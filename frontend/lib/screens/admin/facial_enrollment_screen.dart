import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';
import '../../widgets/camera_simulation_widget.dart';
import '../../widgets/one_dark_card.dart';
import '../../widgets/scan_face_icon.dart';

class FacialEnrollmentScreen extends StatefulWidget {
  final AppUser student;

  const FacialEnrollmentScreen({super.key, required this.student});

  @override
  State<FacialEnrollmentScreen> createState() => _FacialEnrollmentScreenState();
}

class _FacialEnrollmentScreenState extends State<FacialEnrollmentScreen> {
  final List<String> _capturedPhotoPaths = [];
  bool _consentGiven = false;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    // Pre-populate existing photos if any
    final existingPhotos = AppRepository().getStudentPhotos(widget.student.uid);
    if (existingPhotos.isNotEmpty) {
      _capturedPhotoPaths.addAll(existingPhotos.map((p) => p.storagePath));
      _consentGiven = true;
    } else {
      // Default sample 5 photos for immediate demo testability
      for (int i = 1; i <= 5; i++) {
        _capturedPhotoPaths.add('photo_enrolment_$i.jpg');
      }
    }
  }

  void _addCapturedPhoto(String path) {
    if (_capturedPhotoPaths.length >= 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nombre maximal de 10 photos atteint.')),
      );
      return;
    }
    setState(() {
      _capturedPhotoPaths.add(path);
    });
  }

  void _removePhoto(int index) {
    setState(() {
      _capturedPhotoPaths.removeAt(index);
    });
  }

  Future<void> _submitEnrollment() async {
    if (!_consentGiven) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez cocher la case de consentement de l\'étudiant (Loi 09-08).'),
          backgroundColor: OneDarkColors.red,
        ),
      );
      return;
    }

    if (_capturedPhotoPaths.length < 5 || _capturedPhotoPaths.length > 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Veuillez fournir entre 5 et 10 photos (Actuel: ${_capturedPhotoPaths.length}).'),
          backgroundColor: OneDarkColors.yellow,
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      await AppRepository().saveStudentEnrollment(
        uidEtudiant: widget.student.uid,
        photoPaths: _capturedPhotoPaths,
        consentGiven: _consentGiven,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Enrôlement facial réussi pour ${widget.student.fullName} (Embeddings TensorFlow générés) !'),
            backgroundColor: OneDarkColors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: OneDarkColors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isValidCount = _capturedPhotoPaths.length >= 5 && _capturedPhotoPaths.length <= 10;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text('ENRÔLEMENT FACIAL • ${widget.student.nom}'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Student Profile Header
            OneDarkCard(
              title: 'Étudiant à enrôler',
              icon: Icons.person_pin,
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: OneDarkColors.blue.withOpacity(0.2),
                    child: Text(
                      widget.student.prenom[0],
                      style: const TextStyle(color: OneDarkColors.blue, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.student.fullName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        widget.student.email,
                        style: TextStyle(
                          color: isDark ? OneDarkColors.darkTextMuted : OneDarkColors.lightTextMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Camera Simulation Capture Widget
            CameraSimulationWidget(
              title: 'Capture faciale CameraX / Galerie',
              subtitle: 'Prenez 5 à 10 photos claires du visage sous différents angles',
              onPhotoCaptured: _addCapturedPhoto,
            ),
            const SizedBox(height: 16),

            // Photos Counter & Gallery Thumbnails
            OneDarkCard(
              title: 'Photos capturées (${_capturedPhotoPaths.length} / 10)',
              icon: Icons.photo_library,
              trailing: Text(
                isValidCount ? 'COMPLET (5-10)' : 'INCOMPLET (<5)',
                style: TextStyle(
                  color: isValidCount ? OneDarkColors.green : OneDarkColors.yellow,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
              child: _capturedPhotoPaths.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text(
                        'Aucune photo capturée. Utilisez le bouton "Prendre une photo" ou "Galerie".',
                        textAlign: TextAlign.center,
                      ),
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(_capturedPhotoPaths.length, (index) {
                        return Stack(
                          children: [
                            Container(
                              width: 75,
                              height: 75,
                              decoration: BoxDecoration(
                                color: OneDarkColors.darkSurface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: OneDarkColors.blue, width: 1),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const ScanFaceIcon(size: 32, color: OneDarkColors.blue),
                                  const SizedBox(height: 4),
                                  Text(
                                    '#${index + 1}',
                                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              child: InkWell(
                                onTap: () => _removePhoto(index),
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(
                                    color: OneDarkColors.red,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.close, size: 12, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
            ),
            const SizedBox(height: 16),

            // Consent Checkbox (Loi 09-08)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: OneDarkColors.yellow.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: OneDarkColors.yellow),
              ),
              child: CheckboxListTile(
                value: _consentGiven,
                activeColor: OneDarkColors.blue,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Consentement biométrique (Loi 09-08)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                subtitle: const Text(
                  'L\'étudiant confirme avoir donné son consentement explicite pour la capture, le stockage et l\'extraction de ses données biométriques (embeddings faciaux).',
                  style: TextStyle(fontSize: 11),
                ),
                onChanged: (val) {
                  setState(() => _consentGiven = val ?? false);
                },
              ),
            ),
            const SizedBox(height: 24),

            // Extraction & Submit Button
            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _submitEnrollment,
              icon: _isProcessing
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.cloud_upload),
              label: Text(_isProcessing ? 'GÉNÉRATION EMBEDDINGS...' : 'ENREGISTRER & CALCULER EMBEDDINGS'),
            ),
          ],
        ),
      ),
    );
  }
}
