import cv2
import time

# 1. Définition des chemins
MODEL_PATH = "models/face_detection_yunet_2023mar.onnx"
IMAGE_PATH = "tests/person_sans_visage.jpg"
OUTPUT_PATH = "outputs/detection_result4.jpg"

# 2. Chargement de l'image
image = cv2.imread(IMAGE_PATH)

if image is None:
    raise FileNotFoundError("Impossible de charger l'image")

# 3. Récupération des dimensions
height, width = image.shape[:2]

# 4. Initialisation du modèle YuNet
detector = cv2.FaceDetectorYN.create(
    MODEL_PATH,
    "",
    (width, height),
    0.8,
    0.3,
    5000
)

# 5. Détection des visages
start = time.perf_counter()

_, faces = detector.detect(image)

elapsed = time.perf_counter() - start

# 6. Traitement des résultats
if faces is None or len(faces) == 0:
    print("Aucun visage détecté.")

else:
    print(f"Nombre de visages détectés : {len(faces)}")

    for i, face in enumerate(faces, start=1):

        # Coordonnées du rectangle
        x, y, w, h = face[:4].astype(int)

        # Score de confiance
        confidence = float(face[14])

        # Dessiner le rectangle
        cv2.rectangle(
            image,
            (x, y),
            (x + w, y + h),
            (0, 255, 0),
            2
        )

        # Récupérer les 5 points caractéristiques
        landmarks = face[4:14].reshape(5, 2).astype(int)

        # Dessiner les points
        for px, py in landmarks:
            cv2.circle(
                image,
                (int(px), int(py)),
                2,
                (0, 0, 255),
                -1
            )

        # Afficher le score sur l'image
        label = f"Face {i}: {confidence:.2f}"

        cv2.putText(
            image,
            label,
            (x, max(y - 10, 15)),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.5,
            (0, 255, 0),
            2
        )

        print(
            f"Visage {i} : confiance = {confidence:.2%}"
        )

# 7. Affichage du temps de détection
print(f"Temps de détection : {elapsed:.3f} secondes")

# 8. Enregistrement du résultat
if not cv2.imwrite(OUTPUT_PATH, image):
    raise IOError("Impossible d'enregistrer le résultat")

print(f"Résultat enregistré dans : {OUTPUT_PATH}")