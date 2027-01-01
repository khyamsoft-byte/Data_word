import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/app_theme.dart';

/// Soft minimal editor chrome, following Amir's reference (2027-01-01):
/// near-white / light-gray surfaces, large soft cards with barely-there
/// shadows, capsule and circular light-gray controls with a small label
/// underneath, calm iPhone-like spacing. Emerald stays as the single
/// accent (microphone, selected states). Dark theme is the same system
/// on a deep emerald-gray; the document page itself stays white.
///
/// No backdrop blur anywhere here: these surfaces are opaque, so scrolling
/// behind/inside them stays cheap.
class SoftPalette {
  const SoftPalette._({
    required this.sheet,
    required this.card,
    required this.control,
    required this.controlActive,
    required this.text,
    required this.muted,
    required this.border,
    required this.isDark,
  });

  factory SoftPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? const SoftPalette._(
            sheet: Color(0xFF0E1F19),
            card: Color(0xFF172E25),
            control: Color(0xFF1F3B30),
            controlActive: Color(0xFF2A4A3C),
            text: Color(0xFFF3EFE2),
            muted: Color(0xFF9DB4A8),
            border: Color(0xFF2A4639),
            isDark: true,
          )
        : const SoftPalette._(
            sheet: Color(0xFFF6F5F1),
            card: Colors.white,
            control: Color(0xFFECECE9),
            controlActive: Color(0xFFDFE7E1),
            text: Color(0xFF22251F),
            muted: Color(0xFF8A8D85),
            border: Color(0xFFE3E2DC),
            isDark: false,
          );
  }

  final Color sheet;
  final Color card;
  final Color control;
  final Color controlActive;
  final Color text;
  final Color muted;
  final Color border;
  final bool isDark;

  Color get accent => isDark ? AppColors.goldDark : AppColors.emerald;
  Color get shadow => Colors.black.withValues(alpha: isDark ? 0.35 : 0.05);
}

/// Floating soft sheet shell: grab handle, small centred title, soft card
/// background. The caller adds the outer margin.
class SoftSheet extends StatelessWidget {
  const SoftSheet({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.sheet,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4.5,
              decoration: BoxDecoration(
                color: p.muted.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.muted,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12,
                color: p.muted,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Flexible(child: child),
        ],
      ),
    );
  }
}

/// Large soft white card with a whisper of shadow.
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Small muted section label, like «Select Font» / «Typography» in the
/// reference.
class SoftLabel extends StatelessWidget {
  const SoftLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 2),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: p.muted,
        ),
      ),
    );
  }
}

/// Circular light-gray control with a small label underneath.
class CircleControl extends StatelessWidget {
  const CircleControl({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.enabled = true,
    this.diameter = 52,
  });

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool enabled;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    final fg = !enabled
        ? p.muted.withValues(alpha: 0.45)
        : active
        ? (p.isDark ? AppColors.goldDark : AppColors.emerald)
        : p.text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: active ? p.controlActive : p.control,
          shape: CircleBorder(
            side: active
                ? BorderSide(
                    color: p.accent.withValues(alpha: 0.55),
                    width: 1.4,
                  )
                : BorderSide.none,
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? onTap : null,
            child: SizedBox(
              width: diameter,
              height: diameter,
              child: Center(
                child: HugeIcon(icon: icon, color: fg, size: 23),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 11,
            color: enabled ? p.muted : p.muted.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }
}

/// Capsule segmented control: light-gray track, soft white selected pill.
class CapsuleSegmented<T> extends StatelessWidget {
  const CapsuleSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.control,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final (value, label) in options)
            Expanded(
              child: Material(
                color: value == selected ? p.card : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onChanged(value),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: value == selected
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: p.shadow,
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          )
                        : null,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: value == selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: value == selected ? p.text : p.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Capsule stepper: − value + inside one light-gray pill.
class StepperCapsule extends StatelessWidget {
  const StepperCapsule({
    super.key,
    required this.valueLabel,
    required this.onMinus,
    required this.onPlus,
  });

  final String valueLabel;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    Widget button(List<List<dynamic>> icon, VoidCallback? onTap) {
      return Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Center(
              child: HugeIcon(
                icon: icon,
                size: 18,
                color: onTap == null ? p.muted.withValues(alpha: 0.4) : p.text,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: p.control,
        borderRadius: BorderRadius.circular(999),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(HugeIcons.strokeRoundedMinusSign, onMinus),
          SizedBox(
            width: 44,
            child: Text(
              valueLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
          ),
          button(HugeIcons.strokeRoundedPlusSign, onPlus),
        ],
      ),
    );
  }
}

/// Selectable soft card (font «Aa» cards, paragraph styles, alignment):
/// light-gray fill, dark/emerald frame when selected, like the reference.
class SelectableCard extends StatelessWidget {
  const SelectableCard({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
    this.width,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Material(
      color: selected ? p.card : p.control.withValues(alpha: 0.65),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? (p.isDark ? AppColors.goldDark : const Color(0xFF3A3F3A))
                  : Colors.transparent,
              width: 1.6,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Colour dot like the Theme circles in the reference.
class ColorDot extends StatelessWidget {
  const ColorDot({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
    this.none = false,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  /// «No colour» dot: white with a small ✕.
  final bool none;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(
              color: selected ? p.accent : p.border,
              width: selected ? 2.4 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: p.shadow,
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: none
              ? HugeIcon(
                  icon: HugeIcons.strokeRoundedCancelCircle,
                  size: 18,
                  color: p.muted,
                )
              : selected
              ? HugeIcon(
                  icon: HugeIcons.strokeRoundedCheckmarkCircle01,
                  size: 18,
                  color: color.computeLuminance() > 0.6
                      ? AppColors.emerald
                      : Colors.white,
                )
              : null,
        ),
      ),
    );
  }
}
