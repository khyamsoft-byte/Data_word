import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

import 'tinyasr_engine.dart';

DictationEngine createTinyAsrEngine() => TinyAsrEngine();

// --- FFI signatures -------------------------------------------------------
typedef _LoadFileC = Pointer<Void> Function(
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  IntPtr,
);
typedef _LoadFileDart = Pointer<Void> Function(
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint8>,
  int,
);
typedef _FreeC = Void Function(Pointer<Void>);
typedef _FreeDart = void Function(Pointer<Void>);
typedef _SetThreadsC = Void Function(Pointer<Void>, Uint32);
typedef _SetThreadsDart = void Function(Pointer<Void>, int);
typedef _SessionNewC = Pointer<Void> Function(
  Pointer<Void>,
  Pointer<Utf8>,
  Pointer<Void>,
  Uint32,
  Int32,
  Pointer<Uint8>,
  IntPtr,
);
typedef _SessionNewDart = Pointer<Void> Function(
  Pointer<Void>,
  Pointer<Utf8>,
  Pointer<Void>,
  int,
  int,
  Pointer<Uint8>,
  int,
);
typedef _PushC = Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, IntPtr);
typedef _PushDart = Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, int);
typedef _FinishC = Pointer<Utf8> Function(Pointer<Void>);
typedef _FinishDart = Pointer<Utf8> Function(Pointer<Void>);
typedef _VersionC = Uint32 Function();
typedef _VersionDart = int Function();

class TinyAsrEngine implements DictationEngine {
  DynamicLibrary? _lib;
  Pointer<Void> _models = nullptr;
  Pointer<Void> _session = nullptr;
  final _partials = StreamController<String>.broadcast();
  final StringBuffer _committed = StringBuffer();

  static const libraryName = 'libtinyasr.so';

  @override
  Stream<String> get partials => _partials.stream;

  DynamicLibrary? _tryLoad() {
    if (_lib != null) return _lib;
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      _lib = DynamicLibrary.open(libraryName);
      return _lib;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<EngineInfo> probe(ModelPaths? paths) async {
    if (kIsWeb || !Platform.isAndroid) {
      return const EngineInfo(
        EngineStatus.unsupportedPlatform,
        'تایپ صوتی آفلاین در نسخه اندروید فعال است؛ روی این پلتفرم موتور TinyASR در دسترس نیست.',
      );
    }
    if (_tryLoad() == null) {
      return const EngineInfo(
        EngineStatus.nativeLibraryMissing,
        'کتابخانه بومی TinyASR در این نسخه قرار نگرفته است؛ تایپ صوتی فعال نیست.',
      );
    }
    if (paths == null ||
        !await File(paths.$1).exists() ||
        !await File(paths.$2).exists()) {
      return const EngineInfo(
        EngineStatus.modelMissing,
        'مدل فارسی TinyASR دانلود نشده است. یک بار دانلودش کنید تا تایپ صوتی آفلاین کار کند.',
      );
    }
    return const EngineInfo(EngineStatus.ready, 'موتور تایپ صوتی آماده است.');
  }

  void _ensureModels(ModelPaths paths) {
    if (_models != nullptr) return;
    final lib = _tryLoad();
    if (lib == null) {
      throw StateError('کتابخانه بومی TinyASR در دسترس نیست.');
    }
    final loadFile = lib.lookupFunction<_LoadFileC, _LoadFileDart>(
      'tinyasr_load_file',
    );
    final err = calloc<Uint8>(512);
    final modelPtr = paths.$1.toNativeUtf8();
    final vadPtr = paths.$2.toNativeUtf8();
    try {
      _models = loadFile(modelPtr, vadPtr, err, 512);
      if (_models == nullptr) {
        final reason = err.cast<Utf8>().toDartString();
        throw StateError('بارگذاری مدل فارسی ممکن نشد: $reason');
      }
    } finally {
      calloc.free(err);
      calloc.free(modelPtr);
      calloc.free(vadPtr);
    }
    lib.lookupFunction<_SetThreadsC, _SetThreadsDart>('tinyasr_set_threads')(
      _models,
      2,
    );
  }

  int get apiVersion {
    final lib = _tryLoad();
    if (lib == null) return 0;
    return lib.lookupFunction<_VersionC, _VersionDart>('tinyasr_version')();
  }

  @override
  Future<void> start(ModelPaths paths) async {
    _ensureModels(paths);
    final lib = _lib!;
    final sessionNew = lib.lookupFunction<_SessionNewC, _SessionNewDart>(
      'tinyasr_session_new',
    );
    final err = calloc<Uint8>(512);
    final lang = 'fa'.toNativeUtf8();
    try {
      _session = sessionNew(_models, lang, nullptr, 0, 0, err, 512);
      if (_session == nullptr) {
        throw StateError(
          'شروع جلسه تایپ صوتی ممکن نشد: ${err.cast<Utf8>().toDartString()}',
        );
      }
    } finally {
      calloc.free(err);
      calloc.free(lang);
    }
    _committed.clear();
  }

  /// Parses one JSON event array from push/finish, updates committed text
  /// and emits the live partial. Returns newly committed text.
  String _consumeEvents(String? json) {
    if (json == null || json.isEmpty) return '';
    final events = jsonDecode(json) as List<dynamic>;
    var partial = '';
    for (final event in events) {
      if (event is! Map) continue;
      final words = (event['words'] as List?) ?? const [];
      final text = words
          .map((w) => (w as Map)['text'] as String? ?? '')
          .join(' ')
          .trim();
      switch (event['type']) {
        case 'commit':
          if (text.isNotEmpty) {
            if (_committed.isNotEmpty) _committed.write(' ');
            _committed.write(text);
          }
        case 'replace':
          _committed
            ..clear()
            ..write(text);
        case 'partial':
          final open = ((event['open'] as List?) ?? const [])
              .map((w) => (w as Map)['text'] as String? ?? '')
              .join(' ');
          final tail = ((event['tail'] as List?) ?? const [])
              .map((w) => (w as Map)['text'] as String? ?? '')
              .join(' ');
          partial = [open, tail].where((s) => s.trim().isNotEmpty).join(' ');
      }
    }
    final live = [
      _committed.toString(),
      partial,
    ].where((s) => s.trim().isNotEmpty).join(' ');
    if (live.isNotEmpty) _partials.add(live);
    return _committed.toString();
  }

  @override
  void feedPcm16(Uint8List chunk) {
    if (_session == nullptr || _lib == null) return;
    final samples = chunk.length ~/ 2;
    if (samples == 0) return;
    final pcm = calloc<Float>(samples);
    final view = ByteData.sublistView(chunk);
    for (var i = 0; i < samples; i++) {
      pcm[i] = view.getInt16(i * 2, Endian.little) / 32768.0;
    }
    try {
      final push = _lib!.lookupFunction<_PushC, _PushDart>(
        'tinyasr_session_push',
      );
      final result = push(_session, pcm, samples);
      if (result != nullptr) _consumeEvents(result.toDartString());
    } finally {
      calloc.free(pcm);
    }
  }

  @override
  Future<String> stop() async {
    if (_session == nullptr || _lib == null) return '';
    final finish = _lib!.lookupFunction<_FinishC, _FinishDart>(
      'tinyasr_session_finish',
    );
    final result = finish(_session);
    if (result != nullptr) _consumeEvents(result.toDartString());
    _lib!.lookupFunction<_FreeC, _FreeDart>('tinyasr_session_free')(_session);
    _session = nullptr;
    return _committed.toString().trim();
  }

  @override
  Future<String> transcribeWavFile(ModelPaths paths, String audioPath) async {
    final bytes = await File(audioPath).readAsBytes();
    final pcm16 = WavPcm.decodeTo16kMonoPcm16(bytes);
    await start(paths);
    // Feed in ~320 ms chunks like live dictation.
    const chunkBytes = 5120 * 2;
    for (var i = 0; i < pcm16.length; i += chunkBytes) {
      final end = (i + chunkBytes).clamp(0, pcm16.length);
      feedPcm16(Uint8List.sublistView(pcm16, i, end));
    }
    return stop();
  }

  @override
  void dispose() {
    if (_session != nullptr && _lib != null) {
      _lib!.lookupFunction<_FreeC, _FreeDart>('tinyasr_session_free')(_session);
      _session = nullptr;
    }
    if (_models != nullptr && _lib != null) {
      _lib!.lookupFunction<_FreeC, _FreeDart>('tinyasr_free')(_models);
      _models = nullptr;
    }
    _partials.close();
  }
}
