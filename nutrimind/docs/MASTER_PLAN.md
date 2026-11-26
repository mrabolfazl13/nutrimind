# Master plan

## Product thesis

Calorie apps treat food as a number. NutriMind treats it as behaviour: it
explains every target, respects Persian/Iranian food reality, works with zero
connectivity and never turns the user's data into a product.

## Non-negotiable constraints

- No custom backend and no mandatory cloud service.
- Local first: local processing → local DB → on-device intelligence →
  optional external AI (explicit consent) → optional future account sync.
- Fully usable with no account, no network, no analytics.
- No WebView UI: Flutter widgets only.
- No invented nutrition values.

## Phases

| Phase | Scope | Status |
|---|---|---|
| 0 | Repository audit, constraints, decisions | Done |
| 1 | Foundation: Flutter app, theme, RTL, DB + Drift, routing | Done |
| 2 | Nutrition engine + 150+ scenario tests | Done |
| 3 | Food data foundation + curation pipeline | Partial — 138 curated foods, target 1000 |
| 4 | Product UI: onboarding, dashboard, diary, search, progress, settings | Done |
| 5 | Local coach + optional external AI adapter | Done (external path untested without a key) |
| 6 | QA, docs, release build | Tests/docs done; release APK built and signed with the local release key (arm64); AAB pending SDK reinstall |

### Phase 1 — foundation

- Material 3 design system with `NutritionColors` theme extension.
- Vazirmatn font, full `fa_IR` localization, forced RTL, Jalali dates.
- Drift schema v1 with indexes, foreign keys and WAL.
- GoRouter shell with five tabs plus a modal food-search route.

### Phase 2 — engine

- Pure Dart, no Flutter imports, deterministic output.
- Mifflin-St Jeor → TDEE → goal adjustment → safety clamps → macro split.
- Explain steps and safety flags travel with the result.
- 196 engine/units/trend/adherence tests.

### Phase 3 — data

- Idempotent seed loader reading `assets/seed_data/foods.json`.
- Every record carries `source`, `confidence`, `verified`; validation test
  rejects implausible values.
- **Gap:** 138 of 1000 records. The spec forbids fabricating data; the
  curation plan is in `docs/DATA_CURATION.md`.

### Phase 4 — UI

- 5-step onboarding with live target preview and safety notes.
- Dashboard: calorie ring, macros, water, weight trend, six meals, insight.
- Diary: date strip, per-meal sections, edit/delete, daily summary.
- Search: normalized Persian search, categories, favourites, portion sheet.
- Progress: custom weight chart with 7-day moving average, adherence report.
- Coach: local intent engine, suggestion chips, privacy banner.
- Settings: appearance, digits, profile editing, AI consent, backup/restore,
  wipe, formula explanation, licenses.

### Phase 5 — intelligence

- `LocalCoach` answers questions about remaining calories, protein, water,
  weight trend, hunger, snacks, training, sleep, plateaus, medical caution.
- `AiService` + `OpenAiCompatibleClient` behind two switches (consent and
  online). API key in platform secure storage, never in SQLite.

### Phase 6 — remaining

- Produce the AAB (config ready; first run hit a local SDK/disk failure),
  re-enable R8, add remaining ABIs.
- Grow the curated food set to 1000 with the same source/confidence policy.
- Optional: barcode camera scanning, notifications scheduler, CSV export.
