import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/features/dictation/model_manager_io.dart';

/// Bundled-model extraction fallback logic (0.1.13): the real extraction
/// needs the Android asset channel and the 36MB model, so these tests cover
/// the decision paths around it with a mocked channel.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(ModelManager.bundledChannelName);
  late Directory tempDir;
  var channelCalls = 0;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('model_manager_test');
    channelCalls = 0;
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  void mockChannel(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          channelCalls++;
          return handler(call);
        });
  }

  ModelManager manager({bool isAndroid = true, Dio? dio}) => ModelManager(
    dio: dio,
    bundledChannel: channel,
    isAndroid: isAndroid,
    documentsDir: () async => tempDir,
  );

  Future<void> writeSparse(String path, int length) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final raf = await file.open(mode: FileMode.write);
    await raf.setPosition(length - 1);
    await raf.writeByte(0);
    await raf.close();
  }

  test('cached model is returned without touching the channel', () async {
    mockChannel((_) async => throw StateError('must not be called'));
    await writeSparse('${tempDir.path}/models/fa.tzf', 11 * 1024 * 1024);
    await writeSparse('${tempDir.path}/models/silero_vad.onnx', 600 * 1024);

    final paths = await manager().existingPaths();

    expect(paths, isNotNull);
    expect(paths!.$1, endsWith('models/fa.tzf'));
    expect(paths.$2, endsWith('models/silero_vad.onnx'));
    expect(channelCalls, 0);
  });

  test('non-Android never tries bundled extraction', () async {
    mockChannel((_) async => true);

    expect(await manager(isAndroid: false).existingPaths(), isNull);
    expect(channelCalls, 0);
  });

  test('missing bundled asset: existingPaths is null, never throws', () async {
    mockChannel(
      (_) async => throw PlatformException(code: 'copy_failed'),
    );

    expect(await manager().existingPaths(), isNull);
    expect(channelCalls, greaterThan(0));
  });

  test('download falls back to network when bundle is unavailable', () async {
    mockChannel((_) async => false);
    final dio = Dio()..httpClientAdapter = _FailingAdapter();

    await expectLater(
      manager(dio: dio).download((_) {}),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('دانلود مدل انجام نشد'),
        ),
      ),
    );
    expect(channelCalls, greaterThan(0));
  });
}

class _FailingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(requestOptions: options, error: 'offline in test');
  }

  @override
  void close({bool force = false}) {}
}
