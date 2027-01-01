/// Web stub: the Persian model cannot be cached without a file system.
class ModelManager {
  ModelManager({Object? dio});

  static const int approxDownloadBytes = 37 * 1024 * 1024;

  Future<(String, String)?> existingPaths() async => null;

  Future<int> downloadedBytes() async => 0;

  Future<void> deleteModel() async {
    throw StateError('کتابخانه‌ای روی این پلتفرم دانلود نشده است.');
  }

  Future<(String, String)> download(
    void Function(double progress) onProgress,
  ) async {
    throw StateError(
      'دانلود مدل فارسی در نسخه اندروید انجام می‌شود؛ روی این پلتفرم ممکن نیست.',
    );
  }
}
