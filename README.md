# AreYouHere

AreYouHere is a university attendance management platform with a Flutter client (`frontend/`) and a FastAPI REST API (`backend/`), supporting dedicated workflows for administrators, professors, and students.

## Features

### Frontend (`frontend/`)
- **Role-based authentication:** Separate flows for `ADMIN`, `PROF`, and `ETUDIANT` accounts, with light/dark theme switching (`OneDarkTheme`).
- **Administrator workspace:**
  - Create, edit, filter, and delete user accounts (`Admin`, `Prof`, `Etudiant`).
  - Assign students to professors.
  - Enroll student facial photos via camera or gallery.
- **Professor workspace:**
  - View attendance dashboard metrics (sessions, average attendance, open complaints, at-risk students) and session history.
  - Record or pick a class video for attendance checks (`ProfCameraAttendanceScreen`).
  - Review and resolve student attendance complaints.
  - Manage profile details and change account password.
- **Student workspace:**
  - View personal absences and session attendance records.
  - Submit attendance complaints for contested sessions.
  - View and mark notifications as read.

### Backend (`backend/`)
- **Authentication & security:** JWT access and refresh tokens with rotation and revocation, Argon2 password hashing, role-based access control, request logging, security headers, and CORS.
- **Admin management:** CRUD for student and professor accounts, profile photo uploads (JPEG/PNG, up to 5 MB), academic groups, courses, professor assignments, student enrollments, and dashboard statistics.
- **Attendance & justifications:** Professor-managed attendance sessions (`SCHEDULED`, `ACTIVE`, `CLOSED`, `CANCELLED`), manual attendance marking (`PRESENT`, `ABSENT`, `LATE`) with duplicate prevention, student attendance consultation, absence justifications with document uploads, and internal notifications.
- **AI video analysis:** Internal YuNet + SFace pipeline that analyzes uploaded MP4 class videos (face detection, alignment, embedding extraction and statistics) through `POST /api/v1/ai/analyze-video`, restricted to authenticated professors. Model weights are installed separately and are not committed; automatic student identification and attendance marking remain out of scope.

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

> **Note:** The Flutter app currently runs against an in-memory demo repository (`AppRepository`). On the login screen, you can sign in with a seeded account or enter a role keyword (`admin`, `prof`, `etudiant` / `stud`) in the email field.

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
    ├── assets/demo/         # Demo video asset
    ├── lib/                 # Screens, models, services, theme, utils, widgets
    ├── test/                # Flutter widget tests
    ├── pubspec.yaml
    └── README.md
```
