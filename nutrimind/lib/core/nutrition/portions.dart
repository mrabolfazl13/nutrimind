/// Portion resolution: what one "unit" of a food actually weighs.
///
/// The app never asks the user to convert grams in their head. Every food
/// arrives with the household measures the source data provides ("یک کف دست
/// نان", "یک قاشق غذاخوری ماست", "۳ عدد خرما"), stored in `food_portions`.
/// This layer turns those rows into one uniform list the picker can render and
/// the calorie maths a plain multiplication.
library;

/// Broad shape of a measure. Drives grouping, ordering and iconography.
enum PortionKind {
  serving,
  cup,
  piece,
  spoon,
  teaspoon,
  volume,
  gram,
  other;

  /// Classifies a Persian label. Stored data carries no kind column, and labels
  /// are stable ("قاشق غذاخوری", "لیوان"), so deriving beats a migration.
  static PortionKind fromLabel(String label) {
    bool has(List<String> needles) => needles.any(label.contains);
    if (has(const <String>['کفگیر', 'ملاقه', 'بشقاب', 'پرس', 'سهم', 'ظرف'])) {
      return PortionKind.serving;
    }
    if (has(const <String>['قاشق غذاخوری', 'قاشق بزرگ'])) {
      return PortionKind.spoon;
    }
    if (has(const <String>['قاشق چای', 'قاشق مربا', 'قاشق کوچک'])) {
      return PortionKind.teaspoon;
    }
    if (has(const <String>['لیوان', 'استکان', 'فنجان', 'پیمانه', 'اسکوپ'])) {
      return PortionKind.cup;
    }
    if (has(const <String>[
      'عدد', 'دانه', 'حبه', 'قطعه', 'برش', 'ورق', 'سیخ', 'کف دست', 'بسته',
      'قوطی کبریت', 'تکه', 'واحد',
    ])) {
      return PortionKind.piece;
    }
    return PortionKind.other;
  }
}

/// One selectable measure of a food.
///
/// [grams] is the weight of a *single* unit, so calories are simply
/// `nutrientsPer100g * (grams * amount / 100)`.
class PortionMeasure {
  const PortionMeasure({
    required this.label,
    required this.grams,
    required this.kind,
    this.isDefault = false,
  });

  final String label;
  final double grams;
  final PortionKind kind;
  final bool isDefault;

  /// "۳۰ گرم" — the trailing explanation next to the unit name.
  String get weightLabel {
    final rounded = grams >= 10
        ? grams.round().toString()
        : grams.toStringAsFixed(1);
    return rounded + ' گرم';
  }

  /// Grams implied by [amount] of this unit.
  double gramsFor(double amount) => grams * amount;
}

/// Ordering used to decide the friendliest default: a counted piece or a cup
/// before a spoon. `gram` is last because it is the fallback, never the hero.
const Map<PortionKind, int> _defaultRank = <PortionKind, int>{
  PortionKind.piece: 0,
  PortionKind.cup: 1,
  PortionKind.serving: 2,
  PortionKind.spoon: 3,
  PortionKind.teaspoon: 4,
  PortionKind.volume: 5,
  PortionKind.other: 6,
  PortionKind.gram: 9,
};

/// Builds the ordered measure list for one food.
///
/// [stored] are the `food_portions` rows. A stored `isDefault` wins, because the
/// curated data knows that rice is logged by "پیمانه" and an egg by "عدد".
/// When nothing is marked, the most natural unit is chosen by kind and size.
///
/// Nothing is invented: an empty list means the picker falls back to grams
/// rather than guessing a density.
List<PortionMeasure> resolvePortions(
  List<({String label, double grams, bool isDefault})> stored,
) {
  final byKey = <String, PortionMeasure>{};

  String keyOf(String label) => label
      .replaceAll('یک ', '')
      .replaceAll('\u200c', '')
      .replaceAll(' ', '')
      .trim();

  for (final row in stored) {
    final label = row.label.trim();
    if (label.isEmpty || row.grams <= 0) continue;
    final key = keyOf(label);
    if (key.isEmpty) continue;
    final existing = byKey[key];
    if (existing != null) {
      // Same measure twice: keep the first weight, but honour a default flag.
      if (row.isDefault && !existing.isDefault) {
        byKey[key] = PortionMeasure(
          label: existing.label,
          grams: existing.grams,
          kind: existing.kind,
          isDefault: true,
        );
      }
      continue;
    }
    byKey[key] = PortionMeasure(
      label: label,
      grams: row.grams,
      kind: PortionKind.fromLabel(label),
      isDefault: row.isDefault,
    );
  }

  final measures = byKey.values.toList();
  if (measures.isEmpty) return const <PortionMeasure>[];

  final hasDefault = measures.any((PortionMeasure m) => m.isDefault);
  final fallback = hasDefault ? null : _pickDefault(measures);
  final resolved = <PortionMeasure>[
    for (final measure in measures)
      measure.isDefault || identical(measure, fallback)
          ? PortionMeasure(
              label: measure.label,
              grams: measure.grams,
              kind: measure.kind,
              isDefault: true,
            )
          : measure,
  ];

  // Largest structural units first, grams last: reading order should match the
  // way people think about a portion.
  resolved.sort((PortionMeasure a, PortionMeasure b) {
    final byKind =
        (_defaultRank[a.kind] ?? 9).compareTo(_defaultRank[b.kind] ?? 9);
    if (byKind != 0) return byKind;
    return b.grams.compareTo(a.grams);
  });
  return resolved;
}

PortionMeasure _pickDefault(List<PortionMeasure> measures) {
  final sorted = <PortionMeasure>[...measures]
    ..sort((PortionMeasure a, PortionMeasure b) {
      final byKind =
          (_defaultRank[a.kind] ?? 9).compareTo(_defaultRank[b.kind] ?? 9);
      if (byKind != 0) return byKind;
      // Within a kind the smaller unit is the one people add twice.
      final bySize = a.grams.compareTo(b.grams);
      if (bySize != 0) return bySize;
      return (a.label.contains('یک') ? 0 : 1)
          .compareTo(b.label.contains('یک') ? 0 : 1);
    });
  return sorted.first;
}

/// Which measure best explains a stored weight.
///
/// The diary persists grams only, so to render "۲ کف دست" instead of "۶۰ گرم"
/// we look for a measure the weight divides into a natural quantity. A measure
/// that yields a whole number (or a half) of a counted unit wins; otherwise the
/// largest cup/spoon that still gives at least one unit is used, which reads
/// better than "۰٫۴ پیمانه".
PortionMeasure? bestMeasureFor(List<PortionMeasure>? measures, double grams) {
  if (measures == null || measures.isEmpty || grams <= 0) return null;

  PortionMeasure? best;
  var bestScore = double.negativeInfinity;

  for (final measure in measures) {
    if (measure.grams <= 0) continue;
    final amount = grams / measure.grams;
    // Quantity that would be printed: whole numbers and halves only.
    final rounded = (amount * 2).roundToDouble() / 2;
    if (rounded <= 0) continue;
    final error = (amount - rounded).abs() / rounded;
    if (error > 0.14) continue;

    // Prefer an exact small quantity of a structural unit over a weird one.
    var score = 2 - error;
    score -= (_defaultRank[measure.kind] ?? 6) * 0.08;
    if (rounded == rounded.roundToDouble()) score += 0.25;
    if (measure.kind == PortionKind.gram) score -= 2;
    if (score > bestScore) {
      bestScore = score;
      best = measure;
    }
  }
  return best;
}

/// Quantity steps that make sense for a unit: you count pieces in whole
/// numbers, but pour cups and spoons in halves.
double defaultStep(PortionKind kind) =>
    kind == PortionKind.piece ? 1 : 0.5;

/// Sensible upper bound for the quantity stepper of a given unit.
double maxAmountFor(PortionKind kind) => switch (kind) {
      PortionKind.piece => 20,
      PortionKind.cup => 8,
      PortionKind.serving => 8,
      PortionKind.spoon => 20,
      PortionKind.teaspoon => 20,
      PortionKind.volume => 10,
      PortionKind.gram => 1000,
      PortionKind.other => 20,
    };
