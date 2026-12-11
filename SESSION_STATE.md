# Session State

_Last updated: 2026-12-11_

## Current state
- Milestones 0, 1, 2a and 2c (Open Food Facts food database) are complete, verified and committed.
- Next feature has **not** been started; the user decides what comes next.

## Git
- Branch `main`, no remote. Last commit: `4f830f5 Add Open Food Facts food database (Room schema v3)` (Milestone 2c).
- Milestone 2c committed (see latest commit); no uncommitted changes after the commit that includes this file.

## Latest changes (Milestone 2c)
- Diary "Add food" now opens `FoodSearchRoute(mealId)`; from there: saved food → `FoodEntryRoute(foodId)`, online product → `FoodEntryRoute(barcode)`, or manual → `FoodEntryRoute(mealId)`. Saving returns to the diary.
- Room v3 (`MIGRATION_2_3`): `foods` + `food_entries` gain `saturated_fat/sugars/salt_g_100g`; `foods` gain `image_url`, `is_corrected`, `last_used_at`; unique index on `foods.barcode`.
- `core/network`: `OpenFoodFactsApi` (HttpURLConnection, no new HTTP lib) + `OpenFoodFactsParser` (kotlinx-serialization-json, the only new dependency) + `SearchText` (diacritics removal, barcode detection).
- Text search uses Search-a-licious (`search.openfoodfacts.org`, query `a AND b [AND countries:"en:romania"]`); barcode uses `world.openfoodfacts.org/api/v2/product`. Two search requests per query (Romania-only + world), merged Romania-first. Server mishandles diacritics, so queries are normalised client-side.
- `FoodCatalogRepository`: local search (in-memory, diacritics-insensitive), online search with LRU+TTL cache, 60 s cooldown after HTTP 429, `saveFood` (dedupe by barcode, corrections update the saved food and set `is_corrected`; logged entries keep their own snapshot).
- Entry form: optional saturated fat, sugars, salt; imported products may leave kcal/macros blank (stay `null`); manual foods still require them. Editing an existing entry changes only its snapshot.
- `RemoteImage`: own small loader (https only, memory + disk cache in `cacheDir/product_images`), no Coil.

## Key technical decisions
- Single `:app` module, packages `core/{model,data,database,network,designsystem,ui}`, `feature/*`, `navigation`, `di`. Manual DI (`di/AppContainer.kt`), Navigation 3.
- Entries store a **nutrition snapshot**; `food_id` uses `ON DELETE SET NULL`. Unknown nutrients are `null` (UI "—", totals "≥ x").
- OFF API limits: 10 search / 100 product requests per minute; User-Agent `Caloriq/0.1 (Android food diary)` (no personal data). Data ODbL, photos CC BY-SA; attribution is shown in the UI.
- Toolchain: AGP 9.5.3, Gradle 9.9.4, compileSdk 37.2, minSdk 26.

## Tests (last run)
- Unit: 30 passed. Instrumented (emulator): 20 passed (incl. migration 1→2→3 and `FoodCatalogRepositoryTest` with a fake API). Lint clean; debug and release builds OK.
- Manually verified on the emulator against the live API: search "lapte zuzu", product screen with photo, logging 200 g (124 kcal in the diary), offline message.
- Run instrumented tests with `ANDROID_SERIAL=emulator-5554` (AVD `Medium_Phone_API_37.0`); never install on the physical phone connected over wireless ADB.

## Open issues / limitations
- **To fix (in ROADMAP):** distinct grams vs millilitres with no implicit conversion (liquids are per 100 ml but logged as grams).
- **To fix (in ROADMAP):** bottom navigation bar overlaps the food entry / product screen content.
- Product photos are not available offline until seen once; online search needs internet (saved foods work offline).
- No food library screen to browse/edit/delete saved foods; no product reporting back to Open Food Facts.
- Open Food Facts data can be wrong or incomplete; implausible values (kcal > 900, > 100 g/100 g) are treated as unknown.
- A food cannot be moved to another meal (ROADMAP 2b).

## Next step
- Wait for the user to commit/approve and choose the next feature (`ROADMAP.md`). Context reset recommended.
