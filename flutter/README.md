# Caloriq (Flutter)

The current version of Caloriq, for Android and iOS. What the app does and how
to install it: [main README](../README.md).

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Layout

| Folder | What is in it |
| --- | --- |
| `lib/domain/` | Plain Dart logic and models, no Flutter plugins |
| `lib/data/` | SQLite (`sqflite`) repositories, backup and import |
| `lib/network/` | Open Food Facts client and parser |
| `lib/platform/` | Camera, files, notifications, sharing |
| `lib/ui/` | Screens and widgets |
| `assets/generic_foods.tsv` | Offline basic foods |
| `test/` | Unit and widget tests, run on the computer |

There is no state-management package: `AppScope` passes the repositories down,
and each tab has its own navigator.

## Things to watch out for

- **Database version.** The schema starts from version 4 of the Kotlin app's
  Room database, so its data can be imported, and is now at version 10
  (`lib/data/database.dart`). Every change needs a migration. Once a phone runs
  a newer schema, an older build cannot be installed over it.
- **Backups** are one SQLite file (`lib/data/backup.dart`). A new table must be
  added there too, or it will not be backed up.
- **History is a snapshot.** Diary entries keep their own nutrition values, so
  editing a food never changes past days. Unknown values stay `null`, not zero.
- **Pinned packages.** `dynamic_color` 1.8.1 (2.x did not compile here) and
  `flutter_local_notifications` 22.x (23 needs compileSdk 37).
- **Native Android code** is in `MainActivity.kt` (channel `caloriq/platform`:
  opening the Claude app, the backup folder, widget updates) and
  `CaloriqWidget.kt`. iOS has no widget or automatic backup yet.
- **Signing.** Release APKs use the debug key. Set up a real key before
  distributing the APK.
