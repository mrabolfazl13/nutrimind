# Progress log

## Delivered in this iteration

### Brand and delivery
- Custom product mark (cream leaf in a mint progress ring on deep teal) with
  legacy, round, adaptive and monochrome Android icons, plus branded pre-12
  and Android 12+ splash screens. Default framework icon/splash removed; no
  user-facing screen or launcher label names the implementation stack.
  Assets and regeneration steps in `docs/BRANDING.md`.
- GitHub Actions pipeline (`.github/workflows/android-release.yml`) analyzes,
  tests, builds signed arm64 APK + AAB and publishes a GitHub release on
  `v*` tags.

### Food database
- Seed expanded from 138 foods / 138 portions to **11,330 foods / 35,249
  household portions** (18 categories). Curated tier: 457 original records;
  extended tier: 10,873 Fig Fit records (CC BY-NC-SA 4.0) filtered for
  plausible energy/macros. Detailed provenance and filters in
  `docs/DATA_CURATION.md`.
- Every food now carries its **own household measures**: 47,642 units over
  15,784 names in `assets/seed_data/portions.json`, generated from
  `food_units.csv` by `tool/build_portions.py`. Calories are computed from
  the food's own measure ("یک کف دست", "یک پیمانه", "یک عدد") instead of
  asking for grams — see `docs/database/MIGRATIONS.md` for the payload shape.
- Seed loader v4: bulk batched inserts inside one transaction, portion rows
  with defaults, idempotent upgrades that add only missing foods/portions by
  Persian name and preserve user data. Seed version now **5** (measured
  portions merged in).
- New `other` (سایر غذاها) category for records the classifier cannot place.

### Core
- Flutter project (`ai.nutrimind.nutrimind`) with Material 3 theme, Vazirmatn,
  forced RTL, `fa_IR` localization.
- Drift schema v1: foods, portions, profile, meal entries, weight, water,
  settings, AI settings; indexes and foreign keys.
- Repositories: food (normalized search, favourites, custom food, barcode,
  delete with cascade), profile, diary (join + SQL totals + daily aggregation),
  weight, water, settings.
- Idempotent seed loader (11,330 foods + 35,249 portions, versioned).
- Nutrition engine with explanation and safety flags; units, weight trend
  (7-day moving average), adherence calculator.
- Backup service: JSON export, import, full user-data wipe.
- Optional AI: settings model, secure key store, OpenAI-compatible client,
  consent enforcement.
- Release signing: Gradle reads gitignored `android/key.properties`, falls back
  to debug signing when absent; APK verified with `apksigner` against the
  local keystore.

### UI
- Design system pass: one teal palette (`#0F766E` light / `#5ADCC4` dark),
  borderless cards on a soft shadow instead of outlined boxes, `AppRadius.xl`
  hero surfaces, `heroStart`/`heroEnd` gradient tokens, fade-forwards page
  transitions, floating rounded navigation bar with `extendBody`.
- Portion picker (`portion_sheet.dart`) replaces the gram-only sheet: unit
  chips with weight subtitles, per-kind ±step (1 for pieces, 0.5 for cups), a
  slider, and a gram escape hatch. The diary reconstructs the logged unit from
  stored grams with `bestMeasureFor`, so no entry has to persist a unit id.
- Onboarding: 5 steps, segmented step indicator, validation, live target
  preview, safety notes.
- Dashboard: centred ring hero with three stat dividers, macro tiles, compact
  water/weight cards, gradient insight card.
- Diary: Jalali week strip, per-meal cards with "۲ کف دست · ۶۰ گرم" portion
  lines, add/edit/delete through the portion picker.
- Search: debounced normalized search, batched portion loading (one query per
  result page, not per row), category chips, favourites, meal choice first in
  the detail sheet.
- Custom food sheet: name/category/macros/fiber/default portion, Persian or
  Latin digits, macro-vs-energy warning, local-only labelling; custom foods
  can be deleted from the detail sheet with a cascade confirmation dialog.
- Progress: gradient summary hero with goal-progress bar, pill range picker,
  chart legend, animated moving-average chart, adherence card with tinted
  notes, tile-based weigh-in list.
- Coach: local chat with an assistant avatar, pill composer, suggestion chips,
  typing indicator, footer privacy note.
- Settings: gradient identity card with live targets, pill theme selector,
  icon-led rows, tile-based data/privacy block.
- Update sheet: icon title, rounded progress bar, tinted release-notes panel.

### In-app updates
- Daily silent check against the public GitHub release feed (once per 24h,
  on by default and switchable in Settings); manual check from the About card.
- Shows current/latest version, release notes and size, downloads the arm64
  APK into the app cache with a progress bar, verifies the SHA-256 digest
  published by GitHub, then hands it to the Android package installer through
  a `FileProvider`. Guides the user to the unknown-sources setting when the
  permission is missing. The app stays fully usable when offline.
- Version is read from the installed package instead of being hard-coded.

### Quality
- `flutter analyze`: clean (0 issues).
- 237 tests: 196 engine/units/trend/adherence, 5 Jalali/search utilities,
  3 CSV formatting, 12 database integration, 8 seed-data validation,
  3 seed-loader integration, 7 update/versioning, 3 widget.
- Release APK built and inspected: 26.1 MB, `ai.nutrimind.nutrimind`
  0.1.0, minSdk 24, targetSdk 36, arm64, signed with the local release key
  (SHA-256 `19f4…f570`).
- Docs: README, setup, master plan, architecture, decisions, engine, data
  curation, test report, known issues, migrations.

## Next

1. Build the AAB once the SDK is reinstalled; re-enable R8; add x86_64 and
   armeabi-v7a ABIs.
2. Grow curated foods 138 → 1000 through the workflow in DATA_CURATION.
3. Optional: barcode camera scan, notifications scheduling, file-picker import.
4. Device QA: small screens, large font scale, TalkBack labels.
