import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// Local, offline-first SQLite database.
///
/// The app owns this file completely: no remote backend, no account, no sync.
/// Schema changes must be expressed as migrations (see [migration]) and
/// documented in `docs/database/MIGRATIONS.md`.
@DriftDatabase(
  tables: [
    Foods,
    FoodPortions,
    Profiles,
    MealEntries,
    WeightLogs,
    WaterLogs,
    AppSettings,
    AiSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? openNutriMindDatabase());

  /// Opens the on-device database file. Tests pass a memory executor instead.
  static QueryExecutor openNutriMindDatabase() {
    return driftDatabase(
      name: 'nutrimind',
      native: const DriftNativeOptions(shareAcrossIsolates: true),
    );
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          if (details.wasCreated) {
            await customStatement('PRAGMA journal_mode = WAL');
          }
        },
      );
}
