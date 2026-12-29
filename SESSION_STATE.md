# Session State

_Last updated: 2026-12-29_

## Current state
- Milestones 0, 1, 2a, 2c are committed. Milestone 7 (barcode scanning) is implemented and verified on the emulator, committed, first build installed on the user phone (OnePlus 8T).

## Latest change (photo estimate)
- `feature/photomeal`, `core/model/PhotoEstimate.kt` (parses the pasted JSON), FileProvider, `FoodSource.AI_ESTIMATE` (no schema change). Share to `com.anthropic.claude`; prompt also copied to the clipboard.
- Checked: unit 50 and instrumented 26 pass, lint, release build; on emulator photo, paste, save, camera denial, missing Claude app, bad paste, activity recreation. The phone has the latest build; round trip verified by the user on the phone (photo and prompt arrived, result saved); weight accuracy not measured.
- On-device test (Gemma 4 E2B in AI Edge Gallery, one photo, 21.6 s): missed the pickles, invented items and words, inconsistent values. Not worth integrating.
- Next: the user picks from `ROADMAP.md`; weight accuracy of the photo estimate still unmeasured.

## Previous change (basic foods)
- `assets/generic_foods.tsv` (159 USDA SR Legacy foods, ro + en), `core/data/GenericFoodCatalog.kt`, "Basic foods (USDA)" section in Add food, `FoodEntryRoute.genericId`, `FoodSource.USDA` (no schema change).
- Fixed: logging a saved online product reached by barcode could crash (food id not kept).
- Checked: unit 46 and instrumented tests pass, lint and release build OK, search/log/rescan on emulator. Installed on the phone 2026-12-29.

## Git
- Branch `main`, remote `origin` = private GitHub repo `CristianVita/Caloriq`. Last commit: `f991ab2` (barcode, basic foods, photo estimate), plus this state update.
- Committed 2026-12-29: barcode scanning, form feedback, basic foods, photo estimate.

## Latest change (barcode scanning)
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
- Product photos are offline only once seen; no food library screen; a food cannot move to another meal (2b).
- Implausible OFF values (kcal > 900, > 100 g per 100 g or > 200 g per 100 ml) are treated as unknown.

## Next step
- User checks scanning on the phone and approves the commit. Then the user picks from `ROADMAP.md`; nothing else started. Context reset recommended.
