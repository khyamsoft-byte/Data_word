import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/app_theme.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/features/editor/editor_page.dart';
import 'package:word_voice/features/home/home_page.dart';
import 'package:word_voice/features/library/document_store.dart';
import 'package:word_voice/features/library/library_cubit.dart';
import 'package:word_voice/features/settings/settings_cubit.dart';

Future<void> _loadFonts() async {
  for (final (family, path) in [
    ('Vazirmatn', 'assets/fonts/Vazirmatn-Regular.ttf'),
    ('Vazirmatn', 'assets/fonts/Vazirmatn-Bold.ttf'),
  ]) {
    final loader = FontLoader(family)
      ..addFont(
        Future.value(ByteData.view(File(path).readAsBytesSync().buffer)),
      );
    await loader.load();
  }
}

Widget _app(Widget home, Brightness brightness, DocumentStore store) {
  return MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => SettingsCubit(store)),
      BlocProvider(create: (_) => LibraryCubit(store)..load()),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(brightness),
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      home: home,
    ),
  );
}

WordDocumentModel _sample() {
  final now = DateTime.now();
  return WordDocumentModel(
    id: 'shot',
    title: 'گزارش فروش ماهانه',
    page: const PageSetup(headerText: 'شرکت دیتادیت', footerText: 'محرمانه'),
    createdAt: now,
    updatedAt: now,
    blocks: const [
      DocBlock(kind: BlockKind.heading1, runs: [TextRun('گزارش فروش ماهانه')]),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun('فروش این ماه نسبت به ماه گذشته '),
          TextRun('رشد خوبی', bold: true, colorHex: '064E3B'),
          TextRun(' داشته است و مبلغ کل به ۴٬۹۰۰٬۰۰۰ تومان رسیده است.'),
        ],
      ),
      DocBlock(kind: BlockKind.bullet, runs: [TextRun('افزایش مشتریان جدید')]),
      DocBlock(kind: BlockKind.bullet, runs: [TextRun('کاهش هزینه‌های جاری')]),
      DocBlock(
        kind: BlockKind.quote,
        runs: [TextRun('کیفیت، اولویت همیشگی ماست.')],
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (name, brightness) in [
    ('light', Brightness.light),
    ('dark', Brightness.dark),
  ]) {
    testWidgets('home screenshot $name', (tester) async {
      await _loadFonts();
      tester.view.physicalSize = const Size(412 * 2, 892 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final store = await DocumentStore.open();
      await store.save(_sample());
      await tester.pumpWidget(_app(const HomePage(), brightness, store));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(
        find.byType(HomePage),
        matchesGoldenFile('goldens/home_$name.png'),
      );
    });

    testWidgets('editor screenshot $name', (tester) async {
      await _loadFonts();
      tester.view.physicalSize = const Size(412 * 2, 892 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final store = await DocumentStore.open();
      await tester.pumpWidget(
        _app(EditorPage(document: _sample()), brightness, store),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(
        find.byType(EditorPage),
        matchesGoldenFile('goldens/editor_$name.png'),
      );
    });
  }
}
