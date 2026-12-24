# AreYouHere - Student Attendance Management API

A secure, modular REST API for university attendance management built with FastAPI,
PostgreSQL, SQLAlchemy, Alembic, Pydantic, JWT and Argon2.

The platform has three roles:

- **ADMIN**: manages accounts, academic groups, courses, assignments, enrollments, and system statistics.
- **PROFESSOR**: creates and updates own courses, manages attendance sessions and manual attendance for assigned courses, and reviews justifications.
- **STUDENT**: consults only personal attendance data, submits absence justifications, and manages personal notifications.

The backend also embeds an internal AI module (YuNet + SFace) for video face detection,
embedding extraction and student matching. When a video is analyzed for an active
attendance session, enrolled students are identified from their registered profile
photos and attendance is recorded automatically after the complete video is processed.
The external provider boundary remains disabled by default.

---

## Table of contents

1. [Features](#features)
2. [Technology stack](#technology-stack)
3. [Architecture](#architecture)
4. [Permissions](#permissions)
5. [Business rules](#business-rules)
6. [Security](#security)
7. [AI module](#ai-module)
8. [Installation](#installation)
9. [Environment variables](#environment-variables)
10. [Database migrations](#database-migrations)
11. [Running the API](#running-the-api)
12. [Tests](#tests)
13. [API reference](#api-reference)
14. [Example workflow](#example-workflow)
15. [Operational notes](#operational-notes)

---

## Features

- JWT access and refresh tokens with rotation, revocation and logout.
- Argon2 password hashing.
- Role-based access control enforced from trusted database data.
- Centralized admin account management: create student/professor accounts, list, search,
  filter, paginate, inspect, update, activate, deactivate and delete when applicable.
- Profile photos: mandatory for students, optional for professors, validated by content
  signature (JPEG/JPG/PNG), limited to 5 MB and stored with UUID names under
  `storage/users/students` and `storage/users/professors`.
- Academic management: groups, courses, professor assignment, student group assignment,
  course enrollment.
- Admin dashboard statistics: students, professors, courses, sessions, records, absences,
  attendance rate and absence rate.
- Professor attendance sessions with `SCHEDULED`, `ACTIVE`, `CLOSED`, `CANCELLED` states.
- Manual attendance marking: `PRESENT`, `ABSENT`, `LATE`.
- Duplicate attendance prevention through a unique `(session_id, student_id)` constraint
  and service-level checks.
- Student attendance consultation, filters and per-course percentages.
- Absence justifications with optional secure document uploads and professor review.
- Internal notifications with read/unread state and ownership checks.
- Centralized exception handling, request logging, security headers and CORS.
- Pytest suite covering authentication, RBAC, admin, attendance, justifications,
  notifications, invalid input and unauthorized access.
- Internal AI video analysis module (YuNet + SFace) exposed at
  `POST /api/v1/ai/analyze-video` for professors, with lazy model loading and strict
  upload validation.
- Automatic attendance from video: matching against enrolled students' profile photos
  with SFace cosine similarity, duplicate prevention, `PRESENT`/`ABSENT` marking after
  full video processing, and unknown/ambiguous face reporting.
- Disabled external-provider facial-recognition integration point.

---

## Technology stack

| Component | Technology |
| --- | --- |
| Language | Python 3.11+ (tested with Python 3.14) |
| Web framework | FastAPI |
| Database | PostgreSQL 16 |
| ORM | SQLAlchemy 2.x |
| Migrations | Alembic |
| Validation | Pydantic 2.x |
| Authentication | JWT (PyJWT) |
| Password hashing | Argon2 (`argon2-cffi`) |
| File uploads | `python-multipart` |
| AI / computer vision | OpenCV (`opencv-python-headless`), NumPy |
| Tests | Pytest, FastAPI TestClient, SQLite test database |
| Configuration | `python-dotenv` + `pydantic-settings` |

---

## Architecture

```text
backend/
├── app/
│   ├── main.py
│   ├── core/
│   │   ├── config.py
│   │   ├── logging.py
│   │   ├── permissions.py
│   │   └── security.py
│   ├── database/
│   │   ├── base.py
│   │   └── connection.py
│   ├── models/
│   │   ├── user.py
│   │   ├── student.py
│   │   ├── professor.py
│   │   ├── academic_group.py
│   │   ├── course.py
│   │   ├── enrollment.py
│   │   ├── attendance.py
│   │   ├── absence_justification.py
│   │   ├── notification.py
│   │   ├── token.py
│   │   └── enums.py
│   ├── schemas/
│   │   ├── auth.py
│   │   ├── user.py
│   │   ├── student.py
│   │   ├── professor.py
│   │   ├── academic.py
│   │   ├── course.py
│   │   ├── attendance.py
│   │   ├── justification.py
│   │   ├── notification.py
│   │   ├── admin.py
│   │   └── common.py
│   ├── routers/
│   │   ├── auth.py
│   │   ├── admin.py
│   │   ├── students.py
│   │   ├── professors.py
│   │   ├── courses.py
│   │   ├── attendance.py
│   │   ├── justifications.py
│   │   ├── notifications.py
│   │   └── ai_integration.py
│   ├── services/
│   │   ├── auth_service.py
│   │   ├── user_service.py
│   │   ├── academic_service.py
│   │   ├── admin_service.py
│   │   ├── attendance_service.py
│   │   ├── justification_service.py
│   │   ├── notification_service.py
│   │   └── ...
│   ├── repositories/
│   │   ├── user_repository.py
│   │   ├── student_repository.py
│   │   ├── professor_repository.py
│   │   ├── course_repository.py
│   │   ├── group_repository.py
│   │   ├── enrollment_repository.py
│   │   ├── attendance_repository.py
│   │   ├── justification_repository.py
│   │   ├── notification_repository.py
│   │   └── token_repository.py
│   ├── middleware/
│   │   ├── logging.py
│   │   └── security_headers.py
│   ├── dependencies/
│   │   ├── authentication.py
│   │   └── authorization.py
│   ├── ai/
│   │   ├── assets/          # sample images and preserved example outputs
│   │   ├── interfaces/      # future provider contract
│   │   ├── models/          # ONNX weights (gitignored) and download guide
│   │   ├── schemas/         # face detection and video analysis schemas
│   │   ├── scripts/         # model check, detection, recognition and pipeline scripts
│   │   ├── services/        # video pipeline, embedding and analysis services
│   │   └── utils/           # module-relative asset paths
│   ├── utils/
│   │   ├── exceptions.py
│   │   ├── files.py
│   │   ├── pagination.py
│   │   └── stats.py
│   └── scripts/create_admin.py
├── migrations/
├── tests/
├── alembic.ini
├── docker-compose.yml
├── pytest.ini
├── requirements.txt
├── .env.example
└── README.md
```

Responsibility boundaries:

- **Routers** validate HTTP input and delegate.
- **Services** contain business rules and transactions.
- **Repositories** contain database queries.
- **Models** define persistence and relationships.
- **Schemas** define request and response contracts.

---

## Permissions

| Capability | Admin | Professor | Student |
| --- | :---: | :---: | :---: |
| Manage all accounts | yes | no | no |
| Manage academic groups | yes | no | no |
| Create courses | any course | own courses | no |
| Update courses | any course | own courses | no |
| Delete courses | yes | no | no |
| Assign professors and enroll students | yes | no | no |
| View assigned courses | all | assigned | enrolled |
| View course roster | any course | assigned only | no |
| Create/start/close sessions | no | assigned courses | no |
| Mark/update attendance | no | assigned courses | no |
| View attendance history | dashboard only | assigned courses | own only |
| Submit justifications | no | no | own records |
| Review justifications | view all | assigned courses | no |
| Notifications | own | own | own |
| AI video analysis | no | yes | no |
| AI detection placeholder | no | assigned active sessions only | no |

The role stored in a JWT is never trusted. Every request reloads the user from the
database and checks `is_active` and the current role.

---

## Business rules

### Attendance

- A course is managed by at most one assigned professor.
- Only the assigned professor can manage its sessions and records.
- A session must be `ACTIVE` to mark or update attendance.
- A `CLOSED` session is immutable.
- A student can have only one record per session.
- Only enrolled students can be marked.
- Attendance rate = `(PRESENT + LATE) / total records`.
- Absence rate = `ABSENT / total records`.
- Students can never modify attendance.

### Justifications

- A student can justify only their own `ABSENT` or `LATE` record.
- One justification exists per attendance record.
- Only `PENDING` justifications can be cancelled or reviewed.
- Rejections require a written reason.
- Every decision records the professor and timestamp.
- Approving or rejecting **never modifies or deletes** the original attendance record.
- Cancelling a pending justification deletes the claim and its uploaded document.

### Deletion

- Accounts with academic history must be deactivated, not deleted.
- Courses with attendance sessions cannot be deleted.
- Deleting an academic group detaches its students before removal.
- Administrators cannot delete or deactivate their own account.

### Notifications

- Attendance marking notifies the student (`PRESENT`, `ABSENT`, `LATE`).
- Justification submission notifies the assigned professor, or administrators when no
  professor is assigned.
- Justification decisions notify the student.
- Users can only list, read or delete their own notifications.

---

## Security

- Argon2 password hashing; hashes are never returned or logged.
- Access tokens expire after `ACCESS_TOKEN_EXPIRE_MINUTES`.
- Refresh tokens expire after `REFRESH_TOKEN_EXPIRE_DAYS` and are rotated on refresh.
- Logout blacklists the current access token and revokes the refresh token.
- Deactivation and password changes revoke refresh tokens.
- Role checks are enforced per endpoint and per resource ownership.
- SQL injection is mitigated through SQLAlchemy expression language.
- Pydantic validates all request bodies and query parameters.
- CORS origins come from `CORS_ORIGINS`.
- Centralized exception handlers avoid leaking internal details.
- Request logging excludes bodies, passwords and tokens.
- Security headers: `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`,
  `Permissions-Policy`, `Cross-Origin-Resource-Policy`, and HSTS in production.
- Upload validation:
  - allowed types: PDF, JPEG, PNG (validated by file signature, not only MIME type);
  - profile photos are restricted to JPEG/JPG/PNG;
  - documents are limited by `MAX_UPLOAD_SIZE`; photos are limited by `MAX_PHOTO_SIZE`
    (5 MB by default);
  - random UUID storage names; the original filename is never used as a path;
  - user photos are stored under `storage/users/students` and
    `storage/users/professors`; only the relative path is persisted in the database;
  - replaced or deleted photos are removed from disk after the database commit;
  - originals are never served publicly;
  - downloads are authorized per owner/professor/admin.

Production checklist:

- Set a long random `SECRET_KEY`.
- Use HTTPS behind a reverse proxy.
- Restrict `CORS_ORIGINS`.
- Use a dedicated PostgreSQL user with minimal privileges.
- Configure log retention and monitoring.
- Add rate limiting at the reverse proxy or gateway.
- Periodically clean `revoked_access_tokens` rows after token expiry.

---

## AI module

The AI module lives inside the backend at `app/ai/` and runs in-process. It uses two
pre-trained OpenCV ONNX models:

- **YuNet** for face detection (boxes, five landmarks, confidence scores);
- **SFace** for alignment to 112 × 112 pixels, 128-value embeddings and cosine
  comparison.

### Components

- `app/ai/services/video_pipeline.py`: YuNet + SFace pipeline, lazy model loading,
  thread-safe execution and JSON report generation.
- `app/ai/services/video_analysis_service.py`: validates uploads, streams them to a
  temporary file, runs the pipeline in a worker thread and maps errors to API errors.
- `app/ai/services/face_embedding_service.py`: single-face embedding extraction and
  comparison helpers.
- `app/ai/services/face_matching_service.py`: classifies detected face embeddings
  against enrolled student references using SFace cosine similarity.
- `app/ai/services/video_upload.py`: shared validated temporary MP4 upload handling.
- `app/ai/schemas/video_analysis.py` and `app/ai/schemas/attendance_recognition.py`:
  response schemas for video analysis and automatic attendance results.
- `app/services/automatic_attendance_service.py`: connects matching results to student
  photos and the attendance service.
- `app/ai/interfaces/face_recognition_interface.py`,
  `app/ai/schemas/face_detection.py` and
  `app/ai/services/face_recognition_service.py`: disabled boundary for a future
  verified external provider.
- `app/ai/scripts/`: developer scripts (`check_models`, `detect_image`, `detect_video`,
  `recognize_faces`, `run_pipeline`).
- `app/ai/models/`: model weights directory (gitignored, see its `README.md`).

### Models

The ONNX weight files are not committed. Download them into `backend/app/ai/models/`
(or the `AI_MODELS_DIR` directory):

```bash
cd backend
curl -fL https://huggingface.co/opencv/face_detection_yunet/resolve/main/face_detection_yunet_2023mar.onnx \
  -o app/ai/models/face_detection_yunet_2023mar.onnx
curl -fL https://huggingface.co/opencv/face_recognition_sface/resolve/main/face_recognition_sface_2021dec.onnx \
  -o app/ai/models/face_recognition_sface_2021dec.onnx
python -m app.ai.scripts.check_models
```

Models load lazily on first use, so the API starts even when weights are absent.
Paths resolve relative to `backend/`, and threshold/FPS/size limits are configurable.

### Video analysis endpoint

- `POST /api/v1/ai/analyze-video` accepts a multipart field `file` (MP4 only, 50 MB by
  default) from an authenticated professor and an optional `session_id` form field.
- Without `session_id`, it returns global and per-frame statistics only: face counts,
  valid/failed embeddings, timings and extraction success rate.
- With `session_id`, the session must be `ACTIVE` and belong to a course assigned to the
  professor. Enrolled students' profile photos are embedded with SFace, each detected
  face is matched by cosine similarity, and the response adds:
  - `present` students with similarity score, detection timestamp and record id;
  - `absent` students marked only after the full video was processed;
  - `unknown_faces` for detections below `AI_RECOGNITION_THRESHOLD`;
  - `manual_verification` for ambiguous matches or unavailable reference photos.
- Existing records are never duplicated or overwritten; repeated analyses skip already
  recorded students.
- Errors: `400` empty file or session not active, `401` unauthenticated, `403`
  non-professor or unassigned professor, `404` session not found, `413` too large,
  `415` non-MP4, `422` unprocessable video or no usable frames, `503` models
  unavailable.
- Temporary uploads are deleted after processing and no embeddings are persisted.

### Disabled provider boundary

- `POST /api/v1/ai/face-detection` remains limited to authenticated professors
  assigned to the course of an active attendance session.
- Detection is accepted only while the attendance session is `ACTIVE`; scheduled,
  closed and cancelled sessions are rejected with `400`.
- The endpoint returns `503` unless `AI_INTEGRATION_ENABLED=true` and a verified
  provider is configured. `AI_INTEGRATION_API_KEY` is reserved for a future provider
  credential.
- The future external AI component must not write to the database directly; it must
  call a controlled attendance service.
- No facial images, embeddings or biometric templates are stored. A future biometric
  module must define explicit consent, retention, access-control and deletion policies.

The notification layer also exposes a `NotificationPublisher` protocol with a no-op
implementation, so a future WebSocket publisher can be integrated without changing
business logic. Module details are in `app/ai/README.md`.

---

## Installation

### Prerequisites

- Python 3.11+ (tested on Python 3.14)
- PostgreSQL 16, or Docker
- `pip`

### 1. Create and activate a virtual environment

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
```

### 2. Configure environment variables

```bash
cp .env.example .env
python -c "import secrets; print(secrets.token_urlsafe(48))"
```

Put the generated value in `SECRET_KEY`. Never commit `.env`.

### 3. Start PostgreSQL

Using Docker:

```bash
docker compose up -d db
```

Or use an existing PostgreSQL instance and update `DATABASE_URL`.

### 4. Apply migrations

```bash
alembic upgrade head
```

### 5. Seed test accounts & data (Admin, Professors, Students, Courses)

To populate the database with default accounts (password: `11111111`), academic groups, courses, enrollments, and sessions:

```bash
python -m app.scripts.seed_db --reset
```

Or to create an administrator account manually:

```bash
python -m app.scripts.create_admin \
  --email admin@example.com \
  --password 'ChangeMe123!' \
  --full-name 'System Administrator'
```

### 6. Install AI model weights

Required for the video analysis endpoint only. Run from `backend/`:

```bash
curl -fL https://huggingface.co/opencv/face_detection_yunet/resolve/main/face_detection_yunet_2023mar.onnx \
  -o app/ai/models/face_detection_yunet_2023mar.onnx
curl -fL https://huggingface.co/opencv/face_recognition_sface/resolve/main/face_recognition_sface_2021dec.onnx \
  -o app/ai/models/face_recognition_sface_2021dec.onnx
python -m app.ai.scripts.check_models
```

### 7. Run the API

```bash
uvicorn app.main:app --reload
```

- Swagger UI: <http://localhost:8000/docs>
- ReDoc: <http://localhost:8000/redoc>
- OpenAPI JSON: <http://localhost:8000/openapi.json>
- Health: <http://localhost:8000/health>

All business endpoints use the prefix `/api/v1`.

---

## Environment variables

| Variable | Required | Default | Description |
| --- | :---: | --- | --- |
| `DATABASE_URL` | yes | local PostgreSQL URL | SQLAlchemy URL; use `postgresql+psycopg://...` |
| `SECRET_KEY` | yes | development placeholder | JWT signing key; at least 32 random characters in production |
| `ACCESS_TOKEN_EXPIRE_MINUTES` | no | `30` | Access token lifetime |
| `REFRESH_TOKEN_EXPIRE_DAYS` | no | `7` | Refresh token lifetime |
| `CORS_ORIGINS` | no | localhost origins | Comma-separated allowed origins |
| `MAX_UPLOAD_SIZE` | no | `5242880` | Maximum document upload size in bytes |
| `MAX_PHOTO_SIZE` | no | `5242880` | Maximum profile photo size in bytes (5 MB) |
| `ENVIRONMENT` | no | `development` | Enables production safety checks |
| `DEBUG` | no | `false` | Debug flag |
| `LOG_LEVEL` | no | `INFO` | Logging level |
| `DATABASE_ECHO` | no | `false` | SQL echo |
| `UPLOAD_DIR` | no | `storage` | Relative or absolute upload directory |
| `ALLOWED_UPLOAD_TYPES` | no | PDF/JPEG/PNG | Comma-separated allowed MIME types |
| `AI_INTEGRATION_ENABLED` | no | `false` | Enables the disabled external AI provider boundary |
| `AI_INTEGRATION_API_KEY` | when AI integration enabled | empty | Reserved API key for a future external AI provider |
| `AI_MODELS_DIR` | no | `app/ai/models` | ONNX model directory relative to `backend/` |
| `AI_VIDEO_MAX_SIZE` | no | `52428800` | Maximum uploaded video size in bytes (50 MB) |
| `AI_TARGET_FPS` | no | `2` | Video frame sampling rate |
| `AI_DETECTION_THRESHOLD` | no | `0.8` | YuNet face detection threshold |
| `AI_RECOGNITION_THRESHOLD` | no | `0.363` | SFace cosine similarity threshold |
| `AI_RECOGNITION_MARGIN` | no | `0.05` | Minimum gap between best and second candidate before a match is considered ambiguous |
| `ADMIN_EMAIL` | no | empty | Seed admin email |
| `ADMIN_PASSWORD` | no | empty | Seed admin password |
| `ADMIN_FULL_NAME` | no | `System Administrator` | Seed admin name |

JWT algorithm is configured with `JWT_ALGORITHM` and defaults to `HS256`.

---

## Database migrations

The initial schema is in `migrations/versions/`.

```bash
# apply all migrations
alembic upgrade head

# create a new migration after model changes
alembic revision --autogenerate -m "describe change"

# inspect current revision
alembic current

# roll back one revision
alembic downgrade -1
```

Production must use Alembic. The application does not call `create_all` at startup.

`docker-compose.yml` exposes PostgreSQL on port `5432` with user, password and database
all named `attendance`.

---

## Tests

```bash
python -m pytest -q
```

The suite uses a separate temporary SQLite database and a temporary upload directory
configured in `tests/conftest.py`. It does not touch development or production data.

Coverage includes:

- login, refresh rotation, logout revocation, password change;
- inactive accounts, invalid tokens and invalid input;
- role and resource authorization;
- admin account/group/course/enrollment/dashboard management;
- professor session lifecycle and manual attendance;
- duplicate records, closed sessions, non-enrolled students;
- student attendance consultation and statistics;
- justification submission, secure uploads, cancellation and review;
- attendance history preservation after justification decisions;
- notification read/unread/delete and ownership;
- AI model loading behavior, video analysis service validation and error mapping;
- AI video diagnostics endpoint authorization, validation and error responses;
- disabled external-provider AI endpoint;
- CORS, documentation and security headers.

---

## API reference

Base path: `/api/v1`. Protected endpoints require:

```http
Authorization: Bearer <access_token>
```

### Authentication

| Method | Path | Access | Description |
| --- | --- | --- | --- |
| POST | `/auth/login` | public | Log in and receive access/refresh tokens |
| POST | `/auth/refresh` | public | Rotate a refresh token |
| POST | `/auth/logout` | authenticated | Revoke current access and optional refresh token |
| GET | `/auth/me` | authenticated | Current user |
| POST | `/auth/change-password` | authenticated | Change password and revoke sessions |

### Administration

| Method | Path | Access | Description |
| --- | --- | --- | --- |
| GET | `/admin/dashboard` | admin | Global attendance statistics |
| POST | `/admin/users` | admin | Create a student or professor account (multipart, photo rules by role) |
| GET | `/admin/users` | admin | List/search/filter/paginate accounts |
| GET | `/admin/users/{user_id}` | admin | Account details with student/professor profile |
| PATCH | `/admin/users/{user_id}` | admin | Update account and profile; optional photo replacement |
| POST | `/admin/users/{user_id}/activate` | admin | Activate account |
| POST | `/admin/users/{user_id}/deactivate` | admin | Deactivate account |
| DELETE | `/admin/users/{user_id}` | admin | Delete account when appropriate |
| GET | `/admin/groups` | admin | List academic groups |
| POST | `/admin/groups` | admin | Create group |
| GET | `/admin/groups/{group_id}` | admin | Get group |
| PATCH | `/admin/groups/{group_id}` | admin | Update group |
| DELETE | `/admin/groups/{group_id}` | admin | Delete group and detach students |
| GET | `/admin/groups/{group_id}/students` | admin | List group students |

### Personal profiles

Administrative account creation, listing and mutation are centralized under
`/admin/users`. The role-specific routers only expose the authenticated profile.

| Method | Path | Access | Description |
| --- | --- | --- | --- |
| GET | `/students/me` | student | Own student profile |
| GET | `/professors/me` | professor | Own professor profile |

Multipart fields for `POST /admin/users`:

- `role`: `student` or `professor` (administrator accounts cannot be created);
- `email`, `password`, `first_name`, `last_name`: required;
- `photo`: required for students, optional for professors (JPEG/JPG/PNG, max 5 MB);
- `student_number`, `academic_group_id`: student profile fields;
- `employee_number`, `department`: professor profile fields;
- `is_active`: optional, defaults to `true`.

`PATCH /admin/users/{user_id}` accepts the same optional fields plus `photo` to replace
the current photo, `remove_photo=true` (professors only) and `clear_academic_group=true`.
The role is immutable.

### Courses and enrollments

| Method | Path | Access | Description |
| --- | --- | --- | --- |
| POST | `/courses` | admin, professor | Create course; professors always own the created course |
| GET | `/courses` | admin | List/search/filter/paginate all courses |
| GET | `/courses/mine` | authenticated | Own courses based on role |
| GET | `/courses/{course_id}` | admin, assigned professor, enrolled student | Course details |
| PATCH | `/courses/{course_id}` | admin, assigned professor | Update course; professor assignment is admin-only |
| DELETE | `/courses/{course_id}` | admin | Delete course without sessions |
| PATCH | `/courses/{course_id}/professor` | admin | Assign/unassign professor |
| GET | `/courses/{course_id}/students` | admin, assigned professor | Course roster |
| GET | `/courses/{course_id}/enrollments` | admin, assigned professor | List enrollments |
| POST | `/courses/{course_id}/enrollments` | admin | Enroll student |
| DELETE | `/courses/{course_id}/enrollments/{student_id}` | admin | Unenroll student |

### Attendance

Professor endpoints:

| Method | Path | Description |
| --- | --- | --- |
| POST | `/attendance/sessions` | Create session |
| GET | `/attendance/sessions` | List own sessions with filters |
| GET | `/attendance/sessions/{session_id}` | Session detail with records |
| POST | `/attendance/sessions/{session_id}/start` | Start session |
| POST | `/attendance/sessions/{session_id}/close` | Close session |
| POST | `/attendance/sessions/{session_id}/records` | Mark a student `PRESENT`, `ABSENT` or `LATE` |
| PATCH | `/attendance/records/{record_id}` | Update record in an active session |
| GET | `/attendance/records` | List records for assigned courses |
| GET | `/attendance/stats` | Overall and per-course statistics |

Student endpoints:

| Method | Path | Description |
| --- | --- | --- |
| GET | `/attendance/me` | Own attendance history with filters |
| GET | `/attendance/me/presences` | Own presence records |
| GET | `/attendance/me/absences` | Own absence records |
| GET | `/attendance/me/lates` | Own late records |
| GET | `/attendance/me/stats` | Overall and per-course percentages |

Common filters: `course_id`, `status`, `date_from`, `date_to`, `page`, `size`.

### Absence justifications

| Method | Path | Access | Description |
| --- | --- | --- | --- |
| POST | `/justifications` | student | Submit multipart claim with optional document |
| GET | `/justifications/me` | student | List own claims |
| GET | `/justifications` | admin, professor | List claims for review |
| GET | `/justifications/{justification_id}` | owner, assigned professor, admin | Claim details |
| PATCH | `/justifications/{justification_id}/review` | assigned professor | Approve or reject |
| DELETE | `/justifications/{justification_id}` | owner student | Cancel pending claim |
| GET | `/justifications/{justification_id}/document` | owner, assigned professor, admin | Download document |

Multipart submit fields:

- `attendance_record_id` (integer, required)
- `description` (string, minimum 10 characters, required)
- `file` (optional PDF/JPEG/PNG)

### Notifications

| Method | Path | Description |
| --- | --- | --- |
| GET | `/notifications` | List own notifications |
| GET | `/notifications/unread` | List own unread notifications |
| GET | `/notifications/unread/count` | Count own unread notifications |
| PATCH | `/notifications/{notification_id}/read` | Mark one as read |
| PATCH | `/notifications/read-all` | Mark all own notifications as read |
| DELETE | `/notifications/{notification_id}` | Delete own notification |

### AI

| Method | Path | Access | Description |
| --- | --- | --- | --- |
| POST | `/ai/analyze-video` | professor | Analyze an uploaded MP4 class video with YuNet + SFace; optionally identify students and mark attendance for an active `session_id` |
| POST | `/ai/face-detection` | assigned professor | Reserved external-provider endpoint for an active session; returns `503` while disabled |

`POST /ai/analyze-video` accepts a multipart field `file` (MP4, 50 MB by default) and
an optional `session_id`. Without `session_id` it returns detection/embedding
statistics only. With `session_id` it also returns present, absent, unknown and
manual-verification results with similarity scores and records attendance for the
active session. It returns `400` for an empty file or inactive session, `404` for an
unknown session, `413` when too large, `415` for non-MP4 input, `422` for unprocessable
videos or no usable frames, and `503` when model weights are not installed.

### Health

| Method | Path | Access | Description |
| --- | --- | --- | --- |
| GET | `/health` | public | Health check (outside the `/api/v1` prefix) |

---

## Example workflow

### 1. Log in

```bash
curl -X POST http://localhost:8000/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@example.com","password":"ChangeMe123!"}'
```

Use the returned `access_token`:

```bash
TOKEN="<access_token>"
```

### 2. Create a professor and a student

Professor photo is optional:

```bash
curl -X POST http://localhost:8000/api/v1/admin/users \
  -H "Authorization: Bearer $TOKEN" \
  -F "role=professor" \
  -F "email=prof@example.com" \
  -F "password=Password123!" \
  -F "first_name=Professor" \
  -F "last_name=One" \
  -F "employee_number=EMP-001" \
  -F "department=Computer Science"
```

Student photo is mandatory:

```bash
curl -X POST http://localhost:8000/api/v1/admin/users \
  -H "Authorization: Bearer $TOKEN" \
  -F "role=student" \
  -F "email=student@example.com" \
  -F "password=Password123!" \
  -F "first_name=Student" \
  -F "last_name=One" \
  -F "student_number=STU-001" \
  -F "photo=@student.jpg;type=image/jpeg"
```

### 3. Create a course, assign the professor, enroll the student

```bash
curl -X POST http://localhost:8000/api/v1/courses \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"code":"CS101","name":"Introduction to CS","credits":4,"professor_id":1}'

curl -X POST http://localhost:8000/api/v1/courses/1/enrollments \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"student_id":1}'
```

### 4. Professor creates and starts a session, then marks attendance

```bash
PROF_TOKEN="<professor access token>"

curl -X POST http://localhost:8000/api/v1/attendance/sessions \
  -H "Authorization: Bearer $PROF_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"course_id":1,"session_date":"2026-09-01","start_time":"09:00:00","end_time":"10:00:00"}'

curl -X POST http://localhost:8000/api/v1/attendance/sessions/1/start \
  -H "Authorization: Bearer $PROF_TOKEN"

curl -X POST http://localhost:8000/api/v1/attendance/sessions/1/records \
  -H "Authorization: Bearer $PROF_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"student_id":1,"status":"ABSENT","note":"No show"}'
```

### 5. Student consults attendance and submits a justification

```bash
STUDENT_TOKEN="<student access token>"

curl http://localhost:8000/api/v1/attendance/me/stats \
  -H "Authorization: Bearer $STUDENT_TOKEN"

curl -X POST http://localhost:8000/api/v1/justifications \
  -H "Authorization: Bearer $STUDENT_TOKEN" \
  -F "attendance_record_id=1" \
  -F "description=Medical appointment with a signed certificate." \
  -F "file=@certificate.pdf;type=application/pdf"
```

### 6. Professor reviews the claim

```bash
curl -X PATCH http://localhost:8000/api/v1/justifications/1/review \
  -H "Authorization: Bearer $PROF_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"status":"APPROVED","response":"Certificate accepted"}'
```

The original attendance record remains `ABSENT`; the decision is stored separately.

---

## Operational notes

- Health endpoint: `GET /health`.
- Uploads and profile photos are stored under `UPLOAD_DIR` (`storage` by default); back up
  this directory if claims and photos must be retained.
- Swagger and ReDoc are enabled by default at `/docs` and `/redoc`.
- The API version prefix is `/api/v1`.
- Responses never include password hashes, passwords or refresh token records.
- The refresh/access revocation tables should be pruned after token expiry in long-running
  deployments.
- WebSockets are not enabled in this version. The notification service publisher boundary
  is ready for a future real-time adapter.
- The facial recognition module runs in-process and authenticated. It reads student
  profile photos on demand and never persists embeddings or biometric templates; only
  attendance records are stored. It must stay consistent with applicable privacy and
  biometric-data regulations.

---

## License

This project is provided for academic and educational use.
