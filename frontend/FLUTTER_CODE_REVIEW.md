# Flutter Code Review — AreYouHere

**Date:** 2026-12-15
**Reviewer:** opencode (read-only review)
**Scope:** `frontend/` — 57 Dart files, 9,715 lines — plus the FastAPI integration contracts in `backend/`
**Mode:** Analysis only. No source, config, dependency, or generated file was modified.

---

## A. Scope and Methodology

Reviewed:

- All 57 files under `frontend/lib` (`app/`, `core/`, `features/`, `models/`, `providers/`, `services/`, `shared/`, `widgets/`, `main.dart`)
- `frontend/pubspec.yaml`, `analysis_options.yaml`, `test/widget_test.dart`
- `frontend/android/app/src/main/AndroidManifest.xml`, `frontend/ios/Runner/Info.plist`
- Backend routers, schemas, services, dependencies, enums, and `utils/stats.py` to verify request/response contracts

Commands executed:

| Command | Result |
|---|---|
| `flutter analyze --no-pub` | **36 infos, 0 warnings, 0 errors** (33 `deprecated_member_use`, 3 `prefer_initializing_formals`) |
| `flutter test --no-pub` | **1 test passed** (`test/widget_test.dart`) |
| Dart URI resolution check | Confirmed relative imports in `change_password_dialog.dart` resolve correctly |
| Targeted `grep`/line-count audits | Dead code, unused dependencies, hard-coded page sizes, null assertions |

Limitations:

- No physical device or emulator was run.
- No live backend was available for end-to-end calls; integration findings are based on code contracts.
- No web build was run; the web finding below is a compile-level analysis (`dart:io` usage).
- Items marked **[potential]** depend on runtime conditions; items marked **[confirmed]** are proven by source examination.

---

## B. Critical Issues

**No confirmed CRITICAL issues.** The project compiles (analyzer: 0 errors) and the existing test passes. No issue found that prevents the app from building or starting.

One path that *looks* broken is not:

- `frontend/lib/shared/change_password_dialog.dart:4-6` imports `../../core/...` and `../../providers/...`. From `lib/shared/`, two `..` segments would normally leave `lib/`. Dart resolves relative imports against the package URI (`package:are_you_here/shared/...`) and clamps `..` at the package root, so these resolve to `package:are_you_here/core/...` and `package:are_you_here/providers/...`. Verified with `Uri.resolve`. **Not a bug**, but `../core/...` and `../providers/...` are clearer and should be normalized when the file is next touched.

---

## C. Issue Index

Severity: **HIGH** = broken behavior or security exposure; **MEDIUM** = degraded reliability/portability/data completeness; **LOW** = code quality, dead code, minor UX.

| ID | Severity | File:Line | Finding | Recommended fix (short) |
|---|---|---|---|---|
| H-01 | HIGH | `core/utils/formatters.dart:37-40`; `features/student/student_home_screen.dart:120,175,181-183`; `features/professors/professor_home_screen.dart:123,212,218-220`; `features/administration/admin_dashboard_screen.dart:144,150-151,164,170-171`; `backend/app/utils/stats.py:6` | Attendance/absence percentages are multiplied by 100 twice; progress bars always full; thresholds always true | Use `Formatters.percent` for labels and `/100` for bars/thresholds |
| H-02 | HIGH | `core/network/api_client.dart:43-47,55-58,115-120`; `services/auth_service.dart:30-39`; `backend/app/routers/auth.py:42-56` | Logout is sent without `Authorization` and always receives 401; server never revokes tokens | Remove `logout` from `_isAuthEndpoint` so the bearer header is attached |
| H-03 | HIGH | `ios/Runner/Info.plist`; `core/constants/app_constants.dart:3-7` | iOS has no photo-library usage description (picker crash) and no ATS exception for the default HTTP URL | Add `NSPhotoLibraryUsageDescription` and an ATS/local-network policy; document iOS base URL |
| M-01 | MEDIUM | `core/network/api_client.dart:1,202-204` | Unconditional `dart:io`, `Platform.pathSeparator`, `MultipartFile.fromFile` break web | Use `XFile.readAsBytes()` + `MultipartFile.fromBytes`, or conditional imports |
| M-02 | MEDIUM | `android/.../AndroidManifest.xml`; `core/network/api_client.dart`; `features/authentication/login_screen.dart:55-96` | Cleartext HTTP allowed globally; arbitrary runtime base URL enables credential exfiltration | HTTPS default, debug-only cleartext config, validate/allowlist server URLs |
| M-03 | MEDIUM | `features/courses/course_detail_screen.dart:38,137` | `context.read<AuthProvider>().user!` can throw during forced logout/session-expiry rebuild | Use `user?.role` (nullable) and degrade safely |
| M-04 | MEDIUM | `providers/auth_provider.dart:37-44,60-67`; `services/auth_service.dart:12-26` | Startup awaits are outside `try`; login persists tokens before `me()` succeeds | Wrap initialization; roll back tokens if `me()` fails |
| M-05 | MEDIUM | `features/courses/course_detail_screen.dart:58,61,301`; `features/professors/session_detail_screen.dart:44`; `features/professors/sessions_screen.dart:39`; `features/complaints/justifications_screen.dart:39,46`; `features/complaints/justification_create_screen.dart:53-55`; `features/administration/group_detail_screen.dart:30`; `features/courses/courses_screen.dart:48`; `features/courses/course_form_screen.dart:50` | Hard-coded `size: 100` with no pagination UI truncates students, courses, sessions, and complaints | Add paging/infinite scroll or fetch all pages for pickers |
| M-06 | MEDIUM | `features/professors/session_detail_screen.dart:53-56,74-77`; `features/professors/sessions_screen.dart:90-95` | Starting/closing a session refreshes only the detail; list stays stale because detail never pops with `true` | `context.pop(true)` after start/close, or refresh the list on return |
| L-01 | LOW | `pubspec.yaml:34-41,66` | Unused `google_fonts`, `video_player`, `permission_handler`; unused 1.5 MB `assets/demo/example_vid.mp4` | Remove unused dependencies/assets |
| L-02 | LOW | `core/network/api_endpoints.dart:60`; `core/utils/formatters.dart:32`; `models/page_result.dart:16`; `core/storage/token_storage.dart:29`; `main.dart:38-40` | Dead helpers/endpoints/providers: `faceDetection`, `justificationDocument`, `Formatters.percent`, `PageResult.empty/hasNext`, `TokenStorage.clearAll` | Remove or use them |
| L-03 | LOW | `app/router.dart:374-379`; admin shell `app/router.dart:223-282` | `/admin/complaints/:id` is reachable only by URL; no admin complaints tab/list entry | Add an admin complaints branch (backend already allows admin on `GET /justifications`) |
| L-04 | LOW | `app/router.dart:285-379` | Detail/form routes are top-level, so bottom navigation disappears on push | Nest details in the role shell or use a nested navigator |
| L-05 | LOW | `features/complaints/justification_create_screen.dart:123-125` | `_selectedRecord` is mutated inside `build` without `setState` | Initialize in `initState`/after load; never mutate state in `build` |
| L-06 | LOW | `features/professors/session_form_screen.dart:137-146` | Inactive courses are selectable (labelled “inactif”); backend rejects them with 400 | Filter to active courses or disable submission |
| L-07 | LOW | `features/complaints/justification_create_screen.dart:64-79`; `features/complaints/justification_detail_screen.dart` | Evidence picker accepts images only though backend accepts PDF; no document view/download UI | Allow PDF via `file_picker`; use the existing `justificationDocument` endpoint |
| L-08 | LOW | `android/.../AndroidManifest.xml`; `ios/Runner/Info.plist` | Camera/microphone permissions and descriptions are declared for a feature that is not implemented | Remove unused permissions/descriptions or implement the feature |
| L-09 | LOW | `providers/theme_provider.dart`; `main.dart` | Theme choice is not persisted across launches | Store `ThemeMode` in local storage |
| L-10 | LOW | `widgets/common_widgets.dart` (`UserRoleBadge`) vs `core/utils/status_utils.dart` | Role labels/colors are duplicated | Centralize in one helper |
| L-11 | LOW | `test/widget_test.dart` | Only one smoke test; no tests for formatters, validators, parsing, API interceptors, auth flows | Add unit/widget tests (see Section G) |
| L-12 | LOW | `features/administration/accounts_screen.dart`; `features/notifications/notifications_screen.dart`; `backend/app/main.py:82-91` | Refresh errors can leave stale data visible; backend errors are English in a French UI | Show an inline error/snackbar and localize generic server messages |
| L-13 | LOW | `features/administration/account_form_screen.dart:74-96` | Groups are fetched for every role, though only students need them | Fetch groups only for students |
| L-14 | LOW | `features/administration/account_form_screen.dart` | Admin profile photos are uploaded but never displayed anywhere | Build an avatar from `photo_path` or remove uploads |
| L-15 | LOW | `widgets/common_widgets.dart` (`NotificationBell`) | Badge count is not refreshed globally after login or new notifications | Refresh on shell build/resume or expose a notification notifier |

---

## D. Detailed Findings

### H-01 — Attendance and absence rates are displayed 100× too large

**Severity:** HIGH — **Status:** Confirmed

| Field | Value |
|---|---|
| Files | `frontend/lib/core/utils/formatters.dart` |
| Lines | 37-40 (`Formatters.rate`) |
| Related | `student_home_screen.dart:120,175,181-183`; `professor_home_screen.dart:123,212,218-220`; `admin_dashboard_screen.dart:144,150-151,164,170-171`; `backend/app/utils/stats.py:6` |

**Description:** The backend `attendance_metrics()` returns `attendance_rate` and `absence_rate` as percentages in the `0..100` range (`round((present + late) / total * 100, 2)`). The frontend `Formatters.rate()` multiplies the value by 100 again and appends `%`, so a real rate of `75.0` renders as `7500.0 %`. The same raw `0..100` value is passed to `AppProgressBar`, whose `value.clamp(0, 1)` turns every value above 1 into a full bar. The color conditions (`>= 0.75`) are always true, so every rate is green.

**Why it matters:** Users see mathematically impossible statistics, progress bars that convey no information, and misleading colors. This is visible on all three dashboards (student, professor, admin), so it affects the primary screen of every role.

**Recommended solution:** Decide one unit at the boundary:

- Keep the API in percent (`0..100`), and in Flutter:
  - Use `Formatters.percent(value)` for text.
  - Pass `value / 100` to `AppProgressBar`.
  - Compare thresholds against `75`, or divide before comparing.
- Or change the backend to return fractions (`0..1`) and keep `Formatters.rate` unchanged. Because the API is shared, the frontend-only fix is safer.

Add a unit test for both label and bar value.

**Example fix:**

```dart
// Display: value is already 0..100
Text(Formatters.percent(stats.attendanceRate))

// Bar and color: convert to a 0..1 fraction
AppProgressBar(
  value: stats.attendanceRate / 100,
  color: stats.attendanceRate >= 75 ? Colors.green : Colors.orange,
)
```

Apply the same change for `absenceRate` and for `course.stats.attendanceRate` in the student and professor home screens.

---

### H-02 — Logout is sent without authentication and never revokes server tokens

**Severity:** HIGH (broken functionality + security) — **Status:** Confirmed

| Field | Value |
|---|---|
| Files | `frontend/lib/core/network/api_client.dart`; `frontend/lib/services/auth_service.dart`; `backend/app/routers/auth.py` |
| Lines | `api_client.dart:43-47,55-58,115-120`; `auth_service.dart:30-39`; `auth.py:42-56` |

**Description:** `ApiClient._isAuthEndpoint()` returns true for `logout`, so the request interceptor deliberately does not attach the `Authorization: Bearer <access_token>` header. The backend `POST /auth/logout` depends on `get_current_user`, which requires that header. Every logout therefore returns `401 Unauthorized`. `AuthService.logout()` clears local tokens in a `finally` block, and `AuthProvider.logout()` also clears local session in its `catch`/`finally`, so the UI still logs the user out — but the server never receives a valid logout.

**Why it matters:** The access token expires naturally after 30 minutes, but the refresh token remains valid on the server for up to 7 days. A token copied from the device (or a stolen refresh token) continues to work after the user logs out. The intended token revocation on logout silently never happens. `changePassword` does revoke all sessions server-side, so this affects normal logout only.

**Recommended solution:** The `logout` endpoint needs the bearer header. Remove `logout` from the skip list; the interceptor will attach the access token automatically. Keep `login` and `refresh` skipped (they must not send a stale bearer token). The refresh token is already sent in the body by `AuthService.logout()`, so the backend can revoke both tokens.

**Example fix:**

```dart
bool _isAuthEndpoint(String path) {
  final normalized = path.startsWith('/') ? path.substring(1) : path;
  return normalized == ApiEndpoints.login ||
      normalized == ApiEndpoints.refresh;
  // logout intentionally omitted: it requires the access token
}
```

Add an integration test asserting that `POST /auth/logout` is called with an `Authorization` header and returns 204, and that the refresh token is rejected afterward.

---

### H-03 — iOS configuration blocks media picking and the default HTTP backend

**Severity:** HIGH for iOS support — **Status:** Confirmed configuration gaps

| Field | Value |
|---|---|
| Files | `frontend/ios/Runner/Info.plist`; `frontend/lib/core/constants/app_constants.dart` |
| Lines | `app_constants.dart:3-7` |

**Description:** Two independent iOS problems:

1. `image_picker` is used for gallery selection (`justification_create_screen.dart`, `ai_analysis_screen.dart`) and admin photos (`account_form_screen.dart`). `Info.plist` contains `NSCameraUsageDescription` and `NSMicrophoneUsageDescription` but not `NSPhotoLibraryUsageDescription`. On iOS, accessing the photo library without that key terminates the app.
2. The default base URL is `http://10.0.2.2:8000`. `10.0.2.2` is the Android emulator alias for the host machine; the iOS simulator uses `127.0.0.1`/`localhost`. In addition, iOS App Transport Security blocks cleartext HTTP by default, and no `NSAppTransportSecurity` exception exists. iOS therefore cannot reach the default backend without manual configuration.

**Why it matters:** On iOS, picking an image/video can crash the app, and the default setup cannot connect to the API. The Android emulator path works, which can hide the issue until iOS testing.

**Recommended solution:**

- Add `NSPhotoLibraryUsageDescription` (and `NSPhotoLibraryAddUsageDescription` if writing is ever added) with a clear, user-facing purpose.
- Prefer HTTPS for production. For local development, add a narrowly scoped ATS exception (`NSAllowsLocalNetworking` or a domain exception) or use an HTTPS tunnel. Do not enable `NSAllowsArbitraryLoads` in release.
- Make the default URL platform-aware, or document that iOS must use `http://127.0.0.1:8000` (simulator) / the LAN IP (device) via the server-configuration dialog or `--dart-define=API_BASE_URL=...`.

**Example fix (Info.plist):**

```xml
<key>NSPhotoLibraryUsageDescription</key>
<string>Select a photo or video to attach to a justification or analysis request.</string>
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSAllowsLocalNetworking</key>
  <true/>
</dict>
```

`NSAllowsLocalNetworking` allows local-network HTTP without opening arbitrary cleartext traffic; keep production endpoints on HTTPS.

---

### M-01 — Web build is not possible with the current networking code

**Severity:** MEDIUM — **Status:** Confirmed at source level

| Field | Value |
|---|---|
| File | `frontend/lib/core/network/api_client.dart` |
| Lines | 1 (`import 'dart:io';`), 202-204 |

**Description:** The client unconditionally imports `dart:io`, uses `Platform.pathSeparator` to derive a filename, and uploads with `MultipartFile.fromFile`. `dart:io` is unavailable on the web, and `fromFile` cannot read a browser path. A `web/` directory exists, so the web target is present but would fail to compile.

**Why it matters:** Any `flutter build web` fails, and the platform presence suggests web is expected. The same code also blocks any non-IO platform.

**Recommended solution:** Read upload bytes through `XFile` (already used by `image_picker`, which supports web) and use `MultipartFile.fromBytes`. Derive the file name with `package:path`'s `basename` or pass it explicitly. If native-only code remains necessary, isolate it behind a conditional import.

**Example fix:**

```dart
import 'package:cross_file/cross_file.dart';
import 'package:path/path.dart' as p;

final bytes = await XFile(filePath).readAsBytes();
final name = fileName ?? p.basename(filePath);
map[fileField] = MultipartFile.fromBytes(bytes, filename: name);
```

Remove `import 'dart:io';` entirely if no other `Platform`/`File` usage remains.

---

### M-02 — Cleartext HTTP and an arbitrary server URL expose credentials

**Severity:** MEDIUM (HIGH in a production build) — **Status:** Confirmed

| Field | Value |
|---|---|
| Files | `frontend/android/app/src/main/AndroidManifest.xml`; `frontend/lib/core/network/api_client.dart`; `frontend/lib/features/authentication/login_screen.dart` |
| Lines | Manifest `<application ... android:usesCleartextTraffic="true">`; `login_screen.dart:55-96`; `app_constants.dart:3-7` |

**Description:** The Android manifest enables cleartext traffic for every host, and the default base URL is plain HTTP. The login screen exposes a “server” dialog that accepts any URL and persists it. A user (or an attacker who can influence the URL) can point the app at a malicious server; the app will then send the email, password, JWT access token, refresh token, and uploaded evidence to that server. On Android, cleartext also allows on-path token interception.

**Why it matters:** This is a credential and session-token exfiltration vector, plus a confidentiality issue for justifications and attendance data. It is acceptable for a local-development build, but not for a released app.

**Recommended solution:**

- Default to HTTPS and remove `android:usesCleartextTraffic="true"` from release; use a `network_security_config.xml` scoped to debug builds and specific local hosts.
- In release builds, restrict server configuration to an allowlist of trusted hosts, or remove the dialog entirely.
- Validate the URL scheme and host before saving; show a warning when HTTP is used.
- Consider certificate pinning for production.

**Example fix:**

```xml
<!-- android/app/src/debug/AndroidManifest.xml only -->
<application android:usesCleartextTraffic="true" />
```

For release, keep cleartext disabled and require `https://`. Restrict `updateBaseUrl` in release:

```dart
if (kReleaseMode && !url.startsWith('https://')) {
  throw const ApiException('HTTPS is required.');
}
```

---

### M-03 — Potential null crash in course detail during session expiry

**Severity:** MEDIUM — **Status:** Potential (runtime-dependent)

| Field | Value |
|---|---|
| File | `frontend/lib/features/courses/course_detail_screen.dart` |
| Lines | 38 (`Role get _role => ...user!.role;`), 137 (`_isAdmin`/`_isProfessor` used in `build`) |

**Description:** `AuthProvider._handleSessionExpired()` sets `_user = null` and notifies listeners before GoRouter performs the redirect to `/login`. A rebuild of `CourseDetailScreen` in that window calls `_isAdmin`/`_isProfessor`, which call `_role`, which dereferences `user!`. Because the widget still exists until the router replaces it, this can throw `Null check operator used on a null value`. `JustificationsScreen` has the same `_role` getter but only calls it from `_load`, so its exposure is lower; `CoursesScreen` uses `user?.role` and is safe.

**Why it matters:** A session expiring while the user is on a detail screen can crash the UI instead of cleanly returning to login. The router guard (`router.dart:47`) is safe because it checks `isAuthenticated`/`user == null` first, but widgets below it are not.

**Recommended solution:** Make role access nullable and handle the transitional state, or pass the role down from an authenticated route builder. Avoid `!` on `AuthProvider.user` in widget code.

**Example fix:**

```dart
Role? get _role => context.read<AuthProvider>().user?.role;
bool get _isAdmin => _role == Role.admin;
bool get _isProfessor => _role == Role.professor;
```

If the role is null during a rebuild, render a neutral loading state rather than crashing; the router will redirect immediately.

---

### M-04 — Session initialization and login are only partially protected

**Severity:** MEDIUM — **Status:** Confirmed code paths; impact depends on storage/network failures

| Field | Value |
|---|---|
| Files | `frontend/lib/providers/auth_provider.dart`; `frontend/lib/services/auth_service.dart` |
| Lines | `auth_provider.dart:37-44` (awaits before `try`), `60-67` (login), `auth_service.dart:12-26` |

**Description:** In `initialize()`, `_apiClient.loadBaseUrl()` and `_tokenStorage.readAccessToken()` run before the `try` block. If `flutter_secure_storage` throws (for example on Linux without a secret service, or on a corrupted keystore), the exception is unhandled, `_status` stays `loading`, and the splash screen never resolves. Separately, `login()` calls `AuthService.login()`, which writes both tokens, and only then calls `me()`. If `me()` fails (network drop, 5xx), the tokens remain stored while the provider reports failure; a later restart can authenticate with tokens the user believes were rejected.

**Why it matters:** A storage failure can leave the app permanently on the splash screen, and a failed post-login profile fetch can create an inconsistent “logged out but tokens persisted” state.

**Recommended solution:** Put all startup reads inside `try/catch/finally` and always resolve to `authenticated` or `unauthenticated`. For login, either fetch `me()` before persisting (requires passing the token explicitly) or clear tokens in a `catch` around `me()`.

**Example fix:**

```dart
Future<void> initialize() async {
  _status = AuthStatus.loading;
  notifyListeners();
  try {
    await _apiClient.loadBaseUrl();
    final accessToken = await _tokenStorage.readAccessToken();
    if (accessToken == null || accessToken.isEmpty) {
      _status = AuthStatus.unauthenticated;
      return;
    }
    _user = await _authService.me();
    _status = AuthStatus.authenticated;
  } catch (error) {
    _user = null;
    _status = AuthStatus.unauthenticated;
    _sessionMessage = error is ApiException && error.isUnauthorized
        ? 'Votre session a expiré. Veuillez vous reconnecter.'
        : 'Impossible de vérifier la session.';
    if (error is ApiException && error.isUnauthorized) {
      await _authService.clearLocalSession();
    }
  } finally {
    notifyListeners();
  }
}
```

For login:

```dart
await _authService.login(email, password);
try {
  _user = await _authService.me();
} catch (_) {
  await _authService.clearLocalSession();
  rethrow;
}
_status = AuthStatus.authenticated;
notifyListeners();
```

---

### M-05 — Lists and pickers silently truncate at 100 items

**Severity:** MEDIUM — **Status:** Confirmed

| Field | Value |
|---|---|
| Files | `course_detail_screen.dart:58,61,301`; `session_detail_screen.dart:44`; `sessions_screen.dart:39`; `justifications_screen.dart:39,46`; `justification_create_screen.dart:53-55`; `group_detail_screen.dart:30`; `courses_screen.dart:48`; `course_form_screen.dart:50` |

**Description:** Several screens request exactly 100 rows and never request subsequent pages. Examples:

- Course detail fetches at most 100 students and 100 enrollments.
- The enrollment dialog fetches at most 100 students; a student beyond the first 100 can never be enrolled.
- Session detail fetches at most 100 course students; the professor cannot mark students beyond the first 100.
- Justifications and eligible absence/retake records are capped at 100.
- Admin course list and professor selection are capped at 100.
- Group detail is capped at 100 students.

**Why it matters:** In a real university dataset, courses, groups, and attendance lists can exceed 100. The UI presents incomplete data as if it were complete, and some actions become impossible for valid users.

**Recommended solution:** Add pagination with a “load more” control or infinite scroll for lists, and for pickers either page explicitly or fetch all pages. Reuse `PageResult.page/pages/hasNext` (the model already exposes these fields). Prefer server-side search for student selection instead of downloading the whole list.

**Example fix:**

```dart
Future<List<StudentProfile>> _allCourseStudents(int courseId) async {
  final items = <StudentProfile>[];
  var page = 1;
  while (true) {
    final result = await service.courseStudents(courseId, page: page, size: 100);
    items.addAll(result.items);
    if (!result.hasNext) break;
    page++;
  }
  return items;
}
```

For large datasets, replace the “fetch everything” approach with a searchable, paginated picker.

---

### M-06 — Session list does not refresh after starting/closing a session

**Severity:** MEDIUM — **Status:** Confirmed

| Field | Value |
|---|---|
| Files | `frontend/lib/features/professors/session_detail_screen.dart`; `frontend/lib/features/professors/sessions_screen.dart` |
| Lines | `session_detail_screen.dart:53-56,74-77`; `sessions_screen.dart:90-95` |

**Description:** `_start()` and `_close()` call `_refresh()` on the detail screen but never `context.pop(true)`. The list screen pushes the detail and refreshes only when the result is `true` (`if (changed == true) _refresh();`). Because the detail is popped by the back button, which returns `null`, the list keeps showing the old status after the user returns.

**Why it matters:** The professor sees stale session state and may repeat an action or believe it failed. It is an avoidable inconsistency in the primary attendance workflow.

**Recommended solution:** Return a result when the state changes, or refresh on return regardless of the result. Since the detail can remain open after the action, return `true` when the user leaves, or use a shared invalidation callback.

**Example fix:**

```dart
Future<void> _start() async {
  await context.read<AttendanceService>().startSession(widget.sessionId);
  if (!mounted) return;
  _refresh();
  // mark that the parent should refresh when this route closes
  _changed = true;
}
```

Then wrap the back navigation or use `PopScope` to `Navigator.pop(context, _changed)`. Simpler: always refresh the list in `.then((_) => _refresh())`.

---

### L-01 — Unused dependencies and a large unused asset

**Severity:** LOW — **Status:** Confirmed

`google_fonts`, `video_player`, and `permission_handler` are declared in `pubspec.yaml` but imported nowhere under `lib/`. `assets/demo/example_vid.mp4` (1,570,024 bytes, 1.5 MB) is declared and shipped but never loaded. `google_fonts` is incompatible with the project’s `material_ui` text theme per the project notes, so it should not be reintroduced casually.

**Fix:** Remove the three dependencies and the asset entry; run `flutter pub get` and rebuild. This reduces app size and supply-chain surface.

---

### L-02 — Dead helpers, endpoints, and providers

**Severity:** LOW — **Status:** Confirmed

- `ApiEndpoints.faceDetection` (never called).
- `ApiEndpoints.justificationDocument` (the backend supports document download, but no UI uses it).
- `Formatters.percent` (unused; ironically it is the correct formatter for H-01).
- `PageResult.empty` and `PageResult.hasNext` (unused).
- `TokenStorage.clearAll` (unused).
- `main.dart:38-40` provides `TokenStorage`, `ApiClient`, and `AuthService` with `Provider.value`, but no widget reads them (services are constructed with the same `ApiClient`). Keep only if intentionally exposed for future use.

**Fix:** Use `Formatters.percent` as part of H-01, then remove the rest or add the missing UI that justifies them.

---

### L-03 — Admin complaint detail route is unreachable through the UI

**Severity:** LOW — **Status:** Confirmed

`/admin/complaints/:id` exists at `router.dart:374-379`, and `JustificationsScreen` already supports an admin path (`_basePath` returns `/admin/complaints`). However, the admin `StatefulShellRoute` has only four branches (dashboard, accounts, courses, groups) and no complaints tab or link. An admin can reach the detail only by typing the URL; there is no list to select a complaint from.

**Fix:** Add an admin complaints branch and destination, or remove the dead route. The backend `GET /justifications` already allows admins (`require_admin_or_professor`).

---

### L-04 — Detail routes leave the bottom navigation

**Severity:** LOW — **Status:** Confirmed

Detail/form routes (`/student/courses/:id`, `/student/complaints/:id`, `/professor/sessions/:id`, `/admin/accounts/:id`, etc.) are declared as top-level `GoRoute`s after the `StatefulShellRoute`s. Pushing them covers the shell, so the bottom navigation disappears and the user loses branch context.

**Fix:** If this is intended for a focused editing flow, keep it and document it. Otherwise nest details under their branch routes so the shell remains visible.

---

### L-05 — State is mutated during build

**Severity:** LOW — **Status:** Confirmed

In `justification_create_screen.dart:123-125`, `_selectedRecord` is assigned inside the `AsyncView` builder when it is null. The initial dropdown value happens to render correctly, but mutating state during build is fragile; a rebuild for an unrelated reason can change the selection without a `setState`, and the assignment bypasses the form lifecycle.

**Fix:** Set the default record in `initState` when `initialRecord` is null and the records future completes, or compute the effective selection as `_selectedRecord ?? records.first` without mutating the field.

---

### L-06 — Inactive courses remain selectable

**Severity:** LOW — **Status:** Confirmed

The session form lists inactive courses with “ (inactif)” but allows them to be selected. The backend rejects a session for an inactive course, producing a 400 after submission.

**Fix:** Filter `myCourses()` to `course.isActive` for new sessions, or disable the item and show why.

---

### L-07 — Evidence is image-only and cannot be viewed later

**Severity:** LOW — **Status:** Confirmed

`justification_create_screen.dart` uses `ImagePicker.pickImage` and labels the action as an image attachment. The backend accepts PDF and images, and `ApiEndpoints.justificationDocument` exists but is unused. There is no view/download action in the justification detail screen. Students therefore cannot submit a PDF and cannot inspect the evidence they attached.

**Fix:** Use a document picker that supports PDF + images, validate size/type client-side, and add a document action in the detail screen using the existing endpoint (with an authenticated download or a signed URL).

---

### L-08 — Unused camera/microphone permissions

**Severity:** LOW — **Status:** Confirmed

The Android manifest declares `CAMERA`; the iOS plist declares `NSCameraUsageDescription`, `NSMicrophoneUsageDescription`, and no photo-library key. The app never uses the camera or microphone; the AI screen sends a pre-recorded gallery video. The descriptions claim the app “films the class and detects which students are present,” which overstates the implemented behavior (the backend explicitly does not mark attendance).

**Fix:** Remove the camera/microphone declarations and replace the descriptions with accurate photo-library text. If recording is planned later, add the permissions with the feature.

---

### L-09 — Theme selection is not persisted

**Severity:** LOW — **Status:** Confirmed

`ThemeProvider` toggles `ThemeMode` at runtime but stores nothing. A restart returns to the default. This is a minor UX regression, not a bug.

**Fix:** Persist the selected mode (for example in `shared_preferences` or the existing secure storage) and load it before `runApp` or during initialization.

---

### L-10 — Duplicate role presentation logic

**Severity:** LOW — **Status:** Confirmed

`UserRoleBadge` in `widgets/common_widgets.dart` defines role labels and colors independently of `core/utils/status_utils.dart`. The two can drift.

**Fix:** Move labels/colors into `status_utils.dart` and have the badge consume them.

---

### L-11 — Minimal automated tests

**Severity:** LOW — **Status:** Confirmed

`test/widget_test.dart` only renders the login form. There are no tests for `Formatters` (which would have caught H-01), `Validators`, model `fromJson` parsing, API error extraction, token refresh, logout headers, or role-based routing.

**Fix:** Add, at minimum:

- `formatters_test.dart` for `rate`/`percent`/`date`/`initials`.
- `validators_test.dart` for email/password/number boundaries.
- `models_test.dart` for `PageResult`, `UserModel`, attendance and justification parsing.
- `api_client_test.dart` with a mock adapter for 401 → refresh → retry, failed refresh → session expiry, and multipart field names.
- Widget tests for authenticated/admin/professor routing and the logout flow.

---

### L-12 — Inconsistent error presentation and language

**Severity:** LOW — **Status:** Confirmed

Some screens store a refresh error while retaining the previous list and show no message (`accounts_screen.dart`, `notifications_screen.dart`). Non-`ApiException` errors are rendered with `error.toString()` in `showAppError`. Backend generic messages such as `"Database constraint violation"` and `"Internal server error"` are English in an otherwise French UI.

**Fix:** Use a consistent inline error banner (or snackbar) when stale data is shown; map generic errors to localized French messages; reserve `toString()` for debug logs.

---

### L-13 — Groups are fetched for every account role

**Severity:** LOW — **Status:** Confirmed

`AccountFormScreen._initialize` always fetches `listGroups()` even when the edited user is an admin or professor, where the academic group field is not shown. This is an unnecessary request on every edit of those roles.

**Fix:** Fetch groups only when `_role == Role.student`.

---

### L-14 — Uploaded profile photos are never displayed

**Severity:** LOW — **Status:** Confirmed

The admin account form uploads `photo` and can remove it, and `UserModel`/`StudentProfile` expose `photoPath`. The app displays initials (`AppAvatar`) everywhere and never loads a photo. Uploads currently have no visible effect.

**Fix:** Render the photo (with an authenticated image provider or a backend-served URL) or remove the upload UI until it is supported.

---

### L-15 — Notification badge can be stale

**Severity:** LOW — **Status:** Confirmed

`NotificationBell` loads the unread count once per build of the shell. The notifications screen refreshes the count on return, but a new notification arriving while the user is elsewhere does not update the badge. There is no polling, websocket, or global notification state.

**Fix:** Refresh the count on app resume and after relevant actions, or introduce a `NotificationProvider`/`ChangeNotifier` that the bell listens to. Real-time push is optional.

---

## E. Category Analysis

### Security

| Area | Assessment |
|---|---|
| Token storage | Good: `flutter_secure_storage`; access + refresh tokens are separated. |
| Refresh rotation | Good: both tokens are replaced on refresh; concurrent 401s share one refresh future. |
| Logout | **Broken:** H-02 — server never revokes tokens. |
| Password change | Good: backend revokes sessions; frontend clears local tokens and redirects. |
| Transport | **Weak:** cleartext HTTP globally on Android; arbitrary server URL (M-02). |
| iOS | **Gaps:** missing photo-library key, ATS blocks the default HTTP URL (H-03). |
| Input validation | Good baseline: email/password/required fields, server remains authoritative. |
| Error leakage | Low risk: no stack traces shown; generic backend messages. |
| Permissions | Over-declared camera/microphone for unused features (L-08). |
| CORS | Backend origins are explicit; Flutter web dev ports are not included, so web would need CORS configuration as well. |

### Performance

- No pagination on several lists/pickers (M-05); the biggest scalability risk.
- Some screens load related resources sequentially (`CourseDetailScreen`: course → students → enrollments; `GroupDetailScreen`: group → students). These can run in parallel with `Future.wait`.
- `AccountFormScreen` loads groups unnecessarily for all roles (L-13).
- Image picker compresses to quality 85, which is reasonable.
- No caching layer; each screen refetches on creation. Acceptable for the current size.
- Provider rebuild scope is generally narrow; most widgets use `context.read`, which avoids broad rebuilds.

### Architecture

- Clear layering: `services` wrap Dio, `models` parse JSON, `features` own screens, `widgets` provide shared UI, `providers` own session/theme state.
- `ApiClient` centralizes auth, refresh, multipart, and error mapping — a strength.
- `AuthProvider` doubles as session orchestrator and interceptor callback; this works but couples auth state to a network side effect.
- Routing is centralized but uses string paths repeatedly; a typed route helper would reduce typo risk.
- Detail routes outside the shell create an inconsistent navigation model (L-04).
- The `FutureBuilder` + stored `_future` pattern is consistent across screens.

### State Management

- Provider + `ChangeNotifier` is used appropriately for auth and theme.
- Services are exposed via `Provider` but often read with `context.read`; no unnecessary watching.
- Transitional states are handled well in most screens (`mounted` checks after awaits).
- `CourseDetailScreen` uses `user!` in build-time getters, creating the M-03 crash window.
- `JustificationCreateScreen` mutates state in build (L-05).
- Error state is sometimes stored without clearing stale data (L-12).

### UI/UX

- Coherent visual language: shared cards, badges, empty/error/loading views, consistent French labels.
- Role-specific shells and bottom navigation are clear; admin/professor/student flows are separated.
- H-01 makes the primary dashboard metrics visibly wrong.
- M-06 leaves the session list stale after state changes.
- M-05 means large courses/groups silently show partial data.
- iOS camera/photo behavior can crash the picker (H-03).
- Inactive courses are selectable (L-06).
- Justification evidence is image-only and not viewable (L-07).

### Accessibility

- Most icon-only buttons have tooltips (`IconButton(tooltip: ...)`), which provide semantic labels.
- `StatusBadge` and `RoleBadge` use text plus color, not color alone — good.
- `LinearProgressIndicator` is always paired with a textual rate, so the bar is not the sole information channel.
- Potential issues: long French labels in a five-item bottom bar on narrow screens; fixed `SizedBox(height: 300)` empty states can be awkward with large text scaling; no explicit `Semantics` for the custom `AppAvatar` initials.
- No RTL/internationalization framework; all strings are hard-coded French. This is consistent with the project’s current language choice, but prevents localization.

### Dead Code and Cleanup

- Unused dependencies/assets (L-01).
- Unused endpoints/helpers (L-02).
- Unreachable admin complaints detail route (L-03).
- Unused camera/microphone permissions (L-08).
- `Provider.value` entries in `main.dart` that no widget reads (L-02).

### Backend Integration

All checked contracts match except the items above. Detailed matrix in Section F.

### Test Coverage

- Analyzer: 0 errors/warnings; 36 infos (33 deprecations, 3 style).
- Tests: one smoke test.
- No tests for the issues found here, including the 100× rate bug, logout headers, model parsing, or API error mapping.
- Recommend adding tests before refactoring the networking layer.

---

## F. Verified Backend Integration Matrix

The following were checked against the backend and are **compatible** (no action needed):

| Frontend area | Backend contract | Result |
|---|---|---|
| Login / refresh response | `access_token`, `refresh_token`, `token_type`, `expires_in` | Match |
| Auth user payload | `UserRead` fields (`id`, `email`, `first_name`, `last_name`, `role`, `is_active`, `photo_path`) | Match |
| Admin create/update | Multipart form fields, lowercase `ManagedRole`, bool-as-string, `clear_academic_group`, `remove_photo` | Match |
| Admin user list filter | Uppercase `Role` query for `listUsers`, lowercase for create | Match |
| Courses | List/mine/detail/create/update/delete, professor assignment, enrollments | Match |
| Course update scope | Professor payload omits `professor_id`; admin assigns separately | Match |
| Attendance sessions | `course_id`, `session_date`, `start_time`, `end_time`, `status`, start/close | Match |
| Attendance list query | `course_id`, `status`, date range, pagination | Match |
| My attendance | `/attendance/me`, `/presences`, `/absences`, `/lates`, `/stats` | Match |
| Attendance stats | `AttendanceReport` / `StudentAttendanceStats` shapes | Match (units differ — H-01) |
| Justifications | Create multipart `file`, `attendance_record_id`, `description`; review `status`/`response`; delete | Match |
| Notifications | `unread_only`, `unread_count`, mark-read, mark-all-read, delete, pagination | Match |
| AI analysis | Multipart `file`; response `detected_faces`, `unique_faces`, `frames_processed`, `embeddings_extracted`, `processing_time_seconds`, `message` | Match |
| Admin dashboard | `total_students`, `total_professors`, `total_courses`, `total_sessions`, `total_attendance_records`, `total_absences`, `present`, `absent`, `late`, `attendance_rate`, `absence_rate` | Match (units differ — H-01) |
| Pagination | `Page` with `items`, `total`, `page`, `size`, `pages` | Match |
| Student read | `StudentRead` includes `user`; frontend handles nullable `user` where needed | Match |
| Auth guard | Backend requires Bearer for all protected routes | Frontend attaches it except for logout (H-02) |

**Contract mismatches that need action:** rate units (H-01), logout authentication (H-02).

**Backend-side note for web:** `CORS_ORIGINS` defaults to `http://localhost:3000,http://localhost:5173`. Flutter web dev servers use arbitrary localhost ports; add the actual origin (or a controlled regex) if web is a target.

---

## G. Recommendations and Final Summary

### Issue counts

| Severity | Count |
|---|---|
| CRITICAL | 0 |
| HIGH | 3 |
| MEDIUM | 6 |
| LOW | 15 |
| **Total** | **24** |

### Files with the most problems

1. `frontend/lib/core/network/api_client.dart` — H-02, M-01, part of M-02 and L-02.
2. `frontend/lib/providers/auth_provider.dart` — M-04, part of L-02.
3. `frontend/lib/features/courses/course_detail_screen.dart` — M-03, M-05.
4. `frontend/lib/core/utils/formatters.dart` — H-01, L-02.
5. `frontend/lib/features/student/student_home_screen.dart`, `frontend/lib/features/professors/professor_home_screen.dart`, `frontend/lib/features/administration/admin_dashboard_screen.dart` — H-01.
6. `frontend/lib/features/professors/session_detail_screen.dart` + `sessions_screen.dart` — M-06.
7. `frontend/ios/Runner/Info.plist` — H-03, L-08.
8. `frontend/lib/features/complaints/justification_create_screen.dart` — M-05, L-05, L-07.
9. `frontend/pubspec.yaml` — L-01.
10. `frontend/lib/app/router.dart` — L-03, L-04.

### Overall quality assessment

The codebase is **well-structured and readable** for its size. Layering is consistent, the shared widget set is coherent, naming is clear, and the networking/auth design (centralized client, refresh rotation, secure storage) is better than typical first-pass Flutter code. The analyzer reports no errors or warnings, and the app builds.

The main weaknesses are **contract-level correctness at the UI boundary** (rates and logout), **platform configuration** (iOS permissions/ATS, web `dart:io`), and **pagination completeness**. These are concentrated defects rather than systemic design problems. Test coverage is the largest process gap: a single smoke test would not catch any of the high-severity issues.

### Recommended fix order

1. **H-02 — logout authentication** (small, security-critical; unblocks server-side revocation).
2. **H-01 — rate units** (small, highly visible; fix labels and bars together).
3. **H-03 — iOS Info.plist/ATS** (configuration; unblocks iOS testing).
4. **M-02 — HTTPS/cleartext/server-URL policy** (security hardening; coordinate with deployment).
5. **M-04 — session initialization/login rollback** (reliability; prevents stuck splash/inconsistent tokens).
6. **M-03 — nullable role in course detail** (small crash hardening).
7. **M-06 — session list refresh** (small workflow fix).
8. **M-05 — pagination** (larger; prioritize the enrollment/session pickers where truncation blocks work).
9. **M-01 — web compatibility** (only if web is a supported target).
10. **L-01/L-02/L-08 — cleanup** (dependencies, dead code, permissions).
11. **L-11 — tests** (add alongside the fixes above; start with formatters, validators, and API interceptors).
12. **L-03/L-04/L-05/L-06/L-07/L-09/L-10/L-12/L-13/L-14/L-15 — polish**.

### Verification commands used

```bash
cd frontend
flutter analyze --no-pub   # 36 infos, 0 warnings, 0 errors
flutter test --no-pub      # 1 test passed
```

### What is left / untested

- No live end-to-end run against the FastAPI backend, so the 401 logout behavior and refresh flow are confirmed by code inspection rather than observed network traces.
- No iOS or web build was executed; H-03 and M-01 are configuration/compile analyses.
- No performance profiling on large datasets; M-05 is based on hard-coded page sizes.
- No accessibility audit with a screen reader.
- No dependency license or vulnerability audit was performed.
