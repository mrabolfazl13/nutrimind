import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/database/app_database.dart';
import 'package:nutrimind/core/database/seed/seed_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int expectedFoods;
  late int expectedPortions;

  setUpAll(() {
    final seed = jsonDecode(
      File('assets/seed_data/foods.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final foods = (seed['foods'] as List<dynamic>).cast<Map<String, dynamic>>();
    expectedFoods = foods.length;
    expectedPortions = foods.fold<int>(
      0,
      (sum, food) => sum + (food['portions'] as List<dynamic>).length,
    );
  });

  test('first launch seeds every food with its portions', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await SeedLoader(db).ensureSeeded();

    final foods = await db.select(db.foods).get();
    final portions = await db.select(db.foodPortions).get();
    expect(foods, hasLength(expectedFoods));
    expect(portions, hasLength(expectedPortions));

    final byFood = <int, List<FoodPortion>>{};
    for (final portion in portions) {
      byFood.putIfAbsent(portion.foodId, () => <FoodPortion>[]).add(portion);
    }
    for (final food in foods) {
      final own = byFood[food.id] ?? const <FoodPortion>[];
      expect(own, isNotEmpty, reason: food.nameFa);
      expect(
        own.where((p) => p.isDefault).length,
        1,
        reason: food.nameFa + ' default portions',
      );
    }
  });

  test('re-running the seeder changes nothing', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await SeedLoader(db).ensureSeeded();
    final foodsBefore = await db.select(db.foods).get();
    final portionsBefore = await db.select(db.foodPortions).get();

    await SeedLoader(db).ensureSeeded();

    expect(await db.select(db.foods).get(), hasLength(foodsBefore.length));
    expect(
      await db.select(db.foodPortions).get(),
      hasLength(portionsBefore.length),
    );
  });

  test('upgrading a v1 database adds missing foods without duplicates', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final appleId = await db.into(db.foods).insert(
      FoodsCompanion.insert(
        nameFa: 'سیب',
        category: 'fruit',
        caloriesPer100g: 52,
        searchKey: const Value('سیب'),
      ),
    );
    await db.into(db.appSettings).insert(
      AppSettingsCompanion.insert(key: 'seed_version', value: '1'),
    );

    await SeedLoader(db).ensureSeeded();

    final foods = await db.select(db.foods).get();
    expect(foods, hasLength(expectedFoods));
    expect(
      foods.where((f) => f.nameFa == 'سیب').length,
      1,
      reason: 'the existing food is reused by name',
    );
    final applePortions = await (db.select(db.foodPortions)
          ..where((t) => t.foodId.equals(appleId)))
        .get();
    expect(applePortions, isNotEmpty);
    expect(await db.select(db.foodPortions).get(), hasLength(expectedPortions));
  });
}
