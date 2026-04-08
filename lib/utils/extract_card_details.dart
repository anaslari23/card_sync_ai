import 'dart:convert';
import 'dart:typed_data';

import 'package:card_sync_ai/constants/field_const.dart';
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
  static const double aiTemperature = 0.1;
  static const int maxTokens = 2048;
  static const CardSource qrCodeSource = CardSource.qrCode;
  static const CardSource imageSource =
      CardSource.camera; // Default for image extraction

  // Use localhost (ensure you run 'adb reverse tcp:8000 tcp:8000')
  static const String backendUrl = "http://localhost:8000/scan";
}

// AI Prompts in a separate class for better organization
class _AIPrompts {
  static String get _baseJsonStructure => '''
{
  "${FieldConst.title}": "honorific like Mr., Mrs., Dr., Prof. - ONLY if it comes before the name",
  "${FieldConst.firstName}": "first name",
  "${FieldConst.middleName}": "middle name",
  "${FieldConst.lastName}": "last name",
  "${FieldConst.primaryPhone}": "primary phone in E.164 format",
  "${FieldConst.mobilePhone}": "mobile phone in E.164 format",
  "${FieldConst.email}": "email address",
  "${FieldConst.companyName}": "company or organization name",
  "${FieldConst.position}": "job title or position",
  "${FieldConst.description}": "company or role description",
  "${FieldConst.website}": "website URL",
  "${FieldConst.industry}": "industry or business sector",
  "${FieldConst.street}": "street address",
  "${FieldConst.city}": "city",
  "${FieldConst.state}": "state or province",
  "${FieldConst.postalCode}": "postal or ZIP code",
  "${FieldConst.country}": "country",
  "${FieldConst.notes}": "additional information or notes"
}''';

  static String get _baseRules => '''
IMPORTANT RULES:
1. Extract ALL available information accurately
2. If multiple people are mentioned, put the primary person in main fields and others in notes
3. Phone numbers should be in E.164 format (e.g., +1234567890)
4. Only use title field for honorifics before the name (Mr., Mrs., Dr., Prof.)
5. Professional credentials (M.D., Ph.D., MBA) go in position field, not title
6. Return valid JSON only, no markdown formatting.
7. CRITICAL: Ensure the JSON is complete and ends with "}". Do not truncate the response.
8. Use null for missing fields
9. Ensure addresses are complete when extracted
10. Separate personal titles from professional positions''';

  static String getImageExtractionPrompt() => '''
Extract business card data from the image and return it as JSON in this exact format:
$_baseJsonStructure

$_baseRules

Additional rules for image extraction:
- Extract data from both sides if visible
- Handle multiple languages if present
- Pay attention to logos and visual context
- Extract social media handles if visible''';

  static String getTextExtractionPrompt(String text) => '''
Extract business card data from the following text and return it as JSON in this exact format:
$_baseJsonStructure

$_baseRules

Text to analyze:
$text''';
}

// Retries a Gemini API call on transient errors (e.g. 503) with exponential backoff
Future<T?> _retryGeminiCall<T>(Future<T?> Function() call,
    {int maxAttempts = 3}) async {
  for (int attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      return await call();
    } catch (e) {
      final isTransient = e.toString().contains('503') ||
          e.toString().contains('Service Unavailable') ||
          e.toString().contains('500');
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
      // Clean the JSON response from AI
      final jsonString = jsonText
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .replaceAll('`', '')
          .trim();

      if (jsonString.isEmpty) {
        print('Empty JSON response from AI');
        return null;
      }

      final dynamic parsedJson = jsonDecode(jsonString);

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
      temperature: _ExtractionConstants.aiTemperature,
      maxOutputTokens: _ExtractionConstants.maxTokens,
      topP: 0.9, // Balanced precision
      topK: 40,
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

    // 2. FALLBACK: Direct Gemini extraction (if backend is down or failed)
    print('Falling back to direct Gemini extraction...');
    final prompt = ocrText != null
        ? "${_AIPrompts.getImageExtractionPrompt()}\n\nHere is the OCR text extracted from the card to help you:\n$ocrText"
        : _AIPrompts.getImageExtractionPrompt();

    final response = await _retryGeminiCall(
      () => Gemini.instance.textAndImage(
        generationConfig: _ExtractionService._createAIConfig(),
        text: prompt,
        images: [imageBytes!],
      ),
    );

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
