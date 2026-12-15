# Memory

- **README language:** English
- **Stack:** FastAPI + PostgreSQL backend (`backend/`), Flutter / Dart frontend (`frontend/`).
- **AI module:** Lives in `backend/app/ai/`; ONNX weights (`YuNet`, `SFace`) are gitignored and downloaded to `AI_MODELS_DIR` (default `backend/app/ai/models/`). Models load lazily; video analysis only reports detection/embedding statistics and never marks attendance.
- **Conventions:** Follow `AGENTS.md` (branches from `main`, Conventional Commits, English code/comments/commits). `MEMORY.md` and `PROGRESS.md` are intentionally not in `.gitignore` per user request.
