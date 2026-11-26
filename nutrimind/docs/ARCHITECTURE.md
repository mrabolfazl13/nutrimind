# Architecture

## Shape

```
lib/
  main.dart                 boot: DB → seed → preferences → ProviderScope
  app/
    app.dart                MaterialApp.router, fa_IR, RTL
    providers.dart          Riverpod wiring (single source of truth)
    router/app_router.dart  StatefulShellRoute + /search + /onboarding
    theme/app_theme.dart    design tokens, light/dark themes
    preferences.dart        typed, persisted UI preferences
    formatting.dart         numbers/units/dates → Persian display
    ui/                     reusable widgets (cards, ring, bars, states)
  core/
    database/               Drift schema, repositories, seed loader
    nutrition/              pure-Dart engine, models, units, trends
    ai/                     optional external adapter + secure key store
    services/backup_service.dart
    utils/                  Persian text folding, Jalali dates
  features/
    onboarding/ dashboard/ diary/ foods/ progress/ coach/ settings/ meals/
```

## Layers and dependency direction

```
features (UI) ──▶ app (providers/state) ──▶ core (domain, data)
      │                                        ▲
      └──────────── widgets / theme ───────────┘
```

- `core/nutrition` has **no** Flutter/database imports, so it is testable in
  plain Dart and cannot accidentally depend on UI state.
- Repositories are the only code that talks to Drift; widgets never issue SQL.
- `providers.dart` is the composition root; tests override `databaseProvider`
  with an in-memory executor.

## State

| Provider | Kind | Purpose |
|---|---|---|
| `databaseProvider` | Provider | overridden in `main()` |
| `profileProvider` | Stream | single-row profile |
| `nutritionEvaluationProvider` | Provider | targets + explanation, recomputed from profile |
| `selectedDayProvider` | Notifier | current diary day |
| `diaryEntriesProvider(day)` | Stream.family | entries joined with foods |
| `diaryTotalsProvider(day)` | Stream.family | SQL totals |
| `waterProvider(day)` | Stream.family | millilitres |
| `weightLogsProvider` | Stream | all weigh-ins, newest first |
| `foodSearchProvider(query)` | Future.family | normalized search |
| `preferencesProvider` | Notifier | theme, digits, reminders |
| `aiConfigProvider` | Stream | provider/model/consent |

## Data flow

1. Widget watches a provider.
2. Provider composes repository streams / engine output.
3. Repository runs typed Drift queries (indexes on `search_key`, `log_date`,
   `food_id`, `category`, `barcode`).
4. Engine converts `NutritionProfile` → `NutritionTargets` with explanation.

## Offline and privacy

- All writes go to the on-device SQLite file.
- Backup is a JSON file in the app documents directory; restore reads the
  newest one. No upload endpoint exists in the codebase.
- External AI is a separate, default-off path guarded by two flags and a
  secure-storage key; the UI states exactly what would be sent.

## Design system

- 4-pt spacing scale (`AppSpacing`), radii 12/18/24/pill.
- Vazirmatn (bundled), display/headline/body/label tuning for Persian.
- Semantic `NutritionColors` for calories/protein/carbs/fat/fiber/water.
- Every screen handles loading, empty and error states explicitly.

## Routing

`StatefulShellRoute.indexedStack` keeps tab state: خانه، دفتر غذا، پیشرفت،
مربی، تنظیمات. `/search` sits on the root navigator with `meal`/`date` query
parameters so the diary and dashboard can open it with context.

## Persistence

SQLite via Drift; schema version 1; foreign keys ON; WAL after creation.
Custom foods cascade-delete their diary entries by design (documented in
`docs/database/MIGRATIONS.md`).