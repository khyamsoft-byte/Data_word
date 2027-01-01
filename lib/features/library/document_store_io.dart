import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/document_model.dart';
import '../fonts/custom_fonts.dart';

/// Local document storage: one JSON file per document in the app documents
/// directory. On web (no documents directory) it falls back to memory so the
/// UI still runs; nothing is faked, documents simply do not persist there.
class DocumentStore {
  DocumentStore._(this._dir);

  final Directory? _dir;
  final Map<String, WordDocumentModel> _memory = {};
  final Map<String, DocumentFolder> _memoryFolders = {};
  final Map<String, CustomFont> _memoryFonts = {};

  static Future<DocumentStore> open() async {
    if (kIsWeb) return DocumentStore._(null);
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/documents');
      if (!await dir.exists()) await dir.create(recursive: true);
      return DocumentStore._(dir);
    } catch (_) {
      return DocumentStore._(null);
    }
  }

  bool get persistent => _dir != null;

  File _file(String id) => File('${_dir!.path}/$id.json');

  Future<List<WordDocumentModel>> list() async {
    if (_dir == null) {
      final docs = _memory.values.toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return docs;
    }
    final docs = <WordDocumentModel>[];
    await for (final entity in _dir.list()) {
      if (entity is File && entity.path.endsWith('.json')) {
        try {
          docs.add(WordDocumentModel.decode(await entity.readAsString()));
        } catch (_) {
          // Skip a corrupt file instead of failing the whole library.
        }
      }
    }
    docs.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return docs;
  }

  Future<void> save(WordDocumentModel doc) async {
    doc.updatedAt = DateTime.now();
    if (_dir == null) {
      _memory[doc.id] = doc;
      return;
    }
    await _file(doc.id).writeAsString(doc.encode(), flush: true);
  }

  Future<void> delete(String id) async {
    _memory.remove(id);
    if (_dir != null) {
      final f = _file(id);
      if (await f.exists()) await f.delete();
    }
  }

  File get _foldersFile => File('${_dir!.path}/../folders.json');

  Future<List<DocumentFolder>> listFolders() async {
    if (_dir == null) {
      return _memoryFolders.values.toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
    final f = _foldersFile;
    if (!await f.exists()) return [];
    try {
      final raw = jsonDecode(await f.readAsString()) as List;
      final folders =
          raw
              .map(
                (e) => DocumentFolder.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList()
            ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return folders;
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeFolders(List<DocumentFolder> folders) async {
    if (_dir == null) return;
    await _foldersFile.writeAsString(
      jsonEncode(folders.map((f) => f.toJson()).toList()),
      flush: true,
    );
  }

  Future<void> saveFolder(DocumentFolder folder) async {
    if (_dir == null) {
      _memoryFolders[folder.id] = folder;
      return;
    }
    final folders = await listFolders();
    final i = folders.indexWhere((f) => f.id == folder.id);
    if (i >= 0) {
      folders[i] = folder;
    } else {
      folders.add(folder);
    }
    await _writeFolders(folders);
  }

  Future<void> deleteFolder(String id) async {
    _memoryFolders.remove(id);
    if (_dir == null) return;
    final folders = await listFolders()
      ..removeWhere((f) => f.id == id);
    await _writeFolders(folders);
  }

  /// Small key/value settings (theme mode, model path) beside the documents.
  Future<Map<String, dynamic>> readSettings() async {
    if (_dir == null) return {};
    final f = File('${_dir.path}/../settings.json');
    if (!await f.exists()) return {};
    try {
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  Future<void> writeSettings(Map<String, dynamic> values) async {
    if (_dir == null) return;
    final current = await readSettings();
    current.addAll(values);
    await File('${_dir.path}/../settings.json')
        .writeAsString(jsonEncode(current), flush: true);
  }

  // ---- User-added fonts (raw files beside the documents) --------------

  Directory get _fontsDir => Directory('${_dir!.path}/../fonts');
  File get _fontIndexFile => File('${_fontsDir.path}/index.json');

  String _fontFileName(String name) =>
      '${name.replaceAll(RegExp(r'[^\w\- ]', unicode: true), '_')}.font';

  Future<List<Map<String, String>>> _readFontIndex() async {
    if (!await _fontIndexFile.exists()) return [];
    try {
      final raw = jsonDecode(await _fontIndexFile.readAsString()) as List;
      return raw.map((e) => Map<String, String>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeFontIndex(List<Map<String, String>> index) async {
    if (!await _fontsDir.exists()) {
      await _fontsDir.create(recursive: true);
    }
    await _fontIndexFile.writeAsString(jsonEncode(index), flush: true);
  }

  Future<List<CustomFont>> listCustomFonts() async {
    if (_dir == null) return _memoryFonts.values.toList();
    final fonts = <CustomFont>[];
    for (final entry in await _readFontIndex()) {
      final name = entry['name'];
      final file = entry['file'];
      if (name == null || file == null) continue;
      final f = File('${_fontsDir.path}/$file');
      if (!await f.exists()) continue;
      try {
        fonts.add(CustomFont(name: name, bytes: await f.readAsBytes()));
      } catch (_) {
        // Skip a corrupt font file instead of failing the whole list.
      }
    }
    return fonts;
  }

  Future<void> saveCustomFont(CustomFont font) async {
    if (_dir == null) {
      _memoryFonts[font.name] = font;
      return;
    }
    if (!await _fontsDir.exists()) {
      await _fontsDir.create(recursive: true);
    }
    final fileName = _fontFileName(font.name);
    await File('${_fontsDir.path}/$fileName')
        .writeAsBytes(font.bytes, flush: true);
    final index = await _readFontIndex()
      ..removeWhere((e) => e['name'] == font.name)
      ..add({'name': font.name, 'file': fileName});
    await _writeFontIndex(index);
  }

  Future<void> deleteCustomFont(String name) async {
    _memoryFonts.remove(name);
    if (_dir == null) return;
    final index = await _readFontIndex();
    for (final entry in index.where((e) => e['name'] == name)) {
      final f = File('${_fontsDir.path}/${entry['file']}');
      if (await f.exists()) await f.delete();
    }
    index.removeWhere((e) => e['name'] == name);
    await _writeFontIndex(index);
  }
}
