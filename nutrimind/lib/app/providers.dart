import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ai/ai_client.dart';
import '../core/ai/ai_settings.dart';
import '../core/database/app_database.dart';
import '../core/database/repositories/diary_repository.dart';
import '../core/database/repositories/food_repository.dart';
import '../core/database/repositories/profile_repository.dart';
import '../core/database/repositories/settings_repository.dart';
import '../core/database/repositories/water_repository.dart';
import '../core/database/repositories/weight_repository.dart';
import '../core/nutrition/nutrients.dart';
import '../core/nutrition/nutrition_engine.dart';
import '../core/nutrition/nutrition_models.dart';
import '../core/nutrition/portions.dart';
import '../core/services/backup_service.dart';
import '../core/update/update_service.dart';
import '../features/settings/application/csv_export_service.dart';
import '../core/utils/dates.dart';
import 'preferences.dart';

/// Replaced in `main()` with the real database instance.
final Provider<AppDatabase> databaseProvider = Provider<AppDatabase>((Ref ref) {
  throw UnimplementedError('databaseProvider must be overridden at startup');
});

final Provider<FoodRepository> foodRepositoryProvider =
    Provider<FoodRepository>((Ref ref) {
  return FoodRepository(ref.watch(databaseProvider));
});

final Provider<ProfileRepository> profileRepositoryProvider =
    Provider<ProfileRepository>((Ref ref) {
  return ProfileRepository(ref.watch(databaseProvider));
});

final Provider<DiaryRepository> diaryRepositoryProvider =
    Provider<DiaryRepository>((Ref ref) {
  return DiaryRepository(ref.watch(databaseProvider));
});

final Provider<WeightRepository> weightRepositoryProvider =
    Provider<WeightRepository>((Ref ref) {
  return WeightRepository(ref.watch(databaseProvider));
});

final Provider<WaterRepository> waterRepositoryProvider =
    Provider<WaterRepository>((Ref ref) {
  return WaterRepository(ref.watch(databaseProvider));
});

final Provider<SettingsRepository> settingsRepositoryProvider =
    Provider<SettingsRepository>((Ref ref) {
  return SettingsRepository(ref.watch(databaseProvider));
});

final Provider<CsvExportService> csvExportServiceProvider =
    Provider<CsvExportService>((Ref ref) {
  return CsvExportService(ref.watch(diaryRepositoryProvider));
});

final Provider<BackupService> backupServiceProvider =
    Provider<BackupService>((Ref ref) {
  return BackupService(ref.watch(databaseProvider));
});

final Provider<AiSettingsRepository> aiSettingsRepositoryProvider =
    Provider<AiSettingsRepository>((Ref ref) {
  return AiSettingsRepository(ref.watch(databaseProvider));
});

final Provider<SecureKeyStore> secureKeyStoreProvider =
    Provider<SecureKeyStore>((Ref ref) => SecureKeyStore());

final Provider<AiService> aiServiceProvider = Provider<AiService>((Ref ref) {
  return AiService(
    ref.watch(aiSettingsRepositoryProvider),
    ref.watch(secureKeyStoreProvider),
  );
});

final StreamProvider<AiConfig> aiConfigProvider =
    StreamProvider<AiConfig>((Ref ref) {
  return ref.watch(aiSettingsRepositoryProvider).watch();
});

final Provider<NutritionEngine> nutritionEngineProvider =
    Provider<NutritionEngine>((Ref ref) => const NutritionEngine());

/// Overridden with values read from the database before the first frame.
final Provider<Preferences> initialPreferencesProvider =
    Provider<Preferences>((Ref ref) => const Preferences());

class PreferencesNotifier extends Notifier<Preferences> {
  @override
  Preferences build() => ref.read(initialPreferencesProvider);

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await ref.read(settingsRepositoryProvider).write(Preferences.keyTheme, mode.name);
  }

  Future<void> setPersianDigits(bool enabled) async {
    state = state.copyWith(persianDigits: enabled);
    await ref
        .read(settingsRepositoryProvider)
        .writeBool(Preferences.keyDigits, enabled);
  }

  Future<void> setRemindersEnabled(bool enabled) async {
    state = state.copyWith(remindersEnabled: enabled);
    await ref
        .read(settingsRepositoryProvider)
        .writeBool(Preferences.keyReminders, enabled);
  }

  Future<void> setWaterReminder(bool enabled) async {
    state = state.copyWith(waterReminderEnabled: enabled);
    await ref
        .read(settingsRepositoryProvider)
        .writeBool(Preferences.keyWaterReminder, enabled);
  }

  Future<void> markCoachIntroSeen() async {
    state = state.copyWith(hasSeenCoachIntro: true);
    await ref
        .read(settingsRepositoryProvider)
        .writeBool(Preferences.keyCoachIntro, true);
  }

  Future<void> setAutoUpdateCheck(bool enabled) async {
    state = state.copyWith(autoUpdateCheck: enabled);
    await ref
        .read(settingsRepositoryProvider)
        .writeBool(Preferences.keyAutoUpdate, enabled);
  }

  Future<void> markUpdateChecked(DateTime when) async {
    state = state.copyWith(lastUpdateCheckMs: when.millisecondsSinceEpoch);
    await ref
        .read(settingsRepositoryProvider)
        .writeInt(Preferences.keyLastUpdateCheck, when.millisecondsSinceEpoch);
  }
}

final NotifierProvider<PreferencesNotifier, Preferences> preferencesProvider =
    NotifierProvider<PreferencesNotifier, Preferences>(PreferencesNotifier.new);

final Provider<UpdateService> updateServiceProvider =
    Provider<UpdateService>((Ref ref) => UpdateService());

/// Version name reported by Android, used by the update checker and About UI.
final FutureProvider<String> appVersionProvider = FutureProvider<String>(
  (Ref ref) => ref.watch(updateServiceProvider).currentVersion(),
);

final StreamProvider<Profile?> profileProvider =
    StreamProvider<Profile?>((Ref ref) {
  return ref.watch(profileRepositoryProvider).watch();
});

/// Daily targets derived from the stored profile. Recomputed on every change.
final Provider<NutritionEvaluation?> nutritionEvaluationProvider =
    Provider<NutritionEvaluation?>((Ref ref) {
  final profile = ref.watch(profileProvider).value;
  if (profile == null) return null;
  return ref
      .watch(nutritionEngineProvider)
      .evaluate(profile.toNutritionProfile());
});

class SelectedDayNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => startOfDay(DateTime.now());

  void select(DateTime day) => state = startOfDay(day);

  void selectToday() => state = startOfDay(DateTime.now());
}

final NotifierProvider<SelectedDayNotifier, DateTime> selectedDayProvider =
    NotifierProvider<SelectedDayNotifier, DateTime>(SelectedDayNotifier.new);

final diaryEntriesProvider =
    StreamProvider.family<List<DiaryEntry>, DateTime>((Ref ref, DateTime day) {
  return ref.watch(diaryRepositoryProvider).watchDay(day);
});

final diaryTotalsProvider =
    StreamProvider.family<Nutrients, DateTime>((Ref ref, DateTime day) {
  return ref.watch(diaryRepositoryProvider).watchTotals(day);
});

final waterProvider =
    StreamProvider.family<int, DateTime>((Ref ref, DateTime day) {
  return ref.watch(waterRepositoryProvider).watchDay(day);
});

final StreamProvider<List<WeightLog>> weightLogsProvider =
    StreamProvider<List<WeightLog>>((Ref ref) {
  return ref.watch(weightRepositoryProvider).watchAll();
});

class FoodQuery {
  const FoodQuery({
    this.query = '',
    this.category,
    this.favoritesOnly = false,
  });

  final String query;
  final String? category;
  final bool favoritesOnly;

  @override
  bool operator ==(Object other) =>
      other is FoodQuery &&
      other.query == query &&
      other.category == category &&
      other.favoritesOnly == favoritesOnly;

  @override
  int get hashCode => Object.hash(query, category, favoritesOnly);
}

final foodSearchProvider =
    FutureProvider.family<List<Food>, FoodQuery>((Ref ref, FoodQuery query) {
  return ref.watch(foodRepositoryProvider).search(
        query: query.query,
        category: query.category,
        favoritesOnly: query.favoritesOnly,
        limit: 60,
      );
});

final FutureProvider<List<Food>> recentFoodsProvider =
    FutureProvider<List<Food>>((Ref ref) {
  return ref.watch(foodRepositoryProvider).recentFoods();
});

/// Cache key for a batch of food ids.
///
/// `FutureProvider.family` compares its argument with `==`, and Dart's `Set`
/// compares by identity, so passing the set itself would create a fresh
/// provider — and a fresh query, and a fresh loading frame — on every rebuild,
/// looping forever. A sorted, comma-joined string has the value equality the
/// family needs.
String foodIdsKey(Iterable<int> ids) =>
    (ids.toSet().toList()..sort()).join(',');

/// Measures for a set of foods, resolved in one query.
final portionsForFoodsProvider = FutureProvider.autoDispose
    .family<Map<int, List<PortionMeasure>>, String>(
  (Ref ref, String key) async {
    final foodIds = <int>{
      for (final String part in key.split(','))
        if (part.isNotEmpty) int.parse(part),
    };
    final grouped =
        await ref.watch(foodRepositoryProvider).portionsForFoods(foodIds);
    return <int, List<PortionMeasure>>{
      for (final MapEntry<int, List<FoodPortion>> entry in grouped.entries)
        entry.key: resolvePortions(<({String label, double grams, bool isDefault})>[
          for (final FoodPortion row in entry.value)
            (label: row.label, grams: row.grams, isDefault: row.isDefault),
        ]),
    };
  },
);

final FutureProvider<int> foodCountProvider = FutureProvider<int>((Ref ref) {
  return ref.watch(foodRepositoryProvider).count();
});
