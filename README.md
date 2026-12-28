# Caloriq

Caloriq is a calorie and nutrition tracker for Android. It works entirely on
your phone: **no account, no subscription and no cloud backend** are needed
for any core feature. Your data lives in a local database on the device.

> Status: **Milestone 1.** Foundation plus a local Room database and manual
> food logging in the Diary. Features are built and tested one at a time; see
> [ROADMAP.md](ROADMAP.md).

The optional barcode scanner needs the camera permission. Images are analysed
on the device (bundled ML Kit model, usage reporting removed in the manifest);
only the barcode number is sent to Open Food Facts, and only for foods not
already saved.

Basic foods (meat, vegetables, dairy and so on) are bundled in
`app/src/main/assets/generic_foods.tsv`, so they work offline: a hand-picked part
of USDA FoodData Central "SR Legacy" (public domain) with Romanian and English
names. Values are per 100 g; carbohydrates exclude fibre, as on EU labels, and
salt is sodium x 2.5.

"Estimate from a photo" shares one meal photo with the user's own Claude app,
only on tapping "Send to Claude"; the answer is pasted back, reviewed and saved
as an estimate. No API key or paid service is involved. The photo is re-encoded
(no location metadata) and kept in the app cache until the meal is saved.

## Tech stack

| Area | Choice |
| --- | --- |
| Language | Kotlin 2.5 (AGP built-in Kotlin) |
| UI | Jetpack Compose, Material 3 (BOM 2026.12.00) |
| Adaptive layout | `material3-adaptive-navigation-suite`: bottom bar on phones, rail on tablets |
| Navigation | Navigation 3 (`androidx.navigation3` 1.2) with serializable routes |
| Persistence | Room 2.8 (relational data, via KSP), Preferences DataStore (settings) |
| Async | Kotlin coroutines and Flow |
| Build | Gradle 9.9.4 wrapper, AGP 9.5.3, version catalog |
| SDK levels | minSdk 26 · targetSdk 37 · compileSdk 37.2 |

## Requirements

- Android Studio 2026.2 or newer (bundles a compatible JDK)
- Android SDK Platform **37.2** (AGP installs it automatically if licences are accepted)
- JDK 17 or newer to run Gradle from the command line

## Build and run

```powershell
# Debug APK -> app/build/outputs/apk/debug/app-debug.apk
.\gradlew assembleDebug

# Unit tests and lint
.\gradlew testDebugUnitTest lintDebug

# Install on a connected device or running emulator
.\gradlew installDebug
```

The debug build is installed as `com.caloriq.app.debug`, so it can live next to
a release build on the same device.

## Project structure

Single `:app` module, organised by layer and feature, so each package can be
split into its own Gradle module later without code changes.

```
app/src/main/java/com/caloriq/app/
├── CaloriqApplication.kt      # Creates the AppContainer
├── MainActivity.kt            # Splash, edge-to-edge, theme selection
├── MainViewModel.kt           # Activity-level state (appearance preferences)
├── di/                        # Manual dependency injection
│   ├── AppContainer.kt
│   └── ViewModelFactoryExt.kt
├── core/
│   ├── model/                 # Plain domain models (no Android dependencies)
│   ├── data/                  # Repositories (preferences, food log)
│   ├── database/              # Room database, entities, DAOs, converters
│   ├── ui/                    # Shared formatting (nutrition values, dates)
│   └── designsystem/
│       ├── theme/             # Colours, typography, shapes, spacing, CaloriqTheme
│       └── component/         # Reusable composables (screen scaffold, empty state…)
├── navigation/                # Routes, tabs, navigator, NavDisplay wiring
├── ui/CaloriqApp.kt           # App shell (navigation bar / rail)
└── feature/                   # One package per feature
    ├── today/
    ├── diary/
    ├── progress/
    └── settings/
```

## Architecture

- **Local first.** Everything is stored on the device. Room holds
  nutrition data (foods, meals, food log entries); DataStore holds small
  settings. Network access will be added only for optional features
  (for example barcode lookups or AI meal recognition), never for the core.
- **Unidirectional data flow.** Screens observe a `StateFlow` from their
  ViewModel and send events back to it; ViewModels talk to repositories;
  repositories own the data sources.
- **Manual DI.** `AppContainer` builds the app-wide singletons and ViewModel
  factories pull from it. This keeps the build small and fast. It can be
  replaced with Hilt later without changing screens.
- **Navigation 3.** The back stack is plain observable state owned by
  `CaloriqNavigator`. Each tab keeps its own history; Back at a tab's root
  returns to *Today*; re-selecting a tab pops it to its root.
- **Design system.** `CaloriqTheme` wraps Material 3 with a hand-tuned emerald
  palette for light and dark mode, plus extended semantic colours
  (`CaloriqTheme.colors.protein`, `.carbs`, `.fat`, …). Material You dynamic
  colour is available as an opt-in setting.

## Design

- Emerald (`#047857` light / `#34D399` dark) is the single accent colour.
  Surfaces use green-tinted neutrals.
- Large collapsing titles, generous rounded corners (20 to 28 dp), and a
  gradient summary card for the daily overview.
- The theme can be System, Light or Dark (Settings → Appearance). The choice
  is persisted, and the splash screen stays up until it has been read, so
  the app never flashes the wrong theme.

## Licence

Private project. All rights reserved.
