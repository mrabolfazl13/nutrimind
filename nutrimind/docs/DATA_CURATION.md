# Food data curation

## Current state

- `assets/seed_data/foods.json`, `version: 3`.
- **11,330 foods and 35,249 household portions** (as of this iteration).
- Two tiers:
  1. **Curated (457 records)** — rice/grains, bread, Iranian dishes, dairy,
     fruit, vegetables, legumes, nuts, meat, fish, drinks, fast food,
     international dishes, packaged goods and sweets. Sources: `usda` (USDA
     FoodData Central), `iran-fct` (Iranian food composition table),
     `recipe-calc` (computed from a documented recipe), `label` (manufacturer
     label). `confidence` 55–85; staples with a direct USDA match are
     `verified: true`.
  2. **Extended (10,873 records, `source: figfit`)** — imported from the
     [Fig Fit Persian food database](https://www.kaggle.com/datasets/amirparsadd/figfit-food-database)
     (CC BY-NC-SA 4.0). Covers Iranian dishes, branded packaged products and
     everyday foods that were missing from the curated list. `confidence: 55`,
     `verified: false`.

## Extended dataset import

Raw input: `foods.csv` and `food_units.csv` (not committed; place them in
`nutrimind/` to regenerate). `foods.csv` values are per 100 g; each row in
`food_units.csv` stores a household unit and a multiplier where
`grams = multiplier × 100`.

Import filters (records that fail are dropped, never patched with guesses):

- name 2–90 characters, containing Persian letters, and not `Unknown`;
- calories 0–900 kcal, protein/carbs/fat 0–100 g, sodium 0–20,000 mg,
  sugar/fibre 0–100 g;
- protein + carbs + fat ≤ 105 g;
- energy from macros within 0.70–1.35 of stated kcal (0.50–1.80 for
  high-fibre foods, where fibre inflates carbohydrate);
- 0 kcal accepted only when all macros are 0, or for water/tea/coffee with
  < 3 g macros;
- duplicate Persian names (after orthographic folding) and names already in
  the curated tier are skipped, so the curated values win.

Result: 10,873 of 15,854 rows kept. The 4,981 dropped rows either had no
macronutrient data (calories only), internally inconsistent energy labels, or
duplicated another record. They are intentionally not replaced with invented
values.

Portions: `گرم`/`100 گرم` units are skipped (the UI already accepts grams);
other units are converted to grams, clamped to 1–1000 g, de-duplicated by
label, and capped at 7 per food. A default portion is chosen by priority
(عدد، لیوان، استکان، کف دست، برش، قطعه، بسته، قاشق غذاخوری، پرس); foods with
no usable unit get a 100 g `پرس` default.

### Licence and attribution

The extended tier is distributed under **CC BY-NC-SA 4.0**. Attribution to
Fig Fit must remain in this repository and in the app's about/licences screen.
Share-alike applies to the adapted database. **Non-commercial use only**: a
paid/commercial release requires separate permission from the dataset
publisher. The curated tier is original work.

## Validation gate

`test/data/seed_data_test.dart` enforces on every commit:

- required fields present for all records;
- calories 0–900, macros 0–100 g/100 g, protein + carbs + fat ≤ 110 g;
- energy from macros within 0.70–1.35 of stated kcal for foods ≥ 60 kcal
  (high-fibre plant foods are exempt: fibre inflates carbohydrate);
- unique Persian names containing Persian letters;
- source non-empty, confidence 0–100, portion 1–1000 g;
- at least 450 foods, 1,000 portions, ≥ 15 foods in every category;
- every food has named portions, unique labels, one default matching
  `portionLabel`/`portionGrams`.

`test/database/seed_loader_test.dart` seeds an in-memory database and checks
counts, default uniqueness, idempotency and the v1 → v4 upgrade path.

## Adding curated records

1. Pick a category slice; take the closest documented recipe or reference
   entry and compute per-100 g values from the recipe weights.
2. Set `confidence` by evidence quality: 95–100 direct lab/USDA match,
   80–94 documented recipe, 60–79 label, 45–59 estimate from similar foods.
3. Add the food **and its portions** to `foods.json`, bump `version` and
   `SeedLoader.seedVersion`, run `flutter test test/data` and
   `flutter test test/database/seed_loader_test.dart`.
4. The loader inserts only missing foods/portions by Persian name, so existing
   installs upgrade without duplicates and user-created foods are untouched.
