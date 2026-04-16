import 'dart:convert';
import 'dart:typed_data';

import 'package:card_sync_ai/models/card_source.dart';
import 'package:card_sync_ai/models/visiting_card_data.dart';
import 'package:card_sync_ai/utils/image_handler.dart';
import 'package:card_sync_ai/utils/qr_scanner.dart';
import 'package:card_sync_ai/widgets/image_source_picker_widget.dart';
import 'package:flutter_gemini/flutter_gemini.dart';
import 'package:image_picker/image_picker.dart';

import 'package:http/http.dart' as http;
import '../managers/loading_manager.dart';
import '../models/business_card_model.dart';

// Constants for better maintainability
class _ExtractionConstants {
  static const int maxTextLength = 10000;
  static const int minTextLength = 5;
  // ✅ SPEED: 2048 tokens to ensure long cards never get cut off.
  static const int maxTokens = 2048;

  // ✅ SPEED: gemini-1.5-flash is 10x more available than Pro (avoids 503 errors).
  static const String geminiModel = 'gemini-1.5-flash';

  static const CardSource qrCodeSource = CardSource.qrCode;
  static const CardSource imageSource = CardSource.camera;

  // Use localhost (ensure you run 'adb reverse tcp:8000 tcp:8000')
  static const String backendUrl = "http://localhost:8000/scan";
}

// AI Prompts in a separate class for better organization
class _AIPrompts {
  // ✅ SPEED: Compact prompt — shorter input = fewer tokens = faster response
  static String get _baseJsonStructure => '''
{
  "title": "",
  "first_name": "",
  "middle_name": "",
  "last_name": "",
  "primary_phone": "",
  "mobile_phone": "",
  "email": "",
  "company_name": "",
  "position": "",
  "description": "",
  "website": "",
  "industry": "",
  "street": "",
  "city": "",
  "state": "",
  "postal_code": "",
  "country": "",
  "notes": ""
}''';

  static String getImageExtractionPrompt() =>
      'Act as a professional business card scanner. Your task is to extract EVERY piece of information from the attached image.\n\n'
      'INSTRUCTIONS:\n'
      '1. Scan carefully for: Name, Designation, Company, Multiple Phones, Emails, Website, and full Address.\n'
      '2. If a field has multiple values (like 2 phone numbers), put one in primary/mobile and others in notes.\n'
      '3. Return the data as a single, valid JSON object.\n'
      '4. IMPORTANT: Do not stop or truncate. Ensure the JSON is valid and ends with a "}".\n\n'
      'OUTPUT STRUCTURE:\n'
      '$_baseJsonStructure';

  static String getTextExtractionPrompt(String text) =>
      'Extract all business card details from the text below into a valid JSON object. Do not truncate.\n'
      'Structure: $_baseJsonStructure\n\n'
      'TEXT:\n$text';
}

// Retries a Gemini API call on transient errors (e.g. 503) with exponential backoff
Future<T?> _retryGeminiCall<T>(Future<T?> Function() call,
    {int maxAttempts = 3}) async {
  for (int attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      return await call();
    } catch (e) {
      final errStr = e.toString();

      // ✅ FIX: 403 = API key invalid / unauthorized. Don't retry — fail fast.
      if (errStr.contains('403')) {
        print(
            '[Gemini] ❌ 403 Forbidden — Invalid or missing API key. Check that:\n'
            '  1. Your backend returns a valid "gemini_api" key in /api/auth/login\n'
            '  2. The key is enabled for Gemini API in Google AI Studio\n'
            '  3. The key has no IP/app restrictions blocking it\n'
            '  Error: $e');
        rethrow;
      }

      final isTransient = errStr.contains('503') ||
          errStr.contains('Service Unavailable') ||
          errStr.contains('500');
      if (isTransient && attempt < maxAttempts) {
        final delay = Duration(seconds: 1 << (attempt - 1)); // 1s, 2s, 4s
        print(
            'Gemini transient error (attempt $attempt/$maxAttempts). Retrying in ${delay.inSeconds}s... Error: $e');
        await Future.delayed(delay);
      } else {
        print('Gemini call failed after $attempt attempt(s): $e');
        rethrow;
      }
    }
  }
  return null;
}

// Core extraction logic separated for better maintainability
class _ExtractionService {
  /// Validates and processes AI response to BusinessCardModel
  static Future<BusinessCardModel?> _processAIResponse({
    required String jsonText,
    required CardSource sourceType,
    String? imageBase64,
  }) async {
    try {
      // Step 1: Strip markdown fences and whitespace
      String jsonString = jsonText
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .replaceAll('`', '')
          .trim();

      if (jsonString.isEmpty) {
        print('Empty JSON response from AI');
        return null;
      }

      // Step 2: Extract just the JSON object (from first '{' to last '}')
      final start = jsonString.indexOf('{');
      final end = jsonString.lastIndexOf('}');

      if (start != -1) {
        if (end > start) {
          jsonString = jsonString.substring(start, end + 1);
        } else {
          // ✅ REPAIR: JSON was truncated — try to close the object gracefully
          print('JSON appears truncated, attempting auto-repair...');
          jsonString = jsonString.substring(start);

          // Find the last complete-looking field end (either '",', 'null,', or 'false,')
          // This is a safer way to clean truncated JSON than just lastIndexOf(',')
          final lastFieldEnd =
              RegExp(r'[:,]\s*["\w\s]+$').firstMatch(jsonString);
          if (lastFieldEnd != null) {
            jsonString = jsonString.substring(0, lastFieldEnd.start);
          }

          // Ensure it ends with a closing brace
          if (!jsonString.trim().endsWith('}')) {
            jsonString =
                '${jsonString.trim().endsWith(',') ? jsonString.substring(0, jsonString.length - 1) : jsonString}}';
          }
          print('Repaired JSON: $jsonString');
        }
      }

      dynamic parsedJson;
      try {
        parsedJson = jsonDecode(jsonString);
      } catch (e) {
        print('JSON parse failed even after repair: $e');
        print('Raw JSON string: $jsonText');
        return null;
      }

      if (parsedJson is! Map<String, dynamic>) {
        print(
            'Invalid JSON structure: expected Map, got ${parsedJson.runtimeType}');
        return null;
      }

      print('Successfully parsed JSON with ${parsedJson.keys.length} fields');

      final businessCard = BusinessCardModel.fromJson(
        parsedJson,
        image: imageBase64,
      );

      businessCard.source = sourceType;
      return businessCard;
    } catch (e) {
      print('Error processing AI response: $e');
      print('Raw JSON string: $jsonText');
      return null;
    }
  }

  /// Validates text input for extraction
  static bool _validateTextInput(String text) {
    final trimmedText = text.trim();

    if (trimmedText.isEmpty) {
      print('Empty text provided for extraction');
      return false;
    }

    if (trimmedText.length < _ExtractionConstants.minTextLength) {
      print(
          'Text too short for meaningful extraction: ${trimmedText.length} characters');
      return false;
    }

    if (trimmedText.length > _ExtractionConstants.maxTextLength) {
      print(
          'Text too long, truncating to ${_ExtractionConstants.maxTextLength} characters');
      return true; // We'll truncate but continue
    }

    return true;
  }

  /// Creates optimized AI generation configuration
  static GenerationConfig _createAIConfig() {
    return GenerationConfig(
      temperature: 0.0, // Maximum precision for OCR (avoids guessing)
      maxOutputTokens: _ExtractionConstants.maxTokens,
      topP: 1.0,
      topK: 1,
    );
  }

  /// New: Extract details using our Python Backend (LayoutLMv3 + Gemini)
  static Future<BusinessCardModel?> _extractFromBackend({
    required Uint8List imageBytes,
    required String fileName,
  }) async {
    try {
      print('Calling Python Backend at ${_ExtractionConstants.backendUrl}...');

      var request = http.MultipartRequest(
          'POST', Uri.parse(_ExtractionConstants.backendUrl));
      request.files.add(http.MultipartFile.fromBytes(
        'file',
        imageBytes,
        filename: fileName,
      ));

      var streamedResponse =
          await request.send().timeout(const Duration(seconds: 30));
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        print('Backend successfully processed card');

        return BusinessCardModel.fromJson(
          data,
          image: base64Encode(imageBytes),
        );
      } else {
        print('Backend Error: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e) {
      print('Failed to connect to Python Backend: $e');
      return null;
    }
  }
}

/// New unified function to handle all input sources
Future<BusinessCardModel?> captureAndExtractCardDetailsUnified({
  bool enableEditing = false,
  Uint8List? providedImage,
}) async {
  try {
    if (providedImage != null) {
      print('Processing provided image for extraction');
      return await captureAndExtractCardDetails(
        enableEditing: enableEditing,
        providedImage: providedImage,
      );
    }

    // Show input source picker
    final inputSource = await ImageHandler.showImageSourcePicker();
    if (inputSource == null) {
      print('No input source selected');
      return null;
    }

    print('Selected input source: $inputSource');

    switch (inputSource) {
      case InputSource.camera:
        return await captureAndExtractCardDetails(
          source: ImageSource.camera,
          enableEditing: enableEditing,
        );
      case InputSource.gallery:
        return await captureAndExtractCardDetails(
          source: ImageSource.gallery,
          enableEditing: enableEditing,
        );
      case InputSource.qr:
        return await scanQRCodeAndExtractCardDetails();
    }
  } catch (e) {
    print('Error in unified extraction workflow: $e');
    return null;
  }
}

/// Captures and extracts business card details from images using AI
Future<BusinessCardModel?> captureAndExtractCardDetails({
  ImageSource source = ImageSource.camera,
  bool enableEditing = false,
  Uint8List? providedImage,
}) async {
  Uint8List? imageBytes;

  try {
    // Handle image capture or use provided image
    dynamic result;
    String? ocrText;

    if (providedImage != null) {
      print('Using provided image, compressing...');
      imageBytes = await ImageHandler.compress(providedImage);
    } else {
      print('Capturing new image from $source');
      result = await ImageHandler.captureImage(
        source: source,
        enableEditing: enableEditing,
        compressImage: true,
      );

      if (result is Map) {
        imageBytes = result['bytes'];
        final VisitingCardData? cardData = result['cardData'];
        ocrText = cardData?.rawText;
      } else {
        imageBytes = result as Uint8List?;
      }
    }

    // Validate image data
    if (imageBytes == null || imageBytes.isEmpty) {
      print('No valid image data available for processing');
      return null;
    }

    print('Processing image with Gemini: ${imageBytes.length} bytes');
    if (ocrText != null) {
      print(
          'Using available OCR text as hint for AI: ${ocrText.length} characters');
    }

    LoadingManager.startLoading();

    // 1. PRIMARY: Try the Python Backend (Advanced LayoutLMv3 + Gemini)
    BusinessCardModel? card = await _ExtractionService._extractFromBackend(
      imageBytes: imageBytes,
      fileName: 'card.jpg',
    );

    if (card != null) {
      card.source = _ExtractionConstants.imageSource;
      return card;
    }

    print('SCANNING: Processing with Gemini Pro...');
    print('Image size: ${imageBytes.length} bytes');

    final stopwatch = Stopwatch()..start(); // ⏱️ Start Timer

    final prompt = _AIPrompts.getImageExtractionPrompt();

    final response = await _retryGeminiCall(
      () => Gemini.instance.textAndImage(
        modelName: _ExtractionConstants.geminiModel,
        generationConfig: _ExtractionService._createAIConfig(),
        text: prompt,
        images: [imageBytes!],
      ),
    );

    stopwatch.stop(); // ⏱️ Stop Timer
    print(
        '✅ EXTRACTION COMPLETED in ${stopwatch.elapsed.inMilliseconds / 1000}s');

    if (response?.content?.parts?.isEmpty ?? true) {
      print('No response from AI for image extraction');
      return null;
    }

    final jsonText = response!.content!.parts!
        .whereType<TextPart>()
        .map((e) => e.text)
        .join('');

    return await _ExtractionService._processAIResponse(
      jsonText: jsonText,
      sourceType: _ExtractionConstants.imageSource,
      imageBase64: base64Encode(imageBytes),
    );
  } catch (e) {
    print('Error in image extraction workflow: $e');
    return null;
  } finally {
    LoadingManager.dismissLoading();
    // Clean up image bytes from memory
    imageBytes = null;
  }
}

/// Extracts business card information from QR text using AI
Future<BusinessCardModel?> captureAndExtractCardDetailsFromText(
    String text) async {
  try {
    // Validate input text
    if (!_ExtractionService._validateTextInput(text)) {
      return null;
    }

    // Truncate text if too long
    final processedText = text.length > _ExtractionConstants.maxTextLength
        ? text.substring(0, _ExtractionConstants.maxTextLength)
        : text;

    print(
        'Extracting business card data from text: ${processedText.length} characters');

    LoadingManager.startLoading();

    // Use AI to extract business card data from text (with retry on 503)
    final response = await _retryGeminiCall(
      () => Gemini.instance.text(
        _AIPrompts.getTextExtractionPrompt(processedText),
        modelName: _ExtractionConstants.geminiModel, // ✅ SPEED: flash model
        generationConfig: _ExtractionService._createAIConfig(),
      ),
    );

    if (response?.content?.parts?.isEmpty ?? true) {
      print('No response from AI for text extraction');
      return null;
    }

    final jsonText = response!.content!.parts!
        .whereType<TextPart>()
        .map((e) => e.text)
        .join('');
    print(
        'AI text extraction response received: ${jsonText.length} characters');

    // Process AI response and create business card
    return await _ExtractionService._processAIResponse(
      jsonText: jsonText,
      sourceType: _ExtractionConstants.qrCodeSource,
    );
  } catch (e) {
    print('Error in text extraction workflow: $e');
    return null;
  } finally {
    LoadingManager.dismissLoading();
  }
}
