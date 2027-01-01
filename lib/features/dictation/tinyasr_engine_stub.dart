import 'dart:async';
import 'dart:typed_data';

import 'tinyasr_engine.dart';

DictationEngine createTinyAsrEngine() => _UnsupportedEngine();

/// Web stub: TinyASR native library does not exist here; report honestly.
class _UnsupportedEngine implements DictationEngine {
  final _partials = StreamController<String>.broadcast();

  @override
  Stream<String> get partials => _partials.stream;

  @override
  Future<EngineInfo> probe(ModelPaths? paths) async => const EngineInfo(
    EngineStatus.unsupportedPlatform,
    'تایپ صوتی آفلاین در نسخه اندروید فعال است؛ روی این پلتفرم موتور TinyASR در دسترس نیست.',
  );

  Never _fail() =>
      throw StateError('موتور تایپ صوتی روی این پلتفرم در دسترس نیست.');

  @override
  Future<void> start(ModelPaths paths) async => _fail();

  @override
  void feedPcm16(Uint8List chunk) {}

  @override
  Future<String> stop() async => '';

  @override
  Future<String> transcribeWavFile(ModelPaths paths, String audioPath) async =>
      _fail();

  @override
  void dispose() => _partials.close();
}
