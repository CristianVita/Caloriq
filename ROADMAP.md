# Caloriq roadmap

Each milestone is built, tested and reviewed on its own before the next one
starts. Everything listed under "Core" works offline with no account.

## ✅ Milestone 0: Foundation (v0.1.0)

- [x] Development environment inspected; Gradle wrapper, AGP 9.5, Kotlin 2.5
- [x] Single-module project with layered, feature-based packages
- [x] Emerald Material 3 theme with light and dark modes, extended macro colours
- [x] Persisted theme preference (System / Light / Dark, optional dynamic colour)
- [x] Adaptive navigation (bottom bar / rail) with Navigation 3 and per-tab back stacks
- [x] Placeholder screens: Today, Diary, Progress, Settings
- [x] Splash screen, adaptive launcher icon, edge-to-edge
- [x] Unit tests for navigation behaviour; debug and release builds compile

## Flutter port (Android and iOS, branch `flutter`)
- [x] Project, unsigned iOS IPA workflow, pure logic
- [x] Data layer (Room v4 schema) and database import
- [x] Screens: Today, Diary, meals, add and edit food, move/copy, goals, Settings; compared with the Kotlin app on the emulator
- [x] Barcode scan, photo and description through the Claude app (checked on the emulator)
- [ ] Try the Claude round trip on a physical phone (Android and iPhone)
- [x] Move the real data from the phone into the Flutter app (day totals match)
- [ ] Try the app on a real iPhone
- [x] Backup export and restore (round trip checked on the Android emulator)
- [x] Weight tracker on the Progress tab: history, changes, chart (Flutter only)
- [x] Caloriq app icon on Android and iOS
- [x] Quicker logging: last amount filled in, repeat the previous meal, saved meals
- [x] Calorie statistics on the Progress tab
- [x] Meal reminders (local notifications)
- [x] Today screen: calorie ring and macro rings
- [x] Automatic backup to a chosen folder (Android)
- [x] Water counter
- [x] Recipes (ingredients, portions)
- [x] Home screen widget (Android)
- [x] Sport: activity list with search, burned calories, optional add-back
- [x] One "+" for any day; plan an activity and confirm it afterwards
- [x] Repeat planned activities and ask by notification
- [x] Export meals and sport to Excel
- [ ] Ask for a training data source and import steps and workouts (Health Connect / Apple Health)
- [ ] Automatic backup and widget on iPhone

## Core

### ✅ Milestone 1: Room database and manual food logging
- [x] Room database v1 (`foods`, `meals`, `food_entries`), schema exported to `app/schemas`
- [x] Manual entry: name, kcal, protein, carbs, fat (required) and fibre (optional) per 100 g
- [x] Portion in grams (kitchen scale), nutrition calculated automatically
- [x] Entry linked to a meal, date and time; default meals seeded (Breakfast, Lunch, Dinner, Snack)
- [x] Diary: day navigation, entries grouped by meal, meal and day totals
- [x] Move or copy a food to another meal or day (row menu "Edit meal menu")
- [x] Day panel (calories and macros against the goal) and colour-coded meal cards with a macro bar; animations
- [x] "+" on Today and Diary adds food directly; the meal is picked by time of day and can be changed
- [x] Edit and delete entries; data persists across restarts
- [x] Entries keep a nutrition snapshot, so editing or deleting a food never changes history
- [x] Unknown values stay `null` (shown as "—"; incomplete totals shown as "≥")
- [x] Identical manual foods are reused instead of duplicated
- [x] Unit tests (calculation, validation, grouping) and Room instrumented tests

Deferred to later milestones: food library screen (browse, edit, delete foods),
servings,
migration tests (first needed with schema v2).

### ✅ Milestone 2a: Dynamic meals and snacks
- [x] Any number of meals per day; each has its own date, time and list of foods
- [x] Default categories: Breakfast, Lunch, Dinner, Snack, Other, plus an optional custom name
- [x] Create, rename, edit (category, name, date, time) and delete meals (deleting removes its foods, with confirmation)
- [x] Diary shows meals chronologically, with kcal and macros per meal and daily totals
- [x] Room schema v2 with migration 1→2 that keeps all existing entries (one meal per old slot and day)
- [x] Migration test on a real v1 database file; repository and grouping tests

### ✅ Milestone 2c: Food database (Open Food Facts)
- [x] Search by name, brand or barcode from "Add food"; diacritics-insensitive (`branza` finds `brânză`)
- [x] Romanian products first, international ones after; deduplicated by barcode
- [x] Result rows with photo, name, brand and kcal per 100 g or ml; photos cached on disk
- [x] Product screen with kcal, protein, carbs, fat, fibre, saturated fat, sugars and salt; quantity gives live totals
- [x] Used products saved in Room (unique barcode) and searchable offline; "Recent foods" when the query is empty
- [x] Manual correction of any value (kept for reuse, flagged "corrected"); manual food creation still available
- [x] Entries keep source, brand and a nutrition snapshot, so history never changes
- [x] Missing values stay unknown; offline, rate-limit and service errors shown with retry
- [x] Debounce (700 ms), in-memory cache (15 min), 1-minute pause after HTTP 429; Room schema v3 with migration 2→3
- [x] ODbL/CC BY-SA attribution shown in the search screen and on product entries
- Not included (separate milestones): camera barcode scanning (7), OCR (8), AI recognition (9). Servings are still deferred.

### Known issues to fix (from 2c)
- [x] Distinct grams and millilitres: nutrition per 100 g or 100 ml, conversion only with a known density (g/ml), unknown basis asked from the user; Room schema v4 with migration 3→4
- [x] Fix the bottom navigation bar space clipping the product / food entry screen with the keyboard open

### Milestone 2b: Remaining
- [x] Move foods between meals
- [ ] Reorderable meal templates
- [ ] Copy a meal or a whole day (single foods can be copied); recent and favourite foods
- [ ] Saved recipes and combos built from several foods

### Milestone 3: Goals and profile
- [x] Daily calorie and macro targets (manual, or calculated from body data with Mifflin-St Jeor)
- [x] Today shows calories and macros eaten against the targets
- [ ] Optional per-weekday targets
- [ ] Units (metric / imperial) and first-run onboarding

### Milestone 4: Diary and history
- [ ] Calendar browsing of past days
- [ ] Day detail with per-meal breakdown

### Milestone 5: Kitchen scale workflow
- [ ] Fast gram-entry keypad, tare-style "container weight" subtraction
- [ ] Optional Bluetooth LE kitchen scale integration (investigate supported devices)

### Milestone 6: Weight tracking
- [ ] Log weight entries, trend line, moving average
- [ ] Progress screen charts (weight, calories, macros over time)

### ✅ Milestone 8a: Basic foods (offline)
- [x] 159 everyday foods from USDA FoodData Central, searchable in Romanian and English, with per 100 g values
- [x] Listed in "Add food"; a used one is saved and can be corrected
- [ ] More foods and Romanian dishes as they turn out to be missing

## Smart input (optional; core stays offline)

### ✅ Milestone 7: Barcode scanning
- [x] CameraX and bundled on-device ML Kit scanning (EAN-13, EAN-8, UPC-A, UPC-E), automatic, with torch
- [x] Saved foods first (offline), then Open Food Facts; unknown codes become manual foods that keep the barcode
- [x] Camera permission, duplicate and misread handling; ML Kit usage reporting disabled
- [ ] Verify on a physical phone (real packages, focus, torch)

### Milestone 8: Nutrition label scanning
- [ ] On-device OCR of nutrition facts tables (ML Kit Text Recognition)
- [ ] Parsing per 100 g / per serving, with a review-and-correct screen

### Milestone 9: AI meal recognition from photos
- [x] Photo shared with the user's Claude app; pasted answer gives foods and estimated weights
- [x] Explicit per-photo action, reviewed before logging, labelled as an estimate
- [x] Same flow from a written or dictated meal description ("Describe the meal")
- [ ] Verify the description round trip with the Claude app on a physical phone
- [x] Verify the round trip with the Claude app on a physical phone (weight accuracy not yet measured)
- [x] Try an on-device model and compare: Gemma 4 E2B on one photo was not usable (missed the pickles, invented items); keep the Claude app

## Reports and data ownership

### Milestone 10: Reports for a nutritionist
- [ ] PDF report: period summary, daily tables, macro charts, weight trend
- [ ] Excel (.xlsx) export with raw daily and per-entry data
- [ ] Share through the Android share sheet

### Milestone 11: Backup and restore
- [ ] Manual export and import of a full local backup file
- [ ] Optional backup through the Storage Access Framework (user-chosen location)

## Quality, ongoing
- [ ] Compose UI tests for each feature
- [ ] Accessibility pass (TalkBack, font scaling, contrast)
- [ ] Baseline profiles for startup performance
- [ ] Localisation
