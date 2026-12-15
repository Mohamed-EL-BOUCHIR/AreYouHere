# Progress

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
