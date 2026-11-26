import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/features/settings/application/csv_export_service.dart';

void main() {
  test('csvEscape only quotes when required', () {
    expect(csvEscape('برنج'), 'برنج');
    expect(csvEscape('برنج, روغن'), '"برنج, روغن"');
    expect(csvEscape('برنج، روغن'), 'برنج، روغن');
    expect(csvEscape('یک "قاشق"'), '"یک ""قاشق"""');
    expect(csvEscape('خط\nدوم'), '"خط\nدوم"');
  });

  test('buildDiaryCsv writes a BOM, Persian header and CRLF rows', () {
    final csv = buildDiaryCsv(<DiaryCsvRow>[
      const DiaryCsvRow(
        date: '2026-03-21',
        meal: 'ناهار',
        food: 'برنج پخته',
        grams: 150,
        calories: 195,
        proteinG: 4.5,
        carbsG: 42,
        fatG: 0.5,
        fiberG: 1.2,
        note: 'نرم',
      ),
      const DiaryCsvRow(
        date: '2026-03-21',
        meal: 'شام',
        food: 'کوکو سبزی',
        grams: 100,
        calories: 210,
        proteinG: 8,
        carbsG: 12,
        fatG: 14,
        fiberG: 0,
        note: 'خانگی, تازه',
      ),
    ]);

    expect(csv.startsWith('\uFEFF'), isTrue);
    final header = csv.split('\r\n').first.substring(1);
    expect(
      header,
      'تاریخ,وعده,غذا,گرم,کالری,پروتئین,کربوهیدرات,چربی,فیبر,یادداشت',
    );
    final rows = csv.substring(1).split('\r\n');
    expect(rows.length, 4,
        reason: 'header + two rows + trailing empty segment');
    expect(
      rows[1],
      '2026-03-21,ناهار,برنج پخته,150,195,4.5,42,0.5,1.2,نرم',
    );
    expect(rows[2].contains('"خانگی, تازه"'), isTrue);
  });

  test('buildDiaryCsv handles an empty diary', () {
    final csv = buildDiaryCsv(<DiaryCsvRow>[]);
    expect(csv, '\uFEFF' + diaryCsvHeader.join(',') + '\r\n');
  });
}
