import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../core/files/video_controller.dart';
import '../../core/files/video_files.dart';
import '../../core/files/video_upload.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/page_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/ai_video.dart';
import '../../models/attendance.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/ai_service.dart';
import '../../services/attendance_service.dart';
import '../../widgets/app_video_player.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';
import 'ai_attendance_report.dart';

class AiAnalysisScreen extends StatefulWidget {
  const AiAnalysisScreen({super.key});

  @override
  State<AiAnalysisScreen> createState() => _AiAnalysisScreenState();
}

class _AiAnalysisScreenState extends State<AiAnalysisScreen> {
  final ImagePicker _picker = ImagePicker();

  List<AttendanceSession> _sessions = [];
  int? _sessionId;
  bool _loadingSessions = true;
  String? _sessionsError;

  XFile? _video;
  int? _videoSize;
  bool _picking = false;
  String? _pickError;
  bool _cameraDenied = false;
  bool _cameraBlocked = false;

  bool _analyzing = false;
  double? _uploadProgress;
  String? _analysisError;
  VideoAnalysisResponse? _result;

  final Map<int, int> _recordIds = {};
  final Map<int, AttendanceStatus> _statusOverrides = {};
  bool _correcting = false;

  @override
  void initState() {
    super.initState();
    final isProfessor =
        context.read<AuthProvider>().user?.role == Role.professor;
    if (isProfessor) {
      _loadSessions();
    } else {
      _loadingSessions = false;
    }
  }

  AttendanceSession? get _selectedSession {
    for (final session in _sessions) {
      if (session.id == _sessionId) return session;
    }
    return null;
  }

  bool get _usesRuntimeCameraPermission {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<void> _loadSessions({int? selectId}) async {
    if (mounted) {
      setState(() {
        _loadingSessions = true;
        _sessionsError = null;
      });
    }
    try {
      final service = context.read<AttendanceService>();
      final sessions = await fetchAllPages(
        (page) => service.listSessions(
          status: SessionStatus.active,
          page: page,
          size: 100,
        ),
      );
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        if (selectId != null && sessions.any((session) => session.id == selectId)) {
          _sessionId = selectId;
        } else if (_sessionId != null &&
            sessions.any((session) => session.id == _sessionId)) {
          // Keep the current selection while it remains active.
        } else if (sessions.length == 1) {
          _sessionId = sessions.first.id;
        } else {
          _sessionId = null;
        }
        _loadingSessions = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingSessions = false;
        _sessionsError = error is ApiException ? error.message : error.toString();
      });
    }
  }

  void _onSessionChanged(int? sessionId) {
    if (_analyzing) return;
    setState(() {
      _sessionId = sessionId;
      _result = null;
      _analysisError = null;
      _uploadProgress = null;
      _recordIds.clear();
      _statusOverrides.clear();
    });
  }

  Future<bool> _ensureCameraPermission() async {
    if (!_usesRuntimeCameraPermission) return true;
    try {
      var status = await Permission.camera.status;
      if (!status.isGranted) {
        status = await Permission.camera.request();
      }
      final granted = status.isGranted;
      if (mounted) {
        setState(() {
          _cameraDenied = !granted;
          _cameraBlocked = status.isPermanentlyDenied || status.isRestricted;
        });
      }
      if (!granted) {
        final message = status.isPermanentlyDenied || status.isRestricted
            ? 'Accès caméra bloqué. Activez la caméra dans les paramètres de l’application.'
            : 'Accès caméra refusé. Autorisez la caméra pour enregistrer une vidéo.';
        if (mounted) showAppError(context, ApiException(message));
      }
      return granted;
    } catch (_) {
      return true;
    }
  }

  Future<void> _openSettings() async {
    final opened = await openAppSettings();
    if (!mounted) return;
    showAppMessage(
      context,
      opened
          ? 'Activez l’accès à la caméra dans les paramètres, puis revenez ici.'
          : 'Ouvrez les paramètres de l’application et autorisez la caméra.',
    );
  }

  Future<void> _recordVideo() async {
    if (_picking || _analyzing) return;
    if (_selectedSession == null) {
      showAppError(context, const ApiException('Sélectionnez une séance active.'));
      return;
    }
    final granted = await _ensureCameraPermission();
    if (!granted || !mounted) return;
    setState(() => _picking = true);
    try {
      final picked = await _picker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(minutes: 10),
      );
      if (picked == null || !mounted) return;
      await _setVideo(picked);
    } on PlatformException catch (error) {
      if (!mounted) return;
      final code = error.code.toLowerCase();
      final denied = code.contains('camera_access_denied') ||
          code.contains('camera_access_restricted') ||
          code == 'camera_access_denied';
      setState(() {
        if (denied) {
          _cameraDenied = true;
          _cameraBlocked = code.contains('restricted');
        }
        _pickError = denied
            ? 'Accès caméra refusé. Autorisez la caméra pour enregistrer une vidéo.'
            : 'Impossible d’ouvrir la caméra pour enregistrer la vidéo.';
      });
      showAppError(
        context,
        ApiException(
          denied
              ? 'Accès caméra refusé. Autorisez la caméra pour enregistrer une vidéo.'
              : 'Impossible d’ouvrir la caméra pour enregistrer la vidéo.',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiException ? error.message : error.toString();
      setState(() => _pickError = message);
      showAppError(context, error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_picking || _analyzing) return;
    if (_selectedSession == null) {
      showAppError(context, const ApiException('Sélectionnez une séance active.'));
      return;
    }
    setState(() => _picking = true);
    try {
      final picked = await _picker.pickVideo(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      await _setVideo(picked);
    } on PlatformException catch (error) {
      if (!mounted) return;
      final denied = error.code.toLowerCase().contains('photo_access_denied');
      final message = denied
          ? 'Accès à la galerie refusé. Autorisez l’accès aux photos pour choisir une vidéo.'
          : 'Impossible d’ouvrir la galerie pour choisir une vidéo.';
      setState(() => _pickError = message);
      showAppError(context, ApiException(message));
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiException ? error.message : error.toString();
      setState(() => _pickError = message);
      showAppError(context, error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _setVideo(XFile picked) async {
    final normalized = await normalizeVideoUpload(picked);
    await validateAiVideo(normalized);
    final size = await normalized.length();
    if (!mounted) return;
    setState(() {
      _video = normalized;
      _videoSize = size;
      _result = null;
      _analysisError = null;
      _uploadProgress = null;
      _pickError = null;
      _recordIds.clear();
      _statusOverrides.clear();
    });
  }

  Future<void> _analyze() async {
    if (_analyzing) return;
    final session = _selectedSession;
    final video = _video;
    if (session == null) {
      showAppError(context, const ApiException('Sélectionnez une séance active.'));
      return;
    }
    if (video == null) {
      showAppError(context, const ApiException('Enregistrez ou choisissez une vidéo.'));
      return;
    }
    setState(() {
      _analyzing = true;
      _analysisError = null;
      _uploadProgress = 0;
      _result = null;
      _pickError = null;
      _recordIds.clear();
      _statusOverrides.clear();
    });
    try {
      final result = await context.read<AiService>().analyzeVideo(
            video: video,
            sessionId: session.id,
            onSendProgress: (sent, total) {
              if (!mounted || !_analyzing) return;
              if (total <= 0) return;
              final progress = (sent / total).clamp(0.0, 1.0);
              setState(() => _uploadProgress = progress);
            },
          );
      if (!mounted) return;
      setState(() {
        _result = result;
        _uploadProgress = null;
      });
      showAppMessage(context, 'Analyse terminée. Les présences ont été mises à jour.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _analysisError = error is ApiException ? error.message : error.toString();
        _uploadProgress = null;
      });
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  void _resetForNewAnalysis() {
    if (_analyzing) return;
    final currentSessionId = _selectedSession?.id;
    setState(() {
      _video = null;
      _videoSize = null;
      _result = null;
      _analysisError = null;
      _uploadProgress = null;
      _pickError = null;
      _recordIds.clear();
      _statusOverrides.clear();
    });
    _loadSessions(selectId: currentSessionId);
  }

  Future<void> _openSession() async {
    final sessionId = _result?.attendance?.sessionId ?? _selectedSession?.id;
    if (sessionId == null) return;
    await context.push('/professor/sessions/$sessionId');
    if (!mounted || _analyzing) return;
    _loadSessions(selectId: sessionId);
  }

  Future<void> _correctStudent({
    required int studentId,
    required String studentName,
    required int? recordId,
    required AttendanceStatus? currentStatus,
  }) async {
    if (_correcting || _analyzing) return;
    final sessionId =
        _selectedSession?.id ?? _result?.attendance?.sessionId;
    if (sessionId == null) {
      showAppError(context, const ApiException('Séance introuvable.'));
      return;
    }
    final payload = await showDialog<_CorrectionPayload>(
      context: context,
      builder: (_) => _AttendanceCorrectionDialog(
        studentName: studentName,
        initialStatus: currentStatus ?? AttendanceStatus.present,
      ),
    );
    if (payload == null || !mounted) return;
    setState(() => _correcting = true);
    try {
      final service = context.read<AttendanceService>();
      final existingRecordId = recordId ?? _recordIds[studentId];
      final AttendanceRecord record;
      if (existingRecordId != null) {
        record = await service.updateRecord(
          existingRecordId,
          status: payload.status,
          note: payload.note,
        );
      } else {
        record = await service.markAttendance(
          sessionId: sessionId,
          studentId: studentId,
          status: payload.status,
          note: payload.note,
        );
      }
      if (!mounted) return;
      setState(() {
        _recordIds[studentId] = record.id;
        _statusOverrides[studentId] = record.status;
      });
      showAppMessage(context, 'Présence mise à jour.');
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _correcting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user?.role != Role.professor) {
      return const Center(
        child: AppEmptyView(
          icon: Icons.lock_outline,
          title: 'Accès réservé aux professeurs',
          subtitle:
              'La présence intelligente est disponible uniquement pour les professeurs.',
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () async {
        if (!_analyzing) await _loadSessions();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildIntroCard(context),
          const SizedBox(height: 4),
          _buildSessionCard(context),
          const SizedBox(height: 4),
          if (_result != null)
            AiAttendanceReport(
              result: _result!,
              recordIds: _recordIds,
              statusOverrides: _statusOverrides,
              correcting: _correcting,
              onCorrect: ({
                required int studentId,
                required String studentName,
                required int? recordId,
                required AttendanceStatus? currentStatus,
              }) =>
                  _correctStudent(
                studentId: studentId,
                studentName: studentName,
                recordId: recordId,
                currentStatus: currentStatus,
              ),
              onOpenSession: _openSession,
              onNewAnalysis: _resetForNewAnalysis,
            )
          else ...[
            if (_sessions.isNotEmpty) _buildVideoCard(context),
            if (_analyzing) ...[
              const SizedBox(height: 4),
              _buildProcessingCard(context),
            ],
            if (_analysisError != null) ...[
              const SizedBox(height: 4),
              _buildAnalysisErrorCard(context),
            ],
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildIntroCard(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.primary;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.auto_awesome, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Présence intelligente',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sélectionnez une séance en cours, filmez la classe, puis soumettez la vidéo '
                  'au serveur d’analyse. Les présences sont enregistrées à la fin du traitement complet.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionCard(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Séance active',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                tooltip: 'Actualiser les séances',
                onPressed: _loadingSessions || _analyzing
                    ? null
                    : () => _loadSessions(),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (_loadingSessions && _sessions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: AppLoading(label: 'Chargement des séances actives…'),
            )
          else if (_sessionsError != null && _sessions.isEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _sessionsError!,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.error),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _loadSessions(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Réessayer'),
                ),
              ],
            )
          else if (_sessions.isEmpty)
            Column(
              children: [
                const AppEmptyView(
                  icon: Icons.event_busy_outlined,
                  title: 'Aucune séance active',
                  subtitle:
                      'Créez puis démarrez une séance dans l’onglet Séances pour utiliser la présence intelligente.',
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () => context.go('/professor/sessions'),
                  icon: const Icon(Icons.event_note_outlined),
                  label: const Text('Gérer mes séances'),
                ),
              ],
            )
          else ...[
            if (_sessionsError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _sessionsError!,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.error),
                ),
              ),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Séance à émarger',
                prefixIcon: Icon(Icons.event_note_outlined),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _selectedSession?.id,
                  isExpanded: true,
                  isDense: true,
                  hint: const Text('Choisir une séance'),
                  items: _sessions
                      .map(
                        (session) => DropdownMenuItem<int>(
                          value: session.id,
                          child: Text(
                            '${session.courseCode} • ${session.courseName} — '
                            '${Formatters.date(session.sessionDate)} '
                            '${Formatters.time(session.startTime)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _analyzing ? null : _onSessionChanged,
                ),
              ),
            ),
            if (_selectedSession != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusBadge(
                    label: sessionStatusLabel(_selectedSession!.status),
                    color: sessionStatusColor(_selectedSession!.status),
                  ),
                  Text(
                    'Séance #${_selectedSession!.id} • '
                    '${Formatters.date(_selectedSession!.sessionDate)} • '
                    '${Formatters.time(_selectedSession!.startTime)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Seules vos séances en cours sont proposées. La séance doit rester active pendant l’analyse.',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVideoCard(BuildContext context) {
    final theme = Theme.of(context);
    final hasSession = _selectedSession != null;
    final busy = _picking || _analyzing;
    final canRecord = hasSession && !busy;
    final canAnalyze = hasSession && !busy && _video != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Vidéo de classe',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (_video != null)
                const StatusBadge(label: 'Prête', color: Color(0xFF1565C0)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _video == null
                ? 'Enregistrez la classe depuis la caméra de l’appareil ou choisissez une vidéo MP4 existante.'
                : 'Vérifiez la vidéo avant de lancer l’analyse.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (_video != null) ...[
            AspectRatio(
              aspectRatio: 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AppVideoPlayer(
                  key: ValueKey(_video!.path),
                  createController: () => createLocalVideoController(_video!.path),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.movie_outlined, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _video!.name.isEmpty ? _video!.path : _video!.name,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                if (_videoSize != null)
                  Text(
                    formatFileSize(_videoSize!),
                    style: theme.textTheme.labelSmall,
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (_cameraDenied) ...[
            _buildCameraDeniedCard(context),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!_cameraDenied || _video != null)
                FilledButton.icon(
                  onPressed: canRecord ? _recordVideo : null,
                  icon: _picking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(_video == null ? Icons.videocam_outlined : Icons.refresh),
                  label: Text(
                    _picking
                        ? 'Ouverture…'
                        : _video == null
                            ? 'Enregistrer une vidéo'
                            : 'Refaire la vidéo',
                  ),
                ),
              OutlinedButton.icon(
                onPressed: canRecord ? _pickFromGallery : null,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(_video == null ? 'Choisir une vidéo' : 'Changer'),
              ),
            ],
          ),
          if (!hasSession) ...[
            const SizedBox(height: 8),
            Text(
              'Sélectionnez une séance active avant d’enregistrer ou de choisir une vidéo.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.error),
            ),
          ],
          if (_pickError != null) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, size: 18, color: theme.colorScheme.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _pickError!,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.error),
                  ),
                ),
              ],
            ),
          ],
          if (_video != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canAnalyze ? _analyze : null,
                icon: _analyzing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(
                  _analyzing
                      ? 'Analyse en cours…'
                      : 'Analyser et enregistrer les présences',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Format MP4 • Taille maximale : $maxAiVideoLabel. '
              'L’analyse complète la vidéo et enregistre les présences à la fin du traitement. '
              'Ne soumettez pas la vidéo plusieurs fois.',
              style: theme.textTheme.labelSmall,
            ),
          ] else ...[
            const SizedBox(height: 10),
            Text(
              'Format MP4 • Taille maximale : $maxAiVideoLabel.',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCameraDeniedCard(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.error.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.no_photography_outlined, color: theme.colorScheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Accès caméra requis',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _cameraBlocked
                ? 'L’accès à la caméra est bloqué. Activez-le dans les paramètres de l’application, puis revenez ici.'
                : 'Autorisez l’accès à la caméra pour enregistrer la vidéo de la classe.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (_cameraBlocked)
            FilledButton.tonalIcon(
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Ouvrir les paramètres'),
            )
          else
            OutlinedButton.icon(
              onPressed: _recordVideo,
              icon: const Icon(Icons.lock_open_outlined),
              label: const Text('Autoriser la caméra'),
            ),
        ],
      ),
    );
  }

  Widget _buildProcessingCard(BuildContext context) {
    final theme = Theme.of(context);
    final uploading = _uploadProgress != null && _uploadProgress! < 1;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  uploading ? 'Envoi de la vidéo…' : 'Analyse IA en cours…',
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_uploadProgress != null) ...[
            AppProgressBar(value: _uploadProgress!),
            const SizedBox(height: 4),
            Text(
              '${(_uploadProgress! * 100).toStringAsFixed(0)} % envoyé',
              style: theme.textTheme.bodySmall,
            ),
          ] else
            const LinearProgressIndicator(),
          const SizedBox(height: 10),
          Text(
            uploading
                ? 'La vidéo est en cours d’envoi vers le serveur.'
                : 'Le serveur analyse la vidéo et compare les visages aux photos des étudiants inscrits. '
                    'Cela peut prendre plusieurs minutes.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisErrorCard(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline, color: theme.colorScheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Échec de l’analyse',
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(_analysisError!, style: theme.textTheme.bodySmall),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _video != null && _selectedSession != null ? _analyze : null,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}

class _CorrectionPayload {
  final AttendanceStatus status;
  final String? note;

  const _CorrectionPayload({required this.status, this.note});
}

class _AttendanceCorrectionDialog extends StatefulWidget {
  final String studentName;
  final AttendanceStatus initialStatus;

  const _AttendanceCorrectionDialog({
    required this.studentName,
    required this.initialStatus,
  });

  @override
  State<_AttendanceCorrectionDialog> createState() =>
      _AttendanceCorrectionDialogState();
}

class _AttendanceCorrectionDialogState
    extends State<_AttendanceCorrectionDialog> {
  late AttendanceStatus _status;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.studentName),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<AttendanceStatus>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Statut'),
              items: AttendanceStatus.values
                  .map(
                    (status) => DropdownMenuItem(
                      value: status,
                      child: Text(attendanceStatusLabel(status)),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _status = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Note (optionnelle)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () {
            final note = _noteController.text.trim();
            Navigator.of(context).pop(
              _CorrectionPayload(
                status: _status,
                note: note.isEmpty ? null : note,
              ),
            );
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
