import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;

import 'package:card_sync_ai/models/business_card_model.dart';
import 'package:card_sync_ai/models/card_source.dart';

/// A single word/text region detected by PaddleOCR.
class OcrWord {
  final String text;
  final double confidence;

  /// 4 corner points in the processed image's pixel space:
  /// [[x1,y1], [x2,y2], [x3,y3], [x4,y4]] — top-left → clockwise
  final List<List<int>> box;

  const OcrWord({
    required this.text,
    required this.confidence,
    required this.box,
  });

  factory OcrWord.fromJson(Map<String, dynamic> j) => OcrWord(
        text: j['text'] as String,
        confidence: (j['confidence'] as num).toDouble(),
        box: (j['box'] as List)
            .map((pt) => (pt as List).map((v) => (v as num).toInt()).toList())
            .toList(),
      );

  /// Bounding rect (min/max of the 4 polygon points).
  Rect get boundingRect {
    final xs = box.map((p) => p[0].toDouble()).toList();
    final ys = box.map((p) => p[1].toDouble()).toList();
    return Rect.fromLTRB(
      xs.reduce((a, b) => a < b ? a : b),
      ys.reduce((a, b) => a < b ? a : b),
      xs.reduce((a, b) => a > b ? a : b),
      ys.reduce((a, b) => a > b ? a : b),
    );
  }

  /// Centre Y of this word in the image (useful for spatial sorting).
  double get centerY {
    final ys = box.map((p) => p[1].toDouble()).toList();
    return (ys.reduce((a, b) => a + b)) / ys.length;
  }

  /// Centre X of this word in the image.
  double get centerX {
    final xs = box.map((p) => p[0].toDouble()).toList();
    return (xs.reduce((a, b) => a + b)) / xs.length;
  }

  /// Approximate font size — height of the bounding rect.
  double get height => boundingRect.height;
}

/// Full response from the Colab /ocr endpoint.
class ColabOcrResult {
  final bool success;
  final List<OcrWord> words;
  final int imageWidth;
  final int imageHeight;

  /// Perspective-corrected + binarized image (JPEG bytes).
  /// Show this in the review screen instead of the raw crop.
  final Uint8List? processedImage;

  final bool perspectiveApplied;
  final String? error;

  const ColabOcrResult({
    required this.success,
    required this.words,
    required this.imageWidth,
    required this.imageHeight,
    this.processedImage,
    this.perspectiveApplied = false,
    this.error,
  });

  /// Convenience: all text lines sorted top-to-bottom, left-to-right.
  List<OcrWord> get sortedWords {
    final sorted = List<OcrWord>.from(words);
    sorted.sort((a, b) {
      final dyDiff = a.centerY.compareTo(b.centerY);
      if (dyDiff.abs() > 10) return dyDiff;
      return a.centerX.compareTo(b.centerX);
    });
    return sorted;
  }

  /// Full text in reading order (for debugging / notes field).
  String get fullText => sortedWords.map((w) => w.text).join('\n');

  static ColabOcrResult failure(String error) => ColabOcrResult(
        success: false,
        words: [],
        imageWidth: 0,
        imageHeight: 0,
        error: error,
      );
}

/// HTTP client for the local FastAPI backend (lib/backend/app.py).
///
/// Usage:
///   final card = await LocalOcrService.instance.scan(imageBytes);
///   if (card != null) { /* use backend result */ }
class LocalOcrService {
  LocalOcrService._({required String baseUrl}) : _baseUrl = baseUrl;

  static LocalOcrService? _instance;

  /// Default to localhost:8000. Override via [configure] before first use.
  static LocalOcrService get instance {
    _instance ??= LocalOcrService._(baseUrl: 'http://localhost:8000');
    return _instance!;
  }

  static void configure({required String baseUrl}) {
    _instance = LocalOcrService._(baseUrl: baseUrl);
  }

  final String _baseUrl;

  /// Returns true if the backend is reachable and its model is loaded.
  Future<bool> isAvailable() async {
    try {
      final response =
          await http.get(Uri.parse('$_baseUrl/')).timeout(const Duration(seconds: 2));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// POSTs [imageBytes] (JPEG) to /scan and returns the parsed card, or null
  /// on network error, timeout, or when the backend model is not loaded.
  Future<BusinessCardModel?> scan(
    Uint8List imageBytes, {
    CardSource source = CardSource.camera,
  }) async {
    try {
      final request =
          http.MultipartRequest('POST', Uri.parse('$_baseUrl/scan'));
      request.files.add(http.MultipartFile.fromBytes(
        'file',
        imageBytes,
        filename: 'card.jpg',
      ));

      final streamed = await request.send().timeout(const Duration(seconds: 15));
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode != 200) return null;

      final Map<String, dynamic> json = _decodeJson(response.body);

      if (json.isEmpty) return null;

      final card = BusinessCardModel.fromJson(json);
      return card.copyWith(source: source);
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _decodeJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {};
  }
}

