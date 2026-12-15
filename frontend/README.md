# AreYouHere Frontend

Flutter mobile and web client for the AreYouHere attendance management system.

## Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.14.2`)
- Android Studio, Xcode, or Chrome depending on your target platform

## Setup

Install dependencies:

```bash
cd frontend
flutter pub get
```

## Running the App

Run on a connected device, emulator, or browser:

```bash
cd frontend
flutter run
```

To target a specific device (for example, Chrome):

```bash
cd frontend
flutter run -d chrome
```

### Demo Accounts

The frontend currently uses an in-memory repository (`lib/services/app_repository.dart`) pre-seeded with demo users. On the login screen, you can sign in with a seeded account or type a role keyword (`admin`, `prof`, `etudiant` / `stud`) in the email field to open that workspace.

## Testing & Building

Run widget tests:

```bash
cd frontend
flutter test
```

Run static analysis:

```bash
cd frontend
flutter analyze
```

Build an Android APK:

```bash
cd frontend
flutter build apk
```

## Structure

```text
frontend/
├── assets/demo/         # Demo video asset
├── lib/
│   ├── main.dart        # Entry point and role-based router
│   ├── models/          # Data models
│   ├── screens/         # Admin, professor, student, and login screens
│   ├── services/        # In-memory AppRepository
│   ├── theme/           # Light and dark OneDarkTheme
│   ├── utils/           # Platform-specific video controller helpers
│   └── widgets/         # Reusable UI components
├── test/                # Flutter widget tests
└── pubspec.yaml
```
