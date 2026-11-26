import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/preferences.dart';
import 'app/providers.dart';
import 'core/database/app_database.dart';
import 'core/database/repositories/profile_repository.dart';
import 'core/database/repositories/settings_repository.dart';
import 'core/database/seed/seed_loader.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final database = AppDatabase();
  try {
    await SeedLoader(database).ensureSeeded();
  } catch (error, stack) {
    debugPrint('Seed failed: $error\n$stack');
  }

  final preferences =
      await Preferences.load(SettingsRepository(database));
  final profile = await ProfileRepository(database).load();

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        initialPreferencesProvider.overrideWithValue(preferences),
      ],
      child: NutriMindApp(
        onboardingCompleted: profile?.onboardingCompleted ?? false,
      ),
    ),
  );
}
