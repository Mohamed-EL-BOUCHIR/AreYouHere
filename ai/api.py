import cv2

from fastapi import FastAPI, UploadFile, File, HTTPException
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Lock

from test_pipeline import process_video


# ==========================================
# 1. Configuration de l'API
# ==========================================

app = FastAPI(
    title="AreYouHere AI API",
    description="Service IA de traitement video",
    version="1.0.0"
)

MAX_FILE_SIZE = 50 * 1024 * 1024

model_lock = Lock()


# ==========================================
# 2. Verification du service
# ==========================================

@app.get("/health")
def health_check():

    return {
        "status": "online",
        "service": "AreYouHere AI",
        "models": ["YuNet", "SFace"]
    }


# ==========================================
# 3. Endpoint de traitement video
# ==========================================

@app.post("/ai/analyze-video")
def analyze_video(file: UploadFile = File(...)):

    try:

        # Verification du format
        extension = Path(
            file.filename or ""
        ).suffix.lower()

        if extension != ".mp4":

            raise HTTPException(
                status_code=400,
                detail="Seules les videos MP4 sont acceptees"
            )

        # Creation d'un dossier temporaire
        with TemporaryDirectory() as temp_dir:

            video_path = Path(temp_dir) / "video.mp4"

            file_size = 0

            # Enregistrement temporaire de la video
            with open(video_path, "wb") as output:

                while True:

                    chunk = file.file.read(1024 * 1024)

                    if not chunk:
                        break

                    file_size += len(chunk)

                    if file_size > MAX_FILE_SIZE:

                        raise HTTPException(
                            status_code=413,
                            detail="Video trop volumineuse"
                        )

                    output.write(chunk)

            if file_size == 0:

                raise HTTPException(
                    status_code=400,
                    detail="Fichier vide"
                )

            # Execution du pipeline IA
            with model_lock:

                report = process_video(video_path)

            if report["frames_processed"] == 0:

                raise HTTPException(
                    status_code=422,
                    detail="Aucune frame exploitable"
                )

            # Retourner les resultats
            return {
                "status": "success",
                "analysis": report
            }

    except (OSError, ValueError, cv2.error):

        raise HTTPException(
            status_code=422,
            detail="Impossible de traiter cette video"
        )

    finally:

        file.file.close()