# AreYouHere

AreYouHere is a university attendance management platform with a Flutter client (`frontend/`) and a FastAPI REST API (`backend/`), supporting dedicated workflows for administrators, professors, and students.

## Features

### Frontend (`frontend/`)
- **Authentication:** JWT login against the backend, secure token storage, automatic access-token refresh, session restoration, configurable backend URL, profile consultation, and password change.
- **Role-based workspaces** for `ADMIN`, `PROFESSOR`, and `STUDENT` with light/dark theme support.
- **Administrator:**
  - Dashboard with global student, professor, course, session, attendance, and absence statistics.
  - Account management: search, filter by role, create student/professor accounts with profile photos, edit, activate/deactivate, and delete accounts.
  - Academic group management: create, edit, delete, and view group members.
  - Course management: create, edit, delete, assign a professor, and enroll or remove students.
- **Professor:**
  - Personal dashboard, course consultation, and attendance session management (schedule, start, close, cancel).
  - Manual attendance recording and correction.
  - Student justification review (approve or reject with a response).
  - Intelligent attendance (`Présence intelligente`): select an active session, record or pick an MP4 video, preview it, follow upload progress, and review the server report (present, absent, unknown faces, manual verification with similarity scores), with attendance corrections available directly from the report.
- **Student:**
  - Personal attendance overview and history with status filters.
  - Submission of absence/late justifications with an image attachment, and cancellation of pending submissions.
  - Notifications with unread count and read/delete actions.
- **Shared:** profile screen, password change, notification center, offline-friendly error/loading states, and pull-to-refresh.

### Backend (`backend/`)
- **Authentication & security:** JWT access and refresh tokens with rotation and revocation, Argon2 password hashing, role-based access control, request logging, security headers, and CORS.
- **Admin management:** CRUD for student and professor accounts, profile photo uploads (JPEG/PNG, up to 5 MB), academic groups, courses, professor assignments, student enrollments, and dashboard statistics.
- **Attendance & justifications:** Professor-managed attendance sessions (`SCHEDULED`, `ACTIVE`, `CLOSED`, `CANCELLED`), manual attendance marking (`PRESENT`, `ABSENT`, `LATE`) with duplicate prevention, student attendance consultation, absence justifications with document uploads, and internal notifications.
- **AI video analysis and automatic attendance:** Internal YuNet + SFace pipeline that analyzes uploaded MP4 class videos (face detection, alignment, embedding extraction and statistics) through `POST /api/v1/ai/analyze-video`, restricted to authenticated professors. When `session_id` is supplied for an active session, detected faces are matched against enrolled students' profile photos, attendance is marked after the full video is processed with duplicate prevention, and present, absent, unknown and manual-verification results include similarity scores. Model weights are installed separately and are not committed.

## Quick Start

Component-specific setup and usage guides are in [frontend/README.md](frontend/README.md) and [backend/README.md](backend/README.md).

### Run the Backend

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
docker compose up -d db
alembic upgrade head
uvicorn app.main:app --reload
```

To use the AI video analysis endpoint, download the ONNX weights into `backend/app/ai/models/` (see [backend/app/ai/README.md](backend/app/ai/README.md)).

API docs are available at `http://localhost:8000/docs`.

### Run the Frontend

```bash
cd frontend
flutter pub get
flutter run
```

The app connects to `http://10.0.2.2:8000` by default (Android emulator). Use the backend URL button on the login screen to target another host, such as `http://192.168.1.10:8000` from a physical device.

## Project Structure

```text
AreYouHere/
├── AGENTS.md
├── README.md
├── backend/                 # FastAPI + PostgreSQL REST API
│   ├── app/                 # Routers, services, repositories, models, schemas
│   │   └── ai/              # Internal AI module (YuNet + SFace pipeline, scripts, assets)
│   ├── migrations/          # Alembic database migrations
│   ├── tests/               # Pytest test suite
│   ├── docker-compose.yml   # PostgreSQL 16 service
│   ├── requirements.txt
│   └── README.md
├── docs/
│   ├── CahierDeCharge/      # Project specifications
│   ├── Week 1 Report/       # Week 1 progress report
│   ├── Week 2 Report/       # Week 2 progress report template
│   ├── Week 3 Report/       # Week 3 progress report template
│   └── Week 4 Report/       # Week 4 progress report template
└── frontend/                # Flutter application
    ├── lib/
    │   ├── app/             # Theme, router, app widget
    │   ├── core/            # Constants, API client, secure storage, utilities
    │   ├── features/        # Admin, professor, student, auth, courses, complaints, AI
    │   ├── models/          # API data models
    │   ├── providers/       # Auth and theme state
    │   ├── services/        # REST service layer
    │   ├── shared/          # Shared dialogs
    │   └── widgets/         # Reusable UI and role shell
    ├── test/                # Flutter widget tests
    ├── pubspec.yaml
    └── README.md
```
