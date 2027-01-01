import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/features/dictation/live_text.dart';
import 'package:word_voice/features/dictation/recording_session.dart';
import 'package:word_voice/features/export/docx_codec.dart';

void main() {
  group('recording session «مکث و ادامه»', () {
    test('pause drops frames and freezes the timer, resume continues', () {
      final s = RecordingSession()..start();
      expect(s.acceptsFrames, isTrue);
      s.tick();
      s.tick();
      expect(s.elapsedLabel, '00:02');

      s.pause();
      expect(s.paused, isTrue);
      expect(s.acceptsFrames, isFalse);
      s.tick();
      s.tick();
      expect(s.elapsedLabel, '00:02'); // paused time does not count

      s.resume();
      expect(s.paused, isFalse);
      expect(s.acceptsFrames, isTrue);
      s.tick();
      expect(s.elapsedLabel, '00:03');
    });

    test('cancel/finish resets everything', () {
      final s = RecordingSession()..start();
      s.tick(const Duration(seconds: 65));
      expect(s.elapsedLabel, '01:05');
      s.pause();
      s.finish(); // cancel while paused
      expect(s.recording, isFalse);
      expect(s.paused, isFalse);
      expect(s.acceptsFrames, isFalse);
      expect(s.elapsedLabel, '00:00');
    });

    test('pause/resume outside recording are no-ops', () {
      final s = RecordingSession();
      s.pause();
      expect(s.paused, isFalse);
      s.resume();
      expect(s.recording, isFalse);
      s.tick();
      expect(s.elapsedLabel, '00:00');
    });
  });

  group('live dictation text', () {
    test('restart clears only the current turn segment', () {
      final segment = DictationSegment();
      segment.update('این بخش در حال دیکته است');
      final discarded = segment.restart();
      expect(discarded, 'این بخش در حال دیکته است');
      expect(segment.isEmpty, isTrue);
      segment.update('شروع تازه');
      expect(segment.text, 'شروع تازه');
    });

    test('newest word is blue, older words settle to final color', () {
      final words = LiveTextAging.ageWords(
        'یک دو سه چهار پنج شش هفت هشت نه ده',
      );
      expect(words.last.age, 0);
      expect(words.first.age, 1);
      const finalColor = Color(0xFF1A1A1A);
      expect(
        LiveTextAging.colorFor(words.last.age, finalColor),
        LiveTextAging.freshBlue,
      );
      expect(LiveTextAging.colorFor(words.first.age, finalColor), finalColor);
    });

    test('justified dictated paragraph exports as w:jc both in DOCX', () {
      final now = DateTime.now();
      final doc = WordDocumentModel(
        id: 'justify-doc',
        title: 'دیکته',
        createdAt: now,
        updatedAt: now,
        blocks: const [
          DocBlock(
            align: BlockAlign.justify,
            runs: [TextRun('پاراگراف دیکته‌شده با تراز دوطرفه')],
          ),
        ],
      );
      final zip = ZipDecoder().decodeBytes(DocxCodec.write(doc));
      final xml = utf8.decode(
        zip.files.firstWhere((f) => f.name == 'word/document.xml').content
            as List<int>,
      );
      expect(xml, contains('<w:jc w:val="both"/>'));
      final reopened = DocxCodec.read(
        DocxCodec.write(doc),
        fileName: 'x.docx',
      );
      expect(reopened.blocks.first.align, BlockAlign.justify);
    });
  });

  group('offline bundle', () {
    // Everything the home/editor/export need must ship inside the app
    // bundle (and therefore in the PWA service-worker cache): fonts,
    // WebP images and the app icon. No CDN assets.
    const bundled = [
      'assets/fonts/Lalezar-Regular.ttf',
      'assets/fonts/Vazirmatn-Regular.ttf',
      'assets/fonts/Vazirmatn-Medium.ttf',
      'assets/fonts/Vazirmatn-Bold.ttf',
      'assets/images/mic_datadate.webp',
      'assets/images/data_word_icon.webp',
      'assets/images/folder_new.webp',
      'assets/images/empty_documents.webp',
      'assets/images/templates/template_letter.webp',
      'assets/images/templates/template_minutes.webp',
      'assets/images/templates/template_contract.webp',
      'assets/images/templates/template_resume.webp',
    ];

    test('all offline assets are bundled and non-empty', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final path in bundled) {
        final data = await rootBundle.load(path);
        expect(data.lengthInBytes, greaterThan(0), reason: path);
      }
    });
  });
}
