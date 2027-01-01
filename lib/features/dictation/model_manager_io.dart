import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

/// Downloads and caches the TinyASR Persian model separately from the app
/// bundle: `fa.tzf.gz` (34.2 MiB) + Silero VAD (1.9 MiB) from the official
/// Hugging Face repo TelegramMessenger/TinyASR (Apache-2.0), verified by
/// SHA-256 and gunzipped on device. See docs/ENGINE_STATUS.md.
class ModelManager {
  ModelManager({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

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
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/models');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Returns (modelPath, vadPath) when both are cached, else null.
  Future<(String, String)?> existingPaths() async {
    try {
      final dir = await _modelDir();
      final model = File('${dir.path}/$modelFileName');
      final vad = File('${dir.path}/$vadFileName');
      if (await model.exists() &&
          await model.length() > 10 * 1024 * 1024 &&
          await vad.exists() &&
          await vad.length() > 512 * 1024) {
        return (model.path, vad.path);
      }
    } catch (_) {
      // No documents directory (web): model cannot be cached.
    }
    return null;
  }

  /// Downloads both files with 0..1 overall progress, verifies checksums,
  /// gunzips, and returns (modelPath, vadPath). Throws [StateError] with a
  /// Persian message on failure; partial files are removed.
  Future<(String, String)> download(
    void Function(double progress) onProgress,
  ) async {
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
