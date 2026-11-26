import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../app_database.dart';
import '../../utils/persian_text.dart';

/// Inserts the curated reference food data on first launch.
///
/// Seeding is idempotent: it only runs when the foods table is empty and the
/// stored seed version is lower than the bundled one.
class SeedLoader {
  SeedLoader(this._db);

  final AppDatabase _db;
  static const String _seedKey = 'seed_version';
  static const int seedVersion = 1;

  Future<void> ensureSeeded() async {
    final existing = await _db.customSelect('SELECT COUNT(*) AS c FROM foods')
        .getSingle();
    final count = existing.data['c'] as int? ?? 0;
    final stored = await _readStoredVersion();
    if (count > 0 && stored >= seedVersion) return;

    final raw = await rootBundle.loadString('assets/seed_data/foods.json');
    final decoded = json.decode(raw) as Map<String, dynamic>;
    final foods = (decoded['foods'] as List<dynamic>).cast<Map<String, dynamic>>();

    await _db.transaction(() async {
      for (final food in foods) {
        final nameFa = food['nameFa'] as String;
        final nameEn = food['nameEn'] as String?;
        await _db.into(_db.foods).insert(
          FoodsCompanion.insert(
            nameFa: nameFa,
            nameEn: Value(nameEn),
            category: food['category'] as String,
            caloriesPer100g: (food['calories'] as num).toDouble(),
            proteinPer100g:
                Value((food['protein'] as num).toDouble()),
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
