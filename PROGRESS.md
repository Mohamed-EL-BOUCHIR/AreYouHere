# Progress

## 2026-12-17
- Integrated the FastAPI AI video endpoint into the Flutter professor workspace as a full `Présence intelligente` flow: active session selection, camera/gallery MP4 selection with validation and preview, upload progress, synchronous processing state, attendance report (present/absent/unknown/manual verification), retry and direct attendance corrections.
- Added response/service models, error translations, video helpers (including iOS `.mov` upload normalization), camera/microphone config, and tests for parsing, validation, multipart uploads, role gating, and report rendering.
- Updated frontend/root READMEs and project memory; `flutter test` (25 passed) and `flutter analyze` (no errors/warnings) pass.

## 2026-12-17
- Connected existing YuNet/SFace output to student profile photos and attendance: added `FaceMatchingService`, `AutomaticAttendanceService`, optional `session_id` on `POST /api/v1/ai/analyze-video`, and duplicate-safe automatic `PRESENT`/`ABSENT` marking after full video processing.
- Added `AI_RECOGNITION_MARGIN`, shared video upload helper, attendance result schemas, and tests for matching, unknown/ambiguous detections, duplicate prevention, authorization, and failure safety.
- Updated READMEs and project memory; no AI models, detection algorithm, database tables, or frontend were changed.

## 2026-12-15
- Fixed backend crash: renamed repository `list()` methods to `list_students`/`list_users`/`list_courses`/`list_groups`/`list_justifications`/`list_professors` and `NotificationService.list` to `list_notifications`, updating all call sites. The old names shadowed the builtin `list` inside class bodies, which broke eager annotations (`list[Student]`) on Python 3.11 (Docker base).
- Verified with `pytest` (101 passed), `compileall`, a rebuilt backend image, and container logs/HTTP checks.

## 2026-12-15
- Integrated the Flutter app with the FastAPI backend: Dio client with JWT refresh, secure storage, models, REST services, Provider auth/theme state, GoRouter role-based shells, and all student/professor/admin screens (dashboard, accounts, groups, courses, sessions, attendance, justifications, notifications, AI analysis, profile).
- Replaced the demo app and `AppRepository` with the real API client, updated Android manifest permissions, rewrote widget tests, and updated root/frontend READMEs.
- `flutter analyze` passes without errors/warnings (only Flutter deprecation/prefer-initializing-formals infos remain); `flutter test` passes. Android APK build was attempted but Gradle could not download `io.flutter` debug artifacts from `storage.googleapis.com` due to unavailable network access.

## 2026-12-15
- Integrated the top-level `ai/` module into `backend/app/ai/` (pipeline and embedding services, schemas, scripts, assets, model config) and added professor-only `POST /api/v1/ai/analyze-video`.
- Added OpenCV/NumPy dependencies, AI settings, tests for model loading/services/endpoint, and updated backend/root documentation.
- Removed the old top-level `ai/` directory after verifying functionality was preserved.

## 2026-12-15
- Merged `Backend_branch1` into `main` (`backend/`), updated root `README.md` and `AGENTS.md`, and added run guides in `frontend/README.md` and `backend/README.md`.
- Reimplemented professor interfaces, updated login UI and theme, and updated `frontend/test/widget_test.dart`.
- Organized `docs/` (`CahierDeCharge/`, `Week 1 Report/`, and template folders `Week 2 Report/` to `Week 4 Report/`).
- Created `README.md` in English documenting implemented features, setup, usage, and project structure.
- Recorded `README language: English` in `MEMORY.md`.
- Removed `MEMORY.md` and `PROGRESS.md` from `.gitignore` per user request.
- Added root `.gitignore` (secrets, local data, OS/editor files, and build outputs).
- Added `AGENTS.md` with Flutter commands in section 10.
- Initialized local `MEMORY.md` and `PROGRESS.md`.
