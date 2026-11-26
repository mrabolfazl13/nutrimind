import '../core/utils/dates.dart';
import '../core/utils/persian_text.dart';
import 'preferences.dart';

/// Presentation formatting. Stored and computed values stay Latin; only the
/// rendered text is localized.
extension Formatting on Preferences {
  String number(num value, {int decimals = 0}) {
    final text = formatNumber(value, decimals: decimals);
    return persianDigits ? toPersianDigits(text) : text;
  }

  String kcal(num value) {
    final rounded = value.round();
    return number(rounded) + ' کیلوکالری';
  }

  String gram(num value) => number(value, decimals: value % 1 == 0 ? 0 : 1) + ' گرم';

  String milliliter(num value) => number(value) + ' میلی‌لیتر';

  String percent(num value, {int decimals = 0}) =>
      number(value, decimals: decimals) + '٪';

  String weightKg(num value) => number(value, decimals: 1) + ' کیلوگرم';

  String jalaliLong(DateTime date) {
    final jalali = JalaliDate.fromDateTime(date);
    final text = jalali.day.toString() +
        ' ' +
        jalali.monthName +
        ' ' +
        jalali.year.toString();
    return persianDigits ? toPersianDigits(text) : text;
  }

  String jalaliShort(DateTime date) {
    final jalali = JalaliDate.fromDateTime(date);
    final text = jalali.day.toString() + ' ' + jalali.monthName;
    return persianDigits ? toPersianDigits(text) : text;
  }

  String weekday(DateTime date) => JalaliDate.weekdayName(date);

  String relativeDay(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = target.difference(today).inDays;
    return switch (diff) {
      -1 => 'دیروز',
      0 => 'امروز',
      1 => 'فردا',
      _ => jalaliLong(date),
    };
  }
}
