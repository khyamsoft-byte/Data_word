import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/core/voice_commands.dart';
import 'package:word_voice/features/dictation/tinyasr_engine.dart';
import 'package:word_voice/features/editor/quill_bridge.dart';
import 'package:word_voice/features/export/docx_codec.dart';
import 'package:word_voice/features/export/pdf_exporter.dart';

WordDocumentModel sampleDoc() {
  final now = DateTime.now();
  return WordDocumentModel(
    id: 'sample',
    title: 'گزارش فروش ماهانه',
    page: const PageSetup(
      size: PageSizeKind.a4,
      marginCm: 2,
      headerText: 'شرکت دیتادیت',
      footerText: 'محرمانه',
      showPageNumber: true,
    ),
    createdAt: now,
    updatedAt: now,
    blocks: const [
      DocBlock(
        kind: BlockKind.heading1,
        runs: [TextRun('گزارش فروش ماهانه شرکت دیتادیت')],
      ),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun('این یک سند فارسی است و فروش این ماه '),
          TextRun('رشد خوبی', bold: true, colorHex: '064E3B'),
          TextRun(' داشته است. مبلغ کل ۴٬۹۰۰٬۰۰۰ تومان است.'),
        ],
      ),
      DocBlock(kind: BlockKind.bullet, runs: [TextRun('مورد اول فهرست')]),
      DocBlock(kind: BlockKind.bullet, runs: [TextRun('مورد دوم فهرست')]),
      DocBlock(kind: BlockKind.numbered, runs: [TextRun('گام نخست')]),
      DocBlock(kind: BlockKind.numbered, runs: [TextRun('گام دوم')]),
      DocBlock(kind: BlockKind.quote, runs: [TextRun('کیفیت، اولویت ماست.')]),
      DocBlock(
        runs: [
          TextRun('متن هایلایت‌شده', highlightHex: 'FFF3B0', fontSize: 16),
        ],
      ),
    ],
  );
}

void main() {
  group('VoiceCommands', () {
    test('spoken punctuation becomes symbols', () {
      expect(VoiceCommands.apply('سلام نقطه چطوری علامت سؤال'), 'سلام. چطوری؟');
      expect(
        VoiceCommands.apply('اول ویرگول دوم خط جدید سوم'),
        'اول، دوم\nسوم',
      );
      expect(
        VoiceCommands.apply('پاراگراف اول پاراگراف جدید پاراگراف دوم'),
        'پاراگراف اول\n\nپاراگراف دوم',
      );
    });

    test('command words inside other words are untouched', () {
      expect(VoiceCommands.apply('نقطه‌چین مهم است'), 'نقطه‌چین مهم است');
    });
  });

  group('Document model', () {
    test('json round trip keeps page setup and runs', () {
      final doc = sampleDoc();
      final restored = WordDocumentModel.decode(doc.encode());
      expect(restored.title, doc.title);
      expect(restored.page.headerText, 'شرکت دیتادیت');
      expect(restored.blocks.length, doc.blocks.length);
      expect(restored.blocks[1].runs[1].bold, isTrue);
      expect(restored.wordCount, doc.wordCount);
    });

    test('page sizes and orientation', () {
      expect(const PageSetup(size: PageSizeKind.a4).pageCm, (21.0, 29.7));
      expect(const PageSetup(size: PageSizeKind.a4, landscape: true).pageCm, (
        29.7,
        21.0,
      ));
    });
  });

  group('Quill bridge', () {
    test('blocks -> quill -> blocks keeps kinds and formatting', () {
      final doc = sampleDoc();
      final quill = QuillBridge.toQuillDocument(doc);
      final blocks = QuillBridge.fromQuillDocument(quill);
      expect(blocks.first.kind, BlockKind.heading1);
      expect(blocks[1].align, BlockAlign.justify);
      expect(blocks[1].runs.any((r) => r.bold), isTrue);
      expect(blocks[2].kind, BlockKind.bullet);
      expect(blocks[4].kind, BlockKind.numbered);
      expect(blocks[6].kind, BlockKind.quote);
      expect(blocks.first.plainText, contains('گزارش فروش'));
    });
  });

  group('DOCX codec', () {
    test('export then reopen keeps Persian text and structure', () {
      final doc = sampleDoc();
      final bytes = DocxCodec.write(doc);
      expect(bytes.length, greaterThan(1000));
      final reopened = DocxCodec.read(bytes, fileName: 'گزارش.docx');
      expect(reopened.blocks.first.kind, BlockKind.heading1);
      expect(reopened.plainText, contains('گزارش فروش ماهانه شرکت دیتادیت'));
      expect(reopened.plainText, contains('۴٬۹۰۰٬۰۰۰'));
      expect(
        reopened.blocks.where((b) => b.kind == BlockKind.bullet).length,
        2,
      );
      expect(
        reopened.blocks.where((b) => b.kind == BlockKind.numbered).length,
        2,
      );
      expect(reopened.page.headerText, contains('شرکت دیتادیت'));
      expect(reopened.blocks[1].runs.any((r) => r.bold), isTrue);
    });

    test('invalid file throws Persian FormatException', () {
      expect(
        () => DocxCodec.read(Uint8List.fromList([1, 2, 3]), fileName: 'x.docx'),
        throwsA(isA<FormatException>()),
      );
    });

    test('writes a real sample file for manual inspection', () {
      final file = File('/tmp/data_word_sample.docx');
      file.writeAsBytesSync(DocxCodec.write(sampleDoc()));
      expect(file.existsSync(), isTrue);
    });
  });

  group('PDF exporter', () {
    test('builds a Persian PDF with embedded Vazirmatn', () async {
      final regular = File('assets/fonts/Vazirmatn-Regular.ttf')
          .readAsBytesSync();
      final bold = File('assets/fonts/Vazirmatn-Bold.ttf').readAsBytesSync();
      final bytes = await PdfExporter.build(
        sampleDoc(),
        regularFont: regular,
        boldFont: bold,
      );
      expect(bytes.length, greaterThan(5000));
      expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF');
      File('/tmp/data_word_sample.pdf').writeAsBytesSync(bytes);
    });
  });

  group('WAV decoder', () {
    test('rejects non-WAV with Persian message', () {
      expect(
        () => WavPcm.decodeTo16kMonoPcm16(Uint8List.fromList([0, 1, 2, 3])),
        throwsA(isA<FormatException>()),
      );
    });

    test('decodes 16k mono wav unchanged in length', () {
      final wav = _makeWav(sampleRate: 16000, channels: 1, frames: 1600);
      final pcm = WavPcm.decodeTo16kMonoPcm16(wav);
      expect(pcm.length, 1600 * 2);
    });

    test('resamples 48k stereo to 16k mono', () {
      final wav = _makeWav(sampleRate: 48000, channels: 2, frames: 4800);
      final pcm = WavPcm.decodeTo16kMonoPcm16(wav);
      expect(pcm.length, closeTo(1600 * 2, 4));
    });
  });
}

Uint8List _makeWav({
  required int sampleRate,
  required int channels,
  required int frames,
}) {
  final dataLength = frames * channels * 2;
  final bytes = Uint8List(44 + dataLength);
  final view = ByteData.view(bytes.buffer);
  void ascii(int offset, String s) =>
      bytes.setRange(offset, offset + s.length, s.codeUnits);
  ascii(0, 'RIFF');
  view.setUint32(4, 36 + dataLength, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  view.setUint32(16, 16, Endian.little);
  view.setUint16(20, 1, Endian.little);
  view.setUint16(22, channels, Endian.little);
  view.setUint32(24, sampleRate, Endian.little);
  view.setUint32(28, sampleRate * channels * 2, Endian.little);
  view.setUint16(32, channels * 2, Endian.little);
  view.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  view.setUint32(40, dataLength, Endian.little);
  return bytes;
}
