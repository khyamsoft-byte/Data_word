import '../../core/document_model.dart';

/// Web/in-memory document store: documents work during the session but do
/// not persist (no documents directory on web). Nothing is faked.
class DocumentStore {
  DocumentStore._();

  final Map<String, WordDocumentModel> _memory = {};
  final Map<String, dynamic> _settings = {};

  static Future<DocumentStore> open() async => DocumentStore._();

  bool get persistent => false;

  Future<List<WordDocumentModel>> list() async {
    final docs = _memory.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return docs;
  }

  Future<void> save(WordDocumentModel doc) async {
    doc.updatedAt = DateTime.now();
    _memory[doc.id] = doc;
  }

  Future<void> delete(String id) async => _memory.remove(id);

  Future<Map<String, dynamic>> readSettings() async => Map.of(_settings);

  Future<void> writeSettings(Map<String, dynamic> values) async =>
      _settings.addAll(values);
}
