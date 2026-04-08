import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'package:card_sync_ai/models/visiting_card_data.dart';

// ─────────────────────────────────────────────
// Main Screen
// ─────────────────────────────────────────────
class CameraScanScreen extends StatefulWidget {
  static const String routeName = '/camera-scan';
  const CameraScanScreen({super.key});

  @override
  State<CameraScanScreen> createState() => _CameraScanScreenState();
}

class _CameraScanScreenState extends State<CameraScanScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isCameraInitialized = false;

  final TextRecognizer _textRecognizer = TextRecognizer();
  bool _isProcessing = false;
  bool _hasCaptured = false;

  int _stabilityCount = 0;
  final int _stabilityThreshold = 5;

  // Extracted card fields shown as overlay hints
  VisitingCardData? _previewData;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  // ── Camera init ──────────────────────────────
  Future<void> _initializeCamera() async {
    _cameras = await availableCameras();
    if (_cameras == null || _cameras!.isEmpty) return;

    _controller = CameraController(
      _cameras![0],
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );

    try {
      await _controller!.initialize();
      if (!mounted) return;
      setState(() => _isCameraInitialized = true);
      _startImageStream();
    } catch (e) {
      debugPrint('Camera initialization error: $e');
    }
  }

  void _startImageStream() {
    if (_controller == null || !_controller!.value.isInitialized) return;
    _controller!.startImageStream((CameraImage image) {
      if (_isProcessing || _hasCaptured) return;
      _processImage(image);
    });
  }

  // ── Image format builder ─────────────────────
  InputImage? _buildInputImage(CameraImage image) {
    final camera = _cameras![0];
    final rotation =
        InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
            InputImageRotation.rotation0deg;

    // Android: convert YUV_420_888 → NV21 manually
    if (Platform.isAndroid) {
      try {
        final yPlane = image.planes[0];
        final uPlane = image.planes[1];
        final vPlane = image.planes[2];

        final int ySize = yPlane.bytes.length;
        final int uvSize = image.width * image.height ~/ 2;
        final nv21 = Uint8List(ySize + uvSize);

        // Copy Y plane
        nv21.setRange(0, ySize, yPlane.bytes);

        // Interleave V and U bytes (NV21 = Y + VU)
        int uvIndex = ySize;
        final int uvPixelStride = uPlane.bytesPerPixel ?? 1;
        final int uvRowStride = uPlane.bytesPerRow;
        final int uvWidth = image.width ~/ 2;
        final int uvHeight = image.height ~/ 2;

        for (int row = 0; row < uvHeight; row++) {
          for (int col = 0; col < uvWidth; col++) {
            final int bufferIndex = row * uvRowStride + col * uvPixelStride;
            if (uvIndex + 1 < nv21.length &&
                bufferIndex < vPlane.bytes.length &&
                bufferIndex < uPlane.bytes.length) {
              nv21[uvIndex++] = vPlane.bytes[bufferIndex]; // V
              nv21[uvIndex++] = uPlane.bytes[bufferIndex]; // U
            }
          }
        }

        return InputImage.fromBytes(
          bytes: nv21,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: rotation,
            format: InputImageFormat.nv21,
            bytesPerRow: yPlane.bytesPerRow,
          ),
        );
      } catch (e) {
        debugPrint('NV21 conversion error: $e');
        return null;
      }
    }

    // iOS: bgra8888 — single plane, use directly
    if (Platform.isIOS) {
      final plane = image.planes[0];
      return InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.bgra8888,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
    }

    return null;
  }

  // ── Frame processing + OCR ───────────────────
  Future<void> _processImage(CameraImage image) async {
    _isProcessing = true;
    try {
      final InputImage? inputImage = _buildInputImage(image);
      if (inputImage == null) {
        debugPrint('No valid image data available for processing');
        return;
      }

      final RecognizedText recognized =
          await _textRecognizer.processImage(inputImage);

      if (!mounted || _hasCaptured) return;

      final text = recognized.text.trim();
      if (text.length > 10) {
        _stabilityCount++;

        // Show a live preview of parsed fields while stabilising
        if (_stabilityCount >= 2) {
          final preview = _parseCardFields(text);
          if (mounted) setState(() => _previewData = preview);
        }

        if (_stabilityCount >= _stabilityThreshold) {
          _captureImage();
        }
      } else {
        _stabilityCount = 0;
        if (mounted) setState(() => _previewData = null);
      }
    } catch (e) {
      debugPrint('Error processing image: $e');
    } finally {
      _isProcessing = false;
    }
  }

  // ── Field parser ─────────────────────────────
  VisitingCardData _parseCardFields(String text) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    // Regexes
    final emailRx = RegExp(r'[\w.+-]+@[\w-]+\.[a-zA-Z]{2,}');
    final phoneRx = RegExp(r'(\+?\d[\d\s\-().]{7,}\d)');
    final websiteRx = RegExp(r'(https?://|www\.)[^\s]+', caseSensitive: false);

    // Designation keywords
    final designationKeywords = [
      'manager',
      'director',
      'ceo',
      'cto',
      'coo',
      'founder',
      'co-founder',
      'president',
      'vp',
      'engineer',
      'developer',
      'designer',
      'analyst',
      'consultant',
      'executive',
      'officer',
      'head',
      'lead',
      'senior',
      'junior',
      'associate',
      'partner',
      'advisor',
      'architect',
      'specialist',
    ];

    String? email, phone, website, name, designation, company, address;

    for (final line in lines) {
      if (email == null && emailRx.hasMatch(line)) {
        email = emailRx.firstMatch(line)!.group(0);
        continue;
      }
      if (website == null && websiteRx.hasMatch(line)) {
        website = websiteRx.firstMatch(line)!.group(0);
        continue;
      }
      if (phone == null && phoneRx.hasMatch(line)) {
        phone = phoneRx.firstMatch(line)!.group(0)?.trim();
        continue;
      }
    }

    // Name: usually first clean line (no digits, not too long)
    for (final line in lines) {
      if (line.contains('@') || websiteRx.hasMatch(line)) continue;
      if (phoneRx.hasMatch(line)) continue;
      if (RegExp(r'\d').hasMatch(line)) continue;
      if (line.length < 3 || line.length > 40) continue;

      final lower = line.toLowerCase();
      final isDesignation = designationKeywords.any((kw) => lower.contains(kw));

      if (name == null && !isDesignation) {
        name = line;
      } else if (designation == null && isDesignation) {
        designation = line;
      } else if (company == null && name != null && designation != null) {
        company = line;
      } else if (address == null && company != null) {
        address = line;
      }
    }

    return VisitingCardData(
      name: name,
      designation: designation,
      phone: phone,
      email: email,
      company: company,
      website: website,
      address: address,
      rawText: text,
    );
  }

  // ── Capture ──────────────────────────────────
  Future<void> _captureImage() async {
    if (_hasCaptured || _controller == null) return;
    _hasCaptured = true;

    try {
      HapticFeedback.mediumImpact();
      final XFile file = await _controller!.takePicture();
      final bytes = await file.readAsBytes();

      if (mounted) {
        // Return both bytes AND parsed card data
        Get.back(result: {
          'bytes': bytes,
          'cardData': _previewData,
        });
      }
    } catch (e) {
      debugPrint('Error capturing image: $e');
      _hasCaptured = false;
      _stabilityCount = 0;
    }
  }

  // ── Lifecycle ─────────────────────────────────
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _textRecognizer.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      ctrl.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  // ── Build ─────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (!_isCameraInitialized || _controller == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Camera preview
          Center(child: CameraPreview(_controller!)),

          // Overlay with card cutout + scan line + corners
          _buildOverlay(),

          // Back button
          Positioned(
            top: 50,
            left: 20,
            child: IconButton(
              icon: const Icon(Icons.arrow_back_ios,
                  color: Colors.white, size: 28),
              onPressed: () => Get.back(),
            ),
          ),

          // Top label
          const Positioned(
            top: 58,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                'SCAN VISITING CARD',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  letterSpacing: 2.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),

          // Live field preview (appears while stabilising)
          if (_previewData != null) _buildLivePreview(),

          // Bottom controls
          _buildBottomControls(),
        ],
      ),
    );
  }

  // ── Overlay (cutout + corners + scan line) ────
  Widget _buildOverlay() {
    return LayoutBuilder(builder: (context, constraints) {
      // Visiting card is typically landscape 3.5 × 2 inches
      final cardWidth = constraints.maxWidth * 0.88;
      final cardHeight = cardWidth * (2 / 3.5);

      return Stack(
        children: [
          // Dimmed surround with transparent cutout
          ColorFiltered(
            colorFilter: ColorFilter.mode(
              Colors.black.withOpacity(0.55),
              BlendMode.srcOut,
            ),
            child: Stack(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    backgroundBlendMode: BlendMode.dstOut,
                  ),
                ),
                Center(
                  child: Container(
                    width: cardWidth,
                    height: cardHeight,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Border outline
          Center(
            child: Container(
              width: cardWidth,
              height: cardHeight,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white24, width: 1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildCorners(top: true, cardWidth: cardWidth),
                  _buildCorners(top: false, cardWidth: cardWidth),
                ],
              ),
            ),
          ),

          // Scan line
          _ScanningLine(width: cardWidth, height: cardHeight),
        ],
      );
    });
  }

  Widget _buildCorners({required bool top, required double cardWidth}) {
    const color = Colors.blueAccent;
    const thickness = 3.5;
    const size = 36.0;

    BoxDecoration make(bool isLeft) {
      return BoxDecoration(
        border: Border(
          top: top
              ? const BorderSide(color: color, width: thickness)
              : BorderSide.none,
          bottom: !top
              ? const BorderSide(color: color, width: thickness)
              : BorderSide.none,
          left: isLeft
              ? const BorderSide(color: color, width: thickness)
              : BorderSide.none,
          right: !isLeft
              ? const BorderSide(color: color, width: thickness)
              : BorderSide.none,
        ),
        borderRadius: BorderRadius.only(
          topLeft: top && isLeft ? const Radius.circular(14) : Radius.zero,
          topRight: top && !isLeft ? const Radius.circular(14) : Radius.zero,
          bottomLeft: !top && isLeft ? const Radius.circular(14) : Radius.zero,
          bottomRight:
              !top && !isLeft ? const Radius.circular(14) : Radius.zero,
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(width: size, height: size, decoration: make(true)),
        Container(width: size, height: size, decoration: make(false)),
      ],
    );
  }

  // ── Live field preview strip ──────────────────
  Widget _buildLivePreview() {
    final d = _previewData!;
    return Positioned(
      left: 16,
      right: 16,
      bottom: 170,
      child: AnimatedOpacity(
        opacity: _previewData != null ? 1 : 0,
        duration: const Duration(milliseconds: 400),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.75),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.blueAccent.withOpacity(0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFF00FF88),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'DETECTED FIELDS',
                    style: TextStyle(
                      color: Color(0xFF00FF88),
                      fontSize: 9,
                      letterSpacing: 1.8,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _previewRow(Icons.person_outline, d.name),
              _previewRow(Icons.work_outline, d.designation),
              _previewRow(Icons.business_outlined, d.company),
              _previewRow(Icons.phone_outlined, d.phone),
              _previewRow(Icons.email_outlined, d.email),
              _previewRow(Icons.language_outlined, d.website),
            ].where((w) => w is! SizedBox || true).toList(),
          ),
        ),
      ),
    );
  }

  Widget _previewRow(IconData icon, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Icon(icon, color: Colors.white38, size: 13),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontFamily: 'monospace',
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // ── Bottom controls ───────────────────────────
  Widget _buildBottomControls() {
    return Positioned(
      bottom: 40,
      left: 0,
      right: 0,
      child: Column(
        children: [
          // Status pill
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Container(
              key: ValueKey(_hasCaptured),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color:
                      _hasCaptured ? const Color(0xFF00FF88) : Colors.white24,
                  width: 1,
                ),
              ),
              child: Text(
                _hasCaptured
                    ? 'Capturing...'
                    : _stabilityCount > 0
                        ? 'Hold still... ($_stabilityCount/$_stabilityThreshold)'
                        : 'Align visiting card in frame',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
          // const SizedBox(height: 20),

          // // Shutter button
          // GestureDetector(
          //   onTap: _captureImage,
          //   child: AnimatedContainer(
          //     duration: const Duration(milliseconds: 200),
          //     width: 68,
          //     height: 68,
          //     decoration: BoxDecoration(
          //       shape: BoxShape.circle,
          //       border: Border.all(
          //         color: _hasCaptured ? Colors.grey : Colors.white,
          //         width: 4,
          //       ),
          //     ),
          //     child: Center(
          //       child: AnimatedContainer(
          //         duration: const Duration(milliseconds: 200),
          //         width: 52,
          //         height: 52,
          //         decoration: BoxDecoration(
          //           color: _hasCaptured ? Colors.grey : Colors.white,
          //           shape: BoxShape.circle,
          //         ),
          //       ),
          //     ),
          //   ),
          // ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Animated scanning line widget
// ─────────────────────────────────────────────
class _ScanningLine extends StatefulWidget {
  final double width;
  final double height;
  const _ScanningLine({required this.width, required this.height});

  @override
  State<_ScanningLine> createState() => _ScanningLineState();
}

class _ScanningLineState extends State<_ScanningLine>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            return Stack(
              alignment: Alignment.center,
              children: [
                // Main scan line
                Positioned(
                  top: widget.height * _animationController.value,
                  child: Container(
                    width: widget.width,
                    height: 2,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.blueAccent,
                          Color(0xFF00BFFF),
                          Colors.blueAccent,
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Glow layer
                Positioned(
                  top: widget.height * _animationController.value - 3,
                  child: Container(
                    width: widget.width * 0.6,
                    height: 8,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.blueAccent.withOpacity(0.18),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
