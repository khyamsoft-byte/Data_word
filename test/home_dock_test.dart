import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/app.dart';
import 'package:word_voice/features/library/document_store.dart';

void main() {
  testWidgets('dock shows five destinations and scrolls home/templates', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = await DocumentStore.open();
    await tester.pumpWidget(DataWordApp(store: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Liquid-glass navbar: four labelled tabs plus the separate
    // dictation extra button (icon-only, labelled for semantics).
    for (final label in ['خانه', 'سند جدید', 'بازکردن', 'قالب‌ها']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.bySemanticsLabel('دیکته'), findsOneWidget);
    // Hero title in Lalezar with the microphone photo.
    expect(find.text('ساخت ورد صوتی'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    double offset() {
      final scrollable = find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      );
      return tester.state<ScrollableState>(scrollable.first).position.pixels;
    }

    expect(offset(), 0);
    // Home is the active destination at the top.
    expect(
      tester.getSemantics(find.text('خانه')).flagsCollection.isSelected,
      isTrue,
    );

    await tester.tap(find.text('قالب‌ها'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(offset(), greaterThan(80));
    expect(
      tester.getSemantics(find.text('قالب‌ها')).flagsCollection.isSelected,
      isTrue,
    );

    await tester.tap(find.text('خانه'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(offset(), lessThan(1));
  });
}
