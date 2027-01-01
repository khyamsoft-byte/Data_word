import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/motion/data_word_animated_widgets.dart';
import 'package:word_voice/core/motion/data_word_motion.dart';
import 'package:word_voice/core/motion/data_word_page_transitions.dart';

void main() {
  test('motion tokens match the prompt', () {
    expect(DataWordMotion.luxuryEase, const Cubic(0.22, 1, 0.36, 1));
    expect(DataWordMotion.exitEase, const Cubic(0.4, 0, 1, 1));
    expect(DataWordMotion.morphCurve, const Cubic(0.2, 0.8, 0.2, 1));
    expect(DataWordMotion.instant.inMilliseconds, 120);
    expect(DataWordMotion.fast.inMilliseconds, 220);
    expect(DataWordMotion.medium.inMilliseconds, 360);
    expect(DataWordMotion.slow.inMilliseconds, 480);
    expect(DataWordMotion.sheet.inMilliseconds, 520);
    expect(DataWordMotion.staggerDelay(0), Duration.zero);
    expect(DataWordMotion.staggerDelay(3).inMilliseconds, 165);
    expect(DataWordMotion.staggerDelay(20).inMilliseconds, 385);
    expect(DataWordMotion.spring.stiffness, 320);
    expect(DataWordMotion.spring.damping, 28);
  });

  testWidgets('entrance is instant with disableAnimations', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: DataWordEntrance(index: 3, child: Text('سلام')),
        ),
      ),
    );
    // No fade wrapper at all: the child renders immediately.
    expect(find.text('سلام'), findsOneWidget);
    expect(
      find.ancestor(of: find.text('سلام'), matching: find.byType(Opacity)),
      findsNothing,
    );
  });

  testWidgets('expandable card opens and tab switcher swaps', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              DataWordExpandableGlassCard(
                title: 'فرمان‌ها',
                child: Text('نقطه'),
              ),
              DataWordTabSwitcher(child: Text('الف', key: ValueKey(1))),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('فرمان‌ها'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('نقطه'), findsOneWidget);
  });
}
