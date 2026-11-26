import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/utils/dates.dart';
import 'package:nutrimind/core/utils/persian_text.dart';

void main() {
  test('jalali conversion round trips', () {
    final date = DateTime(2026, 3, 21);
    final jalali = JalaliDate.fromDateTime(date);
    expect(jalali.year, 1405);
    expect(jalali.month, 1);
    expect(jalali.day, 1);
    expect(jalali.toDateTime(), date);
  });

  test('jalali new year 2025', () {
    final jalali = JalaliDate.fromDateTime(DateTime(2025, 3, 21));
    expect(jalali.year, 1404);
    expect(jalali.month, 1);
    expect(jalali.day, 1);
  });

  test('persian digits', () {
    expect(toPersianDigits('1405'), '۱۴۰۵');
    expect(toLatinDigits('۱۴۰۵'), '1405');
  });

  test('search key folds arabic forms and drops zwnj', () {
    expect(buildSearchKey('كتهٔ  سبزي'), 'کته سبزی');
    expect(buildSearchKey('Maast-e  Sonnati'), 'maast-e sonnati');
  });

  test('date keys are stable', () {
    expect(dateKey(DateTime(2026, 4, 5)), '2026-04-05');
    expect(parseDateKey('2026-04-05'), DateTime(2026, 4, 5));
  });
}
