import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Amir's CreamGoldGridBackground style (2027-01-01), adapted to the
/// emerald/cream palette: silky diagonal gradient, soft radial glows and
/// a 36px gold square grid fading at the edges. Fixed layer behind the
/// content; scrolling never repaints it.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradient = isDark
        ? const [Color(0xFF122E25), AppColors.darkBackground, Color(0xFF07120E)]
        : const [Color(0xFFFCF8EF), AppColors.cream, Color(0xFFEEE0C8)];
    final glows = isDark
        ? const [
            (Alignment(-0.55, -0.65), 0.9, Color(0x2E2E7D63)),
            (Alignment(0.05, -0.35), 0.75, Color(0x2ED9B84A)),
            (Alignment(0.0, 0.65), 0.85, Color(0x24064E3B)),
          ]
        : const [
            (Alignment(-0.55, -0.65), 0.9, Color(0xF2FFFCF5)),
            (Alignment(0.05, -0.35), 0.75, Color(0x47C9A227)),
            (Alignment(0.0, 0.65), 0.85, Color(0x1F064E3B)),
          ];
    final lineColor = isDark
        ? AppColors.goldDark.withValues(alpha: 0x26 / 255)
        : AppColors.goldLight.withValues(alpha: 0x38 / 255);

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: const Alignment(-0.7, -1.0),
                    end: const Alignment(0.7, 1.0),
                    stops: const [0.0, 0.48, 1.0],
                    colors: gradient,
                  ),
                ),
              ),
              for (final (center, radius, color) in glows)
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: center,
                        radius: radius,
                        colors: [color, color.withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ),
              IgnorePointer(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const RadialGradient(
                    center: Alignment.center,
                    radius: 0.92,
                    stops: [0.55, 1.0],
                    colors: [Color(0xFFFFFFFF), Color(0x66FFFFFF)],
                  ).createShader(rect),
                  child: CustomPaint(
                    painter: _GoldSquareGridPainter(lineColor: lineColor),
                  ),
                ),
              ),
            ],
          ),
        ),
        child,
      ],
    );
  }
}

class _GoldSquareGridPainter extends CustomPainter {
  const _GoldSquareGridPainter({required this.lineColor});

  static const gridSize = 36.0;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (double x = 0; x <= size.width; x += gridSize) {
      path
        ..moveTo(x, 0)
        ..lineTo(x, size.height);
    }
    for (double y = 0; y <= size.height; y += gridSize) {
      path
        ..moveTo(0, y)
        ..lineTo(size.width, y);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _GoldSquareGridPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}
