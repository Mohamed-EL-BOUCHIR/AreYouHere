import cv2

# Chemins vers les modèles
detection_model = "models/face_detection_yunet_2023mar.onnx"
recognition_model = "models/face_recognition_sface_2021dec.onnx"

# Chargement du modèle YuNet
detector = cv2.FaceDetectorYN.create(
    detection_model,
    "",
    (320, 320)
)

print("[OK] YuNet chargé avec succès")

# Chargement du modèle SFace
recognizer = cv2.FaceRecognizerSF.create(
    recognition_model,
    ""
)

print("[OK] SFace chargé avec succès")

print("[OK] Les deux modèles sont prêts")