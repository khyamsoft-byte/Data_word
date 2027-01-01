import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<String> saveExportFile(Uint8List bytes, String fileName) async {
  final base = await getApplicationDocumentsDirectory();
  final dir = Directory('${base.path}/exports');
  if (!await dir.exists()) await dir.create(recursive: true);
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
