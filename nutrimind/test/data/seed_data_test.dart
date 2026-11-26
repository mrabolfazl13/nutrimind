import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Map<String, dynamic> seed;
  late List<Map<String, dynamic>> foods;

  setUpAll(() {
    final file = File('assets/seed_data/foods.json');
    expect(file.existsSync(), isTrue, reason: 'seed file must exist');
    seed = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    foods = (seed['foods'] as List<dynamic>).cast<Map<String, dynamic>>();
  });

  test('seed file declares a version and a list of foods', () {
    expect(seed['version'], isA<int>());
    expect(foods, isNotEmpty);
  });

  test('every record has the required nutrition fields', () {
    const required = <String>[
      'nameFa',
      'category',
      'calories',
      'protein',
      'carbs',
      'fat',
      'fiber',
      'portionGrams',
      'source',
      'confidence',
    ];
    for (final food in foods) {
      for (final key in required) {
        expect(
          food.containsKey(key),
          isTrue,
          reason: 'missing ' + key + ' in ' + (food['nameFa']?.toString() ?? '?'),
        );
      }
      expect(food['nameFa'], isA<String>());
      expect((food['nameFa'] as String).trim(), isNotEmpty);
    }
  });

  test('values are physically plausible per 100 g', () {
    for (final food in foods) {
      final name = food['nameFa'] as String;
      double n(String key) => (food[key] as num).toDouble();
      expect(n('calories'), inInclusiveRange(0, 900), reason: name);
      expect(n('protein'), inInclusiveRange(0, 100), reason: name);
      expect(n('carbs'), inInclusiveRange(0, 100), reason: name);
      expect(n('fat'), inInclusiveRange(0, 100), reason: name);
      expect(n('fiber'), inInclusiveRange(0, 100), reason: name);
      // Fibre is reported inside carbohydrate on some labels, so it is
      // excluded from this cross-check to avoid rejecting spices.
      final sum = n('protein') + n('carbs') + n('fat');
      expect(sum, lessThanOrEqualTo(110), reason: name + ' macro sum');
      expect(n('portionGrams'), inInclusiveRange(1, 1000), reason: name);
      final confidence = food['confidence'] as int;
      expect(confidence, inInclusiveRange(0, 100), reason: name);
      expect((food['source'] as String).trim(), isNotEmpty, reason: name);
    }
  });

  test('energy roughly agrees with the macronutrient content', () {
    // USDA values include fibre and rounding; 25% tolerance catches typos
    // (e.g. a missing digit) without rejecting legitimate whole foods.
    for (final food in foods) {
      final name = food['nameFa'] as String;
      final kcal = (food['calories'] as num).toDouble();
      final protein = (food['protein'] as num).toDouble();
      final carbs = (food['carbs'] as num).toDouble();
      final fat = (food['fat'] as num).toDouble();
      final fiber = (food['fiber'] as num).toDouble();
      final fromMacros = protein * 4 + carbs * 4 + fat * 9;
      // Low-energy plant foods (lime, herbs, leafy greens) contain organic
      // acids and fibre that the 4/4/9 estimate cannot capture; skip them.
      if (kcal < 60 || fiber > 8) continue;
      final ratio = fromMacros / kcal;
      expect(
        ratio,
        inInclusiveRange(0.7, 1.35),
        reason: name + ' energy ' + kcal.toString() + ' vs macros ' +
            fromMacros.toStringAsFixed(0),
      );
    }
  });

  test('names are unique and searchable', () {
    final names = foods.map((f) => f['nameFa'] as String).toList();
    expect(names.toSet().length, names.length, reason: 'duplicate names');
    for (final food in foods) {
      final name = food['nameFa'] as String;
      expect(RegExp(r'[\u0600-\u06FF]').hasMatch(name), isTrue, reason: name);
    }
  });

  test('every food declares household portions with one default', () {
    for (final food in foods) {
      final name = food['nameFa'] as String;
      final portions = (food['portions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(portions, isNotEmpty, reason: name);
      final labels = <String>{};
      for (final portion in portions) {
        final label = portion['label'] as String;
        expect(label.trim(), isNotEmpty, reason: name);
        expect(labels.add(label), isTrue, reason: name + ': ' + label);
        final grams = (portion['grams'] as num).toDouble();
        expect(grams, inInclusiveRange(1, 1000), reason: name + ': ' + label);
      }
      expect(
        portions.any((p) =>
            p['label'] == food['portionLabel'] &&
            (p['grams'] as num).toDouble() ==
                (food['portionGrams'] as num).toDouble()),
        isTrue,
        reason: name + ' default portion must be listed',
      );
    }
  });

  test('seed is broad enough for everyday logging', () {
    expect(foods.length, greaterThanOrEqualTo(450));
    final portionCount = foods.fold<int>(
      0,
      (sum, f) => sum + (f['portions'] as List<dynamic>).length,
    );
    expect(portionCount, greaterThanOrEqualTo(1000));
    final byCategory = <String, int>{};
    for (final food in foods) {
      final category = food['category'] as String;
      byCategory[category] = (byCategory[category] ?? 0) + 1;
    }
    for (final entry in byCategory.entries) {
      expect(entry.value, greaterThanOrEqualTo(15), reason: entry.key);
    }
    expect(byCategory.length, greaterThanOrEqualTo(15));
  });

  test('seed covers the main Iranian food categories', () {
    final categories = foods.map((f) => f['category'] as String).toSet();
    for (final expected in <String>[
      'rice',
      'bread',
      'iranian_dish',
      'dairy',
      'fruit',
      'vegetable',
      'legume',
      'meat',
    ]) {
      expect(categories, contains(expected));
    }
  });
}