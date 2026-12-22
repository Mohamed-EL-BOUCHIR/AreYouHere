# AreYouHere Frontend

Flutter mobile client for the AreYouHere attendance management system, connected to the FastAPI REST API in `../backend`.

## Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.14.2`)
- Running AreYouHere backend (`http://localhost:8000` by default)
- Android Studio/emulator or a connected Android device

## Setup

Start the backend first (see [../backend/README.md](../backend/README.md)), then install dependencies:

```bash
cd frontend
flutter pub get
```

## Running the App

```bash
cd frontend
flutter run
```

### Backend URL

- Default URL: `http://10.0.2.2:8000` (Android emulator to host machine).
- On a physical device, use the backend URL button on the login screen and enter the host machine's LAN address, for example `http://192.168.1.10:8000`.
- API routes are prefixed with `/api/v1`.
- Android cleartext HTTP is enabled for local development.

Sign in with an account created in the backend (administrator, professor, or student). Sessions are stored with secure storage and access tokens are refreshed automatically.

## Features by Role

### Administrator
- Global statistics dashboard.
- Account search and role filters; create student/professor accounts with photos, edit details, activate/deactivate, and delete accounts.
- Academic group CRUD and member consultation.
- Course CRUD, professor assignment, and student enrollment management.

### Professor
- Dashboard overview, owned courses, and attendance sessions (schedule, start, close, cancel).
- Manual attendance recording and correction.
- Justification review with approve/reject responses.
- Intelligent attendance (`Présence intelligente`): select an active session, record or pick an MP4 video, preview it, follow upload progress, and review the server report (present, absent, unknown faces, manual verification with similarity scores). Attendance corrections can be made from the report and reopened in the session screen.

### Student
- Attendance summary and filterable history.
- Absence/late justification submission with an image attachment.
- Notifications with unread counter and read/delete actions.

### Shared
- Profile details, password change, theme switching, logout, and notification center.

## Testing & Building

```bash
cd frontend
flutter test
flutter analyze
flutter build apk
```

## Structure

```text
frontend/
├── lib/
│   ├── main.dart        # Entry point and dependency wiring
│   ├── app/             # Theme, router, app widget
│   ├── core/            # Constants, Dio API client, secure storage, utilities
│   ├── features/        # Authentication, student, professors, administration,
│   │                    # courses, complaints, notifications, AI
│   ├── models/          # API request/response models
│   ├── providers/       # Auth and theme state
│   ├── services/        # Backend service layer
│   ├── shared/          # Shared dialogs
│   └── widgets/         # Reusable widgets, async views, role shell
├── test/                # Flutter widget tests
└── pubspec.yaml
```
