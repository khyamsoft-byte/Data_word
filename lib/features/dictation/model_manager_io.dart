import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Provides the TinyASR Persian model: `fa.tzf.gz` (34.2 MiB) + Silero VAD
/// (1.9 MiB) from the official Hugging Face repo TelegramMessenger/TinyASR
/// (Apache-2.0), verified by SHA-256 and gunzipped on device.
///
/// Since 0.1.13 the Android APK bundles both files as Android assets
/// (`models/*.modelgz`, fetched at build time by tool/decode_assets.sh), so
/// first launch extracts them locally with no internet — the separate
/// HuggingFace download was unreliable from Iran. The network download
/// remains as a fallback when no bundled copy is available.
/// See docs/ENGINE_STATUS.md.
class ModelManager {
  ModelManager({
    Dio? dio,
    MethodChannel? bundledChannel,
    bool? isAndroid,
    Future<Directory> Function()? documentsDir,
  }) : _dio = dio ?? Dio(),
       _channel = bundledChannel ?? const MethodChannel(bundledChannelName),
       _isAndroid = isAndroid ?? Platform.isAndroid,
       _documentsDir = documentsDir ?? getApplicationDocumentsDirectory;

  final Dio _dio;
  final MethodChannel _channel;
  final bool _isAndroid;
  final Future<Directory> Function() _documentsDir;

  static const bundledChannelName = 'ir.datadate.word_voice/bundled_model';
  static const bundledModelAsset = 'models/fa.tzf.modelgz';
  static const bundledVadAsset = 'models/silero_vad.onnx.modelgz';

  /// Shared in-flight bundled extraction so concurrent probes do not race.
  static Future<(String, String)?>? _extracting;

  static const _base =
      'https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models';
  static const modelUrl = '$_base/fa.tzf.gz';
  static const modelSha256 =
      '88dce8f9af55e337f325834222808017fe5764a35e5a8ac52375b4779808e71f';
  static const vadUrl = '$_base/silero_vad.onnx.gz';
  static const vadSha256 =
      '4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13';
  static const modelFileName = 'fa.tzf';
  static const vadFileName = 'silero_vad.onnx';
  static const int approxDownloadBytes = 37 * 1024 * 1024;

  Future<Directory> _modelDir() async {
    final base = await _documentsDir();
    final dir = Directory('${base.path}/models');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<(String, String)?> _cachedPaths() async {
    final dir = await _modelDir();
    final model = File('${dir.path}/$modelFileName');
    final vad = File('${dir.path}/$vadFileName');
    if (await model.exists() &&
        await model.length() > 10 * 1024 * 1024 &&
        await vad.exists() &&
        await vad.length() > 512 * 1024) {
      return (model.path, vad.path);
    }
    return null;
  }

  /// Returns (modelPath, vadPath) when both are cached; on Android, first
  /// launch extracts them from the bundled APK assets (no internet), so
  /// this also succeeds offline. Returns null when neither cache nor bundle
  /// is available. Never throws: probe must not crash on extraction failure.
  Future<(String, String)?> existingPaths() async {
    try {
      final cached = await _cachedPaths();
      if (cached != null) return cached;
      return await _extractBundledShared();
    } catch (_) {
      // No documents directory / extraction failed: model unavailable.
      return null;
    }
  }

  Future<(String, String)?> _extractBundledShared({
    void Function(double progress)? onProgress,
  }) {
    if (!_isAndroid) return Future.value(null);
    final inFlight = _extracting;
    if (inFlight != null) return inFlight;
    final future = _extractBundled(onProgress: onProgress).whenComplete(() {
      _extracting = null;
    });
    _extracting = future;
    return future;
  }

  /// Extracts both bundled assets into the models cache, verifying SHA-256
  /// of the gzip payload before gunzipping. Returns null (never throws)
  /// when the bundle/channel is unavailable or verification fails.
  Future<(String, String)?> _extractBundled({
    void Function(double progress)? onProgress,
  }) async {
    try {
      final dir = await _modelDir();
      final model = await _extractOne(
        assetPath: bundledModelAsset,
        sha256Hex: modelSha256,
        target: File('${dir.path}/$modelFileName'),
        onProgress: (p) => onProgress?.call(p * 0.95),
      );
      if (model == null) return null;
      final vad = await _extractOne(
        assetPath: bundledVadAsset,
        sha256Hex: vadSha256,
        target: File('${dir.path}/$vadFileName'),
        onProgress: (p) => onProgress?.call(0.95 + p * 0.05),
      );
      if (vad == null) return null;
      onProgress?.call(1);
      return (model, vad);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _extractOne({
    required String assetPath,
    required String sha256Hex,
    required File target,
    required void Function(double) onProgress,
  }) async {
    if (await target.exists() && await target.length() > 512 * 1024) {
      onProgress(1);
      return target.path;
    }
    final gz = File('${target.path}.gz.part');
    try {
      final copied = await _channel.invokeMethod<bool>('copyAsset', {
        'assetPath': assetPath,
        'destPath': gz.path,
      });
      if (copied != true || !await gz.exists()) return null;
      onProgress(0.5);
      final digest = await sha256.bind(gz.openRead()).first;
      if (digest.toString() != sha256Hex) return null;
      final temp = File('${target.path}.part');
      await gz.openRead().transform(gzip.decoder).pipe(temp.openWrite());
      await temp.rename(target.path);
      onProgress(1);
      return target.path;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } finally {
      if (await gz.exists()) await gz.delete();
    }
  }

  /// Prepares both files with 0..1 overall progress and returns
  /// (modelPath, vadPath): first from the bundled APK assets (offline),
  /// falling back to the network download when no bundle is available.
  /// Throws [StateError] with a Persian message on failure; partial files
  /// are removed.
  Future<(String, String)> download(
    void Function(double progress) onProgress,
  ) async {
    final bundled = await _extractBundledShared(onProgress: onProgress);
    if (bundled != null) return bundled;
    final dir = await _modelDir();
    try {
      final model = await _downloadOne(
        url: modelUrl,
        sha256Hex: modelSha256,
        target: File('${dir.path}/$modelFileName'),
        onProgress: (p) => onProgress(p * 0.95),
      );
      final vad = await _downloadOne(
        url: vadUrl,
        sha256Hex: vadSha256,
        target: File('${dir.path}/$vadFileName'),
        onProgress: (p) => onProgress(0.95 + p * 0.05),
      );
      onProgress(1);
      return (model, vad);
    } on StateError {
      rethrow;
    } catch (_) {
      throw StateError('دانلود مدل انجام نشد؛ اتصال اینترنت را بررسی کنید.');
    }
  }

  /// Total bytes of the cached model+VAD on disk (0 when not downloaded).
  Future<int> downloadedBytes() async {
    try {
      final dir = await _modelDir();
      var total = 0;
      for (final name in [modelFileName, vadFileName]) {
        final f = File('${dir.path}/$name');
        if (await f.exists()) total += await f.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /// Deletes the cached model+VAD to free space («حذف کتابخانه»).
  Future<void> deleteModel() async {
    final dir = await _modelDir();
    for (final name in [modelFileName, vadFileName]) {
      final f = File('${dir.path}/$name');
      if (await f.exists()) await f.delete();
    }
  }

  Future<String> _downloadOne({
    required String url,
    required String sha256Hex,
    required File target,
    required void Function(double) onProgress,
  }) async {
    if (await target.exists() && await target.length() > 512 * 1024) {
      onProgress(1);
      return target.path;
    }
    final gz = File('${target.path}.gz.part');
    try {
      await _dio.download(
        url,
        gz.path,
        onReceiveProgress: (received, total) {
          if (total > 0) onProgress(received / total);
        },
      );
      final digest = await sha256.bind(gz.openRead()).first;
      if (digest.toString() != sha256Hex) {
        throw StateError('فایل مدل سالم دانلود نشد (چک‌سام مطابقت ندارد).');
      }
      final temp = File('${target.path}.part');
      await gz.openRead().transform(gzip.decoder).pipe(temp.openWrite());
      await temp.rename(target.path);
      return target.path;
    } finally {
      if (await gz.exists()) await gz.delete();
    }
  }
}
