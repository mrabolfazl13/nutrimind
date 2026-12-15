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
///
/// Portions come from two sources and both are kept:
///   * `foods.json` -> the curated default portion per food,
///   * `portions.json` -> the food's own full unit table ("لیوان", "عدد",
///     "قاشق غذاخوری"…), so a food is never only loggable in grams.
class SeedLoader {
  SeedLoader(this._db);

  final AppDatabase _db;
  static const String _seedKey = 'seed_version';
  static const int seedVersion = 5;
  static const int _batchSize = 800;

  /// `nameFa -> household measures` normalised by `tool/build_portions.py`.
  ///
  /// Returns labels and weights only: `kind` is derived from the label by
  /// [PortionKind.fromLabel], so the bundled file stays compact and there is
  /// exactly one classifier in the app.
  static Future<Map<String, List<({String label, double grams})>>>
      loadMeasuredPortions() async {
    final raw = await rootBundle.loadString('assets/seed_data/portions.json');
    final decoded = json.decode(raw) as Map<String, dynamic>;
    final table = decoded['portions'] as Map<String, dynamic>;
    return <String, List<({String label, double grams})>>{
      for (final MapEntry<String, dynamic> entry in table.entries)
        entry.key: <({String label, double grams})>[
          for (final dynamic item in entry.value as List<dynamic>)
            (
              label: (item as Map<String, dynamic>)['label'] as String,
              grams: (item['grams'] as num).toDouble(),
            ),
        ],
    };
  }

  Future<void> ensureSeeded() async {
    final stored = await _readStoredVersion();
    if (stored >= seedVersion) return;

    final raw = await rootBundle.loadString('assets/seed_data/foods.json');
    final decoded = json.decode(raw) as Map<String, dynamic>;
    final foods = (decoded['foods'] as List<dynamic>).cast<Map<String, dynamic>>();
    final measured = await loadMeasuredPortions();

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
        final curated = declared.isEmpty
            ? <Map<String, dynamic>>[
                <String, dynamic>{
                  'label': defaultLabel ?? 'یک پیمانه',
                  'grams': defaultGrams,
                },
              ]
            : declared;

        // The curated default goes in first so it is the one flagged
        // `is_default`; the food's own unit table fills in everything else.
        final candidates = <({String label, double grams, bool curated})>[
          for (final portion in curated)
            (
              label: portion['label'] as String,
              grams: (portion['grams'] as num).toDouble(),
              curated: true,
            ),
          for (final unit
              in measured[food['nameFa'] as String] ?? const <({String label, double grams})>[])
            (label: unit.label, grams: unit.grams, curated: false),
        ];

        for (final candidate in candidates) {
          final label = candidate.label;
          if (labels.contains(label)) continue;
          final isDefault =
              !hasDefault && candidate.curated && label == defaultLabel;
          newPortions.add(
            FoodPortionsCompanion.insert(
              foodId: foodId,
              label: label,
              grams: candidate.grams,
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
