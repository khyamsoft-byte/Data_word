import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/document_model.dart';
import '../library/document_store.dart';

enum SaveStatus { saved, saving, unsaved, error }

class EditorState extends Equatable {
  const EditorState({
    required this.document,
    this.saveStatus = SaveStatus.saved,
    this.zoom = 1.0,
    this.wordCount = 0,
  });

  final WordDocumentModel document;
  final SaveStatus saveStatus;
  final double zoom;
  final int wordCount;

  int get pageCount => document.estimatedPages;

  EditorState copyWith({
    WordDocumentModel? document,
    SaveStatus? saveStatus,
    double? zoom,
    int? wordCount,
  }) => EditorState(
    document: document ?? this.document,
    saveStatus: saveStatus ?? this.saveStatus,
    zoom: zoom ?? this.zoom,
    wordCount: wordCount ?? this.wordCount,
  );

  @override
  List<Object?> get props => [
    document.id,
    document.title,
    document.page,
    saveStatus,
    zoom,
    wordCount,
  ];
}

/// Holds the working document. The editor widget updates locally per
/// keystroke; this cubit only receives debounced snapshots for autosave,
/// so typing never rebuilds the whole screen through BLoC.
class EditorCubit extends Cubit<EditorState> {
  EditorCubit(this._store, WordDocumentModel document)
    : super(EditorState(document: document, wordCount: document.wordCount));

  final DocumentStore _store;
  Timer? _debounce;

  void onBlocksChanged(List<DocBlock> blocks) {
    state.document.blocks = blocks;
    emit(
      state.copyWith(
        saveStatus: SaveStatus.unsaved,
        wordCount: state.document.wordCount,
      ),
    );
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 900), saveNow);
  }

  Future<void> saveNow() async {
    _debounce?.cancel();
    emit(state.copyWith(saveStatus: SaveStatus.saving));
    try {
      await _store.save(state.document);
      emit(state.copyWith(saveStatus: SaveStatus.saved));
    } catch (_) {
      emit(state.copyWith(saveStatus: SaveStatus.error));
    }
  }

  void setTitle(String title) {
    state.document.title = title.trim().isEmpty ? 'سند بدون عنوان' : title;
    emit(state.copyWith(saveStatus: SaveStatus.unsaved));
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 900), saveNow);
  }

  void setPageSetup(PageSetup page) {
    state.document.page = page;
    // New document identity so page-size/margin changes rebuild the page.
    final doc = state.document;
    emit(
      state.copyWith(
        document: WordDocumentModel(
          id: doc.id,
          title: doc.title,
          blocks: doc.blocks,
          page: page,
          createdAt: doc.createdAt,
          updatedAt: doc.updatedAt,
          sourceFileName: doc.sourceFileName,
        ),
        saveStatus: SaveStatus.unsaved,
      ),
    );
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 900), saveNow);
  }

  void setZoom(double zoom) =>
      emit(state.copyWith(zoom: zoom.clamp(0.55, 1.8)));

  @override
  Future<void> close() async {
    _debounce?.cancel();
    await saveNow();
    return super.close();
  }
}
