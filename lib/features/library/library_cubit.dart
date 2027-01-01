import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/document_model.dart';
import '../templates/document_templates.dart';
import 'document_store.dart';

enum LibraryStatus { loading, ready, error }

/// A document swiped away but not yet deleted from storage. It stays
/// hidden from the list during the grace period so «بازگردانی» can put
/// it back exactly where it was; storage is only touched when the
/// countdown finishes (or a second delete finalises this one).
class PendingDelete extends Equatable {
  const PendingDelete({
    required this.document,
    required this.index,
    required this.expiresAt,
  });

  final WordDocumentModel document;

  /// Position in the document list when it was swiped away.
  final int index;
  final DateTime expiresAt;

  @override
  List<Object?> get props => [document.id, index, expiresAt];
}

class LibraryState extends Equatable {
  const LibraryState({
    this.status = LibraryStatus.loading,
    this.documents = const [],
    this.folders = const [],
    this.errorMessage,
    this.pendingDelete,
  });

  final LibraryStatus status;
  final List<WordDocumentModel> documents;
  final List<DocumentFolder> folders;
  final String? errorMessage;
  final PendingDelete? pendingDelete;

  LibraryState copyWith({
    LibraryStatus? status,
    List<WordDocumentModel>? documents,
    List<DocumentFolder>? folders,
    String? errorMessage,
    PendingDelete? pendingDelete,
    bool clearPendingDelete = false,
  }) => LibraryState(
    status: status ?? this.status,
    documents: documents ?? this.documents,
    folders: folders ?? this.folders,
    errorMessage: errorMessage,
    pendingDelete: clearPendingDelete
        ? null
        : (pendingDelete ?? this.pendingDelete),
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
  List<Object?> get props => [
    status,
    documents,
    folders,
    errorMessage,
    pendingDelete,
  ];
}

/// Creates the countdown timer for a pending delete. Injectable so
/// tests can fire the deadline by hand instead of waiting.
typedef DeleteTimerFactory = Timer Function(
  Duration duration,
  void Function() callback,
);

class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit(
    this.store, {
    this.deleteGrace = const Duration(seconds: 5),
    DeleteTimerFactory? timerFactory,
  }) : _timerFactory = timerFactory ?? Timer.new,
       super(const LibraryState());

  final DocumentStore store;

  /// How long «بازگردانی» stays available after a swipe-delete.
  final Duration deleteGrace;
  final DeleteTimerFactory _timerFactory;
  Timer? _deleteTimer;

  Future<void> load() async {
    emit(state.copyWith(status: LibraryStatus.loading));
    try {
      final pendingId = state.pendingDelete?.document.id;
      final docs = (await store.list())
          .where((d) => d.id != pendingId)
          .toList();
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

  /// Creates a blank document from the «ساخت سند» sheet: [title] is the
  /// subject the user typed (empty falls back to «سند بدون عنوان») and
  /// [folderId] the chosen folder, or null for «بدون پوشه».
  Future<WordDocumentModel> createBlank({
    String? title,
    String? folderId,
  }) async {
    final subject = title?.trim() ?? '';
    final doc = WordDocumentModel.blank(
      title: subject.isEmpty ? 'سند بدون عنوان' : subject,
      folderId: folderId,
    );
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

  /// Immediate delete (no grace period). Swipe-delete uses
  /// [requestDelete] instead.
  Future<void> delete(String id) async {
    if (state.pendingDelete?.document.id == id) {
      await finalizePendingDelete();
      return;
    }
    await store.delete(id);
    await load();
  }

  /// Hides [doc] from the list and starts the undo countdown. The
  /// document is NOT removed from storage yet. If another delete is
  /// already pending, that one is finalised first.
  Future<void> requestDelete(WordDocumentModel doc) async {
    final pending = state.pendingDelete;
    if (pending?.document.id == doc.id) return;
    if (pending != null) await finalizePendingDelete();
    final index = state.documents.indexWhere((d) => d.id == doc.id);
    _deleteTimer?.cancel();
    _deleteTimer = _timerFactory(deleteGrace, () {
      unawaited(finalizePendingDelete());
    });
    emit(
      state.copyWith(
        documents: state.documents.where((d) => d.id != doc.id).toList(),
        pendingDelete: PendingDelete(
          document: doc,
          index: index < 0 ? state.documents.length : index,
          expiresAt: DateTime.now().add(deleteGrace),
        ),
      ),
    );
  }

  /// «بازگردانی»: puts the pending document back at its old position.
  /// Storage was never touched, so nothing can be lost.
  void undoDelete() {
    final pending = state.pendingDelete;
    if (pending == null) return;
    _deleteTimer?.cancel();
    _deleteTimer = null;
    final docs = [...state.documents];
    docs.insert(pending.index.clamp(0, docs.length), pending.document);
    emit(state.copyWith(documents: docs, clearPendingDelete: true));
  }

  /// Countdown finished (or superseded): really delete from storage.
  Future<void> finalizePendingDelete() async {
    final pending = state.pendingDelete;
    if (pending == null) return;
    _deleteTimer?.cancel();
    _deleteTimer = null;
    await store.delete(pending.document.id);
    if (!isClosed) emit(state.copyWith(clearPendingDelete: true));
  }

  @override
  Future<void> close() {
    // App closed during the countdown: the timer dies with the cubit
    // and storage was never touched, so the document simply remains —
    // a swipe can never lose a file by closing the app in time.
    _deleteTimer?.cancel();
    _deleteTimer = null;
    return super.close();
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

  Future<WordDocumentModel> createBlankInFolder(
    String folderId, {
    String? title,
  }) => createBlank(title: title, folderId: folderId);
}
