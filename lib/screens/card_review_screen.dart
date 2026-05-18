import 'dart:math';
import 'dart:typed_data';

import 'package:card_sync_ai/configs/app_theme.dart';
import 'package:card_sync_ai/models/business_card_model.dart';
import 'package:card_sync_ai/screens/add_card_form_screen.dart';
import 'package:card_sync_ai/utils/colab_ocr_service.dart';
import 'package:card_sync_ai/utils/scan_logger.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Review screen shown immediately after capture.
/// Displays the perspective-corrected card (from PaddleOCR server) with
/// accurate polygon bounding boxes overlaid. Falls back to raw crop + ML Kit
/// boxes when Colab is unavailable.
class CardReviewScreen extends StatefulWidget {
  static const String routeName = '/card-review';
  const CardReviewScreen({super.key});

  @override
  State<CardReviewScreen> createState() => _CardReviewScreenState();
}

class _CardReviewScreenState extends State<CardReviewScreen> {
  late final ColabOcrResult _colabResult;
  late final BusinessCardModel _card;

  // Decoded image dimensions for coordinate mapping
  int _imgW = 0;
  int _imgH = 0;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments as Map<String, dynamic>;
    _colabResult = args['colabResult'] as ColabOcrResult;
    _card = args['card'] as BusinessCardModel;

    // Resolve image dimensions from the result
    if (_colabResult.imageWidth > 0) {
      _imgW = _colabResult.imageWidth;
      _imgH = _colabResult.imageHeight;
    } else {
      // Will be resolved lazily by the painter from JPEG header
      _imgW = 0;
      _imgH = 0;
    }
  }

  // Display image: prefer the perspective-corrected image from Colab
  Uint8List get _displayImage => _colabResult.processedImage ?? Uint8List(0);

  bool get _hasDisplayImage => _displayImage.isNotEmpty;

  void _onConfirm() =>
      Get.offNamed(AddCardFormScreen.routeName, arguments: _card);

  void _onRescan() => Get.back(result: 'rescan');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildCardPreview()),
            _buildFieldSummary(),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          IconButton(
            icon:
                const Icon(Icons.arrow_back_ios, color: Colors.white, size: 22),
            onPressed: _onRescan,
          ),
          Expanded(
            child: Column(
              children: [
                const Text(
                  'REVIEW CARD',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    letterSpacing: 2.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (_colabResult.perspectiveApplied)
                  const Text(
                    'Perspective corrected',
                    style: TextStyle(
                        color: Color(0xFF00FF88),
                        fontSize: 10,
                        letterSpacing: 1),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.terminal_rounded,
                color: Colors.white54, size: 22),
            tooltip: 'Scan logs',
            onPressed: _showLogPanel,
          ),
        ],
      ),
    );
  }

  // ── Log panel ─────────────────────────────────
  void _showLogPanel() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ScanLogPanel(),
    );
  }

  // ── Card image + polygon bounding boxes ───────
  Widget _buildCardPreview() {
    if (!_hasDisplayImage) {
      return const Center(
        child: Text('No preview available',
            style: TextStyle(color: Colors.white54)),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final imageAspect = _imgW > 0 && _imgH > 0 ? _imgW / _imgH : 3.5 / 2.0;
        final maxWidth = max(1.0, constraints.maxWidth - 32);
        final maxHeight = max(1.0, constraints.maxHeight - 24);
        var previewWidth = maxWidth;
        var previewHeight = previewWidth / imageAspect;
        if (previewHeight > maxHeight) {
          previewHeight = maxHeight;
          previewWidth = previewHeight * imageAspect;
        }

        return Center(
          child: SizedBox(
            width: previewWidth,
            height: previewHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.08),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(_displayImage, fit: BoxFit.fill),
                    if (_colabResult.words.isNotEmpty)
                      _PolygonOverlay(
                        words: _colabResult.words,
                        imageBytes: _displayImage,
                        knownWidth: _imgW,
                        knownHeight: _imgH,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Detected fields summary ───────────────────
  Widget _buildFieldSummary() {
    final fields = <_FieldChip>[
      if (_card.fullName != null)
        _FieldChip(Icons.person_outline, _card.fullName!),
      if (_card.companyName != null)
        _FieldChip(Icons.business_outlined, _card.companyName!),
      if (_card.position != null)
        _FieldChip(Icons.work_outline, _card.position!),
      if (_card.primaryPhone != null)
        _FieldChip(Icons.phone_outlined, _card.primaryPhone!),
      if (_card.mobilePhone != null)
        _FieldChip(Icons.smartphone_outlined, _card.mobilePhone!),
      if (_card.officePhone != null)
        _FieldChip(Icons.phone_in_talk_outlined, _card.officePhone!),
      if (_card.email != null) _FieldChip(Icons.email_outlined, _card.email!),
      if (_card.website != null)
        _FieldChip(Icons.language_outlined, _card.website!),
    ];

    if (fields.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          _colabResult.success
              ? 'No fields could be parsed — try re-scanning.'
              : 'Colab server not reachable — used on-device fallback.',
          style: const TextStyle(color: Colors.white54, fontSize: 13),
          textAlign: TextAlign.center,
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _colabResult.success
                      ? const Color(0xFF00FF88)
                      : Colors.orange,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _colabResult.success
                    ? 'DETECTED FIELDS (PaddleOCR)'
                    : 'DETECTED FIELDS (on-device fallback)',
                style: TextStyle(
                  color: _colabResult.success
                      ? const Color(0xFF00FF88)
                      : Colors.orange,
                  fontSize: 9,
                  letterSpacing: 1.8,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: fields
                .map((f) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(f.icon, color: Colors.white54, size: 12),
                          const SizedBox(width: 5),
                          Text(
                            f.value,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  // ── Action buttons ────────────────────────────
  Widget _buildActions() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _onRescan,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Re-scan'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white70,
                side: const BorderSide(color: Colors.white24),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: _onConfirm,
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('Looks Good'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Polygon box overlay ────────────────────────────────────────────────────────
/// Paints PaddleOCR polygon boxes over the displayed card image.
/// PaddleOCR returns 4-point polygons (handles skewed/rotated text perfectly).
class _PolygonOverlay extends StatelessWidget {
  final List<OcrWord> words;
  final Uint8List imageBytes;
  final int knownWidth;
  final int knownHeight;

  const _PolygonOverlay({
    required this.words,
    required this.imageBytes,
    required this.knownWidth,
    required this.knownHeight,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      return CustomPaint(
        painter: _PolygonPainter(
          words: words,
          imageBytes: imageBytes,
          widgetSize: Size(constraints.maxWidth, constraints.maxHeight),
          knownWidth: knownWidth,
          knownHeight: knownHeight,
        ),
      );
    });
  }
}

class _PolygonPainter extends CustomPainter {
  final List<OcrWord> words;
  final Uint8List imageBytes;
  final Size widgetSize;
  final int knownWidth;
  final int knownHeight;

  // Cached image size resolved from JPEG header
  Size? _resolvedSize;

  _PolygonPainter({
    required this.words,
    required this.imageBytes,
    required this.widgetSize,
    required this.knownWidth,
    required this.knownHeight,
  });

  Size _getImageSize() {
    if (_resolvedSize != null) return _resolvedSize!;

    if (knownWidth > 0 && knownHeight > 0) {
      _resolvedSize = Size(knownWidth.toDouble(), knownHeight.toDouble());
      return _resolvedSize!;
    }

    // Parse JPEG SOF marker for width/height
    try {
      int i = 0;
      while (i < imageBytes.length - 9) {
        if (imageBytes[i] == 0xFF) {
          final marker = imageBytes[i + 1];
          if (marker == 0xC0 || marker == 0xC2) {
            final h = (imageBytes[i + 5] << 8) | imageBytes[i + 6];
            final w = (imageBytes[i + 7] << 8) | imageBytes[i + 8];
            _resolvedSize = Size(w.toDouble(), h.toDouble());
            return _resolvedSize!;
          }
          if (i + 3 < imageBytes.length) {
            i += 2 + ((imageBytes[i + 2] << 8) | imageBytes[i + 3]);
          } else {
            i++;
          }
        } else {
          i++;
        }
      }
    } catch (_) {}

    // Fallback: use widget size (1:1 mapping, not ideal but won't crash)
    _resolvedSize = widgetSize;
    return _resolvedSize!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final imgSz = _getImageSize();
    final scale = min(size.width / imgSz.width, size.height / imgSz.height);
    final ox = (size.width - imgSz.width * scale) / 2;
    final oy = (size.height - imgSz.height * scale) / 2;

    final paint = Paint()
      ..color = const Color(0xFF00FF88).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final word in words) {
      if (word.box.length < 4) continue;

      final path = Path();
      final pts = word.box.map((pt) {
        return Offset(pt[0] * scale + ox, pt[1] * scale + oy);
      }).toList();

      path.moveTo(pts[0].dx, pts[0].dy);
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_PolygonPainter old) =>
      old.words != words || old.widgetSize != widgetSize;
}

class _FieldChip {
  final IconData icon;
  final String value;
  _FieldChip(this.icon, this.value);
}

// ── Scan log bottom sheet ──────────────────────────────────────────────────────

class _ScanLogPanel extends StatelessWidget {
  const _ScanLogPanel();

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF0D0D0D),
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Title row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  const Icon(Icons.terminal_rounded,
                      color: Color(0xFF00FF88), size: 16),
                  const SizedBox(width: 8),
                  const Text(
                    'SCAN LOGS',
                    style: TextStyle(
                      color: Color(0xFF00FF88),
                      fontSize: 11,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  ValueListenableBuilder(
                    valueListenable: ScanLogger.instance.entries,
                    builder: (_, entries, __) => Text(
                      '${entries.length} entries',
                      style:
                          const TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            // Log list
            Expanded(
              child: ValueListenableBuilder<List<ScanLogEntry>>(
                valueListenable: ScanLogger.instance.entries,
                builder: (_, entries, __) {
                  if (entries.isEmpty) {
                    return const Center(
                      child: Text('No logs yet.',
                          style: TextStyle(color: Colors.white38)),
                    );
                  }
                  return ListView.builder(
                    controller: controller,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    itemCount: entries.length,
                    itemBuilder: (_, i) => _LogRow(entries[i]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  final ScanLogEntry entry;
  const _LogRow(this.entry);

  Color get _levelColor => switch (entry.level) {
        ScanLogLevel.success => const Color(0xFF00FF88),
        ScanLogLevel.warn => const Color(0xFFFFB74D),
        ScanLogLevel.error => const Color(0xFFFF5252),
        ScanLogLevel.info => const Color(0xFF80DEEA),
      };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timestamp
          Text(
            entry.timestamp,
            style: const TextStyle(
                color: Colors.white24, fontSize: 10, fontFamily: 'monospace'),
          ),
          const SizedBox(width: 6),
          // Tag chip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: _levelColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              entry.tag,
              style: TextStyle(
                  color: _levelColor,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5),
            ),
          ),
          const SizedBox(width: 6),
          // Message
          Expanded(
            child: Text(
              entry.message,
              style: TextStyle(
                  color: _levelColor.withValues(alpha: 0.85),
                  fontSize: 11,
                  fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}
