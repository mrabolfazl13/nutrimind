import 'package:flutter/material.dart';

/// NutriMind design tokens.
///
/// The product is Persian-first: the type scale is tuned for Vazirmatn, with
/// generous line height and a 4-point spacing grid. Surfaces are soft and
/// nearly flat — depth comes from shadow and spacing rather than borders, so
/// the screens read as one calm sheet instead of a grid of boxes.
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
  static const double xl = 30;
  static const double pill = 999;
}

class AppShadows {
  const AppShadows._();

  /// Barely-there lift for cards on the app background.
  static List<BoxShadow> card(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return <BoxShadow>[
      BoxShadow(
        color: const Color(0xFF0B2E29).withValues(alpha: isDark ? 0.34 : 0.055),
        blurRadius: 18,
        offset: const Offset(0, 6),
      ),
      BoxShadow(
        color: const Color(0xFF0B2E29).withValues(alpha: isDark ? 0.18 : 0.03),
        blurRadius: 3,
        offset: const Offset(0, 1),
      ),
    ];
  }

  /// Coloured glow used only on the hero surface.
  static List<BoxShadow> hero(Color color) => <BoxShadow>[
        BoxShadow(
          color: color.withValues(alpha: 0.28),
          blurRadius: 30,
          offset: const Offset(0, 16),
        ),
      ];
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
    required this.heroStart,
    required this.heroEnd,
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
  final Color heroStart;
  final Color heroEnd;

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
    Color? heroStart,
    Color? heroEnd,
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
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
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
      heroStart: Color.lerp(heroStart, other.heroStart, t) ?? heroStart,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t) ?? heroEnd,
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
  static const Color _darkPrimary = Color(0xFF5ADCC4);
  static const Color _lightAccent = Color(0xFFE39A3B);
  static const Color _darkAccent = Color(0xFFF0B65A);

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: _lightPrimary,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD5F2EA),
      onPrimaryContainer: Color(0xFF04352E),
      secondary: _lightAccent,
      onSecondary: Color(0xFF3A2400),
      secondaryContainer: Color(0xFFFCEEDA),
      onSecondaryContainer: Color(0xFF402900),
      tertiary: Color(0xFF2F6FED),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFDEE9FF),
      onTertiaryContainer: Color(0xFF001B4A),
      error: Color(0xFFBA1A1A),
      onError: Colors.white,
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: Color(0xFF410002),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF11201D),
      onSurfaceVariant: Color(0xFF54635F),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFF9FBFA),
      surfaceContainer: Color(0xFFF4F7F5),
      surfaceContainerHigh: Color(0xFFEDF2EF),
      surfaceContainerHighest: Color(0xFFE8EEEB),
      outline: Color(0xFFCBD5D1),
      outlineVariant: Color(0xFFE6EDEA),
      inverseSurface: Color(0xFF23322E),
      onInverseSurface: Color(0xFFF1F5F3),
    );
    return _base(
      scheme,
      const NutritionColors(
        calories: Color(0xFF0F766E),
        protein: Color(0xFF2F6FED),
        carbs: Color(0xFFE39A3B),
        fat: Color(0xFF9B59B6),
        fiber: Color(0xFF4C9A2A),
        water: Color(0xFF2196C9),
        success: Color(0xFF2E7D32),
        warning: Color(0xFFB26A00),
        ringTrack: Color(0xFFEDF2F0),
        heroStart: Color(0xFF0F766E),
        heroEnd: Color(0xFF0B4F4A),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: _darkPrimary,
      onPrimary: Color(0xFF00201C),
      primaryContainer: Color(0xFF16443D),
      onPrimaryContainer: Color(0xFFCFF6ED),
      secondary: _darkAccent,
      onSecondary: Color(0xFF2A1A00),
      secondaryContainer: Color(0xFF43300F),
      onSecondaryContainer: Color(0xFFFBEBD3),
      tertiary: Color(0xFF9DB9FF),
      onTertiary: Color(0xFF00194A),
      tertiaryContainer: Color(0xFF12305C),
      onTertiaryContainer: Color(0xFFDBE5FF),
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
      errorContainer: Color(0xFF93000A),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: Color(0xFF131B19),
      onSurface: Color(0xFFE4ECE9),
      onSurfaceVariant: Color(0xFFA9BAB5),
      surfaceContainerLowest: Color(0xFF0C1312),
      surfaceContainerLow: Color(0xFF161F1D),
      surfaceContainer: Color(0xFF1A2422),
      surfaceContainerHigh: Color(0xFF1F2A27),
      surfaceContainerHighest: Color(0xFF24312D),
      outline: Color(0xFF3A4A45),
      outlineVariant: Color(0xFF2A3733),
      inverseSurface: Color(0xFFE4ECE9),
      onInverseSurface: Color(0xFF18211F),
    );
    return _base(
      scheme,
      const NutritionColors(
        calories: Color(0xFF5ADCC4),
        protein: Color(0xFF8FB0FF),
        carbs: Color(0xFFF0B65A),
        fat: Color(0xFFC99BDF),
        fiber: Color(0xFF95CF76),
        water: Color(0xFF6FCBEF),
        success: Color(0xFF8BD48F),
        warning: Color(0xFFF2C170),
        ringTrack: Color(0xFF24312D),
        heroStart: Color(0xFF1B5349),
        heroEnd: Color(0xFF0E211E),
      ),
    );
  }

  static ThemeData _base(ColorScheme scheme, NutritionColors nutrition) {
    final isDark = scheme.brightness == Brightness.dark;
    final background =
        isDark ? const Color(0xFF0A100F) : const Color(0xFFF5F8F6);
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
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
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
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor:
            isDark ? const Color(0xFF17211F) : const Color(0xFFF1F5F3),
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
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurface.withValues(alpha: 0.45),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        selectedColor: scheme.primary,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
        secondaryLabelStyle:
            textTheme.labelMedium?.copyWith(color: scheme.onPrimary),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        showCheckmark: false,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withValues(alpha: 0.42),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        elevation: 0,
        height: 64,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStatePropertyAll<TextStyle?>(
          textTheme.labelSmall,
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (Set<WidgetState> states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.primary.withValues(alpha: 0.14),
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: scheme.outlineVariant),
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
        ),
      ),
    );
  }

  static TextTheme _textTheme(ColorScheme scheme) {
    final color = scheme.onSurface;
    final muted = scheme.onSurface.withValues(alpha: 0.62);
    return TextTheme(
      displayLarge: TextStyle(
        fontSize: 44,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: color,
        letterSpacing: -0.8,
      ),
      displayMedium: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: color,
        letterSpacing: -0.4,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: color,
        letterSpacing: -0.2,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        height: 1.45,
        color: color,
      ),
      titleMedium: TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        height: 1.5,
        color: color,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 1.5,
        color: color,
      ),
      bodyLarge: TextStyle(
        fontSize: 14.5,
        height: 1.75,
        color: color,
      ),
      bodyMedium: TextStyle(
        fontSize: 13,
        height: 1.7,
        color: muted,
      ),
      bodySmall: TextStyle(
        fontSize: 11.8,
        height: 1.65,
        color: muted,
      ),
      labelLarge: const TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        height: 1.4,
      ),
      labelMedium: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        height: 1.4,
      ),
      labelSmall: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.35,
      ),
    );
  }
}
