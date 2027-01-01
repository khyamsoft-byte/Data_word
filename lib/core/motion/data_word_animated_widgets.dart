import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../app_theme.dart';
import 'data_word_motion.dart';

/// One-time entrance: fade + slide from [offset] + scale 0.97→1.
/// [index] drives the 55ms stagger (capped, first 7 items); pass
/// [animate] false for items that already entered (list recycling).
/// disableAnimations renders the child immediately at opacity 1.
class DataWordEntrance extends StatefulWidget {
  const DataWordEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.animate = true,
    this.offset = const Offset(0, 18),
    this.initialScale = 0.97,
  });

  final Widget child;
  final int index;
  final bool animate;
  final Offset offset;
  final double initialScale;

  @override
  State<DataWordEntrance> createState() => _DataWordEntranceState();
}

class _DataWordEntranceState extends State<DataWordEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DataWordMotion.medium,
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context) ||
        !widget.animate ||
        widget.index >= DataWordMotion.staggerMaxItems) {
      _controller.value = 1;
      return;
    }
    Future<void>.delayed(DataWordMotion.staggerDelay(widget.index), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    final curved = CurvedAnimation(
      parent: _controller,
      curve: DataWordMotion.luxuryEase,
    );
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) {
        final t = curved.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: widget.offset * (1 - t),
            child: Transform.scale(
              scale: widget.initialScale + (1 - widget.initialScale) * t,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Press bounce: scale 0.972 in 120ms, springy return. Uses a
/// [Listener] so the child's own tap handling (InkWell etc.) is
/// untouched.
class DataWordPressScale extends StatefulWidget {
  const DataWordPressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.972,
  });

  final Widget child;
  final double pressedScale;

  @override
  State<DataWordPressScale> createState() => _DataWordPressScaleState();
}

class _DataWordPressScaleState extends State<DataWordPressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: (_down && !reduceMotion) ? widget.pressedScale : 1,
        duration: reduceMotion
            ? Duration.zero
            : (_down ? DataWordMotion.instant : DataWordMotion.fast),
        curve: _down ? DataWordMotion.luxuryEase : DataWordMotion.springSnap,
        child: widget.child,
      ),
    );
  }
}

/// Expandable glass card (accordion): closed radius 36, opens with
/// AnimatedSize 380ms luxuryEase + crossfade, the + icon rotates 45°,
/// lightImpact on toggle. The surface is the package glass; inner
/// content stays solid/translucent (no nested refractive glass).
class DataWordExpandableGlassCard extends StatefulWidget {
  const DataWordExpandableGlassCard({
    super.key,
    required this.title,
    required this.child,
    this.initiallyExpanded = false,
  });

  final String title;
  final Widget child;
  final bool initiallyExpanded;

  @override
  State<DataWordExpandableGlassCard> createState() =>
      _DataWordExpandableGlassCardState();
}

class _DataWordExpandableGlassCardState
    extends State<DataWordExpandableGlassCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = AppColors.gold(isDark);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GlassContainer(
      useOwnLayer: true,
      quality: GlassQuality.standard,
      shape: const LiquidRoundedSuperellipse(borderRadius: 36),
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _expanded,
            label: widget.title,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () {
                DataWordHaptics.accordion();
                setState(() => _expanded = !_expanded);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Lalezar',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.onEmerald
                              : AppColors.emerald,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _expanded ? 0.125 : 0,
                      duration: reduceMotion
                          ? Duration.zero
                          : DataWordMotion.fast,
                      curve: DataWordMotion.morphCurve,
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedPlusSign,
                        size: 20,
                        color: gold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: reduceMotion ? Duration.zero : DataWordMotion.expand,
            curve: DataWordMotion.luxuryEase,
            alignment: Alignment.topCenter,
            child: AnimatedCrossFade(
              duration: reduceMotion ? Duration.zero : DataWordMotion.fast,
              firstCurve: DataWordMotion.luxuryEase,
              secondCurve: DataWordMotion.exitEase,
              crossFadeState: _expanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox(width: double.infinity, height: 0),
              secondChild: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: widget.child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pulsing ring around a microphone: gold/emerald idle, red while
/// [recording]. Repeat-reverse transform/opacity only; still when
/// animations are disabled.
class DataWordPulseRing extends StatefulWidget {
  const DataWordPulseRing({
    super.key,
    required this.child,
    this.recording = false,
    this.size = 46,
  });

  final Widget child;
  final bool recording;
  final double size;

  @override
  State<DataWordPulseRing> createState() => _DataWordPulseRingState();
}

class _DataWordPulseRingState extends State<DataWordPulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _controller.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = widget.recording ? AppColors.danger : AppColors.gold(isDark);
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = DataWordMotion.morphCurve.transform(_controller.value);
              return Transform.scale(
                scale: 1 + 0.45 * t,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color.withValues(alpha: 0.55 * (1 - t)),
                      width: 2,
                    ),
                  ),
                ),
              );
            },
          ),
          widget.child,
        ],
      ),
    );
  }
}
