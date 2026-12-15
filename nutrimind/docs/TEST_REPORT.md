# Test report

Command: `flutter test` (Flutter 3.47.2 / Dart 3.13.2, Windows).

**Result: 237 tests, 237 passed, 0 failed.**

| Suite | Tests | Covers |
|---|---|---|
| `test/nutrition/engine_matrix_test.dart` | 150 | generated profile matrix: every goal × activity × diet × gender, bounds, floors, ceilings, macro consistency |
| `test/nutrition/engine_reference_test.dart` | 27 | hand-computed BMR/TDEE references, safety rules, determinism, explanation |
| `test/nutrition/units_test.dart` | 8 | grams/kg/ml/density/piece/tablespoon, invalid input |
| `test/nutrition/weight_trend_test.dart` | 6 | empty, invalid, duplicates, smoothing, slope, insufficient history |
| `test/nutrition/adherence_test.dart` | 5 | logging rate, compliance rates, notes |
| `test/core/dates_test.dart` | 5 | Jalali round-trips, digit shaping, search folding, date keys |
| `test/core/csv_export_test.dart` | 3 | RFC 4180 escaping, BOM/CRLF output, Persian header, empty diary |
| `test/database/repositories_test.dart` | 12 | CRUD, normalized search, custom food, repository delete cascade, cross-day export query, totals, transactions rollback, weight uniqueness, water reset |
| `test/data/seed_data_test.dart` | 8 | schema of seed, plausibility, energy consistency, unique names, category coverage, portion defaults, dataset breadth |
| `test/core/update_test.dart` | 7 | numeric version ordering, v/build metadata, arm64 asset choice, digest parsing, missing APK, release note cleanup |
| `test/nutrition/portions_test.dart` | 18 | label → kind classification, curated default wins, automatic default, dedupe, ordering, invalid weights dropped, `gramsFor`, per-kind steps/limits, `bestMeasureFor` round-trip from stored grams |
| `test/database/seed_loader_test.dart` | 4 | first-launch seeding, measured portions merged from `portions.json`, exactly one default per food, idempotency, v1 → v5 upgrade without duplicates |
| `test/widget/app_smoke_test.dart` | 3 | design-system render, app boots into onboarding, custom food creation flow with in-memory DB |

## What is verified

- Engine output is deterministic and always positive, with calorie floor and
  ceiling respected and macros summing to the calorie target.
- Underweight, minor, pregnant and medical profiles never receive unsafe
  automatic targets.
- Persian search folds Arabic letters and ZWNJ; custom foods match by barcode.
- Foreign-key cascade removes diary rows with a deleted food, including when
  the deletion goes through `FoodRepository.deleteFood`.
- A user can create a custom food from the search screen (name + energy, empty
  macros treated as zero) and it is persisted; the sheet validates Persian and
  Latin digits.
- CSV export escapes commas/quotes/newlines, writes a UTF-8 BOM and CRLF rows
  with Latin digits, and reads entries across all days oldest first.
- Transactions roll back on failure.
- Seed data (11,330 foods / 35,249 curated portions) has no duplicate names,
  no implausible values, no energy mismatches above the documented tolerance,
  and every food has exactly one default household portion.
- Seeding is idempotent and upgrades a v1 database without duplicate foods,
  adding both the missing foods and their measured units; after seeding every
  food still has exactly one default portion even when both curated and
  measured candidates exist.
- Portion reconstruction: a logged weight in grams resolves back to the exact
  household measure it came from ("۲ کف دست" → 60 g → "۲ کف دست").
- The widget tree boots with the real router, theme and localization.

## Not covered yet

- The 2025 UI/UX pass (theme tokens, portion picker, rewritten progress,
  coach, settings, onboarding and update sheets) has **not** been verified with
  `flutter analyze` / `flutter test`: no Flutter SDK was available on the
  machine that made the change. Static checks (brace/paren balance, symbol
  greps) passed, but treat the analysis and test counts above as the last
  verified run, not as a claim about the current tree.
- Golden/visual regression tests and screenshots.
- Real-device widget tests (integration_test); the release APK was built and
  inspected with `aapt`, but not installed on a device here.
- External AI client (requires a key and network; intentionally opt-in).
- Update download/install against a real release on a physical device (the
  parser and version comparison are unit-tested; the installer path is
  exercised only through the Android build).
- Accessibility audit (TalkBack, 200% font scale).

## Android artifact

`flutter build apk --release --target-platform android-arm64` produced
`build/app/outputs/flutter-apk/app-release.apk` (26.1 MB). `aapt dump badging`
verified:

```text
package: ai.nutrimind.nutrimind  versionCode 1  versionName 0.1.0
sdkVersion 24  targetSdkVersion 36  compileSdkVersion 36
application-label: NutriMind
uses-permission: android.permission.INTERNET
```

`apksigner verify --print-certs` confirms the release key, not the debug key:

```text
Signer #1 certificate DN: CN=NutriMind, OU=Mobile, O=NutriMind, L=Tehran, C=IR
Signer #1 certificate SHA-256: 19f46a1a5ce48785b5b1b2481643d9fc172931be7b40c77e54a92a45759af570
```

The APK carries Flutter/Dart code for arm64 only. The AAB task is configured
but needs the NDK; see `docs/KNOWN_ISSUES.md` and `docs/SETUP.md`.

## Static analysis

`flutter analyze` → `No issues found!`
