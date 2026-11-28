import '../core/database/repositories/settings_repository.dart';

enum AppThemeMode { system, light, dark }

/// Non-sensitive user preferences. Everything is stored locally.
class Preferences {
  const Preferences({
    this.themeMode = AppThemeMode.system,
    this.persianDigits = true,
    this.remindersEnabled = false,
    this.waterReminderEnabled = false,
    this.hasSeenCoachIntro = false,
    this.autoUpdateCheck = true,
    this.lastUpdateCheckMs,
  });

  final AppThemeMode themeMode;
  final bool persianDigits;
  final bool remindersEnabled;
  final bool waterReminderEnabled;
  final bool hasSeenCoachIntro;
  final bool autoUpdateCheck;
  final int? lastUpdateCheckMs;

  static const String keyTheme = 'pref.theme_mode';
  static const String keyDigits = 'pref.persian_digits';
  static const String keyReminders = 'pref.reminders';
  static const String keyWaterReminder = 'pref.water_reminder';
  static const String keyCoachIntro = 'pref.coach_intro';
  static const String keyAutoUpdate = 'pref.auto_update';
  static const String keyLastUpdateCheck = 'pref.last_update_check_ms';

  Preferences copyWith({
    AppThemeMode? themeMode,
    bool? persianDigits,
    bool? remindersEnabled,
    bool? waterReminderEnabled,
    bool? hasSeenCoachIntro,
    bool? autoUpdateCheck,
    int? lastUpdateCheckMs,
  }) {
    return Preferences(
      themeMode: themeMode ?? this.themeMode,
      persianDigits: persianDigits ?? this.persianDigits,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      waterReminderEnabled: waterReminderEnabled ?? this.waterReminderEnabled,
      hasSeenCoachIntro: hasSeenCoachIntro ?? this.hasSeenCoachIntro,
      autoUpdateCheck: autoUpdateCheck ?? this.autoUpdateCheck,
      lastUpdateCheckMs: lastUpdateCheckMs ?? this.lastUpdateCheckMs,
    );
  }

  static Future<Preferences> load(SettingsRepository settings) async {
    final mode = await settings.read(keyTheme);
    return Preferences(
      themeMode: AppThemeMode.values.firstWhere(
        (AppThemeMode m) => m.name == mode,
        orElse: () => AppThemeMode.system,
      ),
      persianDigits: await settings.readBool(keyDigits, fallback: true),
      remindersEnabled:
          await settings.readBool(keyReminders, fallback: false),
      waterReminderEnabled:
          await settings.readBool(keyWaterReminder, fallback: false),
      hasSeenCoachIntro:
          await settings.readBool(keyCoachIntro, fallback: false),
      autoUpdateCheck:
          await settings.readBool(keyAutoUpdate, fallback: true),
      lastUpdateCheckMs: await settings.readInt(keyLastUpdateCheck),
    );
  }
}
