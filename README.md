# AreYouHere

AreYouHere is a university attendance management platform with a Flutter client (`frontend/`) and a FastAPI REST API (`backend/`), supporting dedicated workflows for administrators, professors, and students.

## Features

### Frontend (`frontend/`)
- **Authentication:** JWT login against the backend, remember-me option, secure token storage, automatic access-token refresh, session restoration, configurable backend URL (manual or QR scan), and inline password change.
- **Role-based workspaces** for `ADMIN`, `PROFESSOR`, and `STUDENT` with floating navigation bars, live data synchronization, and light/dark theme support.
- **Administrator:**
  - Dashboard with global student, professor, module, session, attendance, and absence statistics.
  - Account management: search, filter by role, create student/professor accounts with interactive profile photo cropping and compression, edit, activate/deactivate, and delete accounts.
  - Filière (academic group) management: create, edit, delete, and view filière students.
  - Module management: create, edit, delete, assign a professor, and link a single filière (automatically enrolling its active students).
  - Read-only consultation of student absence justifications (`Réclamations`).
- **Professor:**
  - Personal dashboard, assigned module consultation, and read-only session history (`Séances`).
  - Quick session launcher (`+ Séance`): select a module and launch either fast one-tap manual roll-call or live in-app camera recording (`Vidéo IA`), closing the session upon completion.
  - Live AI video attendance: records directly from the device or browser camera, runs server face recognition, displays `Absents` first and `Présents` below with one-tap status toggles before closing, and stores the compressed session video.
  - Student justification review (`Réclamations`): inspect the student's claim, attached document, and embedded compressed session video, and approve (rectifying the record to `PRESENT`) or reject in one tap.
- **Student:**
  - Personal attendance overview and history (`Présent` / `Absent`) with module and status filters.
  - Submission of absence justifications (`Réclamations`) with an optional supporting document, and cancellation of pending submissions.
  - Notifications with unread count and read/delete actions.
- **Shared:** minimal profile screen (read-only photo, name, email, and inline password change), notification center, responsive header, and pull-to-refresh.

### Backend (`backend/`)
- **Authentication & security:** JWT access and refresh tokens with rotation and revocation, Argon2 password hashing, role-based access control, request logging, security headers, and CORS.
- **Admin management:** CRUD for student and professor accounts, compressed profile photo uploads (JPEG/PNG, up to 5 MB), filières (`academic_groups`), admin-managed modules (`courses`) with single-filière automatic student enrollment, professor assignments, and dashboard statistics.
- **Attendance & justifications:** Professor-managed attendance sessions (`SCHEDULED`, `ACTIVE`, `CLOSED`, `CANCELLED`), manual and automatic attendance marking with duplicate prevention, compressed session video storage (`ffmpeg` H.264) and authenticated streaming (`GET /api/v1/attendance/sessions/{session_id}/video`), student attendance consultation, absence justifications with document uploads and approval rectification, and internal notifications.
- **AI video analysis and automatic attendance:** Internal YuNet + SFace pipeline (with automatic WebM-to-MP4 `ffmpeg` normalization for browser recordings) that analyzes uploaded class videos through `POST /api/v1/ai/analyze-video`, restricted to authenticated professors. When `session_id` is supplied for an active session, detected faces are matched against enrolled students' profile photos, attendance is marked after the full video is processed, and the compressed video is stored for future justification review. Model weights are installed separately and are not committed.

## Quick Start

Component-specific setup and detailed technical documentation are in [frontend/README.md](frontend/README.md) and [backend/README.md](backend/README.md).

### Prerequisites
- **Python 3.11+** & **Docker** (for backend & PostgreSQL database)
- **Flutter SDK** (`^3.14.2`) & **Android Studio / Chrome** (for frontend)

---

### 1. Run the Backend (FastAPI + PostgreSQL)

```bash
cd backend

# Create and activate virtual environment
python3 -m venv .venv
source .venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Configure environment
cp .env.example .env

# Start PostgreSQL 16 container
docker compose up -d db

# Apply database migrations
alembic upgrade head

# Seed test accounts & sample data (password: 11111111)
python -m app.scripts.seed_db --reset

# Run the API server (accessible from emulator, web, and LAN devices)
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

On startup, the backend prints QR codes in the terminal for connecting mobile devices (you can also print them anytime with `python -m app.scripts.show_qr`).

- **Interactive API Documentation (Swagger):** [http://localhost:8000/docs](http://localhost:8000/docs)
- **Health Check:** [http://localhost:8000/health](http://localhost:8000/health)

---

### 2. Download the AI Model Weights

*(Optional)* To enable the AI video analysis feature (`Présence intelligente`), download the YuNet and SFace ONNX weights into `backend/app/ai/models/`:

```bash
cd backend
mkdir -p app/ai/models
curl -fL https://huggingface.co/opencv/face_detection_yunet/resolve/main/face_detection_yunet_2023mar.onnx -o app/ai/models/face_detection_yunet_2023mar.onnx
curl -fL https://huggingface.co/opencv/face_recognition_sface/resolve/main/face_recognition_sface_2021dec.onnx -o app/ai/models/face_recognition_sface_2021dec.onnx
```

---

### 3. Run the Frontend (Flutter App)

In a separate terminal:

```bash
cd frontend

# Install Flutter packages
flutter pub get

# Run on connected device or default target
flutter run
```

To target Chrome web browser (fixed port matches the default `CORS_ORIGINS` in `backend/.env`):
```bash
flutter run -d chrome --web-port 5173
```
If you run Chrome on a different port, add that `http://localhost:<port>` origin to `CORS_ORIGINS` in `backend/.env` and restart the backend.

#### Backend URL Configuration
Tap the gear icon in the top-left corner of the login screen to configure the backend URL manually or tap **Scanner QR** inside the popup to scan the QR code printed by the backend terminal.

- **Android Emulator:** Defaults to `http://10.0.2.2:8000`
- **Chrome / Web / Desktop:** Set server URL to `http://localhost:8000`
- **Physical Device:** Set server URL to your machine's LAN IP (e.g. `http://192.168.1.10:8000`) or scan the LAN QR code

Log in using the seed admin credentials or an account created via the Administrator workspace.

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
