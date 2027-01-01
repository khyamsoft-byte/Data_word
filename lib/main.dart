import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'app.dart';
import 'features/library/document_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Amir's Liquid Glass kit (2027-01-01): pre-warm the package shaders,
  // then wrap the app so every fixed glass surface shares the iOS 27
  // theme. Brightness follows the app's own ThemeMode (light/dark/system
  // as saved by the user), not just the OS.
  await LiquidGlassWidgets.initialize();
  final store = await DocumentStore.open();
  runApp(
    LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(),
      brightnessResolver: Theme.maybeBrightnessOf,
      child: DataWordApp(store: store),
    ),
  );
}
