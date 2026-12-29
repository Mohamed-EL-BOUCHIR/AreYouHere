
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../models/attendance.dart';
import '../../models/profile.dart';
import '../../services/attendance_service.dart';
import '../../services/course_service.dart';

class VoiceRollCallScreen extends StatefulWidget {
  final int sessionId;

  const VoiceRollCallScreen({
    super.key,
    required this.sessionId,
  });

  @override
  State<VoiceRollCallScreen> createState() => _VoiceRollCallScreenState();
}

class _RollCallEntry {
  final StudentProfile student;
  String transcript = '';
  String? technicalError;
  bool listened = false;
  bool saved = false;
  AttendanceStatus? selectedStatus;

  _RollCallEntry(this.student);
}

class _VoiceRollCallScreenState extends State<VoiceRollCallScreen> {
  final SpeechToText _speech = SpeechToText();

  AttendanceSession? _session;
  final List<_RollCallEntry> _entries = [];

  bool _loading = true;
  bool _saving = false;
  bool _speechInitialized = false;
  bool _listening = false;
  bool _reviewMode = false;

  int _currentIndex = 0;
  String? _localeId;
  String _statusMessage = 'Chargement de la séance...';
  String? _loadError;

  _RollCallEntry? get _currentEntry {
    if (_currentIndex >= _entries.length) return null;
    return _entries[_currentIndex];
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final attendance = context.read<AttendanceService>();
      final courses = context.read<CourseService>();

      final session = await attendance.getSession(widget.sessionId);

      final students = await fetchAllPages(
        (page) => courses.courseStudents(
          session.courseId,
          page: page,
          size: 100,
        ),
      );

      final alreadyMarked = session.records
          .map((record) => record.studentId)
          .toSet();

      final remaining = students
          .where((student) => !alreadyMarked.contains(student.id))
          .toList();

      if (!mounted) return;

      setState(() {
        _session = session;
        _entries.addAll(remaining.map(_RollCallEntry.new));
        _loading = false;
        _reviewMode = remaining.isEmpty;
        _statusMessage = remaining.isEmpty
            ? 'Tous les étudiants ont déjà été enregistrés.'
            : 'Initialisez le service vocal pour commencer.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _initializeSpeech() async {
    if (_speechInitialized) return;

    setState(() {
      _statusMessage = 'Initialisation du service vocal...';
    });

    try {
      final available = await _speech.initialize(
        onStatus: _onSpeechStatus,
        onError: _onSpeechError,
      );

      if (!mounted) return;

      if (!available) {
        setState(() {
          _statusMessage = 'Service vocal indisponible.';
        });
        return;
      }

      final locales = await _speech.locales();
      final french = locales.where(
        (locale) => locale.localeId.toLowerCase().startsWith('fr'),
      );

      final systemLocale = await _speech.systemLocale();

      if (!mounted) return;

      setState(() {
        _speechInitialized = true;
        _localeId = french.isNotEmpty
            ? french.first.localeId
            : systemLocale?.localeId;
        _statusMessage = 'Service vocal prêt.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Erreur d’initialisation : $error';
      });
    }
  }

  void _onSpeechStatus(String status) {
    if (!mounted) return;

    if (status == 'listening') {
      setState(() {
        _listening = true;
        _statusMessage = 'Écoute en cours...';
      });
    } else if (status == 'done' || status == 'notListening') {
      if (_listening) {
        _finishListening();
      }
    }
  }

  void _onSpeechError(dynamic error) {
    if (!mounted) return;

    setState(() {
      _listening = false;
      _currentEntry?.technicalError = error.errorMsg.toString();
      _statusMessage =
          'Erreur de reconnaissance. Réessayez ou vérifiez manuellement.';
    });
  }

  void _onSpeechResult(dynamic result) {
    if (!mounted || _currentEntry == null) return;

    final entry = _currentEntry!;

    setState(() {
      entry.transcript = result.recognizedWords.toString();
    });
  }

  Future<void> _startListening() async {
    final entry = _currentEntry;

    if (!_speechInitialized ||
        entry == null ||
        _listening ||
        _reviewMode) {
      return;
    }

    setState(() {
      entry.transcript = '';
      entry.technicalError = null;
      entry.listened = false;
      entry.selectedStatus = null;
      _statusMessage = 'Démarrage de l’écoute...';
    });

    try {
      await _speech.listen(
        onResult: _onSpeechResult,
        listenOptions: SpeechListenOptions(
          localeId: _localeId,
          listenFor: const Duration(seconds: 12),
          pauseFor: const Duration(seconds: 4),
          partialResults: true,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        entry.technicalError = error.toString();
        _statusMessage = 'Impossible de démarrer l’écoute.';
        _listening = false;
      });
    }
  }

  Future<void> _stopListening() async {
    if (!_listening) return;

    await _speech.stop();

    if (!mounted) return;

    _finishListening();
  }

  void _finishListening() {
    if (!mounted || !_listening) return;

    final entry = _currentEntry;
    if (entry == null) return;

    setState(() {
      _listening = false;
      entry.listened = true;

      // Une réponse reconnue suggère une présence.
      // Le professeur doit toujours confirmer le statut.
      if (entry.transcript.trim().isNotEmpty) {
        entry.selectedStatus = AttendanceStatus.present;
        _statusMessage = 'Réponse détectée. Vérifiez le résultat.';
      } else {
        // Aucune réponse : ne pas déclarer automatiquement absent.
        entry.selectedStatus = null;
        _statusMessage = 'Aucune réponse reconnue. Vérification nécessaire.';
      }
    });
  }

  void _nextStudent() {
    if (_listening) return;

    if (_currentIndex + 1 >= _entries.length) {
      setState(() {
        _reviewMode = true;
        _statusMessage = 'Vérifiez les résultats avant leur enregistrement.';
      });
      return;
    }

    setState(() {
      _currentIndex++;
      _statusMessage = 'Étudiant suivant.';
    });
  }

  void _previousStudent() {
    if (_currentIndex == 0 || _listening) return;

    setState(() {
      _currentIndex--;
      _statusMessage = 'Étudiant précédent.';
    });
  }

  Future<void> _saveResults() async {
    final pending = _entries.where((entry) => !entry.saved).toList();

    if (pending.any((entry) => entry.selectedStatus == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Attribuez un statut à chaque étudiant avant de continuer.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    var savedCount = 0;
    final errors = <String>[];

    for (final entry in pending) {
      try {
        await context.read<AttendanceService>().markAttendance(
              sessionId: widget.sessionId,
              studentId: entry.student.id,
              status: entry.selectedStatus!,
              note: entry.transcript.trim().isNotEmpty
                  ? 'Appel vocal : ${entry.transcript.trim()}'
                  : 'Statut confirmé manuellement après appel vocal.',
            );

        entry.saved = true;
        savedCount++;
      } catch (error) {
        errors.add(
          '${entry.student.user?.fullName ?? entry.student.studentNumber} : $error',
        );
      }

      if (!mounted) return;
      setState(() {});
    }

    if (!mounted) return;

    setState(() => _saving = false);

    final message = errors.isEmpty
        ? '$savedCount présence(s) enregistrée(s).'
        : '$savedCount enregistrée(s), ${errors.length} erreur(s).';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );

    if (errors.isNotEmpty) {
      setState(() {
        _statusMessage = errors.join('\n');
      });
    } else {
      Navigator.of(context).pop(true);
    }
  }

  String _studentName(StudentProfile student) {
    return student.user?.fullName.trim().isNotEmpty == true
        ? student.user!.fullName
        : 'Étudiant ${student.studentNumber}';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Appel vocal')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Appel vocal')),
        body: Center(child: Text('Erreur : $_loadError')),
      );
    }

    if (_session?.status != SessionStatus.active) {
      return Scaffold(
        appBar: AppBar(title: const Text('Appel vocal')),
        body: const Center(
          child: Text('La séance doit être démarrée avant l’appel vocal.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appel vocal'),
      ),
      body: _entries.isEmpty
          ? const Center(
              child: Text('Tous les étudiants sont déjà enregistrés.'),
            )
          : _reviewMode
              ? _buildReview()
              : _buildRollCall(),
    );
  }

  Widget _buildRollCall() {
    final entry = _currentEntry!;
    final student = entry.student;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${_session!.courseCode} • ${_session!.courseName}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: (_currentIndex + 1) / _entries.length,
          ),
          const SizedBox(height: 8),
          Text('Étudiant ${_currentIndex + 1} / ${_entries.length}'),
          const Spacer(),
          const Icon(Icons.record_voice_over, size: 55),
          const SizedBox(height: 20),
          Text(
            _studentName(student),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            student.studentNumber,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Icon(
                    _listening ? Icons.mic : Icons.mic_none,
                    size: 42,
                    color: _listening ? Colors.green : null,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _statusMessage,
                    textAlign: TextAlign.center,
                  ),
                  if (entry.transcript.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Réponse reconnue : ${entry.transcript}',
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (entry.technicalError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Erreur : ${entry.technicalError}',
                      style: const TextStyle(color: Colors.red),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const Spacer(),
          if (!_speechInitialized)
            FilledButton.icon(
              onPressed: _initializeSpeech,
              icon: const Icon(Icons.settings_voice),
              label: const Text('Initialiser le service vocal'),
            )
          else ...[
            FilledButton.icon(
              onPressed: _listening ? null : _startListening,
              icon: const Icon(Icons.mic),
              label: const Text('Écouter la réponse'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _listening ? _stopListening : null,
              icon: const Icon(Icons.stop),
              label: const Text('Arrêter l’écoute'),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _currentIndex > 0 && !_listening
                      ? _previousStudent
                      : null,
                  child: const Text('Précédent'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: !_listening ? _nextStudent : null,
                  child: Text(
                    _currentIndex + 1 == _entries.length
                        ? 'Terminer l’appel'
                        : 'Suivant',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReview() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Vérification des résultats',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Vérifiez chaque étudiant. Une absence doit être confirmée '
                'manuellement par le professeur.',
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _entries.length,
            itemBuilder: (context, index) {
              final entry = _entries[index];
              final name = _studentName(entry.student);

              return Card(
                margin: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(entry.student.studentNumber),
                      if (entry.transcript.isNotEmpty)
                        Text('Réponse : ${entry.transcript}'),
                      if (entry.technicalError != null)
                        Text(
                          'Erreur technique : ${entry.technicalError}',
                          style: const TextStyle(color: Colors.red),
                        ),
                      if (entry.saved)
                        const Chip(label: Text('Déjà enregistré'))
                      else
                        DropdownButton<AttendanceStatus?>(
                          isExpanded: true,
                          value: entry.selectedStatus,
                          hint: const Text('Choisir le statut'),
                          items: [
                            const DropdownMenuItem<AttendanceStatus?>(
                              value: null,
                              child: Text('À vérifier'),
                            ),
                            ...AttendanceStatus.values.map(
                              (status) => DropdownMenuItem<AttendanceStatus?>(
                                value: status,
                                child: Text(
                                  switch (status) {
                                    AttendanceStatus.present => 'Présent',
                                    AttendanceStatus.absent => 'Absent',
                                    AttendanceStatus.late => 'En retard',
                                  },
                                ),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              entry.selectedStatus = value;
                            });
                          },
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _saveResults,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save),
              label: Text(
                _saving ? 'Enregistrement...' : 'Confirmer et enregistrer',
              ),
            ),
          ),
        ),
      ],
    );
  }
}
