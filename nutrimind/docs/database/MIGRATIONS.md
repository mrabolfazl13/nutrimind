# Database migrations

## Current schema — version 1

| Table | Key | Notes |
|---|---|---|
| `foods` | `id` autoincrement | nutrients per 100 g, `search_key`/`category`/`barcode` indexed, `is_custom`, `is_favorite`, `source_note`, `confidence`, `verified` |
| `food_portions` | `id` | FK → foods, cascade delete, `is_default` |
| `profiles` | `id = 1` | single row, JSON-encoded string lists |
| `meal_entries` | `id` | `log_date` (`yyyy-MM-dd`) indexed, FK → foods cascade |
| `weight_logs` | `id` | unique `log_date` index |
| `water_logs` | `id` | `log_date` indexed |
| `app_settings` | `key` | preference/seed-version key-value store |
| `ai_settings` | `id = 1` | provider/model/flags; API key **never** here |

`beforeOpen` enables `PRAGMA foreign_keys = ON` and, on first creation, WAL.

## How to add version 2

1. Change `tables.dart`.
2. Bump `schemaVersion` to 2 in `app_database.dart`.
3. Extend `MigrationStrategy.onUpgrade`:

```dart
onUpgrade: (Migrator m, int from, int to) async {
  if (from < 2) {
    await m.addColumn(db.mealEntries, db.mealEntries.note);
    await m.createIndex(db.idxEntriesDate);
  }
},
```

4. Run `dart run build_runner build` (regenerates `app_database.g.dart`).
5. Add a migration test with `NativeDatabase.memory()` and an old schema,
   then update this document and `docs/TEST_REPORT.md`.

## Seed data versioning

`seed_loader.dart` reads `seed_version` from `app_settings` and only imports
when the JSON `version` is higher. Bump `version` in
`assets/seed_data/foods.json` when adding records so existing installs receive
the new set without duplicates (inserts use `insertOnConflictUpdate` on ids).
