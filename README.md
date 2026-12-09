# Sparnest

Sparnest is a cross-platform app for families that combines shared finances with everyday household organization. Every member gets a personal wallet alongside a shared family account, and the family can work toward savings goals, split up tasks and keep track of important dates together.

The app is built with Flutter and talks to a separate REST backend for all data. Push notifications are delivered through Firebase Cloud Messaging.

## Features

- **Family management** — create a family and invite others via QR code or invite code, including a request and approval flow for joining
- **Wallets & transactions** — personal wallets for each member plus shared family wallets, with balances and transaction history
- **Savings goals** — shared goals with target amount, deadline and participants; members contribute and progress is visualized in charts
- **Tasks & shopping list** — shared task lists and a shopping list for the household
- **Family calendar** — shared entries for appointments and important dates
- **Notifications** — in-app notification center backed by Firebase Cloud Messaging push
- **Profiles & security** — registration with PIN, JWT sessions stored in secure storage, editable profile with avatar

## Tech stack

- Flutter (Dart ^3.13.5), Material 3, Google Fonts
- REST API client (`http`) with JWT bearer auth, tokens kept in `flutter_secure_storage`
- Firebase Core and Cloud Messaging for push notifications
- `qr_flutter` / `mobile_scanner` for invite codes, `table_calendar` for the calendar, `fl_chart` for goal progress

Android, iOS and web are the actively targeted platforms.

## Project structure

```text
lib/
├── config/     App configuration (API endpoints, push keys)
├── models/     Data classes: family, wallet, transaction, goal, ...
├── services/   REST client and session handling
├── screens/    Auth, home, tasks, goals, calendar, family, settings
└── widgets/    Reusable UI components
test/           Widget and model tests
tool/           Helper scripts (version generation)
.github/        CI workflows for Android and iOS
```

## Getting started

You need the Flutter SDK (stable channel) with a working toolchain for your target platform.

```sh
git clone https://github.com/veudal/informatik_projekt.git
cd informatik_projekt
flutter pub get
flutter run
```

## Configuration

- **Backend** — `lib/config/app_config.dart` decides which API the app talks to. Debug builds can point to a local backend on port 1337 via the `useLocalhost` flag; otherwise they use the production API hosted on Render.
- **Firebase** — `lib/firebase_options.dart` is generated with the FlutterFire CLI. If you set up the project yourself, create your own Firebase project and regenerate the file with `flutterfire configure`. Web push additionally uses the VAPID key from `app_config.dart` and the service worker in `web/firebase-messaging-sw.js`.

## Versioning

`lib/version.dart` is generated, never edited by hand. Locally it is derived from git history with:

```sh
sh tool/gen_version.sh
```

The minor version counts merge commits, the patch counts commits since the last merge, and the build number is the total commit count. The resulting version and commit hash are shown in the app's settings screen.

Releases are built by CI, where the semantic version is pinned in the workflow file and the signed APK is published as a GitHub release tagged `v<version>.<build>`.

## Tests and analysis

```sh
flutter test
flutter analyze
```

## CI

- **Android** (`android.yml`) — builds a signed, obfuscated release APK on every push to `main` or `Ziele` that touches app code, and publishes it as a GitHub release.
- **iOS** (`ios.yml`) — manual trigger that builds an unsigned IPA and uploads it as a workflow artifact.

## Related repositories

- **Backend**: https://github.com/veudal/informatik_projekt_backend
- **Database**: https://supabase.com/dashboard/project/mhjtwcwvdtlsvefdnzjk/