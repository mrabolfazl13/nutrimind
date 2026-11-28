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
- Seed loader v4: bulk batched inserts inside one transaction, portion rows
  with defaults, idempotent upgrades that add only missing foods/portions by
  Persian name and preserve user data.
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
- Onboarding: 5 steps, validation, live target preview, safety notes.
- Dashboard: caloric ring, macros, water, weight trend, six meal rows,
  coach insight, pull-to-refresh.
- Diary: Jalali week strip, per-meal cards, add/edit/delete, sticky totals.
- Search: debounced normalized search, category chips, favourites, detail
  sheet with meal choice, portion presets and slider.
- Custom food sheet: name/category/macros/fiber/default portion, Persian or
  Latin digits, macro-vs-energy warning, local-only labelling; custom foods
  can be deleted from the detail sheet with a cascade confirmation dialog.
- Progress: animated custom-painted weight chart with moving average, range
  selector, adherence report, weigh-in dialog, log list.
- Coach: local chat, suggestion chips, typing indicator, privacy banner.
- Settings: theme, digits, profile editing, AI consent sheet, JSON
  backup/restore, CSV export of all diary rows (RFC 4180, UTF-8 BOM, saved to
  app documents), wipe, formula explanation, in-app update sheet, licenses.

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
