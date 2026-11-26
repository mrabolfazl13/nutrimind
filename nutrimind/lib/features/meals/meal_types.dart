import 'package:flutter/material.dart';

/// Fixed meal slots. Stored as stable codes so data survives relabeling.
enum MealType {
  breakfast,
  morningSnack,
  lunch,
  afternoonSnack,
  dinner,
  eveningSnack;

  String get code => name;

  String get label => switch (this) {
        MealType.breakfast => 'صبحانه',
        MealType.morningSnack => 'میان‌وعده صبح',
        MealType.lunch => 'ناهار',
        MealType.afternoonSnack => 'میان‌وعده عصر',
        MealType.dinner => 'شام',
        MealType.eveningSnack => 'میان‌وعده شب',
      };

  IconData get icon => switch (this) {
        MealType.breakfast => Icons.wb_twilight_rounded,
        MealType.morningSnack => Icons.apple_rounded,
        MealType.lunch => Icons.lunch_dining_rounded,
        MealType.afternoonSnack => Icons.cookie_rounded,
        MealType.dinner => Icons.nightlight_round,
        MealType.eveningSnack => Icons.icecream_rounded,
      };

  int get defaultHour => switch (this) {
        MealType.breakfast => 8,
        MealType.morningSnack => 11,
        MealType.lunch => 13,
        MealType.afternoonSnack => 17,
        MealType.dinner => 20,
        MealType.eveningSnack => 22,
      };

  static MealType fromCode(String code) {
    for (final value in MealType.values) {
      if (value.name == code) return value;
    }
    return MealType.breakfast;
  }

  /// The slot that is most likely being edited right now.
  static MealType current() {
    final hour = DateTime.now().hour;
    if (hour < 10) return MealType.breakfast;
    if (hour < 12) return MealType.morningSnack;
    if (hour < 15) return MealType.lunch;
    if (hour < 18) return MealType.afternoonSnack;
    if (hour < 21) return MealType.dinner;
    return MealType.eveningSnack;
  }
}
