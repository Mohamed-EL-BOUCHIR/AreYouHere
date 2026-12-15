# AI models

The AI module uses two pre-trained ONNX models from OpenCV Zoo:

- YuNet: `face_detection_yunet_2023mar.onnx`
- SFace: `face_recognition_sface_2021dec.onnx`

The weight files are **not** committed to the repository. Download them into this
directory (the default `AI_MODELS_DIR=app/ai/models`, relative to `backend/`):

```bash
curl -fL https://huggingface.co/opencv/face_detection_yunet/resolve/main/face_detection_yunet_2023mar.onnx \
  -o app/ai/models/face_detection_yunet_2023mar.onnx

curl -fL https://huggingface.co/opencv/face_recognition_sface/resolve/main/face_recognition_sface_2021dec.onnx \
  -o app/ai/models/face_recognition_sface_2021dec.onnx
```

Verify that the models load:

```bash
python -m app.ai.scripts.check_models
```

Sources:
[YuNet](https://github.com/opencv/opencv_zoo/tree/main/models/face_detection_yunet),
[SFace](https://github.com/opencv/opencv_zoo/tree/main/models/face_recognition_sface),
[OpenCV DNN face tutorial](https://docs.opencv.org/4.x/d0/dd4/tutorial_dnn_face.html).
