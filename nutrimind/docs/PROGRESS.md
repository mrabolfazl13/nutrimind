# Progress log

## Delivered in this iteration

### Core
- Flutter project (`ai.nutrimind.nutrimind`) with Material 3 theme, Vazirmatn,
  forced RTL, `fa_IR` localization.
- Drift schema v1: foods, portions, profile, meal entries, weight, water,
  settings, AI settings; indexes and foreign keys.
- Repositories: food (normalized search, favourites, custom food, barcode),
  profile, diary (join + SQL totals + daily aggregation), weight, water,
  settings.
- Idempotent seed loader (138 foods, versioned).
- Nutrition engine with explanation and safety flags; units, weight trend
  (7-day moving average), adherence calculator.
- Backup service: JSON export, import, full user-data wipe.
- Optional AI: settings model, secure key store, OpenAI-compatible client,
  consent enforcement.

### UI
- Onboarding: 5 steps, validation, live target preview, safety notes.
- Dashboard: caloric ring, macros, water, weight trend, six meal rows,
  coach insight, pull-to-refresh.
- Diary: Jalali week strip, per-meal cards, add/edit/delete, sticky totals.
- Search: debounced normalized search, category chips, favourites, detail
  sheet with meal choice, portion presets and slider.
- Progress: animated custom-painted weight chart with moving average, range
  selector, adherence report, weigh-in dialog, log list.
- Coach: local chat, suggestion chips, typing indicator, privacy banner.
- Settings: theme, digits, profile editing, AI consent sheet, backup/restore,
  wipe, formula explanation, licenses.

### Quality
- `flutter analyze`: clean (0 issues).
- 219 tests: 196 engine/units/trend/adherence, 5 Jalali/search utilities,
  10 database integration, 6 seed-data validation, 2 widget smoke.
- Release APK built and inspected: 26.1 MB, `ai.nutrimind.nutrimind`
  0.1.0, minSdk 24, targetSdk 36, arm64, debug-signed (see SETUP).
- Docs: README, setup, master plan, architecture, decisions, engine, data
  curation, test report, known issues, migrations.

## Next

1. Configure release signing and build an AAB; re-enable R8; add x86_64
   and armeabi-v7a ABIs.
2. Grow curated foods 138 → 1000 through the workflow in DATA_CURATION.
3. Optional: barcode camera scan, notifications scheduling, CSV export.
4. Device QA: small screens, large font scale, TalkBack labels.