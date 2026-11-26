import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../app_database.dart';
import '../../utils/persian_text.dart';

/// Inserts the bundled reference food data on first launch.
///
/// Seeding is idempotent and upgrade-safe: a stored seed version lower than
/// the bundled one inserts only the missing foods (matched by Persian name)
/// and their missing portions, so existing user data is preserved. Inserts
/// are batched because the seed ships thousands of foods and portions.
class SeedLoader {
  SeedLoader(this._db);

  final AppDatabase _db;
  static const String _seedKey = 'seed_version';
  static const int seedVersion = 4;
  static const int _batchSize = 800;

  Future<void> ensureSeeded() async {
    final stored = await _readStoredVersion();
    if (stored >= seedVersion) return;

    final raw = await rootBundle.loadString('assets/seed_data/foods.json');
    final decoded = json.decode(raw) as Map<String, dynamic>;
    final foods = (decoded['foods'] as List<dynamic>).cast<Map<String, dynamic>>();

    final existing = await _db.select(_db.foods).get();
    final idsByName = <String, int>{
      for (final row in existing) row.nameFa: row.id,
    };

    await _db.transaction(() async {
      final newFoods = <FoodsCompanion>[];
      for (final food in foods) {
        final nameFa = food['nameFa'] as String;
        if (idsByName.containsKey(nameFa)) continue;
        final nameEn = food['nameEn'] as String?;
        newFoods.add(
          FoodsCompanion.insert(
            nameFa: nameFa,
            nameEn: Value(nameEn),
            category: food['category'] as String,
            caloriesPer100g: (food['calories'] as num).toDouble(),
            proteinPer100g: Value((food['protein'] as num).toDouble()),
            carbsPer100g: Value((food['carbs'] as num).toDouble()),
            fatPer100g: Value((food['fat'] as num).toDouble()),
            fiberPer100g: Value((food['fiber'] as num).toDouble()),
            sugarPer100g: Value((food['sugar'] as num?)?.toDouble()),
            sodiumPer100gMg: Value((food['sodium'] as num?)?.toDouble()),
            defaultPortionGrams:
                Value((food['portionGrams'] as num).toDouble()),
            sourceNote: Value(food['source'] as String),
            confidence: Value((food['confidence'] as num).toInt()),
            verified: Value(food['verified'] as bool),
            searchKey: Value(buildSearchKey(nameFa + ' ' + (nameEn ?? ''))),
          ),
        );
      }
      for (var start = 0; start < newFoods.length; start += _batchSize) {
        final chunk = newFoods.sublist(
          start,
          (start + _batchSize).clamp(0, newFoods.length),
        );
        await _db.batch((batch) {
          batch.insertAll(_db.foods, chunk);
        });
      }

      if (newFoods.isNotEmpty) {
        final all = await _db.select(_db.foods).get();
        idsByName
          ..clear()
          ..addAll({for (final row in all) row.nameFa: row.id});
      }

      final storedPortions = await _db.select(_db.foodPortions).get();
      final labelsByFood = <int, Set<String>>{};
      final defaultByFood = <int, bool>{};
      for (final portion in storedPortions) {
        labelsByFood.putIfAbsent(portion.foodId, () => <String>{}).add(portion.label);
        if (portion.isDefault) defaultByFood[portion.foodId] = true;
      }

      final newPortions = <FoodPortionsCompanion>[];
      for (final food in foods) {
        final foodId = idsByName[food['nameFa'] as String];
        if (foodId == null) continue;
        final labels = labelsByFood.putIfAbsent(foodId, () => <String>{});
        var hasDefault = defaultByFood[foodId] ?? false;
        final defaultLabel = food['portionLabel'] as String?;
        final defaultGrams = (food['portionGrams'] as num).toDouble();
        final declared = (food['portions'] as List<dynamic>?)
                ?.cast<Map<String, dynamic>>() ??
            const <Map<String, dynamic>>[];
        final portions = declared.isEmpty
            ? <Map<String, dynamic>>[
                <String, dynamic>{
                  'label': defaultLabel ?? 'یک پیمانه',
                  'grams': defaultGrams,
                },
              ]
            : declared;
        for (final portion in portions) {
          final label = portion['label'] as String;
          if (labels.contains(label)) continue;
          final isDefault = !hasDefault && label == defaultLabel;
          newPortions.add(
            FoodPortionsCompanion.insert(
              foodId: foodId,
              label: label,
              grams: (portion['grams'] as num).toDouble(),
              isDefault: Value(isDefault),
            ),
          );
          labels.add(label);
          hasDefault = hasDefault || isDefault;
        }
      }
      for (var start = 0; start < newPortions.length; start += _batchSize) {
        final chunk = newPortions.sublist(
          start,
          (start + _batchSize).clamp(0, newPortions.length),
        );
        await _db.batch((batch) {
          batch.insertAll(_db.foodPortions, chunk);
        });
      }
    });

    await _db.into(_db.appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(
        key: _seedKey,
        value: seedVersion.toString(),
      ),
    );
  }

  Future<int> _readStoredVersion() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(_seedKey)))
        .getSingleOrNull();
    return int.tryParse(row?.value ?? '0') ?? 0;
  }
}
