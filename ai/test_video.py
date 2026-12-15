import cv2
import time
import math
from pathlib import Path

# ==========================================
# 1. Configuration
# ==========================================

MODEL_PATH = "models/face_detection_yunet_2023mar.onnx"
VIDEO_PATH = "tests/videos/classroom.mp4"

OUTPUT_DIR = Path("outputs/video_detection")
FRAMES_DIR = OUTPUT_DIR / "frames"
DETECTIONS_DIR = OUTPUT_DIR / "detections"

FRAMES_DIR.mkdir(parents=True, exist_ok=True)
DETECTIONS_DIR.mkdir(parents=True, exist_ok=True)

TARGET_FPS = 2
DETECTION_THRESHOLD = 0.8


# ==========================================
# 2. Initialisation de YuNet
# ==========================================

detector = cv2.FaceDetectorYN.create(
    MODEL_PATH,
    "",
    (320, 320),
    DETECTION_THRESHOLD,
    0.3,
    5000
)


# ==========================================
# 3. Fonction de detection faciale
# ==========================================

def detect_faces(frame):

    height, width = frame.shape[:2]

    detector.setInputSize((width, height))

    start = time.perf_counter()

    _, faces = detector.detect(frame)

    elapsed = time.perf_counter() - start

    return faces, elapsed


# ==========================================
# 4. Fonction d'annotation des images
# ==========================================

def draw_faces(frame, faces):

    result = frame.copy()

    if faces is None:
        return result

    for i, face in enumerate(faces, start=1):

        x, y, w, h = face[:4].astype(int)

        confidence = float(face[14])

        # Rectangle autour du visage
        cv2.rectangle(
            result,
            (x, y),
            (x + w, y + h),
            (0, 255, 0),
            2
        )

        # Points caracteristiques
        landmarks = face[4:14].reshape(5, 2)

        for px, py in landmarks:

            cv2.circle(
                result,
                (int(px), int(py)),
                2,
                (0, 0, 255),
                -1
            )

        # Affichage du score
        label = f"Face {i}: {confidence:.2f}"

        cv2.putText(
            result,
            label,
            (x, max(y - 10, 15)),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.5,
            (0, 255, 0),
            2
        )

    return result


# ==========================================
# 5. Fonction de traitement video
# ==========================================

def process_video(video_path):

    cap = cv2.VideoCapture(str(video_path))

    if not cap.isOpened():

        cap.release()

        raise IOError(
            f"Impossible d'ouvrir : {video_path}"
        )

    fps = cap.get(cv2.CAP_PROP_FPS)

    if not math.isfinite(fps) or fps <= 0:

        cap.release()

        raise ValueError(
            "Impossible de recuperer les FPS"
        )

    total_frames = int(
        cap.get(cv2.CAP_PROP_FRAME_COUNT)
    )

    width = int(
        cap.get(cv2.CAP_PROP_FRAME_WIDTH)
    )

    height = int(
        cap.get(cv2.CAP_PROP_FRAME_HEIGHT)
    )

    duration = total_frames / fps

    frame_interval = max(
        1, round(fps / TARGET_FPS)
    )

    print("\n--- INFORMATIONS VIDEO ---")
    print(f"Resolution : {width} x {height}")
    print(f"FPS : {fps:.2f}")
    print(f"Nombre de frames : {total_frames}")
    print(f"Duree estimee : {duration:.2f}s")
    print(f"Intervalle : {frame_interval} frames")

    frame_index = 0
    processed_frames = 0
    total_detections = 0
    max_faces = 0
    total_detection_time = 0.0

    start_video = time.perf_counter()

    try:

        while True:

            ret, frame = cap.read()

            if not ret:
                break

            # Selection des frames
            if frame_index % frame_interval == 0:

                timestamp = frame_index / fps

                # Detection
                faces, detection_time = detect_faces(
                    frame
                )

                face_count = (
                    0 if faces is None else len(faces)
                )

                # Annotation
                result = draw_faces(frame, faces)

                # Nom des fichiers
                filename = (
                    f"frame_{frame_index:06d}.jpg"
                )

                # Enregistrement de l'image originale
                if not cv2.imwrite(
                    str(FRAMES_DIR / filename),
                    frame
                ):
                    raise IOError(
                        "Erreur d'enregistrement"
                    )

                # Enregistrement du resultat
                if not cv2.imwrite(
                    str(DETECTIONS_DIR / filename),
                    result
                ):
                    raise IOError(
                        "Erreur d'enregistrement"
                    )

                # Mise a jour des statistiques
                processed_frames += 1
                total_detections += face_count
                total_detection_time += detection_time

                max_faces = max(
                    max_faces,
                    face_count
                )

                print(
                    f"Frame {frame_index:06d} | "
                    f"Temps : {timestamp:.2f}s | "
                    f"Visages : {face_count} | "
                    f"Detection : {detection_time:.3f}s"
                )

            frame_index += 1

    finally:

        cap.release()

    elapsed_video = (
        time.perf_counter() - start_video
    )

    # ==========================================
    # 6. Statistiques finales
    # ==========================================

    print("\n--- STATISTIQUES FINALES ---")

    print(f"Frames lues : {frame_index}")
    print(f"Frames analysees : {processed_frames}")
    print(f"Total detections : {total_detections}")
    print(f"Maximum de visages par frame : {max_faces}")

    if processed_frames > 0:

        average_faces = (
            total_detections / processed_frames
        )

        average_time = (
            total_detection_time / processed_frames
        )

        print(
            f"Moyenne de visages : "
            f"{average_faces:.2f}"
        )

        print(
            f"Temps moyen de detection : "
            f"{average_time:.3f}s"
        )

    print(
        f"Temps total des detections : "
        f"{total_detection_time:.3f}s"
    )

    print(
        f"Temps total du traitement : "
        f"{elapsed_video:.3f}s"
    )

    print(f"\nResultats disponibles dans {OUTPUT_DIR}")


# ==========================================
# 7. Programme principal
# ==========================================

if __name__ == "__main__":

    process_video(VIDEO_PATH)