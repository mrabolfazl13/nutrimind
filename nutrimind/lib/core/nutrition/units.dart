/// Unit conversion for food portions.
///
/// Conversion never invents density or portion weights: a millilitre can only
/// be converted when the caller supplies a density (drinks only, from the food
/// record), and household units (cup, spoon, piece, palm, serving) only when
/// the food record provides a weighed portion.
library;

enum PortionUnit {
  gram,
  kilogram,
  milliliter,
  cup,
  tablespoon,
  teaspoon,
  piece,
  palm,
  serving,
  slice;

  bool get isMass => this == PortionUnit.gram || this == PortionUnit.kilogram;

  bool get isVolume => this == PortionUnit.milliliter;

  bool get needsFoodPortion => !isMass && !isVolume;

  static PortionUnit fromCode(String? code) {
    for (final value in PortionUnit.values) {
      if (value.name == code) return value;
    }
    return PortionUnit.gram;
  }
}

/// A weighed portion defined by food data, e.g. "یک کف دست نان سنگک = ۳۰ گرم".
class PortionOption {
  const PortionOption({
    required this.id,
    required this.label,
    required this.grams,
    this.unit = PortionUnit.serving,
  });

  final String id;
  final String label;
  final double grams;
  final PortionUnit unit;
}

class UnitConversionException implements Exception {
  const UnitConversionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class UnitConversion {
  const UnitConversion({required this.grams, required this.explanation});

  final double grams;
  final String explanation;
}

class UnitConverter {
  const UnitConverter();

  /// Converts [amount] of [unit] to grams.
  ///
  /// Throws [UnitConversionException] when the food record does not carry the
  /// data required for an honest conversion.
  UnitConversion toGrams({
    required double amount,
    required PortionUnit unit,
    PortionOption? portion,
    double? densityGPerMl,
  }) {
    if (amount <= 0 || amount.isNaN || amount.isInfinite) {
      throw const UnitConversionException('مقدار باید عددی مثبت باشد.');
    }
    switch (unit) {
      case PortionUnit.gram:
        return UnitConversion(
          grams: amount,
          explanation: amount.toStringAsFixed(0) + ' گرم',
        );
      case PortionUnit.kilogram:
        return UnitConversion(
          grams: amount * 1000,
          explanation: amount.toStringAsFixed(2) + ' کیلوگرم',
        );
      case PortionUnit.milliliter:
        if (densityGPerMl == null || densityGPerMl <= 0) {
          throw const UnitConversionException(
            'برای تبدیل میلی‌لیتر به گرم، چگالی معتبر لازم است و برای این غذا '
            'ثبت نشده است.',
          );
        }
        return UnitConversion(
          grams: amount * densityGPerMl,
          explanation: amount.toStringAsFixed(0)
              + ' میلی‌لیتر با چگالی '
              + densityGPerMl.toStringAsFixed(2)
              + ' گرم بر میلی‌لیتر',
        );
      case PortionUnit.cup:
      case PortionUnit.tablespoon:
      case PortionUnit.teaspoon:
      case PortionUnit.piece:
      case PortionUnit.palm:
      case PortionUnit.serving:
      case PortionUnit.slice:
        if (portion == null || portion.grams <= 0) {
          throw const UnitConversionException(
            'وزن این واحد برای این غذا ثبت نشده است؛ مقدار را با گرم وارد کنید.',
          );
        }
        return UnitConversion(
          grams: amount * portion.grams,
          explanation: amount.toStringAsFixed(2)
              + ' × '
              + portion.label +
              ' (' +
              portion.grams.toStringAsFixed(0)
              + ' گرم)',
        );
    }
  }

  /// Display helper that never throws: returns null when conversion is not
  /// possible with the available data.
  double? tryGrams({
    required double amount,
    required PortionUnit unit,
    PortionOption? portion,
    double? densityGPerMl,
  }) {
    try {
      return toGrams(
        amount: amount,
        unit: unit,
        portion: portion,
        densityGPerMl: densityGPerMl,
      ).grams;
    } on UnitConversionException {
      return null;
    }
  }
}
