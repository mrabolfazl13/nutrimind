import 'package:drift/drift.dart';

import '../../nutrition/nutrients.dart';
import '../../utils/dates.dart';
import '../app_database.dart';

class DiaryEntry {
  const DiaryEntry({required this.entry, required this.food});

  final MealEntry entry;
  final Food food;

  Nutrients get nutrients => Nutrients(
        calories: food.caloriesPer100g,
        proteinG: food.proteinPer100g,
        carbsG: food.carbsPer100g,
        fatG: food.fatPer100g,
        fiberG: food.fiberPer100g,
        sugarG: food.sugarPer100g ?? 0,
        sodiumMg: food.sodiumPer100gMg ?? 0,
      ).forGrams(entry.grams);
}

class DiaryRepository {
  DiaryRepository(this._db);

  final AppDatabase _db;

  Stream<List<DiaryEntry>> watchDay(DateTime day) {
    final key = dateKey(day);
    final query = _db.select(_db.mealEntries).join(<Join<HasResultSet, dynamic>>[
      innerJoin(_db.foods, _db.foods.id.equalsExp(_db.mealEntries.foodId)),
    ])..where(_db.mealEntries.logDate.equals(key));
    return query.watch().map((List<TypedResult> rows) {
      return rows.map((TypedResult row) {
        return DiaryEntry(
          entry: row.readTable(_db.mealEntries),
          food: row.readTable(_db.foods),
        );
      }).toList();
    });
  }

  /// Every entry, oldest first, used by the CSV export.
  Future<List<DiaryEntry>> allEntries({int limit = 5000}) async {
    final query = _db.select(_db.mealEntries).join(<Join<HasResultSet, dynamic>>[
      innerJoin(_db.foods, _db.foods.id.equalsExp(_db.mealEntries.foodId)),
    ])
      ..orderBy(<OrderingTerm>[
        OrderingTerm.asc(_db.mealEntries.logDate),
        OrderingTerm.asc(_db.mealEntries.id),
      ])
      ..limit(limit);
    final rows = await query.get();
    return rows
        .map((TypedResult row) => DiaryEntry(
              entry: row.readTable(_db.mealEntries),
              food: row.readTable(_db.foods),
            ))
        .toList();
  }

  Future<List<DiaryEntry>> entriesFor(DateTime day) async {
    final key = dateKey(day);
    final query = _db.select(_db.mealEntries).join(<Join<HasResultSet, dynamic>>[
      innerJoin(_db.foods, _db.foods.id.equalsExp(_db.mealEntries.foodId)),
    ])..where(_db.mealEntries.logDate.equals(key));
    final rows = await query.get();
    return rows
        .map((TypedResult row) => DiaryEntry(
              entry: row.readTable(_db.mealEntries),
              food: row.readTable(_db.foods),
            ))
        .toList();
  }

  Stream<Nutrients> watchTotals(DateTime day) {
    return watchDay(day).map((List<DiaryEntry> entries) {
      return entries.fold<Nutrients>(
        Nutrients.zero,
        (Nutrients sum, DiaryEntry entry) => sum + entry.nutrients,
      );
    });
  }

  Future<int> addEntry({
    required DateTime day,
    required String mealTypeCode,
    required int foodId,
    required double grams,
    String note = '',
  }) {
    return _db.into(_db.mealEntries).insert(
      MealEntriesCompanion.insert(
        logDate: dateKey(day),
        mealTypeCode: mealTypeCode,
        foodId: foodId,
        grams: grams,
        note: Value(note),
      ),
    );
  }

  Future<void> updateGrams(int entryId, double grams) async {
    await (_db.update(_db.mealEntries)..where((t) => t.id.equals(entryId)))
        .write(MealEntriesCompanion(
      grams: Value(grams),
      updatedAt: Value(DateTime.now()),
    ));
  }

  Future<void> moveToMeal(int entryId, String mealTypeCode) async {
    await (_db.update(_db.mealEntries)..where((t) => t.id.equals(entryId)))
        .write(MealEntriesCompanion(
      mealTypeCode: Value(mealTypeCode),
      updatedAt: Value(DateTime.now()),
    ));
  }

  Future<void> deleteEntry(int entryId) async {
    await (_db.delete(_db.mealEntries)..where((t) => t.id.equals(entryId)))
        .go();
  }

  Future<void> deleteDay(DateTime day) async {
    await (_db.delete(_db.mealEntries)
          ..where((t) => t.logDate.equals(dateKey(day))))
        .go();
  }

  /// Days that have at least one entry, newest first.
  Future<List<DateTime>> loggedDays({int limit = 90}) async {
    final rows = await _db.customSelect(
      'SELECT log_date FROM meal_entries GROUP BY log_date ORDER BY log_date DESC LIMIT ?',
      variables: <Variable<Object>>[Variable<int>(limit)],
    ).get();
    return rows
        .map((QueryRow row) => parseDateKey(row.data['log_date'] as String))
        .toList();
  }

  Future<Map<String, int>> entryCountByFood({int limit = 10}) async {
    final rows = await _db.customSelect(
      'SELECT food_id, COUNT(*) AS c FROM meal_entries GROUP BY food_id ORDER BY c DESC LIMIT ?',
      variables: <Variable<Object>>[Variable<int>(limit)],
    ).get();
    return <String, int>{
      for (final QueryRow row in rows)
        (row.data['food_id'] as int).toString(): row.data['c'] as int? ?? 0,
    };
  }

  /// Raw per-day totals used by reports (SQL aggregation, no food loading).
  Future<List<({String date, double calories, double protein, double fiber})>>
      dailyTotalsBetween(DateTime from, DateTime to) async {
    final rows = await _db.customSelect(
      'SELECT m.log_date AS d, '
      'SUM(f.calories_per100g * m.grams / 100.0) AS kcal, '
      'SUM(f.protein_per100g * m.grams / 100.0) AS protein, '
      'SUM(f.fiber_per100g * m.grams / 100.0) AS fiber '
      'FROM meal_entries m JOIN foods f ON f.id = m.food_id '
      'WHERE m.log_date >= ? AND m.log_date <= ? GROUP BY m.log_date ORDER BY m.log_date',
      variables: <Variable<Object>>[
        Variable<String>(dateKey(from)),
        Variable<String>(dateKey(to)),
      ],
    ).get();
    return rows.map((QueryRow row) {
      return (
        date: row.data['d'] as String,
        calories: (row.data['kcal'] as num?)?.toDouble() ?? 0,
        protein: (row.data['protein'] as num?)?.toDouble() ?? 0,
        fiber: (row.data['fiber'] as num?)?.toDouble() ?? 0,
      );
    }).toList();
  }
}
