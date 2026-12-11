# Session State

_Last updated: 2026-12-11_

## Current state
- Milestones 0 (foundation), 1 (Room + manual logging) and 2a (dynamic meals and snacks) are complete and verified.
- Next feature has **not** been started; the user decides what comes next.

## Git
- Branch `main`, no remote. Last commit: `ce03cd1 Add Room database and manual food logging`.
- **Uncommitted changes**: all of Milestone 2a (awaiting user approval to commit).

## Latest changes (Milestone 2a)
- Room DB v2. `meals` is now a *logged meal*: `category` (BREAKFAST/LUNCH/DINNER/SNACK/OTHER), optional custom `name`, `date`, `time`. No seeded rows any more.
- `food_entries` lost `date`/`time` (owned by the meal); `meal_id` FK is `ON DELETE CASCADE` (deleting a meal deletes its foods).
- Migration 1→2 (`core/database/Migrations.kt`): one meal per (old slot, day) with entries, timed at the earliest entry; the 4 seeded slots map to categories by `sort_order`, other slots become OTHER with their name as custom name. All entries preserved.
- Diary: "Add meal" FAB (dialog: category chips, custom name, date, time), per-meal card with time, kcal, macros, foods, "Add food", menu (edit/delete meal); meals sorted chronologically; day totals card.
- Food entry form no longer has meal/date/time; route is `FoodEntryRoute(entryId?, mealId?)`.

## Key technical decisions
- Single `:app` module, packages `core/{model,data,database,designsystem,ui}`, `feature/*`, `navigation`, `di`. Manual DI (`di/AppContainer.kt`), Navigation 3.
- Entries store a **nutrition snapshot**; `food_id` uses `ON DELETE SET NULL`. Unknown nutrients are `null` (UI "—", totals "≥ x").
- Dates/times stored as ISO text. Default category labels come from string resources (`mealLabel` in `core/ui/MealFormat.kt`), so they follow the device language.
- Toolchain: AGP 9.5.3, Gradle 9.9.4, compileSdk 37.2, minSdk 26.

## Relevant files
- `core/database/` (entities, DAOs, `CaloriqDatabase`, `Migrations.kt`), `core/data/repository/FoodLogRepository.kt`
- `core/model/Meal.kt`, `FoodEntry.kt`; `feature/diary/` (`DiaryScreen`, `MealDialog`, ViewModel); `feature/foodentry/`
- Schemas: `app/schemas/.../1.json`, `2.json`

## Tests (last run)
- Unit: 18 passed. Instrumented (emulator): 10 passed (incl. `MigrationTest` on a real v1 DB file). Lint clean; debug and release build OK.
- Run instrumented tests with `ANDROID_SERIAL=emulator-5554` (AVD `Medium_Phone_API_37.0`); never install on the physical phone connected over wireless ADB.

## Open issues / limitations
- A food cannot be moved to another meal (delete and re-add).
- No food library screen; only grams; Today summary card is a placeholder (needs goals, Milestone 3).
- No copy of meals/days, recents or favourites yet (Milestone 2b).

## Next step
- Commit Milestone 2a after user approval, then wait for the user to choose the next feature (`ROADMAP.md`). Context reset recommended.
