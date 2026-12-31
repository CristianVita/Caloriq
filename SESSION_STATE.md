# Session State

_Last updated: 2026-12-31_

## Current state
- Milestones 0, 1, 2a, 2c, 7 and 8a are committed and pushed. Daily goals (Milestone 3, first part) are committed and pushed.

## Flutter port (branch `flutter`, worktree `C:\dev\Caloriq-flutter`)
- Approved plan: 0 empty app + unsigned iOS IPA, 1 pure logic, 2 data (same schema as Room v4, sqflite) + import, 3 UI, 4 camera + Claude share, 5 move the real data + iOS release.
- Stage 0: `flutter/` (id `com.caloriq.app`, Android label "Caloriq", minSdk 26), `.github/workflows/ios.yml`. IPA built by GitHub Actions on each push to `flutter`.
- Stage 1: `flutter/lib/domain/` and `test/domain_test.dart`; 40 tests pass, analyze clean.
- Stage 2: `flutter/lib/data/`, `flutter/lib/network/`; sqflite with the Room v4 schema, repositories, basic foods, Open Food Facts, settings, `importKotlinDatabase` (keeps ids; settings from an extra `kotlin_prefs` table). 85 tests pass, analyze clean, debug APK builds. Online search not tried against the real service; no import of the real phone data yet; no UI wiring or file picker.
- Stage 3: `flutter/lib/ui/` (no state-management package; `AppScope` passes the repositories, one navigator per tab). "Import database" in Settings (`file_selector`). Added `intl`, `flutter_localizations`, `dynamic_color` 1.8.1 (2.x does not compile with this Flutter). Of the add options only Manual exists until stage 4.
- Checked: 90 tests, analyze, debug APK; on emulator side by side with Kotlin, same test data imported, same figures. Not checked: iPhone, tablet layout, dynamic colour on/off, online search from the UI.
- Stage 4: scan (`mobile_scanner`, `data/barcode_scan.dart`), photo and description (`image_picker`, `platform/`, `ui/estimate_screen.dart`; photo re-encoded with `image` to drop location). Android opens the Claude app directly (channel `caloriq/platform` in `MainActivity`); iOS uses the share menu (`share_plus`).
- Checked: 93 tests, analyze; release APK on emulator: scan to Open Food Facts to form, camera photo, "Claude not installed", refused permission. Not checked: the real Claude app, gallery picker, torch, anything on iOS (also UPC-E values from Apple's scanner).
- Data move: copy `caloriq.db` from the debug build with `adb run-as` (no Kotlin change, no uninstall); add goals and theme to the copy; Flutter imports it.
- Data move done 2026-12-30: Flutter release build installed on the phone next to the Kotlin debug app; database copy imported, day totals and goals match. The Kotlin app is left as a fallback; the two do not sync, and a new import would replace newer entries.
- iOS test pre-release `v0.1.0-ios-test.4` (IPA from commit 82d1d37) on GitHub; not yet run on a real iPhone.
- Backup: Settings > Export backup / Restore backup (`data/backup.dart`, `platform/backup_file.dart`). One database file with all rows and `kotlin_prefs`, restored by the same code as the Kotlin import; not encrypted. Android uses the system "save as" picker, iOS the share menu. 94 tests, analyze, release build; emulator: export, clear app, restore, export again, identical rows. Not yet on the phone or checked on iOS.
- Next: user tries Claude round trip and scanning on the phone; feedback from the iPhone tester.
- Weight tracker (Progress tab): `domain/weight.dart`, `data/weight_repository.dart`, `ui/progress_screen.dart` (own chart, no new dependency). Database version 5 adds `weight_entries`; Kotlin v4 files still import, and files without weights leave them alone. Backups include weights.
- App icon: the Kotlin vectors on Android; iOS PNGs rendered from the same geometry.
- Checked: 98 tests, analyze, release build; emulator: update over version 4, add weights, chart, export (version 5 with weights), icon. Not yet on the phone, not on iOS.
- Quick add: `ui/quick_add.dart` in Add food; saved meals are saved from the Diary meal menu. Database version 6 adds `saved_meals` (JSON snapshots), included in backups.
- Calories on Progress: `domain/calorie_stats.dart`, `ui/calorie_card.dart`; today is left out of the figures.
- Reminders (Settings, off by default): `domain/reminders.dart`, `data/reminder_scheduler.dart`, `platform/notifications.dart`; 14 days scheduled ahead, rebuilt after each change and on resume. `flutter_local_notifications` pinned to 22.x (23 needs compileSdk 37).
- Checked: 102 tests, analyze, release build; emulator: repeat, saved meal, prefilled amount, chart, a reminder that fired. Installed on the Android phone; not on iOS; not committed.
- Today has its own card (`ui/today_summary.dart`): calorie ring, macro rings, macro split; Diary keeps `day_summary.dart`. The user approved it as seen in the dark theme.
- DB version 7 adds `water_entries` and `recipes`; older APKs cannot be reinstalled.
- Automatic backup (`data/auto_backup.dart`, SAF folder, one file a day, 7 kept) and widget (`CaloriqWidget.kt`, `data/widget_updater.dart`) are Android only.
- Water: 250 ml glasses, goal 2000 ml. Recipes: ingredients from saved or basic foods; a portion is logged as an entry without a food row.
- Checked: 107 tests, analyze, release build, emulator (backup file, water, recipe, widget). Installed on the phone (screen locked, not seen there). Committed and pushed.
- Sport: `domain/activity.dart` (list, MET estimates), `data/activity_repository.dart`, `ui/{sport_card,activity_screen}.dart`; DB version 10 (`activity_entries` with `done`, `plan`, `ask_at`; `activity_plans`); setting "Add burned calories" off by default. The "+" button opens `ui/add_sheet.dart` (food, activity, water, weight) on the shown day; Diary shows Sport and Water; a future activity is only planned, confirmed (intensity, duration) on or after its day. 116 tests, analyze, release build, emulator; installed on the phone. Committed and pushed to `flutter`. Then added (committed and pushed): repeat on weekdays or every N days (8 weeks ahead) and a "did you go?" notification with Yes/No; 119 tests, emulator (notification fired, Yes from a closed app). `data_test` "a watcher sees later writes" failed once, passes alone and on rerun. Idea, not approved: take workouts from training-tracker or Health Connect.
- Settings privacy texts reworded (the phone's own backup may keep a copy; Android backup stays on).
- Excel export (committed and pushed): Settings > Export to Excel, `data/report.dart` + `data/xlsx.dart` (own writer on `archive`, already a transitive dependency), Romanian headings, sheets "Zile" and "Jurnal", sent through the share menu. A sample opened fine in Excel.
- UI stays in English. UI changes wanted after stage 3 starts go into Flutter only.

## Latest change (UI redesign, committed locally; installed on the phone 2026-12-29)
- User asked for: not like Eat&Track, more colour and contrast, animations. Rings removed (`DonutChart` deleted).
- `core/ui/DaySummary.kt` (Today + Diary), coloured collapsible meal cards with tinted shadows, compact top bar, slide/fade transitions.
- "+" uses `core/model/PendingMeal.kt` (negative meal id; `FoodLogRepository.logFood` finds or creates the meal). Add food: meal picker, four icon actions.
- Checked: unit 59, instrumented 29, lint, debug and release build (needed `-Pksp.incremental=false` once); on emulator "+" logging, light/dark, fold.
- Not checked: animations by eye, over-goal colours, photo/describe/scan from "+".
- Idea for the main session: take Nutrily as a reference for the photo and scan flow.

## Previous change (move/copy food, committed)
- Diary food row menu "Edit meal menu": move or copy to a meal on any day, or to a new meal (source meal's time). `MealTarget`, `FoodLogRepository.moveEntry/copyEntry`, `feature/diary/TransferFoodDialog.kt`. No schema change.
- Checked: unit tests, instrumented 28 passed (emulator), lint, debug and release build; on emulator copy to tomorrow and move to a new snack. Installed on the phone 2026-12-29.

## Previous change (diary rings, committed)
- Diary day card: goal ring + macro bars when goals are set, else macro donut; each meal has a macro donut (`core/designsystem/component/DonutChart.kt`, `feature/diary/MacroShares.kt`). No split is shown if a macro is unknown.
- Checked: unit tests, lint, debug and release build, both states on emulator. Installed on the phone 2026-12-29.

## Previous change (describe the meal, committed)
- Add food > "Describe the meal": `PhotoMealRoute(fromText)` reuses `feature/photomeal`; text goes to the Claude app, the pasted JSON is reviewed and saved as `AI_ESTIMATE`. No schema change.
- Checked: unit tests, lint, debug and release build; on emulator (debug id `com.caloriq.app.debug`): send without Claude app, paste sample answer, save, photo screen. Instrumented tests not run. Debug build installed on the phone 2026-12-29.
- Goal: less manual entry for varied meals. User chose free options (no paid API). Ideas kept for later: repeat a recent meal, prefill last quantity, offline sentence search.

## Previous change (daily goals)
- `core/model/{DailyGoals,GoalCalculator}.kt`, `feature/goals`, `feature/today/TodayViewModel.kt`, `GoalsRoute` (from Today and Settings). Targets in DataStore; no schema change.
- Calculator: Mifflin-St Jeor x activity, lose -500 / gain +300, never below resting energy; protein 1.6 g/kg, fat 30 %, rest carbs. Adults only; body data is not saved.
- Checked: unit tests (incl. `GoalCalculatorTest`), lint, debug and release build; on emulator calculate, save, log food, over target, invalid value, restart, remove. Instrumented tests not rerun. Installed on the phone 2026-12-29.
- Not done in Milestone 3: per-weekday targets, imperial units, onboarding.

## Photo estimate
- `feature/photomeal` shares photo and prompt to the Claude app; the pasted JSON is parsed. Weight accuracy not measured. On-device Gemma was tried and rejected.

## Previous change (basic foods)
- `assets/generic_foods.tsv` (159 USDA SR Legacy foods, ro + en), `core/data/GenericFoodCatalog.kt`, "Basic foods (USDA)" section in Add food, `FoodEntryRoute.genericId`, `FoodSource.USDA` (no schema change).
- Fixed: logging a saved online product reached by barcode could crash (food id not kept).
- Checked: unit 46 and instrumented tests pass, lint and release build OK, search/log/rescan on emulator. Installed on the phone 2026-12-29.

## Git
- Branch `main`, remote `origin` = public GitHub repo `CristianVita/Caloriq`. Latest commit: "Redesign Today, Diary and Add food" (not pushed). Previous pushed: `a39a097`.

## Barcode scanning
- `feature/barcodescan` (screen, ViewModel, CameraX + ML Kit camera), `core/model/Barcodes.kt` (check digit, UPC-E expansion, UPC-A = 13-digit form), "Scan barcode" button in Add food.
- `FoodEntryRoute.newBarcode` + `FoodCatalogRepository.saveManualFood` keep the barcode of manual foods. No schema change.
- Fixed: OFF answers HTTP 404 for unknown barcodes, which showed as a service error.
- ML Kit `datatransport` components removed in the manifest (no usage reporting).
- R8: `proguard-rules.pro` keeps `ComponentRegistrar` constructors, otherwise the release build crashes when scanning. Test release builds after ML Kit or AGP updates.

## Phone feedback (2026-12-14)
- Done: nutrition values are now one card in EU label order (label + compact field, keyboard Next); density is hidden behind a link, with approximate presets. Unit tests + lint OK, checked on emulator. Installed on the phone.
- Done: macros required for manual foods are marked with *; an imported product without any nutrition value shows a note saying they are optional (checked on emulator: saves with amount only). The note is on the phone too.
- Known: the unfound code 8590421072622 is an almost empty Open Food Facts record (photo only, no name), so "not found" is expected. Text search does not tolerate typos ("waffers").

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
- Milestone 7 run: unit 43, instrumented 24 passed. Lint without errors; release build OK.
- Emulator (virtual camera): permission denied/allowed; EAN-13 to Open Food Facts to logged entry; offline rescan of a saved food; offline unknown code, retry, manual creation, rescan found; release build (signed with the debug key) scans.
- Not tested: torch (emulator has no flash), EAN-8/UPC through the camera (unit tests only), landscape scanner, physical phone.
- Run instrumented tests with `ANDROID_SERIAL=emulator-5554` (AVD `Medium_Phone_API_37.0`); never install on the physical phone connected over wireless ADB. They uninstall the app, wiping emulator data.
- Emulator camera: `-camera-back virtualscene -virtualscene-poster wall=<png>`, then `adb emu automation play <sdk>/emulator/resources/macros/Walk_to_image_room`.

## Open issues / limitations
- Many OFF products have no reliable basis, so the user must pick 100 g or 100 ml.
- OFF provides no density; the user types it. Entries logged before v4 stay in grams, including liquids (edit them to correct).
- Product photos are offline only once seen; no food library screen.
- Implausible OFF values (kcal > 900, > 100 g per 100 g or > 200 g per 100 ml) are treated as unknown.

## Next step
- User accepted the design. Flutter port (Android + iOS) approved, on branch `flutter`.
