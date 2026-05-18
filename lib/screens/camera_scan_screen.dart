import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import 'package:card_sync_ai/models/business_card_model.dart';
import 'package:card_sync_ai/models/card_source.dart';
import 'package:card_sync_ai/utils/colab_ocr_service.dart'
    show ColabOcrResult, LocalOcrService, OcrWord;
import 'package:card_sync_ai/utils/scan_logger.dart';
import 'package:card_sync_ai/utils/smart_card_parser.dart';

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
  bool _isStreaming = false;
  InputImageRotation _lastInputRotation = InputImageRotation.rotation0deg;

  int _stabilityCount = 0;
  final int _stabilityThreshold = 5;

  // Live preview
  BusinessCardModel? _previewData;

  // Bounding boxes for live overlay
  List<Rect> _screenSpaceBoxes = [];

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

  Future<void> _startImageStream() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (_isStreaming || _controller!.value.isStreamingImages) return;
    try {
      await _controller!.startImageStream((CameraImage image) {
        if (_isProcessing || _hasCaptured) return;
        _processImage(image);
      });
      _isStreaming = true;
    } catch (e) {
      debugPrint('Image stream start error: $e');
      _isStreaming = _controller?.value.isStreamingImages ?? false;
    }
  }

  Future<void> _stopImageStream() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (!_isStreaming && !controller.value.isStreamingImages) return;
    try {
      await controller.stopImageStream();
    } catch (e) {
      debugPrint('Image stream stop error: $e');
    } finally {
      _isStreaming = false;
    }
  }

  // Accepts a backend result only when it contains a believable name AND at
  // least one contact detail (phone or email). This guards against the base
  // LayoutLMv3 weights randomly labelling address tokens as NAME.
  static bool _backendResultIsUsable(BusinessCardModel? card) {
    if (card == null) return false;
    final hasName = (card.firstName?.isNotEmpty ?? false) ||
        (card.lastName?.isNotEmpty ?? false);
    final hasContact = (card.primaryPhone?.isNotEmpty ?? false) ||
        (card.mobilePhone?.isNotEmpty ?? false) ||
        (card.email?.isNotEmpty ?? false);
    return hasName && hasContact;
  }

  Future<void> _resetForRescan() async {
    _hasCaptured = false;
    _isProcessing = false;
    _stabilityCount = 0;
    _screenSpaceBoxes = [];
    _previewData = null;
    if (mounted) setState(() {});
    await _startImageStream();
  }

  // ── Image format builder ─────────────────────
  InputImage? _buildInputImage(CameraImage image) {
    final camera = _cameras![0];
    final rotation =
        InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
            InputImageRotation.rotation0deg;
    _lastInputRotation = rotation;

    if (Platform.isAndroid) {
      try {
        final yPlane = image.planes[0];
        final uPlane = image.planes[1];
        final vPlane = image.planes[2];

        final int ySize = yPlane.bytes.length;
        final int uvSize = image.width * image.height ~/ 2;
        final nv21 = Uint8List(ySize + uvSize);

        nv21.setRange(0, ySize, yPlane.bytes);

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
              nv21[uvIndex++] = vPlane.bytes[bufferIndex];
              nv21[uvIndex++] = uPlane.bytes[bufferIndex];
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

  // ── Coordinate transform ─────────────────────
  // Transforms a bounding box from camera image coordinates to screen coordinates.
  // Uses the same cover-fit math as the full-screen CameraPreview.
  List<Rect> _transformBoxesToScreen(
      List<Rect> imageBoxes, Size imageSize, Size previewSize) {
    if (imageBoxes.isEmpty) return const [];

    final rotations = <InputImageRotation>[
      _lastInputRotation,
      InputImageRotation.rotation0deg,
      InputImageRotation.rotation90deg,
      InputImageRotation.rotation270deg,
      InputImageRotation.rotation180deg,
    ];

    List<Rect> bestBoxes = const [];
    var bestScore = -double.infinity;
    for (final rotation in rotations.toSet()) {
      final mapped = _mapBoxesForRotation(
        imageBoxes,
        imageSize,
        previewSize,
        rotation,
      );
      final score = _scoreOverlayBoxes(mapped, previewSize);
      if (score > bestScore) {
        bestScore = score;
        bestBoxes = mapped;
      }
    }

    return bestBoxes;
  }

  List<Rect> _mapBoxesForRotation(
    List<Rect> imageBoxes,
    Size imageSize,
    Size previewSize,
    InputImageRotation rotation,
  ) {
    final displaySize = _rotatedImageSize(imageSize, rotation);
    final double scale = max(previewSize.width / displaySize.width,
        previewSize.height / displaySize.height);
    final double ox = (previewSize.width - displaySize.width * scale) / 2;
    final double oy = (previewSize.height - displaySize.height * scale) / 2;

    return imageBoxes.map((rawBox) {
      final box = _rotateImageRect(rawBox, imageSize, rotation);
      return Rect.fromLTRB(
        box.left * scale + ox,
        box.top * scale + oy,
        box.right * scale + ox,
        box.bottom * scale + oy,
      );
    }).toList();
  }

  double _scoreOverlayBoxes(List<Rect> boxes, Size previewSize) {
    if (boxes.isEmpty) return -double.infinity;
    final screen = Offset.zero & previewSize;
    final scanArea = Rect.fromLTWH(
      previewSize.width * 0.06,
      previewSize.height * 0.22,
      previewSize.width * 0.88,
      previewSize.height * 0.52,
    );
    final center = scanArea.center;

    var score = 0.0;
    for (final box in boxes) {
      final clipped = box.intersect(screen);
      if (clipped.isEmpty) {
        score -= 80;
        continue;
      }

      final visibleRatio =
          clipped.width * clipped.height / max(1.0, box.width * box.height);
      score += visibleRatio * 40;
      if (scanArea.overlaps(clipped)) score += 30;

      final distance = (clipped.center - center).distance;
      final normalizedDistance =
          distance / max(previewSize.width, previewSize.height);
      score -= normalizedDistance * 35;

      if (box.left < 0 ||
          box.top < 0 ||
          box.right > previewSize.width ||
          box.bottom > previewSize.height) {
        score -= 20;
      }
    }
    return score / boxes.length;
  }

  Size _rotatedImageSize(Size imageSize, InputImageRotation rotation) {
    switch (rotation) {
      case InputImageRotation.rotation90deg:
      case InputImageRotation.rotation270deg:
        return Size(imageSize.height, imageSize.width);
      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        return imageSize;
    }
  }

  Rect _rotateImageRect(
    Rect box,
    Size imageSize,
    InputImageRotation rotation,
  ) {
    switch (rotation) {
      case InputImageRotation.rotation90deg:
        return Rect.fromLTRB(
          imageSize.height - box.bottom,
          box.left,
          imageSize.height - box.top,
          box.right,
        );
      case InputImageRotation.rotation180deg:
        return Rect.fromLTRB(
          imageSize.width - box.right,
          imageSize.height - box.bottom,
          imageSize.width - box.left,
          imageSize.height - box.top,
        );
      case InputImageRotation.rotation270deg:
        return Rect.fromLTRB(
          box.top,
          imageSize.width - box.right,
          box.bottom,
          imageSize.width - box.left,
        );
      case InputImageRotation.rotation0deg:
        return box;
    }
  }

  // ── Frame processing + OCR ───────────────────
  Future<void> _processImage(CameraImage image) async {
    _isProcessing = true;
    try {
      final InputImage? inputImage = _buildInputImage(image);
      if (inputImage == null) return;

      final RecognizedText recognized =
          await _textRecognizer.processImage(inputImage);

      if (!mounted || _hasCaptured) return;

      final text = recognized.text.trim();

      // Update bounding boxes for live overlay
      final imageSize = Size(image.width.toDouble(), image.height.toDouble());

      // Collect image-space boxes from all blocks
      final rawBoxes = recognized.blocks.map((b) => b.boundingBox).toList();

      if (rawBoxes.isNotEmpty) {
        final screenSize = MediaQuery.sizeOf(context);
        final screenBoxes =
            _transformBoxesToScreen(rawBoxes, imageSize, screenSize);
        if (mounted && !_hasCaptured) {
          setState(() => _screenSpaceBoxes = screenBoxes);
        }
      }

      if (text.length > 10) {
        _stabilityCount++;

        if (_stabilityCount >= 2) {
          final preview = SmartCardParser.parse(
            recognized,
            imageSize: imageSize,
            source: CardSource.camera,
          );
          if (mounted) setState(() => _previewData = preview);
        }

        if (_stabilityCount >= _stabilityThreshold) {
          _captureImage();
        }
      } else {
        _stabilityCount = 0;
        if (mounted) {
          setState(() {
            _previewData = null;
            _screenSpaceBoxes = [];
          });
        }
      }
    } catch (e) {
      debugPrint('Error processing image: $e');
    } finally {
      _isProcessing = false;
    }
  }

  // ── Capture ──────────────────────────────────
  Future<void> _captureImage() async {
    if (_hasCaptured || _controller == null) return;
    _hasCaptured = true;

    try {
      HapticFeedback.mediumImpact();
      final screenSize = MediaQuery.sizeOf(context);
      await _stopImageStream();
      _isProcessing = false;
      _screenSpaceBoxes = [];
      if (mounted) setState(() {});

      ScanLogger.instance.clear();
      ScanLogger.instance.info('Capture', 'Shutter triggered');

      final XFile file = await _controller!.takePicture();
      final rawBytes = await file.readAsBytes();
      ScanLogger.instance
          .info('Capture', 'Raw image: ${rawBytes.length ~/ 1024} KB');

      // 1. Crop to the detected card, falling back to the guide frame if needed.
      final (croppedBytes, croppedSize) =
          await _cropToCardCutout(rawBytes, screenSize);
      final croppedB64 = base64Encode(croppedBytes);
      ScanLogger.instance.info(
          'Capture',
          'Cropped: ${croppedBytes.length ~/ 1024} KB  '
              '${croppedSize.width.toInt()}×${croppedSize.height.toInt()}px');

      // 2. Preprocess + ML Kit OCR (fully on-device, no network)
      final processedBytes = await _preprocessForOcr(croppedBytes);

      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/card_crop.jpg');
      await tempFile.writeAsBytes(processedBytes);

      final croppedInput = InputImage.fromFilePath(tempFile.path);
      final RecognizedText recognized =
          await _textRecognizer.processImage(croppedInput);

      final totalLines =
          recognized.blocks.fold(0, (sum, b) => sum + b.lines.length);
      ScanLogger.instance.info('MLKit',
          '${recognized.blocks.length} blocks  $totalLines lines detected');
      for (final b in recognized.blocks) {
        for (final line in b.lines) {
          ScanLogger.instance.info('OCR', '"${line.text}"');
        }
      }

      ScanLogger.instance.info('Parser', '── Field classification (MLP) ──');
      final BusinessCardModel mlkitCard = SmartCardParser.parse(
        recognized,
        imageSize: croppedSize.isEmpty ? null : croppedSize,
        imageBase64: croppedB64,
        source: CardSource.camera,
      );

      // Try the local FastAPI backend (LayoutLMv3).
      // Quick 2-second availability check first to avoid a 15-second hang
      // when the server is not running.
      BusinessCardModel card = mlkitCard;
      final backendAvailable = await LocalOcrService.instance.isAvailable();
      if (backendAvailable) {
        ScanLogger.instance.info('Backend', 'Server reachable — calling /scan …');
        final BusinessCardModel? backendCard =
            await LocalOcrService.instance.scan(processedBytes, source: CardSource.camera);
        if (_backendResultIsUsable(backendCard)) {
          ScanLogger.instance.success('Backend', 'Backend result used ✓');
          card = backendCard!.copyWith(
            image: mlkitCard.image,
            // Prefer on-device notes (richer text) over backend's sparse output.
            notes: mlkitCard.notes ?? backendCard.notes,
          );
        } else {
          ScanLogger.instance.info('Backend', 'Backend result insufficient — using on-device result');
        }
      } else {
        ScanLogger.instance.info('Backend', 'Server not reachable — using on-device result');
      }

      // ML Kit boxes are in the preprocessed (upscaled) image space.
      // Scale them back to original crop dimensions for the review screen overlay.
      final scaleBack =
          (croppedSize.width > 0 && processedBytes.length > croppedBytes.length)
              ? croppedSize.width / 1600.0
              : 1.0;

      final ColabOcrResult colabResult = ColabOcrResult(
        success: true,
        words: recognized.blocks
            .expand((b) => b.lines.map((l) {
                  final box = l.boundingBox;
                  return OcrWord(
                    text: l.text,
                    confidence: 1.0,
                    box: [
                      [
                        (box.left * scaleBack).round(),
                        (box.top * scaleBack).round()
                      ],
                      [
                        (box.right * scaleBack).round(),
                        (box.top * scaleBack).round()
                      ],
                      [
                        (box.right * scaleBack).round(),
                        (box.bottom * scaleBack).round()
                      ],
                      [
                        (box.left * scaleBack).round(),
                        (box.bottom * scaleBack).round()
                      ],
                    ],
                  );
                }))
            .toList(),
        imageWidth: croppedSize.width.toInt(),
        imageHeight: croppedSize.height.toInt(),
        processedImage: croppedBytes,
      );

      // Log final field assignments
      ScanLogger.instance.success('Fields', 'name="${card.fullName ?? '-'}"');
      ScanLogger.instance
          .success('Fields', 'company="${card.companyName ?? '-'}"');
      ScanLogger.instance
          .success('Fields', 'designation="${card.position ?? '-'}"');
      ScanLogger.instance.success(
          'Fields',
          'phone="${card.primaryPhone ?? '-'}"  '
              'mobile="${card.mobilePhone ?? '-'}"  '
              'office="${card.officePhone ?? '-'}"');
      ScanLogger.instance.success('Fields', 'email="${card.email ?? '-'}"');
      ScanLogger.instance.success('Fields', 'website="${card.website ?? '-'}"');
      if (card.street != null || card.city != null) {
        ScanLogger.instance.success(
            'Fields',
            'address="${[
              card.street,
              card.city,
              card.state
            ].whereType<String>().join(', ')}"');
      }
      if (card.notes != null) {
        ScanLogger.instance.info('Fields', 'notes="${card.notes}"');
      }

      if (mounted) {
        final result = await Get.toNamed(
          '/card-review',
          arguments: {
            'colabResult': colabResult,
            'card': card,
          },
        );

        if (result == 'rescan') {
          await _resetForRescan();
        }
      }
    } catch (e) {
      debugPrint('Error capturing image: $e');
      await _resetForRescan();
    }
  }

  // ── OCR preprocessing ─────────────────────────────────────────────────────
  // Applied BEFORE passing the cropped image to ML Kit.
  // Steps (in order of impact):
  //   1. Upscale to ≥1600 px wide  — ML Kit accuracy jumps significantly on
  //      larger images; most card crops come out at ~800–1000 px.
  //   2. Sharpen                   — tightens blurry character edges caused by
  //      camera optics and JPEG compression.
  //   3. Contrast boost            — lifts faint/coloured text off backgrounds.
  // Grayscale is intentionally skipped: coloured text (orange, red, blue) can
  // lose contrast vs the background when converted to grey.
  Future<Uint8List> _preprocessForOcr(Uint8List bytes) async {
    try {
      img.Image? image = img.decodeJpg(bytes);
      if (image == null) return bytes;

      // 1. Upscale — cubic keeps character edges smooth
      if (image.width < 1600) {
        final scale = 1600 / image.width;
        image = img.copyResize(
          image,
          width: 1600,
          height: (image.height * scale).round(),
          interpolation: img.Interpolation.cubic,
        );
        ScanLogger.instance
            .info('Preprocess', 'Upscaled to ${image.width}×${image.height}');
      }

      // 2. Sharpen — emphasises character edges
      image = img.convolution(
        image,
        filter: [0, -1, 0, -1, 5, -1, 0, -1, 0],
      );

      // 3. Contrast boost — helps faint / coloured text stand out
      image = img.adjustColor(image, contrast: 1.35);

      final result = Uint8List.fromList(img.encodeJpg(image, quality: 95));
      ScanLogger.instance
          .info('Preprocess', 'Done — ${result.length ~/ 1024} KB');
      return result;
    } catch (e) {
      ScanLogger.instance.warn('Preprocess', 'Failed: $e — using raw crop');
      return bytes;
    }
  }

  // ── Crop to detected card ─────────────────────
  // Returns (croppedBytes, croppedSize) so callers can pass size to the parser.
  Future<(Uint8List, Size)> _cropToCardCutout(
      Uint8List bytes, Size screenSize) async {
    try {
      final img.Image? decoded = img.decodeJpg(bytes);
      if (decoded == null) return (bytes, Size.zero);

      final img.Image oriented = img.bakeOrientation(decoded);
      final _DetectedCard? detectedCard = _detectCard(oriented);
      if (detectedCard != null) {
        final img.Image cropped = _rectifyDetectedCard(
          oriented,
          detectedCard,
        );

        final croppedBytes =
            Uint8List.fromList(img.encodeJpg(cropped, quality: 92));
        ScanLogger.instance.success(
            'Crop',
            detectedCard.isPerspectiveCorrected
                ? 'Perspective card crop ${cropped.width}×${cropped.height}'
                : 'Auto card crop ${cropped.width}×${cropped.height}');
        return (
          croppedBytes,
          Size(cropped.width.toDouble(), cropped.height.toDouble())
        );
      }

      ScanLogger.instance
          .warn('Crop', 'Auto card crop failed — using guide frame fallback');

      final double sw = screenSize.width;
      final double sh = screenSize.height;
      final double cardW = sw * 0.88;
      final double cardH = cardW * (2 / 3.5);
      final double cutL = (sw - cardW) / 2;
      final double cutT = (sh - cardH) / 2;

      final double imgW = oriented.width.toDouble();
      final double imgH = oriented.height.toDouble();
      final double scale = min(sw / imgW, sh / imgH);
      final double ox = (sw - imgW * scale) / 2;
      final double oy = (sh - imgH * scale) / 2;

      final int cx = ((cutL - ox) / scale).round().clamp(0, oriented.width - 1);
      final int cy =
          ((cutT - oy) / scale).round().clamp(0, oriented.height - 1);
      final int cw = (cardW / scale).round().clamp(1, oriented.width - cx);
      final int ch = (cardH / scale).round().clamp(1, oriented.height - cy);

      final img.Image cropped =
          img.copyCrop(oriented, x: cx, y: cy, width: cw, height: ch);

      final croppedBytes =
          Uint8List.fromList(img.encodeJpg(cropped, quality: 92));
      return (croppedBytes, Size(cw.toDouble(), ch.toDouble()));
    } catch (e) {
      debugPrint('Crop error: $e');
      return (bytes, Size.zero);
    }
  }

  _DetectedCard? _detectCard(img.Image image) {
    final int maxSide = max(image.width, image.height);
    final double scale = maxSide > 900 ? 900 / maxSide : 1.0;
    final img.Image sample = scale < 1.0
        ? img.copyResize(
            image,
            width: (image.width * scale).round(),
            height: (image.height * scale).round(),
            interpolation: img.Interpolation.average,
          )
        : image;

    final background = _estimateBackgroundColor(sample);
    final int w = sample.width;
    final int h = sample.height;
    final rowCounts = List<int>.filled(h, 0);
    final colCounts = List<int>.filled(w, 0);
    final mask = List<Uint8List>.generate(h, (_) => Uint8List(w));

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final pixel = sample.getPixel(x, y);
        if (!_isLikelyCardPixel(pixel, background)) continue;
        mask[y][x] = 1;
        rowCounts[y]++;
        colCounts[x]++;
      }
    }

    final component = _largestCardLikeComponent(mask, w, h);
    final int? top;
    final int? bottom;
    final int? left;
    final int? right;
    if (component != null) {
      top = component.top;
      bottom = component.bottom;
      left = component.left;
      right = component.right;
      ScanLogger.instance.info(
          'Crop',
          'Card component ${component.width}×${component.height} '
              'pixels=${component.pixelCount}');
    } else {
      final int minRowPixels = max(8, (w * 0.10).round());
      final int minColPixels = max(8, (h * 0.08).round());
      top = _firstDenseIndex(rowCounts, minRowPixels);
      bottom = _lastDenseIndex(rowCounts, minRowPixels);
      left = _firstDenseIndex(colCounts, minColPixels);
      right = _lastDenseIndex(colCounts, minColPixels);
    }
    if (top == null || bottom == null || left == null || right == null) {
      return null;
    }

    final sampleRect = Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      (right + 1).toDouble(),
      (bottom + 1).toDouble(),
    );
    final sampleCorners = _estimateCardCorners(mask, sampleRect);
    final rectifiedCorners = sampleCorners == null
        ? null
        : _scaleAndPadCorners(
            sampleCorners,
            1 / scale,
            image.width.toDouble(),
            image.height.toDouble(),
          );

    var detectedRect = Rect.fromLTRB(
      left / scale,
      top / scale,
      (right + 1) / scale,
      (bottom + 1) / scale,
    ).inflate(18 / scale);

    detectedRect = Rect.fromLTRB(
      detectedRect.left.clamp(0, image.width - 1).toDouble(),
      detectedRect.top.clamp(0, image.height - 1).toDouble(),
      detectedRect.right.clamp(1, image.width).toDouble(),
      detectedRect.bottom.clamp(1, image.height).toDouble(),
    );

    if (detectedRect.width < image.width * 0.25 ||
        detectedRect.height < image.height * 0.10) {
      return null;
    }

    final aspect = detectedRect.width / detectedRect.height;
    final areaRatio = (detectedRect.width * detectedRect.height) /
        (image.width.toDouble() * image.height.toDouble());
    if (aspect < 1.15 ||
        aspect > 2.45 ||
        areaRatio < 0.04 ||
        areaRatio > 0.85) {
      return null;
    }

    return _DetectedCard(
      bounds: detectedRect,
      corners: rectifiedCorners,
    );
  }

  _MaskComponent? _largestCardLikeComponent(
    List<Uint8List> mask,
    int width,
    int height,
  ) {
    final visited = Uint8List(width * height);
    _MaskComponent? best;

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final start = y * width + x;
        if (mask[y][x] == 0 || visited[start] == 1) continue;

        final component = _floodComponent(mask, visited, width, height, x, y);
        final componentArea = component.width * component.height;
        final imageArea = width * height;
        final aspect = component.width / component.height;
        final fillRatio = component.pixelCount / componentArea;
        final areaRatio = componentArea / imageArea;

        final isCardLike = component.width >= width * 0.25 &&
            component.height >= height * 0.08 &&
            aspect >= 1.15 &&
            aspect <= 2.55 &&
            areaRatio >= 0.035 &&
            areaRatio <= 0.85 &&
            fillRatio >= 0.18;

        if (!isCardLike) continue;
        if (best == null || component.pixelCount > best.pixelCount) {
          best = component;
        }
      }
    }

    return best;
  }

  _MaskComponent _floodComponent(
    List<Uint8List> mask,
    Uint8List visited,
    int width,
    int height,
    int startX,
    int startY,
  ) {
    final queue = <int>[startY * width + startX];
    visited[startY * width + startX] = 1;

    var cursor = 0;
    var left = startX;
    var right = startX;
    var top = startY;
    var bottom = startY;
    var count = 0;

    while (cursor < queue.length) {
      final index = queue[cursor++];
      final x = index % width;
      final y = index ~/ width;
      count++;
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      if (y > bottom) bottom = y;

      void push(int nx, int ny) {
        if (nx < 0 || ny < 0 || nx >= width || ny >= height) return;
        if (mask[ny][nx] == 0) return;
        final nextIndex = ny * width + nx;
        if (visited[nextIndex] == 1) return;
        visited[nextIndex] = 1;
        queue.add(nextIndex);
      }

      push(x + 1, y);
      push(x - 1, y);
      push(x, y + 1);
      push(x, y - 1);
    }

    return _MaskComponent(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      pixelCount: count,
    );
  }

  List<Offset>? _estimateCardCorners(List<Uint8List> mask, Rect rect) {
    Offset? topLeft;
    Offset? topRight;
    Offset? bottomLeft;
    Offset? bottomRight;
    var minSum = double.infinity;
    var maxSum = -double.infinity;
    var minDiff = double.infinity;
    var maxDiff = -double.infinity;

    final left = rect.left.floor().clamp(0, mask.first.length - 1);
    final right = rect.right.ceil().clamp(1, mask.first.length);
    final top = rect.top.floor().clamp(0, mask.length - 1);
    final bottom = rect.bottom.ceil().clamp(1, mask.length);

    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        if (mask[y][x] == 0) continue;
        final sum = x + y.toDouble();
        final diff = x - y.toDouble();
        final point = Offset(x.toDouble(), y.toDouble());
        if (sum < minSum) {
          minSum = sum;
          topLeft = point;
        }
        if (sum > maxSum) {
          maxSum = sum;
          bottomRight = point;
        }
        if (diff < minDiff) {
          minDiff = diff;
          bottomLeft = point;
        }
        if (diff > maxDiff) {
          maxDiff = diff;
          topRight = point;
        }
      }
    }

    if (topLeft == null ||
        topRight == null ||
        bottomRight == null ||
        bottomLeft == null) {
      return null;
    }

    final corners = [topLeft, topRight, bottomRight, bottomLeft];
    final topEdge = (topRight - topLeft).distance;
    final bottomEdge = (bottomRight - bottomLeft).distance;
    final leftEdge = (bottomLeft - topLeft).distance;
    final rightEdge = (bottomRight - topRight).distance;
    if ([topEdge, bottomEdge, leftEdge, rightEdge].any((edge) => edge < 20)) {
      return null;
    }

    final width = max(topEdge, bottomEdge);
    final height = max(leftEdge, rightEdge);
    final aspect = width / height;
    if (aspect < 1.15 || aspect > 2.45) return null;

    return corners;
  }

  List<Offset> _scaleAndPadCorners(
    List<Offset> corners,
    double scale,
    double maxWidth,
    double maxHeight,
  ) {
    final scaled = corners.map((point) => point * scale).toList();
    final center = scaled.reduce((a, b) => a + b) / scaled.length.toDouble();
    const padding = 18.0;
    return scaled.map((point) {
      final vector = point - center;
      final distance = vector.distance;
      if (distance == 0) return point;
      final expanded = point + vector / distance * padding;
      return Offset(
        expanded.dx.clamp(0, maxWidth - 1).toDouble(),
        expanded.dy.clamp(0, maxHeight - 1).toDouble(),
      );
    }).toList();
  }

  img.Image _rectifyDetectedCard(img.Image image, _DetectedCard detected) {
    final corners = detected.corners;
    if (corners == null) {
      return img.copyCrop(
        image,
        x: detected.bounds.left.round(),
        y: detected.bounds.top.round(),
        width: detected.bounds.width.round(),
        height: detected.bounds.height.round(),
      );
    }

    final topWidth = (corners[1] - corners[0]).distance;
    final bottomWidth = (corners[2] - corners[3]).distance;
    final leftHeight = (corners[3] - corners[0]).distance;
    final rightHeight = (corners[2] - corners[1]).distance;
    final targetWidth = max(topWidth, bottomWidth).round().clamp(320, 2200);
    final targetHeight = max(leftHeight, rightHeight).round().clamp(180, 1400);

    return img.copyRectify(
      image,
      topLeft: img.Point(corners[0].dx, corners[0].dy),
      topRight: img.Point(corners[1].dx, corners[1].dy),
      bottomRight: img.Point(corners[2].dx, corners[2].dy),
      bottomLeft: img.Point(corners[3].dx, corners[3].dy),
      interpolation: img.Interpolation.linear,
      toImage: img.Image(width: targetWidth, height: targetHeight),
    );
  }

  ({double r, double g, double b, double luma}) _estimateBackgroundColor(
      img.Image image) {
    final samples = <img.Pixel>[];
    final int w = image.width;
    final int h = image.height;
    final points = [
      Offset(w * 0.05, h * 0.05),
      Offset(w * 0.50, h * 0.05),
      Offset(w * 0.95, h * 0.05),
      Offset(w * 0.05, h * 0.50),
      Offset(w * 0.95, h * 0.50),
      Offset(w * 0.05, h * 0.95),
      Offset(w * 0.50, h * 0.95),
      Offset(w * 0.95, h * 0.95),
    ];

    for (final p in points) {
      final x = p.dx.round().clamp(0, w - 1);
      final y = p.dy.round().clamp(0, h - 1);
      samples.add(image.getPixel(x, y));
    }

    double avg(num Function(img.Pixel p) channel) =>
        samples.map(channel).reduce((a, b) => a + b) / samples.length;

    final r = avg((p) => p.r);
    final g = avg((p) => p.g);
    final b = avg((p) => p.b);
    return (r: r, g: g, b: b, luma: _luma(r, g, b));
  }

  bool _isLikelyCardPixel(
    img.Pixel pixel,
    ({double r, double g, double b, double luma}) background,
  ) {
    final r = pixel.r.toDouble();
    final g = pixel.g.toDouble();
    final b = pixel.b.toDouble();
    final luma = _luma(r, g, b);
    final colorDistance = sqrt(
      pow(r - background.r, 2) +
          pow(g - background.g, 2) +
          pow(b - background.b, 2),
    );

    final saturation = _saturation(r, g, b);
    final backgroundSaturation =
        _saturation(background.r, background.g, background.b);

    return colorDistance > 38 ||
        (luma - background.luma).abs() > 34 ||
        (luma > 145 && background.luma < 120) ||
        (saturation - backgroundSaturation).abs() > 0.22;
  }

  int? _firstDenseIndex(List<int> counts, int threshold) {
    for (var i = 0; i < counts.length; i++) {
      final windowEnd = min(counts.length, i + 5);
      final dense = counts.sublist(i, windowEnd).where((c) => c >= threshold);
      if (dense.length >= 3) return i;
    }
    return null;
  }

  int? _lastDenseIndex(List<int> counts, int threshold) {
    for (var i = counts.length - 1; i >= 0; i--) {
      final windowStart = max(0, i - 4);
      final dense =
          counts.sublist(windowStart, i + 1).where((c) => c >= threshold);
      if (dense.length >= 3) return i;
    }
    return null;
  }

  double _luma(double r, double g, double b) =>
      0.299 * r + 0.587 * g + 0.114 * b;

  double _saturation(double r, double g, double b) {
    final maxChannel = max(r, max(g, b));
    final minChannel = min(r, min(g, b));
    if (maxChannel <= 0) return 0;
    return (maxChannel - minChannel) / maxChannel;
  }

  // ── Lifecycle ─────────────────────────────────
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _isStreaming = false;
    _controller?.dispose();
    _textRecognizer.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _isStreaming = false;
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
          Positioned.fill(child: _buildCameraPreview()),

          // Live bounding box overlay
          if (_screenSpaceBoxes.isNotEmpty)
            Positioned.fill(
              child: CustomPaint(
                painter: _BoundingBoxPainter(_screenSpaceBoxes),
              ),
            ),

          // Card cutout + scan line + corners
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

          // Live field preview
          if (_previewData != null) _buildLivePreview(),

          // Bottom status
          _buildBottomControls(),
        ],
      ),
    );
  }

  // ── Overlay (scan guide + scan line) ──────────
  Widget _buildCameraPreview() {
    final controller = _controller!;
    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return CameraPreview(controller);
    }

    final displayWidth = previewSize.height;
    final displayHeight = previewSize.width;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: displayWidth,
          height: displayHeight,
          child: CameraPreview(controller),
        ),
      ),
    );
  }

  // ── Overlay (scan guide + scan line) ──────────
  Widget _buildOverlay() {
    return LayoutBuilder(builder: (context, constraints) {
      final scanWidth = constraints.maxWidth * 0.88;
      final scanHeight = constraints.maxHeight * 0.48;

      return Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.26),
              ),
            ),
          ),
          Center(
            child: SizedBox(
              width: scanWidth,
              height: scanHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white10, width: 1),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
          _ScanningLine(width: scanWidth, height: scanHeight),
        ],
      );
    });
  }

  // ── Live field preview strip ──────────────────
  Widget _buildLivePreview() {
    final d = _previewData!;
    final phone = d.primaryPhone ?? d.mobilePhone ?? d.officePhone;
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
            color: Colors.black.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.blueAccent.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              _previewRow(Icons.person_outline, d.fullName),
              _previewRow(Icons.work_outline, d.position),
              _previewRow(Icons.business_outlined, d.companyName),
              _previewRow(Icons.phone_outlined, phone),
              _previewRow(Icons.email_outlined, d.email),
              _previewRow(Icons.language_outlined, d.website),
            ],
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
                        : 'Point camera at visiting card',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetectedCard {
  final Rect bounds;
  final List<Offset>? corners;

  const _DetectedCard({
    required this.bounds,
    required this.corners,
  });

  bool get isPerspectiveCorrected => corners != null;
}

class _MaskComponent {
  final int left;
  final int top;
  final int right;
  final int bottom;
  final int pixelCount;

  const _MaskComponent({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.pixelCount,
  });

  int get width => right - left + 1;
  int get height => bottom - top + 1;
}

// ─────────────────────────────────────────────
// Bounding box painter
// ─────────────────────────────────────────────
class _BoundingBoxPainter extends CustomPainter {
  final List<Rect> boxes;
  _BoundingBoxPainter(this.boxes);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF00FF88).withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final box in boxes) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(3)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BoundingBoxPainter old) => old.boxes != boxes;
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
                Positioned(
                  top: widget.height * _animationController.value - 3,
                  child: Container(
                    width: widget.width * 0.6,
                    height: 8,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.blueAccent.withValues(alpha: 0.18),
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
