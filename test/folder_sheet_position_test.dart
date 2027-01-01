import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/features/home/glass_folders.dart';

Widget _card(List<WordDocumentModel> docs) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 340,
            child: GlassFolderCard(
              folder: DocumentFolder.create('قراردادها', seed: 0),
              docs: docs,
              onOpenDoc: (_) {},
              onShowAll: () {},
              onAdd: () {},
              onRename: () {},
              onDelete: () {},
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  // Base geometry: front panel top edge = 54 headroom + 74 = 128.
  const frontTopEdge = 128.0;

  testWidgets('closed folder sheet head peeks above the glass front',
      (tester) async {
    final doc = WordDocumentModel.blank(title: 'قرارداد اجاره');
    await tester.pumpWidget(_card([doc]));
    await tester.pumpAndSettle();

    final sheetTop =
        tester.getTopLeft(find.byKey(ValueKey('sheet-${doc.id}'))).dy;
    // Nearest sheet top is 92: 36 units above the front panel edge,
    // so the title row is visible while the folder is closed.
    expect(sheetTop, closeTo(92, 1));
    expect(sheetTop, lessThan(frontTopEdge - 30));
    expect(find.text('قرارداد اجاره'), findsOneWidget);
  });

  testWidgets('empty folder blank sheets also peek out of the pocket',
      (tester) async {
    await tester.pumpWidget(_card(const []));
    await tester.pumpAndSettle();

    final frontSheetTop =
        tester.getTopLeft(find.byKey(const ValueKey('blank-1'))).dy;
    final backSheetTop =
        tester.getTopLeft(find.byKey(const ValueKey('blank-0'))).dy;
    expect(frontSheetTop, closeTo(92, 1));
    expect(backSheetTop, closeTo(80, 1));
    expect(backSheetTop, greaterThan(0));
  });
}
