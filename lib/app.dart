import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';

import 'core/app_background.dart';
import 'core/app_theme.dart';
import 'features/fonts/custom_fonts_cubit.dart';
import 'features/home/home_page.dart';
import 'features/library/document_store.dart';
import 'features/library/library_cubit.dart';
import 'features/settings/settings_cubit.dart';

class DataWordApp extends StatelessWidget {
  const DataWordApp({super.key, required this.store});

  final DocumentStore store;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => SettingsCubit(store)..load()),
        BlocProvider(create: (_) => LibraryCubit(store)..load()),
        BlocProvider(create: (_) => CustomFontsCubit(store)..load()),
      ],
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, settings) => MaterialApp(
          title: 'دیتا ورد',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(Brightness.light),
          darkTheme: buildAppTheme(Brightness.dark),
          themeMode: settings.themeMode,
          locale: const Locale('fa'),
          supportedLocales: const [Locale('fa'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          builder: (context, child) =>
              AppBackground(child: child ?? const SizedBox.shrink()),
          home: const HomePage(),
        ),
      ),
    );
  }
}
