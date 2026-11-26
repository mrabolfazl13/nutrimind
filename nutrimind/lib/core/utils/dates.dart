/// Gregorian <-> Jalali (Solar Hijri) conversion.
///
/// Algorithm: the well-known jalaali-js conversion (breakpoints based on the
/// 33-year cycle). Dates are date-only; no timezone arithmetic is involved.
library;

class JalaliDate {
  const JalaliDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  static const List<String> monthNames = <String>[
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

  static const List<String> weekdayNames = <String>[
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنجشنبه',
    'جمعه',
    'شنبه',
    'یکشنبه',
  ];

  factory JalaliDate.fromDateTime(DateTime date) {
    final converted = _toJalali(date.year, date.month, date.day);
    return JalaliDate(converted.$1, converted.$2, converted.$3);
  }

  DateTime toDateTime() {
    final converted = _toGregorian(year, month, day);
    return DateTime(converted.$1, converted.$2, converted.$3);
  }

  String get monthName => monthNames[month - 1];

  /// e.g. "۱۲ فروردین ۱۴۰۵" (digits are converted by the presentation layer).
  String formatLong() => day.toString() + ' ' + monthName + ' ' + year.toString();

  String formatShort() => year.toString() +
      '/' +
      month.toString().padLeft(2, '0') +
      '/' +
      day.toString().padLeft(2, '0');

  static String weekdayName(DateTime date) {
    // DateTime.weekday: Monday == 1 ... Sunday == 7.
    return weekdayNames[date.weekday - 1];
  }

  static (int, int, int) _toJalali(int gy, int gm, int gd) {
    const gDaysInMonth = <int>[0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    var gy2 = gm > 2 ? gy + 1 : gy;
    var days = 355666 +
        365 * gy +
        ((gy2 + 3) ~/ 4) -
        ((gy2 + 99) ~/ 100) +
        ((gy2 + 399) ~/ 400) +
        gd +
        gDaysInMonth[gm - 1];
    var jy = -1595 + 33 * (days ~/ 12053);
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    var jm = 1;
    var jd = 1;
    if (days < 186) {
      jm = 1 + days ~/ 31;
      jd = 1 + days % 31;
    } else {
      jm = 7 + (days - 186) ~/ 30;
      jd = 1 + (days - 186) % 30;
    }
    return (jy, jm, jd);
  }

  static (int, int, int) _toGregorian(int jy, int jm, int jd) {
    var jy2 = jy + 1595;
    var days = -355668 +
        365 * jy2 +
        (jy2 ~/ 33) * 8 +
        ((jy2 % 33) + 3) ~/ 4 +
        jd +
        (jm < 7 ? (jm - 1) * 31 : ((jm - 7) * 30) + 186);
    var gy = 400 * (days ~/ 146097);
    days %= 146097;
    if (days > 36524) {
      gy += 100 * ((days - 1) ~/ 36524);
      days = (days - 1) % 36524;
      if (days >= 365) days++;
    }
    gy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      gy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    var gd = days + 1;
    const salA = <int>[0, 31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    const salB = <int>[0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    final leap = (gy % 4 == 0 && gy % 100 != 0) || gy % 400 == 0;
    final monthDays = leap ? salA : salB;
    var gm = 1;
    while (gm <= 12 && gd > monthDays[gm]) {
      gd -= monthDays[gm];
      gm++;
    }
    return (gy, gm, gd);
  }
}

/// Stable `yyyy-MM-dd` key used for all date-indexed rows.
String dateKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return date.year.toString() + '-' + month + '-' + day;
}

DateTime parseDateKey(String key) {
  final parts = key.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

DateTime startOfDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);
