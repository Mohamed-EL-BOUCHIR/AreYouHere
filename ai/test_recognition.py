import cv2
from pathlib import Path

# ==========================================
# 1. Configuration
# ==========================================

DETECTION_MODEL = "models/face_detection_yunet_2023mar.onnx"
RECOGNITION_MODEL = "models/face_recognition_sface_2021dec.onnx"

TEST_DIR = Path("tests/recognition")
OUTPUT_DIR = Path("outputs/recognition")

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

MAX_SIZE = 480

DETECTION_THRESHOLD = 0.8
RECOGNITION_THRESHOLD = 0.363


# ==========================================
# 2. Initialisation de YuNet
# ==========================================

detector = cv2.FaceDetectorYN.create(
    DETECTION_MODEL,
    "",
    (320, 320),
    DETECTION_THRESHOLD,
    0.3,
    5000
)


# ==========================================
# 3. Initialisation de SFace
# ==========================================

recognizer = cv2.FaceRecognizerSF.create(
    RECOGNITION_MODEL,
    ""
)


# ==========================================
# 4. Redimensionnement de l'image
# ==========================================

def resize_image(image):

    height, width = image.shape[:2]

    if max(height, width) > MAX_SIZE:

        scale = MAX_SIZE / max(height, width)

        new_width = max(1, int(width * scale))
        new_height = max(1, int(height * scale))

        image = cv2.resize(
            image,
            (new_width, new_height),
            interpolation=cv2.INTER_AREA
        )

    return image


# ==========================================
# 5. Extraction de l'embedding
# ==========================================

def extract_embedding(image_path):

    print(f"\nImage : {image_path.name}")

    # Chargement de l'image
    image = cv2.imread(str(image_path))

    if image is None:
        raise FileNotFoundError(
            f"Impossible de charger : {image_path}"
        )

    height, width = image.shape[:2]

    print(f"Dimensions originales : {width} x {height}")

    # Redimensionnement
    image = resize_image(image)

    height, width = image.shape[:2]

    print(f"Nouvelles dimensions : {width} x {height}")

    # Configuration de YuNet
    detector.setInputSize((width, height))
    detector.setScoreThreshold(DETECTION_THRESHOLD)

    # Premiere tentative de detection
    _, faces = detector.detect(image)

    # Deuxieme tentative si aucun visage detecte
    if faces is None or len(faces) == 0:

        print("Nouvelle tentative avec un seuil de 0.6")

        detector.setScoreThreshold(0.6)

        _, faces = detector.detect(image)

    # Verification du resultat
    face_count = 0 if faces is None else len(faces)

    print(f"Nombre de visages detectes : {face_count}")

    if face_count == 0:
        raise ValueError(
            f"Aucun visage detecte dans {image_path}"
        )

    if face_count > 1:
        raise ValueError(
            f"Plusieurs visages detectes dans {image_path}"
        )

    face = faces[0]

    print(f"Confiance de detection : {face[14]:.4f}")

    # Alignement du visage
    aligned_face = recognizer.alignCrop(
        image,
        face
    )

    # Extraction de l'embedding
    embedding = recognizer.feature(aligned_face).copy()

    # Enregistrement du visage aligne
    output_path = OUTPUT_DIR / (
        image_path.stem + "_aligned.jpg"
    )

    if not cv2.imwrite(str(output_path), aligned_face):
        raise IOError(
            f"Impossible d'enregistrer : {output_path}"
        )

    print(f"Visage aligne : {aligned_face.shape}")
    print(f"Embedding : {embedding.shape}")
    print(f"Output : {output_path}")

    return embedding


# ==========================================
# 6. Comparaison des embeddings
# ==========================================

def compare_faces(embedding1, embedding2):

    score = recognizer.match(
        embedding1,
        embedding2,
        cv2.FaceRecognizerSF_FR_COSINE
    )

    print(f"Similarite cosinus : {score:.4f}")

    if score >= RECOGNITION_THRESHOLD:
        print("Resultat : correspondance probable")
    else:
        print("Resultat : non-correspondance")

    return score


# ==========================================
# 7. Programme principal
# ==========================================

if __name__ == "__main__":

    # Extraction des embeddings
    embedding1 = extract_embedding(
        TEST_DIR / "person1_a.jpg"
    )

    embedding2 = extract_embedding(
        TEST_DIR / "person1_b.jpg"
    )

    embedding3 = extract_embedding(
        TEST_DIR / "person2_a.jpg"
    )

    # Test 1
    print("\n--- TEST 1 : MEME PERSONNE ---")

    compare_faces(embedding1, embedding2)

    # Test 2
    print("\n--- TEST 2 : PERSONNES DIFFERENTES ---")

    compare_faces(embedding1, embedding3)

    # Test 3
    print("\n--- TEST 3 : MEME IMAGE ---")

    compare_faces(embedding1, embedding1)

    print("\nTous les tests ont ete executes.")