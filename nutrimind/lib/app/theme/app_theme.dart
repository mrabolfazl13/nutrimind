import 'package:flutter/material.dart';

/// NutriMind design tokens.
///
/// The product is Persian-first: the type scale is tuned for Vazirmatn, with
/// generous line height and a 4-point spacing grid.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double huge = 48;
}

class AppRadius {
  const AppRadius._();

  static const double sm = 12;
  static const double md = 18;
  static const double lg = 24;
  static const double pill = 999;
}

/// Semantic colors that Material does not model (macros, water, progress).
@immutable
class NutritionColors extends ThemeExtension<NutritionColors> {
  const NutritionColors({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    required this.water,
    required this.success,
    required this.warning,
    required this.ringTrack,
  });

  final Color calories;
  final Color protein;
  final Color carbs;
  final Color fat;
  final Color fiber;
  final Color water;
  final Color success;
  final Color warning;
  final Color ringTrack;

  @override
  NutritionColors copyWith({
    Color? calories,
    Color? protein,
    Color? carbs,
    Color? fat,
    Color? fiber,
    Color? water,
    Color? success,
    Color? warning,
    Color? ringTrack,
  }) {
    return NutritionColors(
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      fiber: fiber ?? this.fiber,
      water: water ?? this.water,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      ringTrack: ringTrack ?? this.ringTrack,
    );
  }

  @override
  NutritionColors lerp(ThemeExtension<NutritionColors>? other, double t) {
    if (other is! NutritionColors) return this;
    return NutritionColors(
      calories: Color.lerp(calories, other.calories, t) ?? calories,
      protein: Color.lerp(protein, other.protein, t) ?? protein,
      carbs: Color.lerp(carbs, other.carbs, t) ?? carbs,
      fat: Color.lerp(fat, other.fat, t) ?? fat,
      fiber: Color.lerp(fiber, other.fiber, t) ?? fiber,
      water: Color.lerp(water, other.water, t) ?? water,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      ringTrack: Color.lerp(ringTrack, other.ringTrack, t) ?? ringTrack,
    );
  }
}

extension NutritionColorsX on BuildContext {
  NutritionColors get nutritionColors =>
      Theme.of(this).extension<NutritionColors>()!;
}

class AppTheme {
  const AppTheme._();

  static const Color _lightPrimary = Color(0xFF0F766E);
  static const Color _darkPrimary = Color(0xFF4FD1B8);
  static const Color _lightAccent = Color(0xFFE39A3B);
  static const Color _darkAccent = Color(0xFFF0B65A);

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: _lightPrimary,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD3EFE9),
      onPrimaryContainer: Color(0xFF03302A),
      secondary: _lightAccent,
      onSecondary: Color(0xFF3A2400),
      secondaryContainer: Color(0xFFFBEBD3),
      onSecondaryContainer: Color(0xFF3A2400),
      error: Color(0xFFB3261E),
      onError: Colors.white,
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF14211E),
      surfaceContainerHighest: Color(0xFFF1F3F1),
      outline: Color(0xFFD5DCD9),
      outlineVariant: Color(0xFFE7ECEA),
    );
    return _base(scheme, const NutritionColors(
      calories: Color(0xFF0F766E),
      protein: Color(0xFF2F6FED),
      carbs: Color(0xFFE39A3B),
      fat: Color(0xFF9B59B6),
      fiber: Color(0xFF4C9A2A),
      water: Color(0xFF2196C9),
      success: Color(0xFF2E7D32),
      warning: Color(0xFFB26A00),
      ringTrack: Color(0xFFE9EFEC),
    ));
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: _darkPrimary,
      onPrimary: Color(0xFF00251F),
      primaryContainer: Color(0xFF17453D),
      onPrimaryContainer: Color(0xFFC9F3E9),
      secondary: _darkAccent,
      onSecondary: Color(0xFF2A1A00),
      secondaryContainer: Color(0xFF43300F),
      onSecondaryContainer: Color(0xFFFBEBD3),
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
      surface: Color(0xFF131C1A),
      onSurface: Color(0xFFE4ECE9),
      surfaceContainerHighest: Color(0xFF1C2724),
      outline: Color(0xFF31403C),
      outlineVariant: Color(0xFF24312E),
    );
    return _base(scheme, const NutritionColors(
      calories: Color(0xFF4FD1B8),
      protein: Color(0xFF7FA8FF),
      carbs: Color(0xFFF0B65A),
      fat: Color(0xFFC48BDB),
      fiber: Color(0xFF8BC46B),
      water: Color(0xFF63C7EC),
      success: Color(0xFF8BD48F),
      warning: Color(0xFFF2C170),
      ringTrack: Color(0xFF22302C),
    ));
  }

  static ThemeData _base(ColorScheme scheme, NutritionColors nutrition) {
    final isDark = scheme.brightness == Brightness.dark;
    final background =
        isDark ? const Color(0xFF0B1211) : const Color(0xFFF6F7F5);
    final textTheme = _textTheme(scheme);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: 'Vazirmatn',
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[nutrition],
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor:
            isDark ? const Color(0xFF16211F) : const Color(0xFFF1F3F1),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurface.withValues(alpha: 0.45),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        showDragHandle: true,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        elevation: 0,
        height: 68,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStatePropertyAll<TextStyle?>(
          textTheme.labelSmall,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    );
  }

  static TextTheme _textTheme(ColorScheme scheme) {
    final color = scheme.onSurface;
    final muted = scheme.onSurface.withValues(alpha: 0.62);
    return TextTheme(
      displayLarge: TextStyle(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: color,
        letterSpacing: -0.5,
      ),
      displayMedium: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: color,
      ),
      headlineMedium: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: color,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.45,
        color: color,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.5,
        color: color,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        height: 1.7,
        color: color,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        height: 1.7,
        color: muted,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.6,
        color: muted,
      ),
      labelLarge: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.4,
      ),
      labelMedium: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 1.4,
      ),
      labelSmall: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
      ),
    );
  }
}
