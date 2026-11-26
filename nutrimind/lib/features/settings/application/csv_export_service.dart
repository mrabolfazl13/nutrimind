import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../core/database/repositories/diary_repository.dart';
import '../../meals/meal_types.dart';

/// One flat diary row ready for CSV output. Kept separate from the Drift rows
/// so formatting can be tested without a database.
class DiaryCsvRow {
  const DiaryCsvRow({
    required this.date,
    required this.meal,
    required this.food,
    required this.grams,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.note,
  });

  final String date;
  final String meal;
  final String food;
  final double grams;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final String note;
}

const List<String> diaryCsvHeader = <String>[
  'تاریخ',
  'وعده',
  'غذا',
  'گرم',
  'کالری',
  'پروتئین',
  'کربوهیدرات',
  'چربی',
  'فیبر',
  'یادداشت',
];

/// Quotes a field only when it contains a comma, quote or newline, doubling
/// embedded quotes per RFC 4180.
String csvEscape(String value) {
  if (!value.contains(RegExp(r'[,"\r\n]'))) return value;
  return '"' + value.replaceAll('"', '""') + '"';
}

String _number(double value) {
  final text = value.toStringAsFixed(1);
  return text.endsWith('.0')
      ? text.substring(0, text.length - 2)
      : text;
}

/// Builds a UTF-8 BOM CSV with CRLF line endings so Excel opens Persian text
/// correctly. Numbers stay in Latin digits for spreadsheet compatibility.
String buildDiaryCsv(List<DiaryCsvRow> rows) {
  final buffer = StringBuffer('\uFEFF');
  buffer.write(diaryCsvHeader.map(csvEscape).join(','));
  buffer.write('\r\n');
  for (final row in rows) {
    buffer
      ..write(<String>[
        csvEscape(row.date),
        csvEscape(row.meal),
        csvEscape(row.food),
        _number(row.grams),
        _number(row.calories),
        _number(row.proteinG),
        _number(row.carbsG),
        _number(row.fatG),
        _number(row.fiberG),
        csvEscape(row.note),
      ].join(','))
      ..write('\r\n');
  }
  return buffer.toString();
}

class CsvExportService {
  CsvExportService(this._diary);

  final DiaryRepository _diary;

  Future<File> exportDiary() async {
    final entries = await _diary.allEntries();
    final rows = entries.map((DiaryEntry entry) {
      final food = entry.food;
      final grams = entry.entry.grams;
      final factor = grams / 100;
      return DiaryCsvRow(
        date: entry.entry.logDate,
        meal: MealType.fromCode(entry.entry.mealTypeCode).label,
        food: food.nameFa,
        grams: grams,
        calories: food.caloriesPer100g * factor,
        proteinG: food.proteinPer100g * factor,
        carbsG: food.carbsPer100g * factor,
        fatG: food.fatPer100g * factor,
        fiberG: food.fiberPer100g * factor,
        note: entry.entry.note,
      );
    }).toList();

    final directory = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final file = File(
      directory.path +
          Platform.pathSeparator +
          'nutrimind-diary-' +
          stamp +
          '.csv',
    );
    await file.writeAsString(
      buildDiaryCsv(rows),
      encoding: utf8,
      flush: true,
    );
    return file;
  }
}
