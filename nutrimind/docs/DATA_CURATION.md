# Food data curation

## Current state

- `assets/seed_data/foods.json`, `version: 1`
- **138** curated records covering rice/grains, bread, Iranian dishes,
  dairy, fruit, vegetables, legumes, nuts, meat, fish, drinks, fast food,
  international dishes, packaged goods and sweets.
- Sources: `usda` (USDA FoodData Central), `iran-fct` (Iranian food
  composition table values), `recipe-calc` (computed from documented recipe
  ingredients), `label` (manufacturer label).
- `confidence` 45–100; only staple foods with a direct USDA match are marked
  `verified: true`.

## Why 138 and not 1000

The brief explicitly forbids inventing nutrition data to reach a count.
Real values require a source per record; generating plausible-looking macros
would poison the product's core promise. The gap is therefore a data task,
tracked openly, not a code shortcut.

## Validation gate

`test/data/seed_data_test.dart` enforces on every commit:

- required fields present for all records;
- calories 0–900, macros 0–100 g/100 g, sum ≤ 115 g;
- energy from macros within 0.70–1.35 of stated kcal for foods ≥ 60 kcal
  (low-energy plant foods are exempt: organic acids/fibre distort 4/4/9);
- unique Persian names containing Persian letters;
- source non-empty, confidence 0–100, portion 1–1000 g;
- coverage of the main Iranian food categories.

## Curation workflow to reach 1000

1. Pick a category slice (e.g. 80 Iranian stews/kebabs).
2. For each item take the closest documented recipe or reference entry;
   record the source id and compute per-100 g values from the recipe weights.
3. Set `confidence` by evidence quality: 95–100 direct lab/USDA match,
   80–94 documented recipe, 60–79 label, 45–59 estimate from similar foods.
4. Add to `foods.json`, bump `version`, update the database seed version, and
   run `flutter test test/data`. The loader replaces only when the version
   increases, so existing installs upgrade cleanly.
5. Never edit an existing record's numbers without a source; add a new
   versioned record instead when the reference changes materially.

## Portions

Each custom food gets a default portion row (`FoodPortions`). Seed foods use
`portionLabel`/`portionGrams` for household units (e.g. «یک کف دست», «یک
لیوان»). The UI presets 50/100/150/200/250 g and a 5–800 g slider.

## Attribution

Source codes are stored per record and displayed in the food detail sheet.
Before a public release, verify redistribution terms for each source and add
a NOTICE file.