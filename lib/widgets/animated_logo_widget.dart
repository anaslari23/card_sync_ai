import 'dart:math';

import 'package:flutter/material.dart';

class AnimatedLogoWidget extends StatefulWidget {
  final Widget child;
  final double size;
  final Color primaryColor;
  final Color? secondaryColor;
  final double strokeWidth;
  final Duration animationDuration;

  const AnimatedLogoWidget({
    super.key,
    required this.child,
    required this.size,
    required this.primaryColor,
    this.secondaryColor,
    this.strokeWidth = 3.0,
    this.animationDuration = const Duration(seconds: 2),
  });

  @override
  State<AnimatedLogoWidget> createState() => _AnimatedLogoWidgetState();
}

class _AnimatedLogoWidgetState extends State<AnimatedLogoWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: widget.animationDuration,
    )..repeat();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The actual logo
          Container(
            width: widget.size - widget.strokeWidth * 2,
            height: widget.size - widget.strokeWidth * 2,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 8,
                  spreadRadius: 1,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: widget.child,
          ),

          // Animated border
          AnimatedBuilder(
            animation: _animationController,
            builder: (context, child) {
              return CustomPaint(
                size: Size(widget.size, widget.size),
                painter: CircularProgressPainter(
                  animation: _animationController.value,
                  primaryColor: widget.primaryColor,
                  secondaryColor: widget.secondaryColor ??
                      widget.primaryColor.withOpacity(0.3),
                  strokeWidth: widget.strokeWidth,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class CircularProgressPainter extends CustomPainter {
  final double animation;
  final Color primaryColor;
  final Color secondaryColor;
  final double strokeWidth;

  CircularProgressPainter({
    required this.animation,
    required this.primaryColor,
    required this.secondaryColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Background circle
    final backgroundPaint = Paint()
      ..color = secondaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius - strokeWidth / 2, backgroundPaint);

    // Animated arc
    final foregroundPaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Draw multiple arcs for a more interesting effect
    final startAngle1 = -pi / 2;
    final sweepAngle1 = 2 * pi * (0.5 + 0.5 * sin(animation * 2 * pi));

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
      startAngle1,
      sweepAngle1,
      false,
      foregroundPaint,
    );

    // Second arc with different animation phase
    final startAngle2 = pi / 2 + animation * 2 * pi;
    final sweepAngle2 = pi / 4 * sin(animation * 4 * pi);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
      startAngle2,
      sweepAngle2,
      false,
      foregroundPaint,
    );
  }

  @override
  bool shouldRepaint(CircularProgressPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
