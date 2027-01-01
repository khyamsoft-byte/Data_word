import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/document_model.dart';
import '../templates/document_templates.dart';
import 'document_store.dart';

enum LibraryStatus { loading, ready, error }

class LibraryState extends Equatable {
  const LibraryState({
    this.status = LibraryStatus.loading,
    this.documents = const [],
    this.folders = const [],
    this.errorMessage,
  });

  final LibraryStatus status;
  final List<WordDocumentModel> documents;
  final List<DocumentFolder> folders;
  final String? errorMessage;

  LibraryState copyWith({
    LibraryStatus? status,
    List<WordDocumentModel>? documents,
    List<DocumentFolder>? folders,
    String? errorMessage,
  }) => LibraryState(
    status: status ?? this.status,
    documents: documents ?? this.documents,
    folders: folders ?? this.folders,
    errorMessage: errorMessage,
  );

  /// Documents inside [folderId], newest first (documents already sorted).
  List<WordDocumentModel> docsInFolder(String folderId) =>
      documents.where((d) => d.folderId == folderId).toList();

  String? folderName(String? folderId) {
    if (folderId == null) return null;
    for (final f in folders) {
      if (f.id == folderId) return f.name;
    }
    return null;
  }

  @override
  List<Object?> get props => [status, documents, folders, errorMessage];
}

class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit(this.store) : super(const LibraryState());

  final DocumentStore store;

  Future<void> load() async {
    emit(state.copyWith(status: LibraryStatus.loading));
    try {
      final docs = await store.list();
      final folders = await store.listFolders();
      emit(
        state.copyWith(
          status: LibraryStatus.ready,
          documents: docs,
          folders: folders,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: LibraryStatus.error,
          errorMessage: 'خواندن سندهای ذخیره‌شده ممکن نشد.',
        ),
      );
    }
  }

  Future<WordDocumentModel> createBlank() async {
    final doc = WordDocumentModel.blank();
    await store.save(doc);
    await load();
    return doc;
  }

  Future<WordDocumentModel> createFromTemplate(
    DocumentTemplate template,
  ) async {
    final doc = template.createDocument();
    await store.save(doc);
    await load();
    return doc;
  }

  Future<void> addImported(WordDocumentModel doc) async {
    await store.save(doc);
    await load();
  }

  Future<void> delete(String id) async {
    await store.delete(id);
    await load();
  }

  Future<void> rename(WordDocumentModel doc, String title) async {
    doc.title = title.trim().isEmpty ? doc.title : title.trim();
    await store.save(doc);
    await load();
  }

  // ---- Folders -----------------------------------------------------------

  Future<DocumentFolder> createFolder(String name) async {
    final folder = DocumentFolder.create(
      name.trim().isEmpty ? 'پوشه جدید' : name,
      seed: state.folders.length,
    );
    await store.saveFolder(folder);
    await load();
    return folder;
  }

  Future<void> renameFolder(DocumentFolder folder, String name) async {
    if (name.trim().isEmpty) return;
    folder.name = name.trim();
    await store.saveFolder(folder);
    await load();
  }

  /// Deletes the folder only; its documents become «بدون پوشه».
  Future<void> deleteFolder(String folderId) async {
    for (final doc in state.documents.where((d) => d.folderId == folderId)) {
      doc.folderId = null;
      await store.save(doc);
    }
    await store.deleteFolder(folderId);
    await load();
  }

  Future<void> moveDocument(String docId, String? folderId) async {
    final docs = await store.list();
    for (final doc in docs) {
      if (doc.id == docId) {
        doc.folderId = folderId;
        await store.save(doc);
        break;
      }
    }
    await load();
  }

  Future<WordDocumentModel> createBlankInFolder(String folderId) async {
    final doc = WordDocumentModel.blank(folderId: folderId);
    await store.save(doc);
    await load();
    return doc;
  }
}
