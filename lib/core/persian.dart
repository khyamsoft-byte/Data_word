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

  static const _jalaliMonths = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];

  /// Gregorian -> Jalali (year, month, day), standard arithmetic conversion.
  static (int, int, int) jalali(DateTime t) {
    final gy = t.year, gm = t.month, gd = t.day;
    final gDayNo =
        365 * (gy - 1600) +
        ((gy - 1600 + 3) ~/ 4) -
        ((gy - 1600 + 99) ~/ 100) +
        ((gy - 1600 + 399) ~/ 400);
    const gMonthDays = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    var dayNo = gDayNo + gMonthDays[gm - 1] + gd - 1;
    if (gm > 2 && ((gy % 4 == 0 && gy % 100 != 0) || gy % 400 == 0)) {
      dayNo++;
    }
    var jDayNo = dayNo - 79;
    final jNp = jDayNo ~/ 12053;
    jDayNo %= 12053;
    var jy = 979 + 33 * jNp + 4 * (jDayNo ~/ 1461);
    jDayNo %= 1461;
    if (jDayNo >= 366) {
      jy += (jDayNo - 1) ~/ 365;
      jDayNo = (jDayNo - 1) % 365;
    }
    const jMonthDays = [31, 31, 31, 31, 31, 31, 30, 30, 30, 30, 30, 29];
    var jm = 0;
    while (jm < 11 && jDayNo >= jMonthDays[jm]) {
      jDayNo -= jMonthDays[jm];
      jm++;
    }
    return (jy, jm + 1, jDayNo + 1);
  }

  /// e.g. «امروز، ۱۰:۲۴» / «دیروز، ۱۶:۰۵» / «۱۲ اردیبهشت، ۰۹:۱۷»
  static String dateTimeLabel(DateTime t) {
    final now = DateTime.now();
    final time =
        '${digits(t.hour.toString().padLeft(2, '0'))}:${digits(t.minute.toString().padLeft(2, '0'))}';
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'امروز، $time';
    if (diff == 1) return 'دیروز، $time';
    final (jy, jm, jd) = jalali(t);
    final year = jy == jalali(now).$1 ? '' : ' ${digits(jy)}';
    return '${digits(jd)} ${_jalaliMonths[jm - 1]}$year، $time';
  }

  /// e.g. «جمعه ۱۲ دی ۱۴۰۵» for today (or [t] when given).
  static String todayLabel([DateTime? t]) {
    final now = t ?? DateTime.now();
    const weekdays = [
      'دوشنبه',
      'سه‌شنبه',
      'چهارشنبه',
      'پنجشنبه',
      'جمعه',
      'شنبه',
      'یکشنبه',
    ];
    final (jy, jm, jd) = jalali(now);
    return '${weekdays[now.weekday - 1]} ${digits(jd)} ${_jalaliMonths[jm - 1]} ${digits(jy)}';
  }

  static String fileSize(int bytes) {
    if (bytes < 1024) return '${digits(bytes)} بایت';
    if (bytes < 1024 * 1024) {
      return '${digits((bytes / 1024).toStringAsFixed(0))} کیلوبایت';
    }
    return '${digits((bytes / (1024 * 1024)).toStringAsFixed(1))} مگابایت';
  }
}
