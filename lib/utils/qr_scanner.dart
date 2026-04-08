import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:card_sync_ai/managers/loading_manager.dart';
import 'package:card_sync_ai/models/business_card_model.dart';
import 'package:card_sync_ai/models/card_source.dart';
import 'package:card_sync_ai/utils/extract_card_details.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:oktoast/oktoast.dart';
import 'package:uuid/uuid.dart';

// Constants for QR processing
class _QRConstants {
  static const int maxDataLength = 5000;
  static const int minDataLength = 3;
  static const CardSource qrCodeSource = CardSource.qrCode;
}

// QR Data Processing Result
class QRProcessingResult {
  final String rawData;
  final String dataType;
  final BusinessCardModel? parsedCard;
  final bool usedAI;
  final DateTime processedAt;
  final String? errorMessage;

  QRProcessingResult({
    required this.rawData,
    required this.dataType,
    this.parsedCard,
    this.usedAI = false,
    required this.processedAt,
    this.errorMessage,
  });

  @override
  String toString() {
    return 'QRProcessingResult(type: $dataType, usedAI: $usedAI, hasCard: ${parsedCard != null}, error: $errorMessage)';
  }
}

// QR Data Analyzer for better classification
class _QRDataAnalyzer {
  static String analyzeDataType(String data) {
    final trimmed = data.trim();

    if (trimmed.toUpperCase().startsWith('BEGIN:VCARD')) return 'vCard';
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) return 'JSON';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://'))
      return 'URL';
    if (trimmed.contains('\n') ||
        trimmed.contains(',') ||
        trimmed.contains(';')) return 'Structured Text';
    if (RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}')
        .hasMatch(trimmed)) return 'Contact Info';

    return 'Plain Text';
  }

  static bool isValidContactData(String data) {
    final trimmed = data.trim();

    // If data is too short, it's probably not contact info
    if (trimmed.length < 5) return false;

    // Check for common contact indicators (more flexible)
    final contactIndicators = [
      RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}'), // Email
      RegExp(r'[\d\+\-\(\)\s]{7,}'), // Phone (7+ digits with formatting)
      RegExp(
          r'\b(Inc\.?|LLC|Corp\.?|Company|Co\.?|Ltd\.?|Limited|Group|Solutions|Services|Consulting|Technologies|Tech)\b',
          caseSensitive: false), // Company
      RegExp(r'BEGIN:VCARD', caseSensitive: false), // vCard
      RegExp(
          r'\b(CEO|CTO|CFO|Manager|Director|President|VP|Vice President|Engineer|Developer|Designer|Analyst)\b',
          caseSensitive: false), // Job titles
      RegExp(r'\b(Mr\.?|Mrs\.?|Ms\.?|Dr\.?|Prof\.?)\s+[A-Z][a-z]+',
          caseSensitive: false), // Names with titles
      RegExp(r'\b[A-Z][a-z]+\s+[A-Z][a-z]+\b'), // Full names (First Last)
      RegExp(r'https?://[^\s]+'), // URLs
      RegExp(r'\b\d{3}[-.\s]?\d{3}[-.\s]?\d{4}\b'), // US phone format
      RegExp(r'\+\d{1,3}[-.\s]?\d+'), // International phone
    ];

    // For structured formats, be more lenient
    if (trimmed.toUpperCase().startsWith('BEGIN:VCARD') ||
        (trimmed.startsWith('{') && trimmed.endsWith('}')) ||
        trimmed.startsWith('http')) {
      return true;
    }

    // For unstructured text, require at least 2 contact indicators OR one strong indicator
    final matchCount =
        contactIndicators.where((pattern) => pattern.hasMatch(trimmed)).length;

    // Strong indicators that almost guarantee contact info
    final strongIndicators = [
      RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}'), // Email
      RegExp(r'BEGIN:VCARD', caseSensitive: false), // vCard
    ];

    final hasStrongIndicator =
        strongIndicators.any((pattern) => pattern.hasMatch(trimmed));

    // Return true if has strong indicator OR multiple weak indicators
    return hasStrongIndicator ||
        matchCount >= 2 ||
        // Special case: if it contains structured data separators, be more lenient
        (matchCount >= 1 &&
            (trimmed.contains('\n') ||
                trimmed.contains(',') ||
                trimmed.contains(';')));
  }

  static Map<String, dynamic> getDataStatistics(String data) {
    final lines =
        data.split('\n').where((line) => line.trim().isNotEmpty).length;
    final words =
        data.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).length;
    final hasEmail = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}')
        .hasMatch(data);
    final hasPhone = RegExp(r'[\d\+\-\(\)\s]{7,}').hasMatch(data);
    final hasUrl = RegExp(r'https?://').hasMatch(data);

    return {
      'length': data.length,
      'lines': lines,
      'words': words,
      'hasEmail': hasEmail,
      'hasPhone': hasPhone,
      'hasUrl': hasUrl,
    };
  }
}

/// Enhanced QR Scanner Screen with improved tracking and processing
class QRScannerScreen extends StatefulWidget {
  static const String routeName = '/qr-scanner';

  const QRScannerScreen({super.key});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  final GlobalKey _scannerKey = GlobalKey();
  MobileScannerController? _cameraController;
  bool _isScanning = true;
  bool _isProcessing = false;
  bool _isCameraInitialized = false;
  String? _lastScannedData;
  QRProcessingResult? _lastResult;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeScanner();
    });
  }

  Future<void> _initializeScanner() async {
    try {
      print('🎥 Initializing camera controller...');

      // Create controller with minimal configuration
      _cameraController = MobileScannerController();

      // Small delay to allow camera to initialize
      await Future.delayed(const Duration(milliseconds: 300));

      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
          _errorMessage = null;
        });
        print('✅ Camera controller initialized successfully');
      }
    } catch (e) {
      print('❌ Error initializing camera: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Camera not available. Please check permissions.';
          _isCameraInitialized = false;
        });
      }
    }
  }

  /// Captures screenshot of the QR scanner widget
  Future<Uint8List?> _captureQRScannerScreenshot() async {
    try {
      print('📸 Capturing QR scanner screenshot...');

      final RenderRepaintBoundary boundary = _scannerKey.currentContext!
          .findRenderObject() as RenderRepaintBoundary;

      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final Uint8List pngBytes = byteData.buffer.asUint8List();
        print('✅ Screenshot captured: ${pngBytes.length} bytes');
        return pngBytes;
      } else {
        print('❌ Failed to convert screenshot to bytes');
        return null;
      }
    } catch (e) {
      print('❌ Error capturing screenshot: $e');
      return null;
    }
  }

  @override
  void dispose() {
    print('🗑️ Disposing camera controller...');
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text(
          'Scan QR Code',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: Icon(
              Icons.flash_off,
              color: _isProcessing || !_isCameraInitialized
                  ? Colors.grey.withOpacity(0.5)
                  : Colors.grey,
            ),
            onPressed: _isProcessing || !_isCameraInitialized
                ? null
                : () {
                    // Toggle torch if controller is available
                    try {
                      _cameraController?.toggleTorch();
                    } catch (e) {
                      print('❌ Error toggling torch: $e');
                    }
                  },
          ),
          IconButton(
            icon: Icon(
              Icons.camera_rear,
              color: _isProcessing || !_isCameraInitialized
                  ? Colors.grey.withOpacity(0.5)
                  : Colors.white,
            ),
            onPressed: _isProcessing || !_isCameraInitialized
                ? null
                : () {
                    // Switch camera if controller is available
                    try {
                      _cameraController?.switchCamera();
                    } catch (e) {
                      print('❌ Error switching camera: $e');
                    }
                  },
          ),
        ],
      ),
      body: Stack(
        children: [
          // Camera initialization or error state
          if (!_isCameraInitialized || _errorMessage != null)
            _buildCameraInitializationState(),

          // QR Scanner (only show when camera is ready)
          if (_isCameraInitialized &&
              _cameraController != null &&
              _errorMessage == null)
            RepaintBoundary(
              key: _scannerKey,
              child: MobileScanner(
                onDetect: _onDetect,
              ),
            ),

          // Processing overlay
          if (_isProcessing)
            Container(
              width: double.infinity,
              height: double.infinity,
              color: Colors.black.withOpacity(0.7),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'Processing QR Code...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),

          // Scanning overlay (only show when scanning and camera ready)
          if (!_isProcessing && _isCameraInitialized && _errorMessage == null)
            Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.5),
              ),
              child: _buildScanningOverlay(context),
            ),
        ],
      ),
    );
  }

  Widget _buildCameraInitializationState() {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_errorMessage != null) ...[
              const Icon(
                Icons.error_outline,
                color: Colors.red,
                size: 64,
              ),
              const SizedBox(height: 16),
              Text(
                'Camera Error',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _errorMessage = null;
                  });
                  _initializeScanner();
                },
                child: const Text('Retry'),
              ),
            ] else ...[
              const CircularProgressIndicator(color: Colors.white),
              const SizedBox(height: 16),
              const Text(
                'Initializing Camera...',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildScanningOverlay(BuildContext context) {
    return Stack(
      children: [
        // Scanning area with animated border
        Center(
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).primaryColor,
                width: 2,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Stack(
              children: [
                // Corner indicators
                ...List.generate(
                    4, (index) => _buildCornerIndicator(context, index)),
              ],
            ),
          ),
        ),
        // Instructions
        Positioned(
          bottom: 150,
          left: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.8),
              borderRadius: BorderRadius.circular(10),
            ),
            child: _buildInstructions(context),
          ),
        ),
      ],
    );
  }

  Widget _buildCornerIndicator(BuildContext context, int index) {
    const double size = 20;
    final color = Theme.of(context).primaryColor;

    late Alignment alignment;
    late BorderRadius borderRadius;

    switch (index) {
      case 0: // Top-left
        alignment = Alignment.topLeft;
        borderRadius = const BorderRadius.only(topLeft: Radius.circular(8));
        break;
      case 1: // Top-right
        alignment = Alignment.topRight;
        borderRadius = const BorderRadius.only(topRight: Radius.circular(8));
        break;
      case 2: // Bottom-left
        alignment = Alignment.bottomLeft;
        borderRadius = const BorderRadius.only(bottomLeft: Radius.circular(8));
        break;
      case 3: // Bottom-right
        alignment = Alignment.bottomRight;
        borderRadius = const BorderRadius.only(bottomRight: Radius.circular(8));
        break;
    }

    return Align(
      alignment: alignment,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withOpacity(0.8),
          borderRadius: borderRadius,
        ),
      ),
    );
  }

  Widget _buildInstructions(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.qr_code_scanner,
          color: Theme.of(context).primaryColor,
          size: 40,
        ),
        const SizedBox(height: 12),
        const Text(
          'Position the QR code within the frame',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'AI will extract contact information from any text format',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 14,
          ),
          textAlign: TextAlign.center,
        ),
        if (_lastResult != null) ...[
          const SizedBox(height: 8),
          Text(
            'Last scan: ${_lastResult!.dataType}',
            style: const TextStyle(
              color: Colors.green,
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'Supports: vCard • JSON • Contact Info • Plain Text',
            style: TextStyle(
              color: Colors.white60,
              fontSize: 11,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  void _onDetect(BarcodeCapture capture) {
    if (!_isScanning || _isProcessing || !_isCameraInitialized) return;

    try {
      final List<Barcode> barcodes = capture.barcodes;
      if (barcodes.isEmpty) return;

      final barcode = barcodes.first;
      final rawData = barcode.rawValue?.trim();

      if (rawData == null || rawData.isEmpty) {
        print('⚠️ Empty QR code detected');
        return;
      }

      // Prevent duplicate processing
      if (_lastScannedData == rawData) {
        print('⚠️ Duplicate QR code detected, ignoring');
        return;
      }

      // Validate data length
      if (rawData.length < _QRConstants.minDataLength) {
        print('⚠️ QR code data too short: ${rawData.length} chars');
        showToast("QR code data too short");
        return;
      }

      if (rawData.length > _QRConstants.maxDataLength) {
        print('⚠️ QR code data too long: ${rawData.length} chars');
        showToast("QR code data too long (${rawData.length} chars)");
        return;
      }

      print(
          '📱 QR code detected: ${rawData.substring(0, rawData.length > 50 ? 50 : rawData.length)}${rawData.length > 50 ? '...' : ''}');

      // Update state
      setState(() {
        _isScanning = false;
        _isProcessing = true;
        _lastScannedData = rawData;
      });

      _processQRCodeDataEnhanced(rawData, capture.image);
    } catch (e) {
      print('❌ Error in QR detection: $e');
      showToast("Error reading QR code");
    }
  }

  Future<void> _processQRCodeDataEnhanced(
      String qrData, Uint8List? qrImage) async {
    final startTime = DateTime.now();
    QRProcessingResult? result;

    try {
      LoadingManager.startLoading();

      // Analyze QR data
      final dataType = _QRDataAnalyzer.analyzeDataType(qrData);
      final stats = _QRDataAnalyzer.getDataStatistics(qrData);
      final isValidContact = _QRDataAnalyzer.isValidContactData(qrData);

      print('🔍 QR Data Analysis:');
      print('   Type: $dataType');
      print('   Length: ${stats['length']} chars');
      print('   Lines: ${stats['lines']}');
      print('   Words: ${stats['words']}');
      print('   Has Email: ${stats['hasEmail']}');
      print('   Has Phone: ${stats['hasPhone']}');
      print('   Has URL: ${stats['hasUrl']}');
      print('   Valid Contact: $isValidContact');
      print(
          '   Raw Data Preview: ${qrData.substring(0, qrData.length > 100 ? 100 : qrData.length)}${qrData.length > 100 ? '...' : ''}');

      if (!isValidContact) {
        print('⚠️ QR data does not appear to contain contact information');
        print('💡 Attempting AI extraction anyway...');
        // Don't return early - let AI try to extract anyway
      }

      // Extract business card information
      final businessCard = await _extractCardDetailsFromQRText(qrData, qrImage);

      // Create processing result
      result = QRProcessingResult(
        rawData: qrData,
        dataType: dataType,
        parsedCard: businessCard,
        usedAI: businessCard?.source == _QRConstants.qrCodeSource,
        processedAt: DateTime.now(),
      );

      final processingTime = DateTime.now().difference(startTime);
      print('⏱️ Processing completed in ${processingTime.inMilliseconds}ms');
      print('📊 Result: $result');

      if (businessCard != null) {
        _lastResult = result;

        // 📸 Capture QR scanner screenshot for Odoo API
        try {
          print('📸 Capturing QR scanner screenshot...');
          final screenshotBytes = await _captureQRScannerScreenshot();
          if (screenshotBytes != null) {
            print(
                '✅ Screenshot captured successfully: ${screenshotBytes.length} bytes');
            // TODO: Send screenshot directly to Odoo API
            // Note: This bypasses AI processing as requested
          } else {
            print('⚠️ Failed to capture screenshot');
          }
        } catch (e) {
          print('❌ Screenshot capture error: $e');
        }

        showToast("QR Code processed successfully!");
        Get.back(result: businessCard);
      } else {
        result = QRProcessingResult(
          rawData: qrData,
          dataType: dataType,
          processedAt: DateTime.now(),
          errorMessage: "Failed to extract contact information",
        );

        print('❌ Failed to extract contact information from QR code');

        // Show option to try anyway if it seems like it might contain contact info
        if (qrData.length > 10 &&
            (qrData.contains(' ') || qrData.contains('\n'))) {
          showToast(
              "Could not extract contact info. Try scanning again or check QR code format.");
        } else {
          showToast("QR code doesn't appear to contain contact information");
        }

        _resetScanning();
      }
    } catch (e) {
      final processingTime = DateTime.now().difference(startTime);
      result = QRProcessingResult(
        rawData: qrData,
        dataType: _QRDataAnalyzer.analyzeDataType(qrData),
        processedAt: DateTime.now(),
        errorMessage: e.toString(),
      );

      print(
          '❌ Error processing QR code (${processingTime.inMilliseconds}ms): $e');
      print('📊 Error Result: $result');

      showToast("Error processing QR code: ${e.toString()}");
      _resetScanning();
    } finally {
      LoadingManager.dismissLoading();
    }
  }

  void _resetScanning() {
    if (mounted) {
      setState(() {
        _isScanning = true;
        _isProcessing = false;
      });
    }
  }

  /// Enhanced extraction of business card information from QR text using AI
  Future<BusinessCardModel?> _extractCardDetailsFromQRText(
      String qrData, Uint8List? qrImage) async {
    try {
      final dataLength = qrData.length;
      final dataType = _QRDataAnalyzer.analyzeDataType(qrData);

      print('📝 Extracting card details:');
      print('   Data Type: $dataType');
      print('   Data Length: $dataLength chars');
      print(
          '   Preview: ${qrData.substring(0, dataLength > 100 ? 100 : dataLength)}${dataLength > 100 ? '...' : ''}');

      // First try to parse structured data (vCard, JSON, etc.)
      final structuredCard = await _parseQRCodeData(qrData);
      if (structuredCard != null) {
        print('✅ Successfully parsed structured QR data ($dataType)');

        // Add QR image if available
        if (qrImage != null) {
          structuredCard.image = base64Encode(qrImage);
          print('🖼️ QR image attached to card');
        }

        structuredCard.source = _QRConstants.qrCodeSource;
        return structuredCard;
      }

      // If no structured data found, send QR text to AI for extraction
      print('🤖 No structured data found, sending to AI for extraction');
      return await _sendQRTextToAI(qrData, qrImage);
    } catch (e) {
      print('❌ Error extracting card details from QR text: $e');
      return null;
    }
  }

  /// Enhanced AI processing for QR text extraction
  Future<BusinessCardModel?> _sendQRTextToAI(
      String qrText, Uint8List? qrImage) async {
    try {
      final startTime = DateTime.now();
      print('🚀 Sending QR text to AI for extraction');
      print('   Text length: ${qrText.length} characters');

      // Use the AI extraction function designed for text input
      final businessCard = await captureAndExtractCardDetailsFromText(qrText);

      final processingTime = DateTime.now().difference(startTime);

      if (businessCard != null) {
        print(
            '✅ AI extraction successful (${processingTime.inMilliseconds}ms)');
        print(
            '   Extracted: ${businessCard.firstName} ${businessCard.lastName}');
        print('   Company: ${businessCard.companyName ?? 'N/A'}');
        print('   Email: ${businessCard.email ?? 'N/A'}');
        print(
            '   Phone: ${businessCard.primaryPhone ?? businessCard.mobilePhone ?? 'N/A'}');

        // Add the QR image to the business card if available
        if (qrImage != null) {
          businessCard.image = base64Encode(qrImage);
          print('🖼️ QR image attached to extracted card');
        }

        businessCard.source = _QRConstants.qrCodeSource;
        return businessCard;
      } else {
        print(
            '❌ AI extraction returned null (${processingTime.inMilliseconds}ms)');
        return null;
      }
    } catch (e) {
      print('❌ Error sending QR text to AI: $e');
      return null;
    }
  }

  /// Enhanced QR code data parsing with better validation
  Future<BusinessCardModel?> _parseQRCodeData(String qrData) async {
    try {
      final trimmedData = qrData.trim();
      final dataType = _QRDataAnalyzer.analyzeDataType(trimmedData);

      print('🔍 Parsing QR code data:');
      print('   Detected type: $dataType');
      print('   Data length: ${trimmedData.length} chars');

      // Check if it's a vCard format
      if (trimmedData.toUpperCase().startsWith('BEGIN:VCARD')) {
        print('📇 Processing vCard format');
        return _parseVCard(trimmedData);
      }

      // Check if it's JSON format
      if (trimmedData.startsWith('{') && trimmedData.endsWith('}')) {
        try {
          final Map<String, dynamic> jsonData = jsonDecode(trimmedData);
          print(
              '📄 Processing JSON format with ${jsonData.keys.length} fields');
          return _parseJsonCard(jsonData);
        } catch (e) {
          print('❌ Failed to parse as JSON: $e');
        }
      }

      // Check if it's a URL format
      if (trimmedData.startsWith('http://') ||
          trimmedData.startsWith('https://')) {
        print('🔗 Processing URL format');
        return _parseUrlFormat(trimmedData);
      }

      // Check if it's a simple contact format (multiple lines or comma-separated)
      if (trimmedData.contains('\n') ||
          trimmedData.contains(',') ||
          trimmedData.contains(';')) {
        print('📝 Processing structured text format');
        return _parseSimpleFormat(trimmedData);
      }

      // If none of the structured formats work, return null to use AI
      print('❓ No structured format detected, will use AI extraction');
      return null;
    } catch (e) {
      print('❌ Error parsing QR code data: $e');
      return null;
    }
  }

  /// Parses vCard format QR codes
  BusinessCardModel _parseVCard(String vCardData) {
    final Map<String, String> fields = {};

    final lines = vCardData.split('\n');
    for (final line in lines) {
      if (line.contains(':')) {
        final parts = line.split(':');
        if (parts.length >= 2) {
          final key = parts[0].trim().toUpperCase();
          final value = parts.sublist(1).join(':').trim();

          // Handle different vCard fields
          switch (key) {
            case 'FN':
              fields['fullName'] = value;
              break;
            case 'N':
              final nameParts = value.split(';');
              if (nameParts.isNotEmpty) fields['lastName'] = nameParts[0];
              if (nameParts.length > 1) fields['firstName'] = nameParts[1];
              if (nameParts.length > 2) fields['middleName'] = nameParts[2];
              if (nameParts.length > 3) fields['title'] = nameParts[3];
              break;
            case 'TEL':
            case 'TEL;TYPE=CELL':
            case 'TEL;TYPE=MOBILE':
              fields['mobilePhone'] = value.replaceAll(RegExp(r'[^\d+]'), '');
              break;
            case 'TEL;TYPE=WORK':
              fields['primaryPhone'] = value.replaceAll(RegExp(r'[^\d+]'), '');
              break;
            case 'EMAIL':
            case 'EMAIL;TYPE=WORK':
              fields['email'] = value;
              break;
            case 'ORG':
              fields['companyName'] = value;
              break;
            case 'TITLE':
              fields['position'] = value;
              break;
            case 'URL':
              fields['website'] = value;
              break;
            case 'ADR':
            case 'ADR;TYPE=WORK':
              final addressParts = value.split(';');
              if (addressParts.length >= 3) {
                fields['street'] =
                    '${addressParts[0]} ${addressParts[1]}'.trim();
                fields['city'] = addressParts[2];
              }
              if (addressParts.length >= 4) fields['state'] = addressParts[3];
              if (addressParts.length >= 5)
                fields['postalCode'] = addressParts[4];
              if (addressParts.length >= 6) fields['country'] = addressParts[5];
              break;
            case 'NOTE':
              fields['notes'] = value;
              break;
          }
        }
      }
    }

    // If fullName exists but no separate name fields, try to parse it
    if (fields['fullName'] != null && fields['firstName'] == null) {
      final nameParts = fields['fullName']!.split(' ');
      if (nameParts.isNotEmpty) {
        fields['firstName'] = nameParts.first;
        if (nameParts.length > 1) {
          fields['lastName'] = nameParts.sublist(1).join(' ');
        }
      }
    }

    return BusinessCardModel(
      id: const Uuid().v1(),
      title: fields['title'],
      firstName: fields['firstName'],
      middleName: fields['middleName'],
      lastName: fields['lastName'],
      primaryPhone: fields['primaryPhone'],
      mobilePhone: fields['mobilePhone'],
      email: fields['email'],
      companyName: fields['companyName'],
      position: fields['position'],
      website: fields['website'],
      street: fields['street'],
      city: fields['city'],
      state: fields['state'],
      postalCode: fields['postalCode'],
      country: fields['country'],
      notes: fields['notes'],
      source: CardSource.qrCode,
      savedToDraft: false,
      savedToContact: false,
      savedToOdoo: false,
      isBothSideIncluded: false,
      createdAt: DateTime.now(),
    );
  }

  /// Parses JSON format QR codes
  BusinessCardModel _parseJsonCard(Map<String, dynamic> jsonData) {
    return BusinessCardModel(
      id: const Uuid().v1(),
      title: jsonData['title'],
      firstName: jsonData['firstName'] ?? jsonData['first_name'],
      middleName: jsonData['middleName'] ?? jsonData['middle_name'],
      lastName: jsonData['lastName'] ?? jsonData['last_name'],
      primaryPhone: jsonData['phone'] ?? jsonData['primaryPhone'],
      mobilePhone: jsonData['mobile'] ?? jsonData['mobilePhone'],
      email: jsonData['email'],
      companyName: jsonData['company'] ?? jsonData['companyName'],
      position: jsonData['position'] ?? jsonData['title'],
      website: jsonData['website'] ?? jsonData['url'],
      street: jsonData['address'] ?? jsonData['street'],
      city: jsonData['city'],
      state: jsonData['state'],
      postalCode: jsonData['postalCode'] ?? jsonData['zip'],
      country: jsonData['country'],
      notes: jsonData['notes'],
      source: CardSource.qrCode,
      savedToDraft: false,
      savedToContact: false,
      savedToOdoo: false,
      isBothSideIncluded: false,
      createdAt: DateTime.now(),
    );
  }

  /// Parses simple text format QR codes
  BusinessCardModel _parseSimpleFormat(String data) {
    final lines = data
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    final Map<String, String> fields = {};

    // Also try comma and semicolon separated format
    if (lines.length == 1 && (data.contains(',') || data.contains(';'))) {
      final separator = data.contains(',') ? ',' : ';';
      lines.clear();
      lines.addAll(data
          .split(separator)
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty));
    }

    for (final line in lines) {
      final trimmedLine = line.trim();
      if (trimmedLine.isEmpty) continue;

      // Check for email pattern
      if (RegExp(r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b')
          .hasMatch(trimmedLine)) {
        fields['email'] = trimmedLine;
      }
      // Check for phone number pattern
      else if (RegExp(r'[\d\+\-\(\)\s]{7,}').hasMatch(trimmedLine) &&
          RegExp(r'\d').allMatches(trimmedLine).length >= 7) {
        final cleanPhone = trimmedLine.replaceAll(RegExp(r'[^\d+]'), '');
        if (fields['primaryPhone'] == null) {
          fields['primaryPhone'] = cleanPhone;
        } else {
          fields['mobilePhone'] = cleanPhone;
        }
      }
      // Check for URL pattern
      else if (RegExp(r'^https?://').hasMatch(trimmedLine)) {
        fields['website'] = trimmedLine;
      }
      // Check for potential company names (usually contain company keywords)
      else if (RegExp(
              r'\b(Inc\.?|LLC|Corp\.?|Company|Co\.?|Ltd\.?|Limited|Group|Solutions|Services|Consulting|Technologies|Tech)\b',
              caseSensitive: false)
          .hasMatch(trimmedLine)) {
        if (fields['companyName'] == null) {
          fields['companyName'] = trimmedLine;
        }
      }
      // Remaining lines might be names
      else {
        if (fields['firstName'] == null) {
          final nameParts =
              trimmedLine.split(' ').where((part) => part.isNotEmpty).toList();
          if (nameParts.isNotEmpty) {
            fields['firstName'] = nameParts.first;
            if (nameParts.length > 1) {
              fields['lastName'] = nameParts.sublist(1).join(' ');
            }
          }
        } else if (fields['companyName'] == null) {
          // If we already have a name, this might be company
          fields['companyName'] = trimmedLine;
        } else if (fields['position'] == null) {
          // Could be a position/title
          fields['position'] = trimmedLine;
        }
      }
    }

    return BusinessCardModel(
      id: const Uuid().v1(),
      firstName: fields['firstName'],
      lastName: fields['lastName'],
      primaryPhone: fields['primaryPhone'],
      mobilePhone: fields['mobilePhone'],
      email: fields['email'],
      companyName: fields['companyName'],
      position: fields['position'],
      website: fields['website'],
      source: CardSource.qrCode,
      savedToDraft: false,
      savedToContact: false,
      savedToOdoo: false,
      isBothSideIncluded: false,
      createdAt: DateTime.now(),
    );
  }

  /// Parses URL format that might contain contact parameters
  BusinessCardModel _parseUrlFormat(String url) {
    final uri = Uri.parse(url);
    final params = uri.queryParameters;

    return BusinessCardModel(
      id: const Uuid().v1(),
      firstName: params['name'] ?? params['firstName'],
      lastName: params['lastName'],
      primaryPhone: params['phone'] ?? params['tel'],
      email: params['email'],
      companyName: params['company'],
      website: url,
      source: CardSource.qrCode,
      savedToDraft: false,
      savedToContact: false,
      savedToOdoo: false,
      isBothSideIncluded: false,
      createdAt: DateTime.now(),
    );
  }
}

// Debug helper function for testing QR validation
void debugQRValidation(String testData) {
  final dataType = _QRDataAnalyzer.analyzeDataType(testData);
  final stats = _QRDataAnalyzer.getDataStatistics(testData);
  final isValid = _QRDataAnalyzer.isValidContactData(testData);

  print('🧪 Debug QR Validation:');
  print('   Data: $testData');
  print('   Type: $dataType');
  print('   Valid: $isValid');
  print('   Stats: $stats');
  print('   ---');
}

/// Enhanced utility function to scan QR code and extract business card details
Future<BusinessCardModel?> scanQRCodeAndExtractCardDetails() async {
  try {
    final startTime = DateTime.now();
    print('🎯 Starting QR scanning workflow...');

    final result = await Get.to<BusinessCardModel>(
      () => const QRScannerScreen(),
      fullscreenDialog: true,
      transition: Transition.fadeIn,
      duration: const Duration(milliseconds: 300),
    );

    final totalTime = DateTime.now().difference(startTime);

    if (result != null) {
      print('🎉 QR scan completed successfully!');
      print('   Total time: ${totalTime.inMilliseconds}ms');
      print('   Source: ${result.source}');
      print('   Contact: ${result.firstName} ${result.lastName}');
      print('   Company: ${result.companyName ?? 'N/A'}');
      print('   Has image: ${result.image != null}');

      return result;
    } else {
      print('❌ QR scan cancelled or failed (${totalTime.inMilliseconds}ms)');
      return null;
    }
  } catch (e) {
    print('❌ Error in QR scanning workflow: $e');
    showToast("Error opening QR scanner");
    return null;
  }
}
