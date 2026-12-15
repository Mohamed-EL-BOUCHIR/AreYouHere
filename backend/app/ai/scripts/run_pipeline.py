import argparse
from pathlib import Path

from app.ai.services.video_pipeline import VideoPipeline
from app.ai.utils.paths import OUTPUTS_DIR, SAMPLES_DIR


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Run the YuNet + SFace video analysis pipeline."
    )
    parser.add_argument(
        "--video",
        type=Path,
        default=SAMPLES_DIR / "pipeline" / "test.mp4",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=OUTPUTS_DIR / "pipeline" / "pipeline_results.json",
    )
    args = parser.parse_args()

    pipeline = VideoPipeline()
    report = pipeline.process_video(args.video)

    print("\n--- FINAL STATISTICS ---")
    for key, value in report.items():
        if key != "frames":
            print(f"{key}: {value}")

    output_path = pipeline.save_report(report, args.output)
    print(f"\nReport saved: {output_path}")


if __name__ == "__main__":
    main()
