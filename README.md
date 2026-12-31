# Caloriq

A calorie and nutrition tracker for your phone. **No account, no subscription,
no ads.** Your food diary and your weight are kept on your phone, not on a
server of ours (there is none).

## What you can do

- **Log what you eat**: search, scan a barcode, pick from basic foods, or type
  the values yourself.
- **See your day**: calories and protein, carbs and fat against your own goals.
- **Log faster**: repeat a meal, save the ones you eat often, or build recipes
  and log them per portion.
- **Track progress**: weight with a chart, and calories over the last 7 or 30
  days.
- **Log sport** and see the calories burned (an estimate).
- **Count your water** and get optional meal reminders.
- **Estimate a meal** from a photo or a short description, using your own
  Claude app. Always check the numbers: it is an estimate.

The app is in English. Basic foods can be searched in Romanian or English, and
they work without internet.

On **Android** you also get a home screen widget and an automatic daily backup
into a folder you choose.

## Get the app

### iPhone (iOS 15 or later)

The iPhone version is a **test build**: it has not been tried on a real iPhone
yet. It is not on the App Store.

1. Open [Releases](https://github.com/CristianVita/Caloriq/releases) on the
   iPhone, download `caloriq.ipa` from the newest one and keep it in Files.
2. Set up [SideStore](https://docs.sidestore.io). The first setup needs a
   computer.
3. In SideStore: **My Apps > +** and choose `caloriq.ipa`.
4. If iOS asks, turn on Developer Mode and trust the developer profile in
   Settings.

With a free Apple ID you have to refresh the app from SideStore every 7 days.

### Android (8.0 or later)

There is no ready-made download yet. See [For developers](#for-developers) to
build it yourself.

## Keep your data safe

- Go to **Settings > Export backup** now and then, and keep the file somewhere
  other than the phone. On Android you can turn on **automatic backup** instead.
- To update, install the new version **over** the old one. **Deleting the app
  deletes your data.**
- A backup file is **not encrypted** and contains your whole diary. Do not share
  it with anyone you would not show the diary to.

**Settings > Export to Excel** makes a table of your meals and sport for the
last 7 days, 30 days or everything, to send to a nutritionist, for example. Its
headings are in Romanian.

## Privacy

Caloriq has no accounts, analytics or ads. The internet is used only when:

- you search for a product or scan a new barcode: the search text or barcode
  number goes to [Open Food Facts](https://openfoodfacts.org), and product
  photos are downloaded from there;
- you ask for an estimate: your photo or description is handed to your Claude
  app, only after you choose to send it. Location data is removed from photos.

Your phone's own system backup (Google or iCloud), if you have it on, may
include the app's data.

## Food data

Product data comes from Open Food Facts
([ODbL](https://opendatacommons.org/licenses/odbl/1-0/), photos CC BY-SA). It
is written by volunteers, so check it against the label. Basic foods come from
USDA FoodData Central (public domain).

Caloriq is not medical advice.

---

## For developers

There are two versions in this repository:

| Version | Where | State |
| --- | --- | --- |
| Flutter, Android and iOS | [`flutter/`](https://github.com/CristianVita/Caloriq/tree/flutter/flutter), branch `flutter` | **Current.** New features go here. |
| Kotlin and Jetpack Compose, Android only | `app/` | The original. Not developed further. |

### Flutter version

Built with Flutter 3.47.9 (stable).

```powershell
git switch flutter
cd flutter
flutter pub get
flutter test
flutter build apk --release
```

The APK is in `build/app/outputs/flutter-apk/`. It is signed with the debug key,
which is fine for your own phone but not for a store. Updates install over it
only if they are signed with the same key.

The unsigned iOS IPA is built by GitHub Actions
([`ios.yml`](https://github.com/CristianVita/Caloriq/blob/flutter/.github/workflows/ios.yml))
on each push to `flutter`, so no Mac is needed. Code layout and things to watch
out for are in
[`flutter/README.md`](https://github.com/CristianVita/Caloriq/blob/flutter/flutter/README.md).

### Kotlin version

Needs Android Studio 2026.2 or newer and SDK Platform 37.2.

```powershell
.\gradlew assembleDebug
.\gradlew testDebugUnitTest lintDebug
```

The debug build is installed as `com.caloriq.app.debug`. It is a single `:app`
module: `core/` (models, data, Room, design system), `feature/` (one package per
screen), Navigation 3, manual dependency injection.

### Project notes

[ROADMAP.md](https://github.com/CristianVita/Caloriq/blob/flutter/ROADMAP.md) lists what is done and what is next.

## Licence

All rights reserved.
