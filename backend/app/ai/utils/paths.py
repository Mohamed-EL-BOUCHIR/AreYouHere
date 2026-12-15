from pathlib import Path

YUNET_MODEL_FILENAME = "face_detection_yunet_2023mar.onnx"
SFACE_MODEL_FILENAME = "face_recognition_sface_2021dec.onnx"

AI_DIR = Path(__file__).resolve().parent.parent
ASSETS_DIR = AI_DIR / "assets"
SAMPLES_DIR = ASSETS_DIR / "samples"
OUTPUTS_DIR = ASSETS_DIR / "outputs"
