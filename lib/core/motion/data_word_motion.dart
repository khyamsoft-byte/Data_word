import 'package:flutter/animation.dart';
import 'package:flutter/services.dart';

/// Central motion tokens for Data Word (Amir's premium motion prompt,
/// 2027-01-01). Every important animation reads its curve/duration from
/// here instead of scattering magic numbers.
abstract final class DataWordMotion {
  // Curves.
  static const Curve luxuryEase = Cubic(0.22, 1, 0.36, 1);
  static const Curve springSnap = Curves.easeOutBack;
  static const Curve exitEase = Cubic(0.4, 0, 1, 1);
  static const Curve morphCurve = Cubic(0.2, 0.8, 0.2, 1);

  /// Physical spring matching [springSnap] for simulation-driven motion.
  static const SpringDescription spring = SpringDescription(
    mass: 1,
    stiffness: 320,
    damping: 28,
  );

  // Durations.
  static const Duration instant = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 220);
  static const Duration medium = Duration(milliseconds: 360);
  static const Duration slow = Duration(milliseconds: 480);
  static const Duration sheet = Duration(milliseconds: 520);

  // Page / sheet specifics from the prompt.
  static const Duration pageEnter = Duration(milliseconds: 440);
  static const Duration pageExit = Duration(milliseconds: 320);
  static const Duration tabSwitch = Duration(milliseconds: 280);
  static const Duration expand = Duration(milliseconds: 380);

  // Stagger: 55ms per item, capped at 385ms (first 7 items only).
  static const Duration staggerStep = Duration(milliseconds: 55);
  static const Duration staggerCap = Duration(milliseconds: 385);
  static const int staggerMaxItems = 7;

  static Duration staggerDelay(int index) {
    if (index <= 0) return Duration.zero;
    final ms = staggerStep.inMilliseconds * index;
    return Duration(
      milliseconds: ms > staggerCap.inMilliseconds
          ? staggerCap.inMilliseconds
          : ms,
    );
  }
}

/// Haptic vocabulary of the motion system. Callers gate nothing: these
/// are no-ops where the platform has no haptics (web included).
abstract final class DataWordHaptics {
  static void tab() => HapticFeedback.selectionClick();
  static void accordion() => HapticFeedback.lightImpact();
  static void recordToggle() => HapticFeedback.mediumImpact();
}
