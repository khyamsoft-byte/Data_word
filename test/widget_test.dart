import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/app.dart';
import 'package:word_voice/features/library/document_store.dart';

void main() {
  testWidgets('home shows Persian actions and empty state', (tester) async {
    final store = await DocumentStore.open();
    await tester.pumpWidget(DataWordApp(store: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('دیتا ورد'), findsOneWidget);
    expect(find.text('سند جدید'), findsOneWidget);
    expect(find.text('بازکردن Word'), findsOneWidget);
    expect(find.text('تایپ صوتی'), findsOneWidget);
    expect(find.text('قالب‌های سریع'), findsOneWidget);
    expect(find.text('اسناد اخیر'), findsOneWidget);
  });

  testWidgets('new document opens the A4 editor', (tester) async {
    final store = await DocumentStore.open();
    await tester.pumpWidget(DataWordApp(store: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text('سند جدید'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.textContaining('کلمه'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });
}
