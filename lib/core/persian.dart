/// Persian digit/date helpers for the UI.
abstract final class Fa {
  static const _digits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

  static String digits(Object value) => value.toString().replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => _digits[int.parse(m[0]!)],
  );

  static String relativeTime(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'همین حالا';
    if (d.inMinutes < 60) return '${digits(d.inMinutes)} دقیقه پیش';
    if (d.inHours < 24) return '${digits(d.inHours)} ساعت پیش';
    if (d.inDays < 30) return '${digits(d.inDays)} روز پیش';
    return '${digits(t.year)}/${digits(t.month)}/${digits(t.day)}';
  }

  static String fileSize(int bytes) {
    if (bytes < 1024) return '${digits(bytes)} بایت';
    if (bytes < 1024 * 1024) {
      return '${digits((bytes / 1024).toStringAsFixed(0))} کیلوبایت';
    }
    return '${digits((bytes / (1024 * 1024)).toStringAsFixed(1))} مگابایت';
  }
}
