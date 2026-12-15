import 'package:drift/drift.dart';

import '../app_database.dart';
import '../../utils/persian_text.dart';

class CustomFoodDraft {
  const CustomFoodDraft({
    required this.nameFa,
    this.nameEn,
    required this.category,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    this.fiberPer100g = 0,
    this.sugarPer100g,
    this.sodiumPer100gMg,
    this.defaultPortionGrams = 100,
    this.portionLabel = 'یک واحد',
    this.barcode,
  });

  final String nameFa;
  final String? nameEn;
  final String category;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final double fiberPer100g;
  final double? sugarPer100g;
  final double? sodiumPer100gMg;
  final double defaultPortionGrams;
  final String portionLabel;
  final String? barcode;
}

class FoodRepository {
  FoodRepository(this._db);

  final AppDatabase _db;

  Future<List<Food>> search({
    String query = '',
    String? category,
    bool favoritesOnly = false,
    int limit = 40,
    int offset = 0,
  }) async {
    final normalized = buildSearchKey(query);
    final pattern = normalized.isEmpty ? '%' : '%' + normalized + '%';
    final sql = StringBuffer('SELECT * FROM foods WHERE 1 = 1');
    final variables = <Variable<Object>>[];
    if (normalized.isNotEmpty) {
      sql.write(' AND search_key LIKE ?');
      variables.add(Variable<String>(pattern));
    }
    if (category != null) {
      sql.write(' AND category = ?');
      variables.add(Variable<String>(category));
    }
    if (favoritesOnly) {
      sql.write(' AND is_favorite = 1');
    }
    sql.write(' ORDER BY is_favorite DESC, name_fa ASC LIMIT ? OFFSET ?');
    variables.add(Variable<int>(limit));
    variables.add(Variable<int>(offset));

    final rows = await _db.customSelect(
      sql.toString(),
      variables: variables,
      readsFrom: <ResultSetImplementation<dynamic, dynamic>>{_db.foods},
    ).get();
    return rows.map((QueryRow row) => _db.foods.map(row.data)).toList();
  }

  Future<List<Food>> favorites({int limit = 40}) =>
      search(favoritesOnly: true, limit: limit);

  Future<Food?> byId(int id) async {
    return (_db.select(_db.foods)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<Food?> byBarcode(String barcode) async {
    return (_db.select(_db.foods)..where((t) => t.barcode.equals(barcode)))
        .getSingleOrNull();
  }

  Future<List<FoodPortion>> portionsOf(int foodId) {
    return (_db.select(_db.foodPortions)
          ..where((t) => t.foodId.equals(foodId))
          ..orderBy(<OrderClauseGenerator<$FoodPortionsTable>>[
            (t) => OrderingTerm.desc(t.isDefault),
          ]))
        .get();
  }

  /// Portions for many foods in one round trip, grouped by food id.
  ///
  /// The diary renders a whole day at once, so resolving measures per row would
  /// mean dozens of queries for a screen the user scrolls.
  Future<Map<int, List<FoodPortion>>> portionsForFoods(
    Iterable<int> foodIds,
  ) async {
    final ids = foodIds.toSet().toList();
    if (ids.isEmpty) return const <int, List<FoodPortion>>{};
    final rows = await (_db.select(_db.foodPortions)
          ..where((t) => t.foodId.isIn(ids))
          ..orderBy(<OrderClauseGenerator<$FoodPortionsTable>>[
            (t) => OrderingTerm.desc(t.isDefault),
          ]))
        .get();
    final grouped = <int, List<FoodPortion>>{};
    for (final row in rows) {
      grouped.putIfAbsent(row.foodId, () => <FoodPortion>[]).add(row);
    }
    return grouped;
  }

  Future<List<Food>> recentFoods({int limit = 10}) async {
    final rows = await _db.customSelect(
      'SELECT f.* FROM foods f '
      'JOIN meal_entries m ON m.food_id = f.id '
      'GROUP BY f.id ORDER BY MAX(m.created_at) DESC LIMIT ?',
      variables: <Variable<Object>>[Variable<int>(limit)],
      readsFrom: <ResultSetImplementation<dynamic, dynamic>>{
        _db.foods,
        _db.mealEntries,
      },
    ).get();
    return rows.map((QueryRow row) => _db.foods.map(row.data)).toList();
  }

  Future<void> toggleFavorite(int foodId) async {
    final food = await byId(foodId);
    if (food == null) return;
    await (_db.update(_db.foods)..where((t) => t.id.equals(foodId)))
        .write(FoodsCompanion(
      isFavorite: Value(!food.isFavorite),
      updatedAt: Value(DateTime.now()),
    ));
  }

  Future<int> createCustomFood(CustomFoodDraft draft) async {
    final id = await _db.into(_db.foods).insert(
      FoodsCompanion.insert(
        nameFa: draft.nameFa,
        nameEn: Value(draft.nameEn),
        category: draft.category,
        barcode: Value(draft.barcode),
        caloriesPer100g: draft.caloriesPer100g,
        proteinPer100g: Value(draft.proteinPer100g),
        carbsPer100g: Value(draft.carbsPer100g),
        fatPer100g: Value(draft.fatPer100g),
        fiberPer100g: Value(draft.fiberPer100g),
        sugarPer100g: Value(draft.sugarPer100g),
        sodiumPer100gMg: Value(draft.sodiumPer100gMg),
        defaultPortionGrams: Value(draft.defaultPortionGrams),
        sourceNote: const Value('user'),
        confidence: const Value(100),
        isCustom: const Value(true),
        searchKey: Value(
          buildSearchKey(draft.nameFa + ' ' + (draft.nameEn ?? '')),
        ),
      ),
    );
    await _db.into(_db.foodPortions).insert(
      FoodPortionsCompanion.insert(
        foodId: id,
        label: draft.portionLabel,
        grams: draft.defaultPortionGrams,
        isDefault: const Value(true),
      ),
    );
    return id;
  }

  /// Deletes a food. Foreign keys cascade to portions and diary entries.
  Future<void> deleteFood(int foodId) async {
    await (_db.delete(_db.foods)..where((t) => t.id.equals(foodId))).go();
  }

  Future<int> count() async {
    final row = await _db.customSelect('SELECT COUNT(*) AS c FROM foods').getSingle();
    return row.data['c'] as int? ?? 0;
  }

  Future<Map<String, int>> countByCategory() async {
    final rows = await _db.customSelect(
      'SELECT category, COUNT(*) AS c FROM foods GROUP BY category',
    ).get();
    return <String, int>{
      for (final QueryRow row in rows)
        row.data['category'] as String: row.data['c'] as int? ?? 0,
    };
  }

  Future<Food> save(FoodsCompanion companion) async {
    final id = await _db.into(_db.foods).insert(companion);
    return (await byId(id))!;
  }
}
