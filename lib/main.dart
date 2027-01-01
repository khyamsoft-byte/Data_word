import 'package:flutter/material.dart';

import 'app.dart';
import 'features/library/document_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await DocumentStore.open();
  runApp(DataWordApp(store: store));
}
