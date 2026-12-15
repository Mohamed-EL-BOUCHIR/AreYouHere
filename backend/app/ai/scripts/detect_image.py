import argparse
import time
from pathlib import Path

import cv2

from app.ai.services.video_pipeline import VideoPipeline
from app.ai.utils.paths import OUTPUTS_DIR, SAMPLES_DIR


def detect_faces_in_image(image_path: Path, output_path: Path) -> None:
    image = cv2.imread(str(image_path))
    if image is None:
        raise FileNotFoundError(f"Unable to load image: {image_path}")

    height, width = image.shape[:2]
    detector = VideoPipeline().detector
    detector.setInputSize((width, height))

    start = time.perf_counter()
    _, faces = detector.detect(image)
    elapsed = time.perf_counter() - start

    if faces is None or len(faces) == 0:
        print("No faces detected.")
    else:
        print(f"Detected faces: {len(faces)}")
        for i, face in enumerate(faces, start=1):
            x, y, w, h = face[:4].astype(int)
            confidence = float(face[14])

            cv2.rectangle(image, (x, y), (x + w, y + h), (0, 255, 0), 2)

            landmarks = face[4:14].reshape(5, 2).astype(int)
            for px, py in landmarks:
                cv2.circle(image, (int(px), int(py)), 2, (0, 0, 255), -1)

            label = f"Face {i}: {confidence:.2f}"
            cv2.putText(
                image,
                label,
                (x, max(y - 10, 15)),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.5,
                (0, 255, 0),
                2,
            )

            print(f"Face {i}: confidence = {confidence:.2%}")

    print(f"Detection time: {elapsed:.3f} seconds")

    output_path.parent.mkdir(parents=True, exist_ok=True)
    if not cv2.imwrite(str(output_path), image):
        raise IOError(f"Unable to save result: {output_path}")

    print(f"Result saved to: {output_path}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Detect faces in an image.")
    parser.add_argument(
        "--image",
        type=Path,
        default=SAMPLES_DIR / "person_sans_visage.jpg",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=OUTPUTS_DIR / "detection_result4.jpg",
    )
    args = parser.parse_args()
    detect_faces_in_image(args.image, args.output)


if __name__ == "__main__":
    main()
