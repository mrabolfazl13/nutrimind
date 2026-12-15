import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/database/app_database.dart';
import 'package:nutrimind/core/database/seed/seed_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int expectedFoods;
  late int curatedPortions;
  late Map<String, List<dynamic>> measured;

  setUpAll(() {
    final seed = jsonDecode(
      File('assets/seed_data/foods.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final foods = (seed['foods'] as List<dynamic>).cast<Map<String, dynamic>>();
    expectedFoods = foods.length;
    curatedPortions = foods.fold<int>(
      0,
      (sum, food) => sum + (food['portions'] as List<dynamic>).length,
    );

    final units = jsonDecode(
      File('assets/seed_data/portions.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    measured = (units['portions'] as Map<String, dynamic>)
        .map((key, value) => MapEntry(key, value as List<dynamic>));
  });

  test('first launch seeds every food with its portions', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await SeedLoader(db).ensureSeeded();

    final foods = await db.select(db.foods).get();
    final portions = await db.select(db.foodPortions).get();
    expect(foods, hasLength(expectedFoods));

    // Every food keeps at least its curated portions, and the unit table adds
    // the household measures on top of them.
    expect(portions.length, greaterThanOrEqualTo(curatedPortions));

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

  test('foods carry their own household measures, not only grams', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await SeedLoader(db).ensureSeeded();

    final rice = await (db.select(db.foods)
          ..where((t) => t.nameFa.equals('برنج سفید پخته')))
        .getSingleOrNull();
    expect(rice, isNotNull);
    final ricePortions = await (db.select(db.foodPortions)
          ..where((t) => t.foodId.equals(rice!.id)))
        .get();
    // "یک پیمانه" (curated) plus whatever the unit table knows about rice.
    expect(ricePortions.length, greaterThan(1));
    expect(
      ricePortions.any((FoodPortion p) => p.label.contains('پیمانه')),
      isTrue,
    );

    // A food only listed in the unit table still lands with real measures.
    final bread = await (db.select(db.foods)
          ..where((t) => t.nameFa.equals('نان سنگک')))
        .getSingleOrNull();
    if (bread != null) {
      final breadPortions = await (db.select(db.foodPortions)
            ..where((t) => t.foodId.equals(bread.id)))
          .get();
      expect(breadPortions, isNotEmpty);
      expect(
        breadPortions.any((FoodPortion p) => p.grams > 1 && p.grams < 200),
        isTrue,
        reason: 'a palm of bread is a real weighed portion',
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
    expect(measured.containsKey('سیب'), isTrue);
  });
}
