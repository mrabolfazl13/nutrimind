import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/nutrition/units.dart';

void main() {
  const converter = UnitConverter();

  group('mass units', () {
    test('grams pass through unchanged', () {
      expect(
        converter.toGrams(amount: 120, unit: PortionUnit.gram).grams,
        120,
      );
    });

    test('kilograms are converted to grams', () {
      expect(
        converter.toGrams(amount: 1.5, unit: PortionUnit.kilogram).grams,
        1500,
      );
    });

    test('invalid amounts throw', () {
      expect(
        () => converter.toGrams(amount: 0, unit: PortionUnit.gram),
        throwsA(isA<UnitConversionException>()),
      );
      expect(
        () => converter.toGrams(amount: -5, unit: PortionUnit.gram),
        throwsA(isA<UnitConversionException>()),
      );
    });
  });

  group('volume units', () {
    test('millilitres without density are rejected', () {
      expect(
        () => converter.toGrams(amount: 200, unit: PortionUnit.milliliter),
        throwsA(isA<UnitConversionException>()),
      );
      expect(
        converter.tryGrams(amount: 200, unit: PortionUnit.milliliter),
        isNull,
      );
    });

    test('millilitres use the provided density', () {
      final result = converter.toGrams(
        amount: 200,
        unit: PortionUnit.milliliter,
        densityGPerMl: 1.03,
      );
      expect(result.grams, closeTo(206, 0.001));
    });

    test('cup without a weighed portion is rejected', () {
      expect(
        () => converter.toGrams(amount: 1, unit: PortionUnit.cup),
        throwsA(isA<UnitConversionException>()),
      );
    });
  });

  group('household units', () {
    test('piece uses the food specific weight', () {
      final result = converter.toGrams(
        amount: 2,
        unit: PortionUnit.piece,
        portion: const PortionOption(
          id: 'egg',
          label: 'عدد تخم‌مرغ',
          grams: 50,
          unit: PortionUnit.piece,
        ),
      );
      expect(result.grams, 100);
    });

    test('tablespoon uses the food specific weight', () {
      final result = converter.toGrams(
        amount: 3,
        unit: PortionUnit.tablespoon,
        portion: const PortionOption(
          id: 'oil-tbsp',
          label: 'قاشق غذاخوری روغن',
          grams: 13.5,
          unit: PortionUnit.tablespoon,
        ),
      );
      expect(result.grams, closeTo(40.5, 0.001));
    });

    test('palm without a weighed portion is rejected', () {
      expect(
        converter.tryGrams(amount: 1, unit: PortionUnit.palm),
        isNull,
      );
    });
  });
}
