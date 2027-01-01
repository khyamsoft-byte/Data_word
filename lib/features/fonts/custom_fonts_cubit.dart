import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../library/document_store.dart';
import 'custom_fonts.dart';

class CustomFontsState {
  const CustomFontsState({this.fonts = const [], this.loaded = false});

  final List<CustomFont> fonts;
  final bool loaded;

  Map<String, Uint8List> get bytesByName => {
    for (final f in fonts) f.name: f.bytes,
  };
}

/// User-added fonts: persisted in the DocumentStore (files on mobile,
/// base64 localStorage on web), registered with FontLoader on start so
/// they render in the editor and can be embedded in PDF export.
class CustomFontsCubit extends Cubit<CustomFontsState> {
  CustomFontsCubit(this._store) : super(const CustomFontsState());

  final DocumentStore _store;

  Future<void> load() async {
    try {
      final fonts = await _store.listCustomFonts();
      for (final font in fonts) {
        try {
          await CustomFontRules.register(font);
        } catch (_) {
          // A font that no longer registers stays listed for deletion.
        }
      }
      emit(CustomFontsState(fonts: fonts, loaded: true));
    } catch (_) {
      emit(const CustomFontsState(loaded: true));
    }
  }

  /// Validates, saves and registers a picked TTF/OTF file. Returns the
  /// font name, or throws [CustomFontException] with a Persian message.
  Future<String> addFont({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final name = CustomFontRules.validate(
      fileName: fileName,
      bytes: bytes,
      existingNames: state.fonts.map((f) => f.name),
    );
    final font = CustomFont(name: name, bytes: bytes);
    try {
      await CustomFontRules.register(font);
    } catch (_) {
      throw const CustomFontException(
        'این فایل فونت خوانده نشد؛ یک فایل TTF یا OTF سالم انتخاب کنید.',
      );
    }
    await _store.saveCustomFont(font);
    emit(
      CustomFontsState(
        fonts: [
          for (final f in state.fonts)
            if (f.name != name) f,
          font,
        ],
        loaded: true,
      ),
    );
    return name;
  }

  Future<void> removeFont(String name) async {
    await _store.deleteCustomFont(name);
    emit(
      CustomFontsState(
        fonts: state.fonts.where((f) => f.name != name).toList(),
        loaded: true,
      ),
    );
  }
}
