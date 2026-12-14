# AreYouHere - Student Attendance Management API

A secure, modular REST API for university attendance management built with FastAPI,
PostgreSQL, SQLAlchemy, Alembic, Pydantic, JWT and Argon2.

The platform has three roles:

- **ADMIN**: manages accounts, academic groups, courses, assignments, enrollments, and system statistics.
- **PROFESSOR**: creates and updates own courses, manages attendance sessions and manual attendance for assigned courses, and reviews justifications.
- **STUDENT**: consults only personal attendance data, submits absence justifications, and manages personal notifications.

Facial recognition is intentionally **not implemented**. The project contains only its
interfaces, schemas, service boundary and a disabled placeholder endpoint.

---

## Table of contents

1. [Features](#features)
2. [Technology stack](#technology-stack)
3. [Architecture](#architecture)
4. [Permissions](#permissions)
5. [Business rules](#business-rules)
6. [Security](#security)
7. [AI integration boundary](#ai-integration-boundary)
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
- Disabled facial-recognition integration point with no detection logic.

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
| Tests | Pytest, FastAPI TestClient, SQLite test database |
| Configuration | `python-dotenv` + `pydantic-settings` |

---

## Architecture

```text
mon_projet/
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
│   │   ├── interfaces/face_recognition_interface.py
│   │   ├── services/face_recognition_service.py
│   │   └── schemas/face_detection.py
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
| AI placeholder | no | assigned active sessions only | no |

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

## AI integration boundary

This version does **not** perform facial recognition and contains no OpenCV, PyTorch,
YOLO or face-recognition dependencies.

Prepared components:

- `app/ai/interfaces/face_recognition_interface.py`: abstract provider contract.
- `app/ai/schemas/face_detection.py`: detection event and verification schemas.
- `app/ai/services/face_recognition_service.py`: integration boundary. It performs no
  detection and never marks attendance.
- `POST /api/v1/ai/face-detection`: JWT-protected placeholder returning `503` by default.

Access and safety rules:

- Only authenticated professors may call the endpoint. Admin and student tokens receive
  `403`, missing or invalid tokens receive `401`.
- The professor must be assigned to the course of the attendance session, and the
  session must belong to that course.
- Detection is accepted only while the attendance session is `ACTIVE`; scheduled,
  closed and cancelled sessions are rejected with `400`.
- Detection is disabled unless `AI_INTEGRATION_ENABLED=true`.
- Even when enabled, no provider is installed, so the service returns `503`.
- `AI_INTEGRATION_API_KEY` is reserved for a future provider credential; it is not an
  endpoint authentication mechanism.
- No attendance is marked automatically without a real verified detection source.
- The future AI component must not write to the database directly. It must call a
  controlled attendance service.
- No facial images, embeddings or biometric templates are stored in this version.
- A future biometric module must define explicit consent, retention, access-control and
  deletion policies before collecting any biometric data.

The notification layer also exposes a `NotificationPublisher` protocol with a no-op
implementation, so a future WebSocket publisher can be integrated without changing
business logic.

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

### 5. Create the first administrator

```bash
python -m app.scripts.create_admin \
  --email admin@example.com \
  --password 'ChangeMe123!' \
  --full-name 'System Administrator'
```

Alternatively set `ADMIN_EMAIL`, `ADMIN_PASSWORD` and `ADMIN_FULL_NAME` in `.env` and run:

```bash
python -m app.scripts.create_admin
```

### 6. Run the API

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
| `AI_INTEGRATION_ENABLED` | no | `false` | Enables the future AI integration boundary |
| `AI_INTEGRATION_API_KEY` | when AI enabled | empty | API key for the future external AI component |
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
- disabled AI endpoint;
- CORS, documentation and security headers.

Current result: **58 tests passing**.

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

### AI integration (disabled)

| Method | Path | Access | Description |
| --- | --- | --- | --- |
| POST | `/ai/face-detection` | assigned professor | Reserved detection endpoint for an active session; returns `503` while disabled |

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
- The facial recognition module must remain separate, authenticated, audited and consistent
  with applicable privacy and biometric-data regulations.

---

## License

This project is provided for academic and educational use.
