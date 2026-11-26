# Test report

Command: `flutter test` (Flutter 3.47.2 / Dart 3.13.2, Windows).

**Result: 219 tests, 219 passed, 0 failed.**

| Suite | Tests | Covers |
|---|---|---|
| `test/nutrition/engine_matrix_test.dart` | 150 | generated profile matrix: every goal × activity × diet × gender, bounds, floors, ceilings, macro consistency |
| `test/nutrition/engine_reference_test.dart` | 27 | hand-computed BMR/TDEE references, safety rules, determinism, explanation |
| `test/nutrition/units_test.dart` | 8 | grams/kg/ml/density/piece/tablespoon, invalid input |
| `test/nutrition/weight_trend_test.dart` | 6 | empty, invalid, duplicates, smoothing, slope, insufficient history |
| `test/nutrition/adherence_test.dart` | 5 | logging rate, compliance rates, notes |
| `test/core/dates_test.dart` | 5 | Jalali round-trips, digit shaping, search folding, date keys |
| `test/database/repositories_test.dart` | 10 | CRUD, normalized search, custom food, cascade, totals, transactions rollback, weight uniqueness, water reset |
| `test/data/seed_data_test.dart` | 6 | schema of seed, plausibility, energy consistency, unique names, category coverage |
| `test/widget/app_smoke_test.dart` | 2 | design-system render, app boots into onboarding with in-memory DB |

## What is verified

- Engine output is deterministic and always positive, with calorie floor and
  ceiling respected and macros summing to the calorie target.
- Underweight, minor, pregnant and medical profiles never receive unsafe
  automatic targets.
- Persian search folds Arabic letters and ZWNJ; custom foods match by barcode.
- Foreign-key cascade removes diary rows with a deleted food.
- Transactions roll back on failure.
- Seed data has no duplicate names, no implausible values and no energy
  mismatches above the documented tolerance.
- The widget tree boots with the real router, theme and localization.

## Not covered yet

- Golden/visual regression tests and screenshots.
- Real-device widget tests (integration_test); the release APK was built and
  inspected with `aapt`, but not installed on a device here.
- External AI client (requires a key and network; intentionally opt-in).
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

The APK is debug-signed and carries Flutter/Dart code for arm64 only; see
`docs/KNOWN_ISSUES.md` and `docs/SETUP.md`.

## Static analysis

`flutter analyze` → `No issues found!`
