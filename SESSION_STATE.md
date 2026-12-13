# Session State

_Last updated: 2026-12-13_

## Current state
- Milestones 0, 1, 2a and 2c are complete and committed.
- The 2c grams/millilitres issue is fixed, verified and committed.
- The bottom bar issue is fixed, verified and committed. No known issues from 2c remain.

## Git
- Branch `main`, no remote. Last code commit: `6c6c6c9 Fix form clipping above the keyboard next to the bottom bar`.
- No uncommitted changes.

## Latest change (bottom bar)
- With the keyboard open, the navigation bar height was reserved twice (below the content and again by `imePadding()`), leaving a gap and clipping the form. `CaloriqApp` now measures the space below `NavDisplay` and marks it as consumed insets; screens are unchanged.

## Earlier changes (units)
- `core/model/MeasureUnit.kt`: GRAM/MILLILITER and `amountInBasis` (converts only with density in g/ml).
- A food declares values per 100 g or per 100 ml (`nutritionUnit`, nullable = unknown) with optional density. Entries snapshot quantity, quantity unit, basis and density.
- Room v4 (`MIGRATION_3_4`, additive): old entries and manual foods are GRAM; imported foods get an unknown basis, chosen by the user on next use.
- OFF parser sets the basis only when `nutrition_data_per` and `product_quantity_unit` agree ("100g" alone proves nothing).
- UI: per 100 g / 100 ml chips, density field, g/ml chips when density is set, units in diary and search.

## Key technical decisions
- Single `:app` module, packages `core/{model,data,database,network,designsystem,ui}`, `feature/*`, `navigation`, `di`. Manual DI, Navigation 3.
- Column names `quantity_g` and `*_100g` are historical; the unit columns give their meaning.
- Entries store a **nutrition snapshot**; `food_id` is `ON DELETE SET NULL`. Unknown nutrients are `null`.
- OFF: Search-a-licious for text search, API v2 for barcodes; limits 10 search / 100 product requests per minute; User-Agent has no personal data. Data ODbL, photos CC BY-SA (attributed in UI).
- AGP 9.5.3, Gradle 9.9.4, compileSdk 37.2, minSdk 26.

## Tests (last run, 2026-12-13)
- Bottom bar fix: unit 38 passed, lint without errors, release build OK; emulator: entry/product screen with keyboard in light and dark, plus dark landscape. Instrumented tests not rerun (no data-layer change).
- Unit: 38 passed. Instrumented: 23 passed (incl. migrations 1→4). Lint without errors; release build OK.
- Emulator, live API: "Lapte integral 3,5%" opened as per 100 ml; 206 ml = 128 kcal; 206 g with density 1.03 = 124 kcal, saved and reopened.
- Run instrumented tests with `ANDROID_SERIAL=emulator-5554` (AVD `Medium_Phone_API_37.0`); never install on the physical phone connected over wireless ADB. They uninstall the app, wiping emulator data.

## Open issues / limitations
- Many OFF products have no reliable basis, so the user must pick 100 g or 100 ml.
- OFF provides no density; the user types it. Entries logged before v4 stay in grams, including liquids (edit them to correct).
- Product photos are offline only once seen; no food library screen; a food cannot move to another meal (2b).
- Implausible OFF values (kcal > 900, > 100 g per 100 g or > 200 g per 100 ml) are treated as unknown.

## Next step
- The user chooses the next task from `ROADMAP.md`; none has been started. Context reset recommended.
