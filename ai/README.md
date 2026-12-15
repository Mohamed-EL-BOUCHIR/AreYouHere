# AreYouHere — Module IA

Module Python de vision par ordinateur pour le projet Flutter de gestion des absences. L'objectif est d'assister le professeur lors de l'appel à partir d'une vidéo. Le prototype actuel détecte les visages, les aligne et génère leurs embeddings ; l'identification collective et la validation des présences restent à implémenter et à tester.

## 1. Modèles et travail réalisé

- **YuNet** : détection de plusieurs visages, rectangles englobants, 5 points caractéristiques et scores de confiance.
- **SFace** : alignement en 112 × 112 pixels, extraction de vecteurs de 128 valeurs et comparaison individuelle par similarité cosinus.
- **OpenCV / Python** : lecture vidéo, échantillonnage à environ 2 FPS, exécution des modèles ONNX sur CPU et génération de rapports JSON.

Ces deux modèles pré-entraînés ont été retenus pour leur simplicité d'intégration, leur documentation commune et l'absence de réentraînement nécessaire au prototype. PyTorch et TensorFlow ne sont pas requis pour les exécuter.

Étapes réalisées : sélection et téléchargement des modèles, test de chargement, détection sur images, comparaison individuelle, traitement vidéo et validation technique du pipeline YuNet + SFace. Une API FastAPI est proposée pour exposer ce pipeline à Flutter.

## 2. Installation

Depuis la racine du dépôt cloné :

```bash
cd ai
python3 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade pip
python -m pip install opencv-python-headless==4.13.0.92 numpy fastapi uvicorn python-multipart
mkdir -p models tests/recognition tests/videos tests/pipeline outputs
```

Si un fichier `requirements.txt` validé par l'équipe est disponible, utiliser `python -m pip install -r requirements.txt` à la place de la commande d'installation des bibliothèques.

Télécharger les poids officiels dans `models/` :

```bash
curl -fL https://huggingface.co/opencv/face_detection_yunet/resolve/main/face_detection_yunet_2023mar.onnx -o models/face_detection_yunet_2023mar.onnx
curl -fL https://huggingface.co/opencv/face_recognition_sface/resolve/main/face_recognition_sface_2021dec.onnx -o models/face_recognition_sface_2021dec.onnx
```

Sources : [YuNet](https://github.com/opencv/opencv_zoo/tree/main/models/face_detection_yunet), [SFace](https://github.com/opencv/opencv_zoo/tree/main/models/face_recognition_sface), [documentation OpenCV](https://docs.opencv.org/4.x/d0/dd4/tutorial_dnn_face.html).

## 3. Tests

| Script | Entrée / objectif |
|---|---|
| `test_models.py` | Vérifier le chargement des deux modèles. |
| `test_detection.py` | `tests/group.jpg` : détection et annotation. |
| `test_recognition.py` | `tests/recognition/person1_a.jpg`, `person1_b.jpg`, `person2_a.jpg` : comparaison individuelle. |
| `test_video.py` | `tests/videos/classroom.mp4` : extraction des frames et détection. |
| `test_pipeline.py` | `tests/pipeline/test.mp4` : alignement et extraction sur vidéo, rapport JSON dans `outputs/pipeline/`. |

Exécuter les scripts depuis `ai/`, par exemple :

```bash
python test_models.py
python test_pipeline.py
```

Configuration expérimentale : seuil YuNet 0,8 ; NMS 0,3 ; seuil SFace 0,363 (référence LFW, non validé en classe). Portraits redimensionnés proportionnellement à 480 pixels maximum ; vidéo conservée à sa résolution originale.

## 4. Résultats obtenus

Comparaison individuelle : même personne **0,7482**, personnes différentes **0,1574**, même image **1,0000** (similarité cosinus).

Vidéo Full HD de 17,72 s à 25 FPS :

| Mesure | YuNet 1 FPS | YuNet 2 FPS | YuNet + SFace 2 FPS |
|---|---:|---:|---:|
| Frames analysées | 18 | 37 | 37 |
| Détections | 70 | 146 | 146 |
| Embeddings générés | — | — | 146 |
| Temps total | 3,037 s | 5,525 s | 4,951 s |

Pipeline complet : 0 échec d'extraction, 2,764 s de détection et 1,246 s d'alignement/extraction. Le taux d'extraction est de 100 %, **pas** un taux de reconnaissance correcte. Les temps sont issus de runs distincts ; le script de détection seul écrit aussi des images sur disque.

## 5. Intégration FastAPI (prototype à valider)

Après ajout de `api.py`, lancer depuis `ai/` :

```bash
python -m uvicorn api:app --host 127.0.0.1 --port 8000
```

Documentation interactive : http://127.0.0.1:8000/docs

| Endpoint | Fonction |
|---|---|
| `GET /health` | Vérifier que le service répond. |
| `POST /ai/analyze-video` | Recevoir une vidéo MP4 dans le champ multipart `file`, retourner les statistiques JSON du pipeline. |

```bash
curl -X POST http://127.0.0.1:8000/ai/analyze-video -F 'file=@tests/pipeline/test.mp4'
```

La réponse contient les statistiques globales et par frame, sans identité ni décision de présence. Le service proposé fonctionne localement, limite la taille du fichier et supprime sa copie temporaire après traitement. L'intégration au backend commun et à Flutter reste à valider.

## 6. Limites et suite

Les détections répétées ne correspondent pas à des étudiants distincts. Il reste à valider les correspondances collectives avec des données adaptées, puis à intégrer la logique d'appel et la validation humaine. Une personne non détectée ne doit pas être automatiquement déclarée absente.

Ne pas versionner `.venv/`, les poids ONNX, les données personnelles, les vidéos identifiantes, les embeddings, les résultats sensibles ni les secrets. Utiliser des données de test autorisées, prévoir un appel manuel alternatif et sécuriser le service avant tout déploiement réel.
