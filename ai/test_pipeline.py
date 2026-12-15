import cv2
import time
import math
import json
from pathlib import Path

# ==========================================
# 1. Configuration
# ==========================================

BASE_DIR = Path(__file__).resolve().parent

DETECTION_MODEL = BASE_DIR / "models/face_detection_yunet_2023mar.onnx"

RECOGNITION_MODEL = BASE_DIR / "models/face_recognition_sface_2021dec.onnx"

VIDEO_PATH = BASE_DIR / "tests/pipeline/test.mp4"

OUTPUT_DIR = BASE_DIR / "outputs/pipeline"

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

TARGET_FPS = 2
DETECTION_THRESHOLD = 0.8


# ==========================================
# 2. Initialisation des modeles
# ==========================================

detector = cv2.FaceDetectorYN.create(
    str(DETECTION_MODEL),
    "",
    (320, 320),
    DETECTION_THRESHOLD,
    0.3,
    5000
)

recognizer = cv2.FaceRecognizerSF.create(
    str(RECOGNITION_MODEL),
    ""
)


# ==========================================
# 3. Analyse d'une frame
# ==========================================

def process_frame(frame):

    height, width = frame.shape[:2]

    detector.setInputSize((width, height))

    start = time.perf_counter()

    _, faces = detector.detect(frame)

    detection_time = time.perf_counter() - start

    face_count = 0 if faces is None else len(faces)

    valid_embeddings = 0
    failed_embeddings = 0
    recognition_time = 0.0

    result = frame.copy()

    if faces is not None:

        for face in faces:

            x, y, w, h = face[:4].astype(int)

            start = time.perf_counter()

            try:

                # Alignement facial
                aligned_face = recognizer.alignCrop(
                    frame,
                    face
                )

                # Extraction des caracteristiques
                embedding = recognizer.feature(
                    aligned_face
                )

                if embedding.size == 128:
                    valid_embeddings += 1
                else:
                    failed_embeddings += 1

            except cv2.error:

                failed_embeddings += 1

            recognition_time += (
                time.perf_counter() - start
            )

            # Annotation de la detection
            cv2.rectangle(
                result,
                (x, y),
                (x + w, y + h),
                (0, 255, 0),
                2
            )

    return {
        "face_count": face_count,
        "valid_embeddings": valid_embeddings,
        "failed_embeddings": failed_embeddings,
        "detection_time": detection_time,
        "recognition_time": recognition_time
    }


# ==========================================
# 4. Traitement de la video
# ==========================================

def process_video(video_path):

    cap = cv2.VideoCapture(str(video_path))

    if not cap.isOpened():

        cap.release()

        raise IOError("Impossible d'ouvrir la video")

    fps = cap.get(cv2.CAP_PROP_FPS)

    if not math.isfinite(fps) or fps <= 0:

        cap.release()

        raise ValueError("FPS invalides")

    total_frames = int(
        cap.get(cv2.CAP_PROP_FRAME_COUNT)
    )

    frame_interval = max(
        1, round(fps / TARGET_FPS)
    )

    frame_index = 0
    processed_frames = 0

    total_faces = 0
    total_embeddings = 0
    total_failures = 0

    total_detection_time = 0.0
    total_recognition_time = 0.0

    frame_results = []

    print("\n--- INFORMATIONS VIDEO ---")

    print(f"FPS : {fps:.2f}")
    print(f"Frames : {total_frames}")
    print(f"Intervalle : {frame_interval}")

    start = time.perf_counter()

    try:

        while True:

            ret, frame = cap.read()

            if not ret:
                break

            if frame_index % frame_interval == 0:

                result = process_frame(frame)

                processed_frames += 1

                total_faces += result["face_count"]

                total_embeddings += result[
                    "valid_embeddings"
                ]

                total_failures += result[
                    "failed_embeddings"
                ]

                total_detection_time += result[
                    "detection_time"
                ]

                total_recognition_time += result[
                    "recognition_time"
                ]

                frame_results.append({
                    "frame_index": frame_index,
                    "timestamp": round(
                        frame_index / fps, 3
                    ),
                    **result
                })

                print(
                    f"Frame {frame_index:06d} | "
                    f"Visages : {result['face_count']} | "
                    f"Embeddings valides : "
                    f"{result['valid_embeddings']}"
                )

            frame_index += 1

    finally:

        cap.release()

    elapsed = time.perf_counter() - start

    # ======================================
    # 5. Generation du rapport
    # ======================================

    report = {
        "video": video_path.name,
        "video_fps": fps,
        "target_fps": TARGET_FPS,
        "frames_read": frame_index,
        "frames_processed": processed_frames,
        "total_face_detections": total_faces,
        "valid_embeddings": total_embeddings,
        "failed_embeddings": total_failures,
        "detection_time_seconds": round(
            total_detection_time, 3
        ),
        "recognition_time_seconds": round(
            total_recognition_time, 3
        ),
        "total_processing_time_seconds": round(
            elapsed, 3
        ),
        "frames": frame_results
    }

    if total_faces > 0:

        report["extraction_success_rate"] = round(
            total_embeddings / total_faces * 100,
            2
        )

    return report


# ==========================================
# 6. Enregistrement JSON
# ==========================================

def save_report(report):

    output_path = OUTPUT_DIR / "pipeline_results.json"

    with open(
        output_path,
        "w",
        encoding="utf-8"
    ) as file:

        json.dump(
            report,
            file,
            indent=4,
            ensure_ascii=False
        )

    print(f"\nRapport enregistre : {output_path}")


# ==========================================
# 7. Programme principal
# ==========================================

if __name__ == "__main__":

    report = process_video(VIDEO_PATH)

    print("\n--- STATISTIQUES FINALES ---")

    for key, value in report.items():

        if key != "frames":
            print(f"{key} : {value}")

    save_report(report)