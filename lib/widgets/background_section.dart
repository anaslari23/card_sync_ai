import 'dart:math' as math;
import 'dart:ui' as ui;

import '../exports.dart';

class BackgroundSection extends StatefulWidget {
  final bool useSingleColor;

  const BackgroundSection({
    super.key,
    this.useSingleColor = false,
  });

  @override
  State<BackgroundSection> createState() => _BackgroundSectionState();
}

class _BackgroundSectionState extends State<BackgroundSection>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final math.Random _random =
      math.Random(42); // Fixed seed for consistent noise

  @override
  void initState() {
    super.initState();
    // Reduce animation updates for better performance
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60), // Slower animation = less redraws
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        // Background - either single color or gradient based on parameter
        Container(
          decoration: BoxDecoration(
            color: widget.useSingleColor ? theme.colorScheme.primary : null,
            gradient: widget.useSingleColor
                ? null
                : LinearGradient(
                    colors: [
                      theme.colorScheme.primary.withAlpha(220),
                      theme.colorScheme.primary.withAlpha(180),
                      theme.colorScheme.secondary.withAlpha(130),
                      theme.colorScheme.tertiary.withAlpha(100) ??
                          theme.colorScheme.secondary.withAlpha(80),
                    ],
                    stops: const [0.0, 0.4, 0.7, 1.0],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
          ),
        ),

        // Procedural noise texture instead of image
        Opacity(
          opacity: 0.03,
          child: CustomPaint(
            painter: ProceduralNoisePainter(_random),
            size: Size.infinite,
          ),
        ),

        // Animated pattern overlay with RepaintBoundary for performance
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Opacity(
                opacity: 0.06,
                child: CustomPaint(
                  painter: OptimizedBackgroundPattern(_controller.value),
                  size: Size.infinite,
                  isComplex: true, // Hint for the framework for optimization
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class ProceduralNoisePainter extends CustomPainter {
  final math.Random random;
  final int density = 5000; // Controls the number of noise points
  final List<Offset> noisePoints = [];
  final double pointSize = 1.0;

  ProceduralNoisePainter(this.random) {
    // Generate noise points once during initialization
    generateNoisePoints();
  }

  void generateNoisePoints() {
    for (int i = 0; i < density; i++) {
      // Generate random coordinates between 0-1
      noisePoints.add(Offset(random.nextDouble(), random.nextDouble()));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = pointSize
      ..strokeCap = StrokeCap.round;

    // Draw noise points
    for (final point in noisePoints) {
      // Scale points to canvas size
      final scaledPoint = Offset(point.dx * size.width, point.dy * size.height);
      canvas.drawPoints(ui.PointMode.points, [scaledPoint], paint);
    }
  }

  @override
  bool shouldRepaint(ProceduralNoisePainter oldDelegate) =>
      false; // Never repaint
}

class OptimizedBackgroundPattern extends CustomPainter {
  final double animationValue;
  final double lineSpacing = 80.0; // Increased spacing for fewer lines
  final int pointsPerLine = 30; // Fixed number of points for performance

  OptimizedBackgroundPattern(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final animOffset = animationValue * 20;
    final maxDimension = math.max(size.width, size.height);

    // Draw fewer lines with dynamic spacing based on screen size
    for (double i = -lineSpacing;
        i < size.width + size.height;
        i += lineSpacing) {
      _drawOptimizedPath(canvas, paint, i + animOffset, size, true);
    }

    // Draw fewer crossing patterns
    for (double i = -lineSpacing * 2;
        i < size.width + size.height;
        i += lineSpacing * 2) {
      _drawOptimizedPath(canvas, paint, i - animOffset, size, false);
    }
  }

  void _drawOptimizedPath(
      Canvas canvas, Paint paint, double offset, Size size, bool horizontal) {
    final path = Path();

    if (horizontal) {
      path.moveTo(0, offset);

      // Calculate point spacing dynamically
      final step = size.width / pointsPerLine;

      // Draw only the necessary points
      for (int i = 0; i <= pointsPerLine; i++) {
        final x = i * step;
        final waveHeight = 10.0;
        final y = offset -
            x +
            math.sin((x / 50) + animationValue * math.pi) * waveHeight;
        path.lineTo(x, y);
      }
    } else {
      path.moveTo(offset, 0);

      // Calculate point spacing dynamically
      final step = size.height / pointsPerLine;

      // Draw only the necessary points
      for (int i = 0; i <= pointsPerLine; i++) {
        final y = i * step;
        final waveWidth = 8.0;
        final x = offset +
            y +
            math.cos((y / 60) + animationValue * math.pi) * waveWidth;
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant OptimizedBackgroundPattern oldDelegate) {
    // Only repaint if animation changed significantly
    return (oldDelegate.animationValue - animationValue).abs() > 0.01;
  }

  @override
  bool shouldRebuildSemantics(covariant CustomPainter oldDelegate) => false;
}
