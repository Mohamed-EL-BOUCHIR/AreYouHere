import argparse
import math
import time
from pathlib import Path

import cv2

from app.ai.services.video_pipeline import VideoPipeline
from app.ai.utils.paths import OUTPUTS_DIR, SAMPLES_DIR


def detect_faces(detector, frame):
    height, width = frame.shape[:2]
    detector.setInputSize((width, height))

    start = time.perf_counter()
    _, faces = detector.detect(frame)
    elapsed = time.perf_counter() - start
    return faces, elapsed


def draw_faces(frame, faces):
    result = frame.copy()
    if faces is None:
        return result

    for i, face in enumerate(faces, start=1):
        x, y, w, h = face[:4].astype(int)
        confidence = float(face[14])

        cv2.rectangle(result, (x, y), (x + w, y + h), (0, 255, 0), 2)

        landmarks = face[4:14].reshape(5, 2)
        for px, py in landmarks:
            cv2.circle(result, (int(px), int(py)), 2, (0, 0, 255), -1)

        label = f"Face {i}: {confidence:.2f}"
        cv2.putText(
            result,
            label,
            (x, max(y - 10, 15)),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.5,
            (0, 255, 0),
            2,
        )

    return result


def process_video(video_path: Path, output_dir: Path) -> None:
    frames_dir = output_dir / "frames"
    detections_dir = output_dir / "detections"
    frames_dir.mkdir(parents=True, exist_ok=True)
    detections_dir.mkdir(parents=True, exist_ok=True)

    pipeline = VideoPipeline()
    detector = pipeline.detector
    target_fps = pipeline.target_fps

    cap = cv2.VideoCapture(str(video_path))
    if not cap.isOpened():
        cap.release()
        raise IOError(f"Unable to open video: {video_path}")

    fps = cap.get(cv2.CAP_PROP_FPS)
    if not math.isfinite(fps) or fps <= 0:
        cap.release()
        raise ValueError("Unable to read FPS")

    total_frames = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
    width = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
    height = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    duration = total_frames / fps
    frame_interval = max(1, round(fps / target_fps))

    print("\n--- VIDEO INFORMATION ---")
    print(f"Resolution: {width} x {height}")
    print(f"FPS: {fps:.2f}")
    print(f"Frames: {total_frames}")
    print(f"Estimated duration: {duration:.2f}s")
    print(f"Interval: {frame_interval} frames")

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

            if frame_index % frame_interval == 0:
                timestamp = frame_index / fps
                faces, detection_time = detect_faces(detector, frame)
                face_count = 0 if faces is None else len(faces)
                result = draw_faces(frame, faces)

                filename = f"frame_{frame_index:06d}.jpg"
                if not cv2.imwrite(str(frames_dir / filename), frame):
                    raise IOError("Failed to save frame")
                if not cv2.imwrite(str(detections_dir / filename), result):
                    raise IOError("Failed to save detection result")

                processed_frames += 1
                total_detections += face_count
                total_detection_time += detection_time
                max_faces = max(max_faces, face_count)

                print(
                    f"Frame {frame_index:06d} | "
                    f"Time: {timestamp:.2f}s | Faces: {face_count} | "
                    f"Detection: {detection_time:.3f}s"
                )

            frame_index += 1
    finally:
        cap.release()

    elapsed_video = time.perf_counter() - start_video

    print("\n--- FINAL STATISTICS ---")
    print(f"Frames read: {frame_index}")
    print(f"Frames analyzed: {processed_frames}")
    print(f"Total detections: {total_detections}")
    print(f"Max faces per frame: {max_faces}")

    if processed_frames > 0:
        print(f"Average faces: {total_detections / processed_frames:.2f}")
        print(f"Average detection time: {total_detection_time / processed_frames:.3f}s")

    print(f"Total detection time: {total_detection_time:.3f}s")
    print(f"Total processing time: {elapsed_video:.3f}s")
    print(f"\nResults available in {output_dir}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Detect faces in a video.")
    parser.add_argument(
        "--video",
        type=Path,
        default=SAMPLES_DIR / "videos" / "classroom.mp4",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=OUTPUTS_DIR / "video_detection",
    )
    args = parser.parse_args()
    process_video(args.video, args.output_dir)


if __name__ == "__main__":
    main()
