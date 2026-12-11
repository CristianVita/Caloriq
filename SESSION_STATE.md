# Session State

_Last updated: 2026-12-11_

## Current state
- Milestone 0 (foundation) and Milestone 1 (Room database and manual food logging) are complete and verified.
- Next milestone has **not** been started; the user decides what comes next.

## Git
- Branch `main`, no remote. Commits: `58805a2 Initial project foundation`, then `Add Room database and manual food logging` (Milestone 1, includes this file; see `git log -1`).
- No uncommitted changes at the time of writing. Commit only with user approval.

## Latest changes (Milestone 1)
- Room DB v1: `foods` (reusable, with `source`/`external_id`/`barcode` for future imports), `meals` (unlimited, `sort_order`; seeded Breakfast/Lunch/Dinner/Snack), `food_entries` (date, time, grams, meal).
- Manual entry form: name, kcal, protein, carbs, fat (required) and fiber (optional) per 100 g, plus grams from the kitchen scale, meal, date and time; live calculated totals.
- Diary: day navigation, entries grouped by meal, meal and day totals, edit and delete (with confirmation).

## Key technical decisions
- Single `:app` module, packages `core/{model,data,database,designsystem,ui}`, `feature/*`, `navigation`, `di`.
- Manual DI (`di/AppContainer.kt`), no Hilt. Navigation 3 with per-tab back stacks (`navigation/CaloriqNavigator.kt`).
- Entries store a **nutrition snapshot** (name and per-100 g values); `food_id` uses `ON DELETE SET NULL`. Editing an entry never changes the food row.
- Unknown nutrients are `null`, never 0. UI shows "—"; incomplete totals are shown as "≥ x" (`NutrientTotal.isComplete`).
- Dates and times are stored as ISO text (`LocalDate`, `HH:mm`) for sortable range queries and exports.
- Identical manual foods are reused (`FoodDao.findManualFood`).
- Toolchain: AGP 9.5.3 (built-in Kotlin 2.5), Gradle 9.9.4, compileSdk 37.2, targetSdk 37, minSdk 26.

## Relevant files
- `core/database/` (entities, DAOs, `CaloriqDatabase`, `Converters`), `core/data/repository/FoodLogRepository.kt`
- `core/model/NutritionFacts.kt`, `FoodEntry.kt`
- `feature/foodentry/` (form, validation, ViewModel), `feature/diary/`
- Schema: `app/schemas/.../1.json`

## Tests (last run)
- Unit tests: 18 passed, 0 failed.
- Room instrumented tests: 6 passed, 0 failed (emulator only).
- Lint: no issues. Debug and release builds succeed.
- Run instrumented tests with `ANDROID_SERIAL=emulator-5554`: the user's physical phone is also connected over wireless ADB, so never install on it.

## Open issues / limitations
- No food library screen yet (browse, edit, delete foods).
- Only grams; no millilitres or servings.
- The Today summary card is still a placeholder (needs goals, Milestone 3).
- Default meal names are stored in the device language at first launch.
- Migration tests are not needed until schema v2.

## Next step
- Wait for the user to choose the next feature (see `ROADMAP.md`).
