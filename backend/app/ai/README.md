# AI module

Computer-vision module integrated into the FastAPI backend. It assists professors
during attendance checks by analyzing an uploaded class video with two pre-trained
OpenCV ONNX models:

- **YuNet** — face detection with bounding boxes, five landmarks and confidence scores.
- **SFace** — face alignment to 112 × 112 pixels, 128-value embeddings and cosine
  similarity comparison.
- **OpenCV** — video reading, frame sampling at about 2 FPS, ONNX inference on CPU
  and JSON report generation.

The module detects faces and generates embeddings. When a video is analyzed for an
active attendance session, detected face embeddings are compared with the registered
profile photos of enrolled students to identify them and record attendance through the
existing attendance service. Embeddings are never persisted.

## Directory layout

```text
backend/app/ai/
├── README.md
├── assets/
│   ├── outputs/              # preserved example outputs
│   └── samples/              # sample images
├── interfaces/               # future provider contract
├── models/                   # ONNX weights (gitignored) and download guide
├── schemas/                  # face detection and video analysis schemas
├── scripts/                  # developer scripts
├── services/
│   ├── face_embedding_service.py
│   ├── face_matching_service.py      # reference matching and classification
│   ├── face_recognition_service.py   # disabled provider boundary
│   ├── video_analysis_service.py     # upload validation and execution
│   ├── video_pipeline.py             # YuNet + SFace pipeline
│   └── video_upload.py               # shared validated temporary upload
└── utils/paths.py            # module-relative asset and model paths
```

## Model installation

Model weights are not committed. Download them from Hugging Face into
`backend/app/ai/models/` (or the directory configured by `AI_MODELS_DIR`):

```bash
cd backend
curl -fL https://huggingface.co/opencv/face_detection_yunet/resolve/main/face_detection_yunet_2023mar.onnx \
  -o app/ai/models/face_detection_yunet_2023mar.onnx
curl -fL https://huggingface.co/opencv/face_recognition_sface/resolve/main/face_recognition_sface_2021dec.onnx \
  -o app/ai/models/face_recognition_sface_2021dec.onnx
python -m app.ai.scripts.check_models
```

Sources: [YuNet](https://github.com/opencv/opencv_zoo/tree/main/models/face_detection_yunet),
[SFace](https://github.com/opencv/opencv_zoo/tree/main/models/face_recognition_sface),
[OpenCV DNN face tutorial](https://docs.opencv.org/4.x/d0/dd4/tutorial_dnn_face.html).

## Configuration

| Setting | Default | Purpose |
| --- | --- | --- |
| `AI_MODELS_DIR` | `app/ai/models` | Model directory relative to `backend/` |
| `AI_VIDEO_MAX_SIZE` | `52428800` | Maximum uploaded video size in bytes (50 MB) |
| `AI_TARGET_FPS` | `2` | Video sampling rate |
| `AI_DETECTION_THRESHOLD` | `0.8` | YuNet confidence threshold |
| `AI_RECOGNITION_THRESHOLD` | `0.363` | SFace cosine threshold (LFW reference, not validated in class) |
| `AI_RECOGNITION_MARGIN` | `0.05` | Minimum gap between best and second candidate before classifying as ambiguous |

YuNet uses NMS `0.3` and top-k `5000`. Portraits are resized proportionally to a
maximum of 480 pixels; videos keep their original resolution.

## API

- `POST /api/v1/ai/analyze-video` — authenticated professors upload an MP4 file in the
  multipart field `file` (maximum 50 MB by default) with an optional `session_id` form
  field. Without `session_id`, the endpoint returns global and per-frame statistics as
  JSON: face counts, valid and failed embeddings, timings and extraction success rate.
  With `session_id`, the session must be active and owned by the professor; enrolled
  students' profile photos are embedded and compared to detected faces. The response
  adds present students with similarity scores and detection timestamps, absent
  students, unknown faces, and students requiring manual verification (ambiguous match
  or unavailable reference photo). Attendance is written only after the complete video
  is processed, and existing records are skipped. It returns `400` for an empty file or
  inactive session, `404` for an unknown session, `413` when too large, `415` for
  non-MP4 files, `422` when the video cannot be processed or has no usable frames, and
  `503` when the models are unavailable.
- `POST /api/v1/ai/face-detection` — existing disabled provider boundary. It returns
  `503` unless `AI_INTEGRATION_ENABLED=true` and a verified provider is configured.

The video analysis service runs the CPU-bound pipeline in a worker thread and
serializes model access with a lock. Temporary uploads are deleted after processing.
The ONNX models are loaded lazily on first use, so the backend starts even when model
weights are absent.

## Developer scripts

Run from `backend/`:

```bash
python -m app.ai.scripts.check_models
python -m app.ai.scripts.detect_image --image app/ai/assets/samples/group.jpg
python -m app.ai.scripts.run_pipeline --video /path/to/video.mp4
python -m app.ai.scripts.detect_video --video /path/to/video.mp4
python -m app.ai.scripts.recognize_faces
```

`recognize_faces` expects single-person images under
`app/ai/assets/samples/recognition/` (`person1_a.jpg`, `person1_b.jpg`,
`person2_a.jpg`); those files are not included.

## Limitations

Matching only considers students enrolled in the session's course. Repeated detections
of the same face are aggregated per student; a student is marked absent only after the
full video is processed and only when they are not flagged for manual verification.
Ambiguous matches and unreadable reference photos require professor review, and the
default SFace threshold may need calibration with authorized classroom data.

Never commit `.venv/`, ONNX weights, personal data, identifying videos, embeddings,
sensitive results or secrets. Use authorized test data, provide a manual fallback and
secure the service before real deployment.
