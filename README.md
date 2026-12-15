# AreYouHere

AreYouHere is a Flutter attendance management application designed for academic environments, with dedicated interfaces for administrators, professors, and students.

## Features

- **Role-based authentication:** Separate flows for `ADMIN`, `PROF`, and `ETUDIANT` accounts, with light/dark theme switching (`OneDarkTheme`).
- **Administrator dashboard:**
  - Create, edit, filter, and delete user accounts (`Admin`, `Prof`, `Etudiant`).
  - Assign students to professors.
  - Enroll student facial photos (via camera or gallery) for attendance recognition.
- **Professor workspace:**
  - View attendance dashboard metrics (sessions, average attendance, open complaints, at-risk students) and session history.
  - Record or pick a class video to run an attendance check (`ProfCameraAttendanceScreen`).
  - Review and resolve student attendance complaints.
  - Manage profile details and change account password.
- **Student workspace:**
  - View personal absences and session attendance records.
  - Submit attendance complaints for contested sessions.
  - View and mark notifications as read.

## Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.14.2`)
- Android Studio / Xcode / Chrome depending on your target platform

## Setup

1. Navigate to the Flutter project directory and install dependencies:

```bash
cd frontend
flutter pub get
```

## Usage

Run the application on a connected device, emulator, or web browser:

```bash
cd frontend
flutter run
```

Run tests:

```bash
cd frontend
flutter test
```

Build an Android APK:

```bash
cd frontend
flutter build apk
```

### Demo Accounts

The app runs with an in-memory repository (`AppRepository`) pre-seeded with demo users. On the login screen, you can sign in with any seeded account or use a role keyword in the email field (`admin`, `prof`, `etudiant` / `stud`) to enter the corresponding workspace.

## Project Structure

```text
AreYouHere/
├── AGENTS.md
├── README.md
├── docs/
│   ├── CahierDeCharge/      # Project specifications
│   ├── Week 1 Report/       # Week 1 progress report
│   ├── Week 2 Report/       # Week 2 progress report template
│   ├── Week 3 Report/       # Week 3 progress report template
│   └── Week 4 Report/       # Week 4 progress report template
└── frontend/                # Flutter application
    ├── assets/demo/         # Demo video asset
    ├── lib/
    │   ├── main.dart        # App entry point and role-based router
    │   ├── models/          # Data models (User, Session, Presence, Complaint, Assignment, Notification, StudentPhoto)
    │   ├── screens/
    │   │   ├── admin/       # Admin dashboard, user form, assignments, facial enrollment
    │   │   ├── prof/        # Professor home, camera attendance, complaints, profile
    │   │   ├── student/     # Student absences, create complaint, notifications
    │   │   └── login_screen.dart
    │   ├── services/        # In-memory AppRepository
    │   ├── theme/           # Light and dark OneDarkTheme
    │   ├── utils/           # Platform-specific video controller helpers
    │   └── widgets/         # Reusable UI components and video/camera widgets
    ├── test/                # Flutter widget tests
    └── pubspec.yaml
```
