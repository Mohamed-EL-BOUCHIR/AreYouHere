from app.ai.services.face_embedding_service import FaceEmbeddingService
from app.ai.utils.paths import OUTPUTS_DIR, SAMPLES_DIR


def report_match(service: FaceEmbeddingService, label: str, embedding1, embedding2) -> None:
    score = service.compare_faces(embedding1, embedding2)
    print(f"\n--- {label} ---")
    print(f"Cosine similarity: {score:.4f}")
    if score >= service.recognition_threshold:
        print("Result: likely match")
    else:
        print("Result: no match")


def main() -> None:
    service = FaceEmbeddingService()
    test_dir = SAMPLES_DIR / "recognition"
    output_dir = OUTPUTS_DIR / "recognition"

    embedding1 = service.extract_embedding(
        test_dir / "person1_a.jpg", aligned_output_dir=output_dir
    )
    embedding2 = service.extract_embedding(
        test_dir / "person1_b.jpg", aligned_output_dir=output_dir
    )
    embedding3 = service.extract_embedding(
        test_dir / "person2_a.jpg", aligned_output_dir=output_dir
    )

    report_match(service, "TEST 1: SAME PERSON", embedding1, embedding2)
    report_match(service, "TEST 2: DIFFERENT PEOPLE", embedding1, embedding3)
    report_match(service, "TEST 3: SAME IMAGE", embedding1, embedding1)

    print("\nAll tests have been executed.")


if __name__ == "__main__":
    main()
