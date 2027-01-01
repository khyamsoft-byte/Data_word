import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/features/export/docx_codec.dart';
import 'package:word_voice/features/export/pdf_exporter.dart';
import 'package:word_voice/features/fonts/custom_fonts.dart';
import 'package:word_voice/features/library/document_store.dart';

Uint8List fakeTtf() => Uint8List.fromList([0, 1, 0, 0, ...List.filled(64, 7)]);

WordDocumentModel docWith(PageSetup page, {String? font}) {
  final now = DateTime.now();
  return WordDocumentModel(
    id: 'border-doc',
    title: 'سند کادردار',
    page: page,
    createdAt: now,
    updatedAt: now,
    blocks: [
      DocBlock(runs: [TextRun('متن سند', fontFamily: font)]),
    ],
  );
}

String documentXml(Uint8List docx) {
  final zip = ZipDecoder().decodeBytes(docx);
  final file = zip.files.firstWhere((f) => f.name == 'word/document.xml');
  return utf8.decode(file.content as List<int>);
}

void main() {
  group('custom fonts', () {
    test('name comes from the file name without extension', () {
      expect(
        CustomFontRules.nameFromFileName('IranSans-Bold.ttf'),
        'IranSans Bold',
      );
      expect(CustomFontRules.nameFromFileName('فونت_من.otf'), 'فونت من');
    });

    test('validate accepts a real-looking TTF and rejects junk', () {
      expect(
        CustomFontRules.validate(
          fileName: 'MyFont.ttf',
          bytes: fakeTtf(),
          existingNames: const [],
        ),
        'MyFont',
      );
      expect(
        () => CustomFontRules.validate(
          fileName: 'MyFont.txt',
          bytes: fakeTtf(),
          existingNames: const [],
        ),
        throwsA(isA<CustomFontException>()),
      );
      expect(
        () => CustomFontRules.validate(
          fileName: 'MyFont.ttf',
          bytes: Uint8List.fromList([9, 9, 9, 9, 9]),
          existingNames: const [],
        ),
        throwsA(isA<CustomFontException>()),
      );
      expect(
        () => CustomFontRules.validate(
          fileName: 'Lalezar.ttf',
          bytes: fakeTtf(),
          existingNames: const [],
        ),
        throwsA(isA<CustomFontException>()),
      );
    });

    test('store saves, lists and deletes a custom font', () async {
      final store = await DocumentStore.open();
      final font = CustomFont(name: 'فونت آزمایشی', bytes: fakeTtf());
      await store.saveCustomFont(font);
      final listed = await store.listCustomFonts();
      final found = listed.where((f) => f.name == font.name).toList();
      expect(found, hasLength(1));
      expect(found.single.bytes, font.bytes);
      await store.deleteCustomFont(font.name);
      final after = await store.listCustomFonts();
      expect(after.where((f) => f.name == font.name), isEmpty);
    });

    test('DOCX writes the custom font name and reads it back', () {
      final doc = docWith(const PageSetup(), font: 'IranSans Bold');
      final xml = documentXml(DocxCodec.write(doc));
      expect(xml, contains('IranSans Bold'));
      final reopened = DocxCodec.read(DocxCodec.write(doc), fileName: 'x.docx');
      expect(reopened.blocks.first.runs.first.fontFamily, 'IranSans Bold');
    });
  });

  group('page border «کادربندی»', () {
    test('old JSON without border fields loads as no border', () {
      final page = PageSetup.fromJson(const {'size': 'a4', 'marginCm': 2.0});
      expect(page.borderStyle, PageBorderStyle.none);
      expect(page.hasBorder, isFalse);
    });

    test('border setting round-trips through JSON', () {
      const page = PageSetup(
        borderStyle: PageBorderStyle.double,
        borderColorHex: 'C9A227',
        borderWidthPt: 1.5,
      );
      final back = PageSetup.fromJson(page.toJson());
      expect(back.borderStyle, PageBorderStyle.double);
      expect(back.borderColorHex, 'C9A227');
      expect(back.borderWidthPt, 1.5);
    });

    test('DOCX contains pgBorders and reads the frame back', () {
      final doc = docWith(
        const PageSetup(
          borderStyle: PageBorderStyle.double,
          borderColorHex: 'C9A227',
          borderWidthPt: 1,
        ),
      );
      final bytes = DocxCodec.write(doc);
      final xml = documentXml(bytes);
      expect(xml, contains('<w:pgBorders'));
      expect(xml, contains('w:val="double"'));
      expect(xml, contains('w:color="C9A227"'));
      final reopened = DocxCodec.read(bytes, fileName: 'x.docx');
      expect(reopened.page.borderStyle, PageBorderStyle.double);
      expect(reopened.page.borderColorHex, 'C9A227');
    });

    test('no border means no pgBorders in DOCX', () {
      final xml = documentXml(DocxCodec.write(docWith(const PageSetup())));
      expect(xml, isNot(contains('pgBorders')));
    });

    test('PDF builds with a page border', () async {
      final font = await _lalezar();
      final bytes = await PdfExporter.build(
        docWith(
          const PageSetup(
            borderStyle: PageBorderStyle.thick,
            borderColorHex: '064E3B',
            borderWidthPt: 1.5,
          ),
        ),
        regularFont: font,
        boldFont: font,
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF');
    });
  });
}

Future<Uint8List> _lalezar() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final data = await rootBundle.load('assets/fonts/Lalezar-Regular.ttf');
  return data.buffer.asUint8List();
}
