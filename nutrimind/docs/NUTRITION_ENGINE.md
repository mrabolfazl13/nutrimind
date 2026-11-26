# Nutrition engine

Pure Dart in `lib/core/nutrition/`. Deterministic: same profile in, same
targets out. Unknown inputs stay `null` instead of being guessed.

## Pipeline

1. **BMR** — Mifflin-St Jeor:
   `10·kg + 6.25·cm − 5·age + s`, with `s = +5` male, `−161` female,
   `−78` for unspecified (midpoint, plus a caution flag).
2. **TDEE** = BMR × activity multiplier: 1.2 / 1.375 / 1.55 / 1.725 / 1.9.
3. **Goal adjustment** (only for adults, only with valid BMI):
   - lose weight: −250 kcal (BMI < 30), −500 (30–34.9), −750 (≥ 35)
   - build muscle: +300; gain weight: +400; maintain/quality/habit: 0.
4. **Safety clamps** — floor 1200 kcal (female) / 1500 (male), ceiling 4500.
   Underweight (BMI < 18.5) never receives a deficit. BMI ≥ 40 skips surplus.
   Minors (< 18) get no automatic deficit/surplus and a caution flag.
   Medical conditions and pregnancy/lactation block automatic targets.
5. **Protein** — g/kg by goal: lose 1.8, build 2.0, gain 1.6, maintain 1.4,
   quality 1.3, habit 1.2; +0.3 for high-protein diet; capped at 40% of energy.
6. **Fat** — 27% of energy (low-carb 33%, high-protein 25%, mediterranean 30%),
   never below 20% or above 40%.
7. **Carbs** — remaining energy, never negative (fat/protein are re-balanced).
8. **Fibre** — 14 g per 1000 kcal, clamped 15–40 g.
9. **Water** — 30 ml/kg + 350 ml activity bonus, clamped 1500–4000 ml,
   rounded to 50 ml.
10. **Expected weekly change** = Δkcal × 7 / 7700 kg, rounded to 0.05.

## Output

`NutritionTargets` carries bmr, tdee, calories, macros, fibre, water, bmi,
target bmi, expected weekly change, confidence, formula id, day type,
`explanation` (ordered `ExplainStep`s) and `safetyFlags`.

## Safety rules (explicit)

| Code | Trigger | Effect |
|---|---|---|
| `underweight` | BMI < 18.5 | no deficit, caution |
| `minor_profile` | age < 18 | no auto deficit/surplus |
| `medical_condition` | profile flag | auto target blocked |
| `pregnancy` | profile flag | auto target blocked |
| `calorie_floor` | target below floor | raised to floor |
| `calorie_ceiling` | target above 4500 | capped |
| `unknown_gender` | gender unspecified | midpoint BMR, lower confidence |
| `missing_anthropometrics` | missing age/height/weight | no auto targets |

## Explainability

Every number shown to the user can be traced: dashboard and settings both
render the same `explanation` list that the engine produced, plus the safety
flags. No hidden heuristics.

## Limits

The engine is a general adult estimator, not a medical device. It does not
diagnose, and the UI never promises a specific result. Users with conditions
are directed to a clinician.