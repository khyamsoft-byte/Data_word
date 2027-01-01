import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/features/home/recent_list.dart';

void main() {
  Widget harness({
    required bool open,
    required ValueChanged<bool> onOpenChanged,
    required VoidCallback onDelete,
    required VoidCallback onPreview,
  }) {
    final doc = WordDocumentModel.blank()..title = 'سند آزمایشی';
    return MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: RecentDocRow(
              doc: doc,
              folderName: null,
              open: open,
              onOpenChanged: onOpenChanged,
              onTap: () {},
              onEdit: () {},
              onPreview: onPreview,
              onMove: () {},
              onRename: () {},
              onDelete: onDelete,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('physical swipe left opens actions, preview fires', (
    tester,
  ) async {
    var open = false;
    var previewed = false;
    await tester.pumpWidget(
      harness(
        open: open,
        onOpenChanged: (v) => open = v,
        onDelete: () {},
        onPreview: () => previewed = true,
      ),
    );
    // Physical left drag (negative dx) even in RTL.
    await tester.drag(find.byType(RecentDocRow), const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(open, isTrue);

    await tester.pumpWidget(
      harness(
        open: true,
        onOpenChanged: (v) => open = v,
        onDelete: () {},
        onPreview: () => previewed = true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('نمایش'));
    await tester.pumpAndSettle();
    expect(previewed, isTrue);
  });

  testWidgets('physical swipe right past threshold deletes', (tester) async {
    var deleted = false;
    await tester.pumpWidget(
      harness(
        open: false,
        onOpenChanged: (_) {},
        onDelete: () => deleted = true,
        onPreview: () {},
      ),
    );
    final width = tester.getSize(find.byType(RecentDocRow)).width;
    await tester.drag(find.byType(RecentDocRow), Offset(width * 0.55, 0));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
  });

  testWidgets('short right swipe springs back without deleting', (
    tester,
  ) async {
    var deleted = false;
    await tester.pumpWidget(
      harness(
        open: false,
        onOpenChanged: (_) {},
        onDelete: () => deleted = true,
        onPreview: () {},
      ),
    );
    await tester.drag(find.byType(RecentDocRow), const Offset(50, 0));
    await tester.pumpAndSettle();
    expect(deleted, isFalse);
    expect(find.text('سند آزمایشی'), findsOneWidget);
  });
}
