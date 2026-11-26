# Architecture decisions

Short ADR-style records. Each entry states the decision, the reason, and the
consequence.

## ADR-001 — No backend, local-only data
**Decision:** SQLite via Drift on the device; no server, no mandatory cloud.
**Why:** the product must work with no account, no internet and no data
leaving the device. **Consequence:** sync/account features remain optional
future work; backups are local JSON files.

## ADR-002 — Drift over raw sqflite
**Decision:** Drift with generated typed queries and migrations.
**Why:** compile-time checked SQL, transactions, streams, testability with an
in-memory executor. **Consequence:** `build_runner` is required after schema
changes.

## ADR-003 — Riverpod for state
**Decision:** Riverpod providers as the composition root.
**Why:** explicit dependencies, easy overrides in tests, streams compose
without `BuildContext`. **Consequence:** feature widgets read providers rather
than repositories directly.

## ADR-004 — Pure-Dart nutrition engine
**Decision:** no Flutter imports in `core/nutrition`.
**Why:** the most safety-critical logic must be testable without a widget
binding and reusable by future clients. **Consequence:** formatting lives in
the UI layer, not the engine.

## ADR-005 — Persian digits only at render time
**Decision:** store and compute with Latin digits; shape to Persian in
`Formatting`/`toPersianDigits`; accept both on input via `toLatinDigits`.
**Why:** mixing digit systems breaks parsing, search and tests.

## ADR-006 — Search normalization instead of exact matching
**Decision:** `buildSearchKey` folds ي→ی, ك→ک, ة→ه, أإآ→ا, strips ZWNJ and
diacritics; stored in an indexed column.
**Why:** users type Arabic letters on Persian keyboards. **Consequence:** the
seed/test fixtures must compute the same key.

## ADR-007 — Curated seed with provenance, never synthetic numbers
**Decision:** every food has `source`, `confidence` and `verified`; the seed
loader is idempotent and versioned.
**Why:** fabricated nutrition data is worse than missing data. **Consequence:**
the 1000-record goal is a curation milestone, not a code milestone; the current
set is 138 records.

## ADR-008 — Local coach first, external AI opt-in
**Decision:** `LocalCoach` implements intents in Dart; `AiService` is a
separate adapter behind consent + online switches; API key in secure storage.
**Why:** intelligence must not require network or an account. **Consequence:**
the external path is intentionally untested without a user key and is labelled
as optional in Settings.

## ADR-009 — Authored RTL, not mirrored LTR
**Decision:** `Directionality.rtl` at the app root, RTL-aware widgets, Jalali
dates, Persian copy written directly in Dart.
**Why:** auto-mirroring produces wrong alignment for numerals and icons.

## ADR-010 — Soft-delete avoided; explicit destructive actions
**Decision:** deleting a meal entry deletes it; deleting a custom food
cascades to its entries by schema design; wiping data requires a confirm
dialog and is documented.
**Why:** predictable storage with no hidden tombstones; the risk is surfaced in
the UI.

## ADR-011 — No notification scheduler in v0.1.0
**Decision:** reminder preferences persist but no OS notifications are
scheduled yet.
**Why:** adding a plugin without the ability to test on a device would be a
silent failure; honesty beats a dead toggle. **Consequence:** tracked as a
known issue.