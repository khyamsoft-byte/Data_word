import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/document_model.dart';
import '../fonts/custom_fonts.dart';

/// Web document store. Everything the user creates stays on the device:
/// documents, folders and settings are kept as JSON in localStorage via
/// shared_preferences, and user-added fonts as base64 there too, so the
/// installed PWA opens and works fully offline after the first load and
/// nothing is lost when the app is closed. (localStorage is a few MB;
/// very large libraries belong in the Android app's file storage.)
class DocumentStore {
  DocumentStore._();

  final Map<String, WordDocumentModel> _memory = {};
  final Map<String, DocumentFolder> _memoryFolders = {};
  Map<String, dynamic> _settings = {};
  bool _loaded = false;

  static const _docsKey = 'library.documents.v1';
  static const _foldersKey = 'library.folders.v1';
  static const _settingsKey = 'library.settings.v1';

  static Future<DocumentStore> open() async {
    final store = DocumentStore._();
    await store._load();
    return store;
  }

  /// Web storage is local (localStorage), so data does persist offline.
  bool get persistent => true;

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final docsRaw = prefs.getString(_docsKey);
      if (docsRaw != null) {
        for (final e in jsonDecode(docsRaw) as List) {
          try {
            final doc = WordDocumentModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            );
            _memory[doc.id] = doc;
          } catch (_) {
            // Skip one corrupt document instead of losing the library.
          }
        }
      }
      final foldersRaw = prefs.getString(_foldersKey);
      if (foldersRaw != null) {
        for (final e in jsonDecode(foldersRaw) as List) {
          try {
            final folder = DocumentFolder.fromJson(
              Map<String, dynamic>.from(e as Map),
            );
            _memoryFolders[folder.id] = folder;
          } catch (_) {
            // Skip one corrupt folder entry.
          }
        }
      }
      final settingsRaw = prefs.getString(_settingsKey);
      if (settingsRaw != null) {
        _settings = Map<String, dynamic>.from(jsonDecode(settingsRaw) as Map);
      }
    } catch (_) {
      // Storage unavailable (private mode): run in memory for the session.
    }
  }

  Future<void> _persistDocs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _docsKey,
        jsonEncode(_memory.values.map((d) => d.toJson()).toList()),
      );
    } catch (_) {
      // Quota/private mode: keep working in memory this session.
    }
  }

  Future<void> _persistFolders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _foldersKey,
        jsonEncode(_memoryFolders.values.map((f) => f.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<List<WordDocumentModel>> list() async {
    await _load();
    final docs = _memory.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return docs;
  }

  Future<void> save(WordDocumentModel doc) async {
    await _load();
    doc.updatedAt = DateTime.now();
    _memory[doc.id] = doc;
    await _persistDocs();
  }

  Future<void> delete(String id) async {
    await _load();
    _memory.remove(id);
    await _persistDocs();
  }

  Future<List<DocumentFolder>> listFolders() async {
    await _load();
    return _memoryFolders.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> saveFolder(DocumentFolder folder) async {
    await _load();
    _memoryFolders[folder.id] = folder;
    await _persistFolders();
  }

  Future<void> deleteFolder(String id) async {
    await _load();
    _memoryFolders.remove(id);
    await _persistFolders();
  }

  Future<Map<String, dynamic>> readSettings() async {
    await _load();
    return Map.of(_settings);
  }

  Future<void> writeSettings(Map<String, dynamic> values) async {
    await _load();
    _settings.addAll(values);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_settingsKey, jsonEncode(_settings));
    } catch (_) {}
  }

  // ---- User-added fonts (base64 in localStorage) ----------------------

  static const _fontIndexKey = 'customFonts.index';
  static String _fontKey(String name) => 'customFonts.bytes.$name';

  Future<List<CustomFont>> listCustomFonts() async {
    final prefs = await SharedPreferences.getInstance();
    final names = prefs.getStringList(_fontIndexKey) ?? const [];
    final fonts = <CustomFont>[];
    for (final name in names) {
      final encoded = prefs.getString(_fontKey(name));
      if (encoded == null) continue;
      try {
        fonts.add(CustomFont(name: name, bytes: base64Decode(encoded)));
      } catch (_) {
        // Skip a corrupt entry instead of failing the whole list.
      }
    }
    return fonts;
  }

  Future<void> saveCustomFont(CustomFont font) async {
    final prefs = await SharedPreferences.getInstance();
    final names = <String>[...(prefs.getStringList(_fontIndexKey) ?? const [])];
    if (!names.contains(font.name)) names.add(font.name);
    await prefs.setString(_fontKey(font.name), base64Encode(font.bytes));
    await prefs.setStringList(_fontIndexKey, names);
  }

  Future<void> deleteCustomFont(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final names = <String>[...(prefs.getStringList(_fontIndexKey) ?? const [])]
      ..remove(name);
    await prefs.remove(_fontKey(name));
    await prefs.setStringList(_fontIndexKey, names);
  }
}
