import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/nutrition/portions.dart';

void main() {
  group('kind classification', () {
    test('recognises the units present in the seed data', () {
      expect(PortionKind.fromLabel('لیوان'), PortionKind.cup);
      expect(PortionKind.fromLabel('استکان'), PortionKind.cup);
      expect(PortionKind.fromLabel('قاشق غذاخوری'), PortionKind.spoon);
      expect(PortionKind.fromLabel('قاشق چای‌خوری'), PortionKind.teaspoon);
      expect(PortionKind.fromLabel('عدد'), PortionKind.piece);
      expect(PortionKind.fromLabel('کف دست'), PortionKind.piece);
      expect(PortionKind.fromLabel('کفگیر'), PortionKind.serving);
      expect(PortionKind.fromLabel('بشقاب'), PortionKind.serving);
    });

    test('unknown labels fall back to other rather than guessing', () {
      expect(PortionKind.fromLabel('سیخ کباب مخصوص'), PortionKind.piece);
      expect(PortionKind.fromLabel('چیزی نامعلوم'), PortionKind.other);
    });
  });

  group('resolvePortions', () {
    test('returns nothing when the food has no measured unit', () {
      expect(resolvePortions(const []), isEmpty);
    });

    test('keeps the curated default when one is stored', () {
      final measures = resolvePortions(<({String label, double grams, bool isDefault})>[
        (label: 'یک پیمانه', grams: 150, isDefault: true),
        (label: 'کفگیر', grams: 120, isDefault: false),
        (label: 'بشقاب', grams: 350, isDefault: false),
      ]);
      expect(measures, hasLength(3));
      final defaults = measures.where((PortionMeasure m) => m.isDefault);
      expect(defaults, hasLength(1));
      expect(defaults.first.label, 'یک پیمانه');
    });

    test('picks a sensible default when none is flagged', () {
      final measures = resolvePortions(<({String label, double grams, bool isDefault})>[
        (label: 'قاشق غذاخوری', grams: 15, isDefault: false),
        (label: 'لیوان', grams: 245, isDefault: false),
        (label: 'عدد', grams: 154, isDefault: false),
      ]);
      // A counted piece beats a spoon for a food you hold in your hand.
      expect(measures.firstWhere((PortionMeasure m) => m.isDefault).label, 'عدد');
    });

    test('de-duplicates labels that differ only by "یک" or ZWNJ', () {
      final measures = resolvePortions(<({String label, double grams, bool isDefault})>[
        (label: 'یک پیمانه', grams: 150, isDefault: true),
        (label: 'پیمانه', grams: 150, isDefault: false),
        (label: 'قاشق چای‌خوری', grams: 5, isDefault: false),
        (label: 'قاشق چای خوری', grams: 5, isDefault: false),
      ]);
      expect(measures, hasLength(2));
    });

    test('orders structural units before spoons and grams', () {
      final measures = resolvePortions(<({String label, double grams, bool isDefault})>[
        (label: 'قاشق چای‌خوری', grams: 5, isDefault: false),
        (label: 'لیوان', grams: 245, isDefault: false),
        (label: 'عدد', grams: 154, isDefault: false),
      ]);
      expect(
        measures.map((PortionMeasure m) => m.kind).toList(),
        <PortionKind>[PortionKind.piece, PortionKind.cup, PortionKind.teaspoon],
      );
    });

    test('drops impossible weights instead of showing them', () {
      final measures = resolvePortions(<({String label, double grams, bool isDefault})>[
        (label: 'عدد', grams: 0, isDefault: false),
        (label: 'لیوان', grams: -5, isDefault: false),
        (label: 'قاشق', grams: 15, isDefault: true),
      ]);
      expect(measures, hasLength(1));
      expect(measures.single.label, 'قاشق');
    });
  });

  group('gramsFor', () {
    test('multiplies the unit weight by the quantity', () {
      const measure = PortionMeasure(
        label: 'کف دست',
        grams: 30,
        kind: PortionKind.piece,
      );
      expect(measure.gramsFor(2), 60);
      expect(measure.gramsFor(0.5), 15);
      expect(measure.weightLabel, '30 گرم');
    });
  });

  group('units that count rather than pour', () {
    test('pieces step by one, cups by half', () {
      expect(defaultStep(PortionKind.piece), 1);
      expect(defaultStep(PortionKind.cup), 0.5);
      expect(defaultStep(PortionKind.spoon), 0.5);
    });

    test('upper bounds are generous but finite', () {
      expect(maxAmountFor(PortionKind.piece), 20);
      expect(maxAmountFor(PortionKind.gram), 1000);
    });
  });

  group('bestMeasureFor', () {
    const measures = <PortionMeasure>[
      PortionMeasure(label: 'کف دست', grams: 30, kind: PortionKind.piece),
      PortionMeasure(label: 'قرص نان', grams: 120, kind: PortionKind.piece),
    ];

    test('describes a stored weight as the unit that divides cleanly', () {
      final measure = bestMeasureFor(measures, 60);
      expect(measure, isNotNull);
      expect(measure!.label, 'کف دست');
    });

    test('returns null instead of inventing a unit', () {
      expect(bestMeasureFor(null, 60), isNull);
      expect(bestMeasureFor(const <PortionMeasure>[], 60), isNull);
      // 37 g is 1.23 palms and 0.31 loaves: neither reads naturally.
      expect(bestMeasureFor(measures, 37), isNull);
    });
  });
}
