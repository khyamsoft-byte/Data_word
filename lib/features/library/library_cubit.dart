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
    this.errorMessage,
  });

  final LibraryStatus status;
  final List<WordDocumentModel> documents;
  final String? errorMessage;

  LibraryState copyWith({
    LibraryStatus? status,
    List<WordDocumentModel>? documents,
    String? errorMessage,
  }) => LibraryState(
    status: status ?? this.status,
    documents: documents ?? this.documents,
    errorMessage: errorMessage,
  );

  @override
  List<Object?> get props => [status, documents, errorMessage];
}

class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit(this.store) : super(const LibraryState());

  final DocumentStore store;

  Future<void> load() async {
    emit(state.copyWith(status: LibraryStatus.loading));
    try {
      final docs = await store.list();
      emit(state.copyWith(status: LibraryStatus.ready, documents: docs));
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
}
