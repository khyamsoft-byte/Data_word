import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/document_model.dart';

/// Local document storage: one JSON file per document in the app documents
/// directory. On web (no documents directory) it falls back to memory so the
/// UI still runs; nothing is faked, documents simply do not persist there.
class DocumentStore {
  DocumentStore._(this._dir);

  final Directory? _dir;
  final Map<String, WordDocumentModel> _memory = {};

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
}
