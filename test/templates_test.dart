import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/core/persian.dart';
import 'package:word_voice/features/templates/document_templates.dart';

void main() {
  group('document templates', () {
    test('four quick templates exist with unique ids', () {
      expect(documentTemplates.length, 4);
      expect(
        documentTemplates.map((t) => t.id).toSet().length,
        documentTemplates.length,
      );
      expect(
        documentTemplates.map((t) => t.title),
        containsAll(['نامه اداری', 'صورت‌جلسه', 'قرارداد', 'رزومه']),
      );
    });

    test('each template builds a real document with structure', () {
      for (final template in documentTemplates) {
        final doc = template.createDocument(now: DateTime(2027, 1, 1));
        expect(doc.title, template.documentTitle);
        expect(doc.blocks.length, greaterThan(4), reason: template.id);
        expect(
          doc.blocks.any((b) => b.kind == BlockKind.heading1),
          isTrue,
          reason: '${template.id} needs a main heading',
        );
        expect(doc.wordCount, greaterThan(10), reason: template.id);
        // Placeholders, never fake personal data.
        expect(doc.plainText, contains('……'), reason: template.id);
        // Round-trips through storage encoding.
        final restored = WordDocumentModel.decode(doc.encode());
        expect(restored.plainText, doc.plainText);
        expect(restored.title, doc.title);
      }
    });

    test('contract has articles and signature line', () {
      final contract = documentTemplates.firstWhere((t) => t.id == 'contract');
      final text = contract.createDocument().plainText;
      expect(text, contains('ماده ۱'));
      expect(text, contains('امضای طرف اول'));
    });
  });

  group('Fa jalali dates', () {
    test('known conversions', () {
      // 1 Farvardin 1405 = 21 March 2026.
      expect(Fa.jalali(DateTime(2026, 3, 21)), (1405, 1, 1));
      // 1 January 2027 = 11 Dey 1405.
      expect(Fa.jalali(DateTime(2027, 1, 1)), (1405, 10, 11));
    });

    test('today label uses Persian digits', () {
      final label = Fa.dateTimeLabel(DateTime.now());
      expect(label, startsWith('امروز، '));
      expect(label, isNot(contains(RegExp(r'[0-9]'))));
    });
  });
}
