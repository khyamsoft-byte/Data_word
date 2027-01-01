import 'dart:ui';

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Liquid-glass surface for FIXED chrome only (toolbar, mic button, sheets).
/// Never used on scrolling lists/pages, to protect scroll performance.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.padding,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.72);
    final border = (isDark ? AppColors.goldDark : AppColors.goldLight)
        .withValues(alpha: 0.45);
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: border),
          ),
          child: child,
        ),
      ),
    );
  }
}
