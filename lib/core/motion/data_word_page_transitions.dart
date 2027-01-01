import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'data_word_motion.dart';

/// Default glass page route (Amir's motion prompt): RTL-aware entrance
/// from the left, fade + scale 0.965→1, corner radius 32→0, while the
/// previous page eases to 0.94 under a scrim. Enter 440ms luxuryEase,
/// exit 320ms. Back navigation and gestures keep working because this
/// is a plain [PageRouteBuilder]; the package ships no
/// PageTransitionsBuilder, so this is the dedicated route.
class DataWordPageRoute<T> extends PageRouteBuilder<T> {
  DataWordPageRoute({required WidgetBuilder builder, super.settings})
    : super(
        transitionDuration: DataWordMotion.pageEnter,
        reverseTransitionDuration: DataWordMotion.pageExit,
        pageBuilder: (context, animation, secondaryAnimation) =>
            builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final enter = CurvedAnimation(
            parent: animation,
            curve: DataWordMotion.luxuryEase,
            reverseCurve: DataWordMotion.exitEase,
          );
          final secondary = CurvedAnimation(
            parent: secondaryAnimation,
            curve: DataWordMotion.luxuryEase,
            reverseCurve: DataWordMotion.exitEase,
          );
          return AnimatedBuilder(
            animation: Listenable.merge([enter, secondary]),
            builder: (context, child) {
              final t = enter.value;
              final s = secondary.value;
              return Stack(
                fit: StackFit.expand,
                children: [
                  // Previous page: scale down + scrim (painted under the
                  // incoming page through the secondary animation of the
                  // route below; here it dims this page when covered).
                  if (s > 0)
                    ColoredBox(color: Colors.black.withValues(alpha: 0.18 * s)),
                  Transform.scale(
                    scale: (0.965 + 0.035 * t) * (1 - 0.06 * s),
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(-0.08, 0),
                        end: Offset.zero,
                      ).animate(enter),
                      child: FadeTransition(
                        opacity: enter,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(32 * (1 - t)),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
            child: child,
          );
        },
      );
}

/// Bottom sheet route with gradual backdrop blur 0→12 (recording /
/// modal sheets). Drag-to-dismiss and barrier tap stay native because
/// this extends [ModalBottomSheetRoute]; only the transition adds the
/// blur layer, animated by the route animation itself.
class DataWordSheetRoute<T> extends ModalBottomSheetRoute<T> {
  DataWordSheetRoute({
    required super.builder,
    super.capturedThemes,
    super.barrierLabel,
    super.backgroundColor,
    super.isScrollControlled = true,
    super.enableDrag = true,
    super.isDismissible = true,
    super.settings,
  }) : super(
         sheetAnimationStyle: const AnimationStyle(
           duration: DataWordMotion.sheet,
           reverseDuration: DataWordMotion.pageExit,
           curve: DataWordMotion.luxuryEase,
           reverseCurve: DataWordMotion.exitEase,
         ),
       );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final sheet = super.buildTransitions(
      context,
      animation,
      secondaryAnimation,
      child,
    );
    if (MediaQuery.disableAnimationsOf(context)) return sheet;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final sigma = 12 * animation.value.clamp(0.0, 1.0);
            if (sigma <= 0.05) return const SizedBox.shrink();
            return BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: const SizedBox.expand(),
            );
          },
        ),
        sheet,
      ],
    );
  }
}

/// Shows a sheet on [DataWordSheetRoute] with captured themes, the
/// drop-in replacement for showModalBottomSheet in this app.
Future<T?> showDataWordSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return Navigator.of(context).push<T>(
    DataWordSheetRoute<T>(
      builder: builder,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: Navigator.of(context).context,
      ),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      backgroundColor: Colors.transparent,
      isScrollControlled: isScrollControlled,
    ),
  );
}

/// Fade 280ms + scale 0.98→1 switcher for tab-like content swaps.
class DataWordTabSwitcher extends StatelessWidget {
  const DataWordTabSwitcher({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : DataWordMotion.tabSwitch,
      switchInCurve: DataWordMotion.luxuryEase,
      switchOutCurve: DataWordMotion.exitEase,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.98, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
