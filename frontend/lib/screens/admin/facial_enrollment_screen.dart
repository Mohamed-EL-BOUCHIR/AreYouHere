import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';
import '../../widgets/scan_face_icon.dart';

class FacialEnrollmentScreen extends StatefulWidget {
  final AppUser student;
  const FacialEnrollmentScreen({super.key, required this.student});

  @override
  State<FacialEnrollmentScreen> createState() => _FacialEnrollmentScreenState();
}

class _FacialEnrollmentScreenState extends State<FacialEnrollmentScreen> {
  final _repo = AppRepository();
  final List<String> _photos = [];
  bool _consent = false;
  bool _saving = false;
  int _sequence = 0;
  static const _accent = Color(0xFF4F46E5);
  static const _danger = Color(0xFFE5484D);

  @override
  void initState() {
    super.initState();
    _photos.addAll(
      _repo.getStudentPhotos(widget.student.uid).map((p) => p.storagePath),
    );
  }

  bool get _validCount => _photos.length >= 5 && _photos.length <= 10;

  void _addSample(String source) {
    if (_saving || _photos.length >= 10) return;
    setState(() {
      _photos.add(
        'demo_${source}_${DateTime.now().microsecondsSinceEpoch}_${_sequence++}.jpg',
      );
    });
  }

  Future<void> _save() async {
    if (!_validCount || !_consent || _saving) return;
    setState(() => _saving = true);
    try {
      await _repo.saveStudentEnrollment(
        uidEtudiant: widget.student.uid,
        photoPaths: List<String>.of(_photos),
        consentGiven: _consent,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Demo enrollment saved. No real facial embeddings were generated.',
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save enrollment: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8);
    final surface = dark ? const Color(0xFF1E293B) : Colors.white;
    final primary = dark ? Colors.white : const Color(0xFF0F172A);
    final muted = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final border = dark ? const Color(0xFF334155) : const Color(0xFFE6E8EC);
    final accent = dark ? const Color(0xFFA5B4FC) : _accent;
    final success = dark ? const Color(0xFF86EFAC) : const Color(0xFF15803D);
    final warning = dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    final canAdd = !_saving && _photos.length < 10;
    final student = widget.student;
    final initials = [student.prenom, student.nom]
        .where((s) => s.trim().isNotEmpty)
        .map((s) => s.trim()[0].toUpperCase())
        .join();

    Widget panel(Widget child) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: child,
    );
    TextStyle heading() =>
        TextStyle(color: primary, fontSize: 15, fontWeight: FontWeight.w600);
    TextStyle secondary() => TextStyle(color: muted, fontSize: 13, height: 1.4);
    final outline = OutlinedButton.styleFrom(
      foregroundColor: primary,
      side: BorderSide(color: border),
      minimumSize: const Size(0, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: primary,
        title: const Text(
          'Accounts',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Switch theme',
            onPressed: () => themeNotifier.toggleTheme(),
            icon: Icon(
              dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              color: muted,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: dark
                            ? const Color(0xFF312E81)
                            : const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: ScanFaceIcon(size: 28, color: accent),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Facial enrollment',
                    style: TextStyle(
                      color: primary,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Manage the reference photos for this student.',
                    style: secondary(),
                  ),
                  const SizedBox(height: 20),
                  panel(
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: const Color(0xFFEEF2FF),
                          foregroundColor: _accent,
                          child: Text(
                            initials.isEmpty ? 'ST' : initials,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(student.fullName, style: heading()),
                              const SizedBox(height: 3),
                              Text(student.email, style: secondary()),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  panel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Capture reference photos',
                                style: heading(),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Demo',
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Prepare 5–10 clear photos from different angles. The current prototype uses samples only; no camera or gallery is accessed.',
                          style: secondary(),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          height: 180,
                          decoration: BoxDecoration(
                            color: const Color(0xFF111827),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const ScanFaceIcon(
                                  size: 62,
                                  color: Color(0xFFA5B4FC),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Camera preview placeholder',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Simulated enrollment',
                                  style: TextStyle(
                                    color: Color(0xFF94A3B8),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: canAdd
                                  ? () => _addSample('camera')
                                  : null,
                              style: outline,
                              icon: const Icon(
                                Icons.camera_alt_outlined,
                                size: 19,
                              ),
                              label: const Text('Capture sample'),
                            ),
                            OutlinedButton.icon(
                              onPressed: canAdd
                                  ? () => _addSample('gallery')
                                  : null,
                              style: outline,
                              icon: const Icon(
                                Icons.photo_library_outlined,
                                size: 19,
                              ),
                              label: const Text('Add gallery sample'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  panel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('Reference photos', style: heading()),
                            ),
                            Text(
                              '${_photos.length}/10',
                              style: TextStyle(
                                color: _validCount ? success : warning,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: _photos.length.clamp(0, 10) / 10,
                            minHeight: 7,
                            backgroundColor: border,
                            color: _validCount ? success : _accent,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _validCount
                              ? 'Photo count complete'
                              : 'At least 5 photos are required.',
                          style: secondary(),
                        ),
                        const SizedBox(height: 12),
                        if (_photos.isEmpty)
                          Text('No reference photos yet.', style: secondary()),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < _photos.length; i++)
                              Stack(
                                children: [
                                  Container(
                                    width: 86,
                                    height: 86,
                                    decoration: BoxDecoration(
                                      color: dark
                                          ? bg
                                          : const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: border),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        ScanFaceIcon(size: 28, color: accent),
                                        const SizedBox(height: 5),
                                        Text(
                                          'Photo ${i + 1}',
                                          style: TextStyle(
                                            color: muted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: IconButton(
                                      tooltip: 'Remove photo ${i + 1}',
                                      padding: EdgeInsets.zero,
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(
                                        minWidth: 32,
                                        minHeight: 32,
                                      ),
                                      onPressed: _saving
                                          ? null
                                          : () => setState(
                                              () => _photos.removeAt(i),
                                            ),
                                      icon: const Icon(
                                        Icons.cancel,
                                        size: 20,
                                        color: _danger,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  panel(
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: _accent,
                      value: _consent,
                      onChanged: _saving
                          ? null
                          : (v) => setState(() => _consent = v ?? false),
                      title: Text(
                        'Biometric consent (Law 09-08)',
                        style: heading(),
                      ),
                      subtitle: Text(
                        'Confirm that the student has explicitly consented to facial photo capture, storage and biometric processing before enrollment.',
                        style: secondary(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _validCount && _consent && !_saving
                          ? _save
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: bg,
                        disabledBackgroundColor: border,
                        disabledForegroundColor: muted,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _saving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: bg,
                              ),
                            )
                          : const Text(
                              'Save demo enrollment',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    style: outline,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
