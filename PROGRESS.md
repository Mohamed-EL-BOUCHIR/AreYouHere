# Progress

## 2026-12-29
- Branch `feat/login-ui-minimal` (uncommitted): removed duplicate `Notifications` tab from the Student bottom bar (`router.dart`; still accessible via the top-right bell icon).
- In `StudentAttendanceScreen`, absences that already have a submitted réclamation now show a clickable status row (`Réclamation · En attente/Approuvée/Rejetée`) opening `/student/complaints/<id>` instead of `Réclamer`.
- Made student justification description/comment optional in both backend (`schemas/justification.py`, `routers/justifications.py`) and Flutter (`JustificationCreateScreen`).
- Fixed pull-to-refresh across all screens (`onRefresh` awaits `_future`, `AlwaysScrollableScrollPhysics`), eliminated all remaining `setState(() => _future = ...)` bugs, and updated `LoginScreen` email placeholder to `prenom.nom@uca.ac.ma`.
- Added `AttendanceRingCard` + `showSessionDoneBanner`, fixed `AppLogo` stroke width, aligned orbital dot in `OnboardingScreen`, regenerated all 11 monochrome launcher icons, added 3-slide `OnboardingScreen` (3-tap logo trigger on `LoginScreen`), drifting dot grid behind `LoginScreen`, minimal monochrome theme across Admin/Student/Professor screens, `DELETE /api/v1/attendance/sessions/{session_id}`, and `hasVideo` resume flow.

## 2026-12-24
- Removed stray `frontend/.venv/` directory and added Python virtual-env/cache ignores (`.venv/`, `__pycache__/`, `*.py[cod]`, `.pytest_cache/`) to the root `.gitignore`.
- Increased bottom scroll clearance (`148px` to `156px`) across all list, dashboard, detail, and form screens so content and submit buttons clear the floating bottom toolbar (and professor FAB), and confirmed/displayed view-only réclamation access for `ADMIN` (no approve/reject controls in UI and `403` enforced on `PATCH /justifications/{id}/review`).
- Renamed branch to `feat/ui-ux-overhaul`, enabled the floating rounded bottom bar across Admin, Professor, and Student shells, removed single-student manual `Inscrire` from `CourseDetailScreen` (enrollments follow the Module's Filière), removed the duplicate bottom deactivate button from `AccountFormScreen` (keeping only the `Compte actif` toggle), and added interactive face photo cropping + client/backend compression (`PhotoCropDialog`, `photo_compressor.dart`, and OpenCV compression in `save_user_photo`).
- Removed all `retard` (`late`) UI cards, subtitles, filters, and seed records across admin/professor/student screens; redesigned the top header (`_RoleTopBar` in `app_shell.dart`) with a desktop-friendly user pill and non-distorted circular avatar; simplified `ProfileScreen` to display the read-only avatar (no photo editing for students), full name, email, and inline password-change fields directly on the page.
- Made `DataSyncProvider.instance` a global singleton wired directly inside `ApiClient` (works across Hot Reload without re-running `main()`), updated `AsyncView` to retain previous data during refreshes (zero spinner flicker), and updated `JustificationDetailScreen` + `JustificationsScreen` (with inline quick `Approuver` / `Rejeter` buttons) + `AiAnalysisScreen` to flip UI status badges in-place immediately on mutation.
- Added `academic_group_id` to `Course` (migration `e3f4a5b6c7d8`, applied to DB) enforcing 1 Filière per Module (and per Séance) with automatic student enrollment sync, restricted Module creation/editing to `ADMIN` only (backend + frontend), and renamed UI terminology from `Groupes`/`Cours` to `Filières`/`Modules`.
- Added `DataSyncProvider` + `AutoRefreshMixin` hooked into `ApiClient.onDataMutated` and tab switches so lists/dashboards refresh automatically without page reloads, and replaced the multi-step réclamation review form with direct one-tap `Approuver` and `Rejeter` buttons.
- Replaced "Voir séance / Refaire" in `AiAttendanceReport` with a single `Terminer` button that closes the session, added `ManualAttendanceScreen` for fast one-tap manual roll-call + automatic session close, restored `Séances` as a strictly read-only results tab (no session creation or record editing), and updated `JustificationService.review` (`mark_present`) so approving a réclamation marks an absent student `PRESENT`.
- Added in-app `LiveCameraRecorder` (`camera: ^0.11.0` + `web: ^1.1.0` for Android, iOS, and Chrome Web, plus Linux desktop `ffmpeg` `/dev/video0` fallback) so tapping `Vidéo (IA)` opens and records from the camera immediately with auto-submit and one-tap status toggles in `AiAttendanceReport`.
- Added WebM (`MediaRecorder`) detection and `ffmpeg` H.264 24fps normalization in `backend/app/ai/services/video_upload.py` so browser webcam recordings process cleanly in OpenCV, and embedded inline `AppVideoPlayer` playback of stored session videos on `JustificationDetailScreen`.
- Enforced same-major (`academic_group_id`) enrollment validation in `AcademicService.add_enrollment` so all students in a course belong to the same academic group/major.
- Branch `feat/professor-ux-redesign`: added `video_path` to `AttendanceSession` (migration `d2e3f4a5b6c7`), `ffmpeg` compression helper (`app/utils/video_compression.py`), video storage on `POST /api/v1/ai/analyze-video`, and `GET /api/v1/attendance/sessions/{session_id}/video` endpoint.
- Redesigned professor navigation to a floating rounded 3-tab bottom bar (`Dashboard`, `Cours`, `Réclamations`) with a prominent `Séance` FAB launching `QuickSessionSheet` (course + manual or video AI mode).
- Simplified `AiAttendanceReport` to show `Absents` first and `Présents` below with one-tap status toggles, added session video access button on `JustificationDetailScreen`, and hid `credits` from course list/detail screens.
- Added `http://localhost:35599` to `CORS_ORIGINS` in `backend/.env` (local only) to fix Flutter Web CORS blocking against the local backend.
- Documented `flutter run -d chrome --web-port 5173` and the `CORS_ORIGINS` requirement for custom Chrome ports in `README.md`.

## 2026-12-22
- Fixed Flutter `_dependents.isEmpty` assertion crash when closing the backend URL dialog on `LoginScreen` by moving the `TextEditingController` into a dedicated `_ServerConfigDialog` `StatefulWidget` so it is disposed only after the dialog route is removed.
- Updated `README.md` Quick Start instructions: added `--host 0.0.0.0 --port 8000` and terminal QR code note for the backend, gave AI model weights download its own section with `mkdir -p app/ai/models`, and documented the login screen gear popup (`Scanner QR`).
- Removed the standalone QR scanner button from the `LoginScreen` top bar; the QR scanner remains available inside the backend settings (gear icon) dialog.

## 2026-12-22
- Replaced the icon on `SplashScreen` with the official app logo (`assets/logo.png`).
- Added QR Code scanning functionality for backend server configuration on `LoginScreen` (`QrScannerDialog` using `mobile_scanner`), available directly from the top bar and server settings dialog.

## 2026-12-22
- Added automatic terminal QR code generator (`app/utils/qr_generator.py` and `python -m app.scripts.show_qr`) displaying UTF-8 block QR codes on startup for same-device (localhost/emulator), same-network (LAN/Hotspot IPs), and outside-network (public tunnel/ngrok) connections. Added `qrcode` to `requirements.txt`.

## 2026-12-22
- Updated LoginScreen UI and state: fixed double error message rendering, set official app logo asset (`frontend/assets/logo.png`), added top-right theme toggle button, top-left backend configuration gear button, and "Se souvenir de moi" (Remember Me) checkbox with secure storage persistence.

## 2026-12-22
- Clarified AI model weight download instructions in `README.md` to specify running `cd backend` before executing `curl` output paths.

## 2026-12-22
- Updated root `README.md` Quick Start section with detailed setup & execution steps for both backend (Virtualenv, Docker DB, migrations, admin creation, Uvicorn, AI weights) and frontend (Flutter targets, backend URL configuration).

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
