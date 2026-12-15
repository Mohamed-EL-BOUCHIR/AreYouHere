from app.ai.services.video_pipeline import AIModelsUnavailableError, VideoPipeline


def main() -> int:
    pipeline = VideoPipeline()
    try:
        pipeline.load_models()
    except AIModelsUnavailableError as exc:
        print(f"[ERROR] {exc}")
        return 1

    print("[OK] YuNet loaded successfully")
    print("[OK] SFace loaded successfully")
    print("[OK] Both models are ready")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
