import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/files/video_files.dart';
import '../../core/files/video_upload.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/page_utils.dart';
import '../../core/utils/formatters.dart';
import '../../models/ai_video.dart';
import '../../models/attendance.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/ai_service.dart';
import '../../services/attendance_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/dashboard_candy.dart';
import 'ai_attendance_report.dart';
import 'live_camera_recorder.dart';

class AiAnalysisScreen extends StatefulWidget {
  final int? initialSessionId;

  const AiAnalysisScreen({super.key, this.initialSessionId});

  @override
  State<AiAnalysisScreen> createState() => _AiAnalysisScreenState();
}

class _AiAnalysisScreenState extends State<AiAnalysisScreen> {
  List<AttendanceSession> _sessions = [];
  int? _sessionId;
  bool _loadingSessions = true;
  String? _sessionsError;

  XFile? _lastVideo;
  bool _analyzing = false;
  double? _uploadProgress;
  String? _analysisError;
  VideoAnalysisResponse? _result;
  int _recorderEpoch = 0;

  final Map<int, int> _recordIds = {};
  final Map<int, AttendanceStatus> _statusOverrides = {};
  final Set<int> _togglingStudents = {};
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    final isProfessor =
        context.read<AuthProvider>().user?.role == Role.professor;
    if (!isProfessor) {
      _loadingSessions = false;
      return;
    }
    if (widget.initialSessionId != null) {
      _sessionId = widget.initialSessionId;
      _loadingSessions = false;
    } else {
      _loadSessions();
    }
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
      final preferred = selectId ?? _sessionId;
      int? resolved;
      if (preferred != null && sessions.any((s) => s.id == preferred)) {
        resolved = preferred;
      } else if (sessions.isNotEmpty) {
        resolved = sessions.first.id;
      }
      setState(() {
        _sessions = sessions;
        _sessionId = resolved;
        _loadingSessions = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sessionsError = error is ApiException ? error.message : error.toString();
        _loadingSessions = false;
      });
    }
  }

  Future<void> _handleVideoRecorded(XFile rawVideo) async {
    final activeSessionId = _sessionId;
    if (activeSessionId == null || _analyzing) return;

    setState(() {
      _analyzing = true;
      _analysisError = null;
      _uploadProgress = 0;
      _result = null;
      _recordIds.clear();
      _statusOverrides.clear();
    });

    try {
      final normalized = await normalizeVideoUpload(rawVideo);
      await validateAiVideo(normalized);
      _lastVideo = normalized;

      if (!mounted) return;
      final result = await context.read<AiService>().analyzeVideo(
            video: normalized,
            sessionId: activeSessionId,
            onSendProgress: (sent, total) {
              if (!mounted || !_analyzing || total <= 0) return;
              setState(() => _uploadProgress = (sent / total).clamp(0.0, 1.0));
            },
          );
      if (!mounted) return;
      setState(() {
        _result = result;
        _uploadProgress = null;
      });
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

  Future<void> _retryLastVideo() async {
    final video = _lastVideo;
    if (video == null || _analyzing) return;
    await _handleVideoRecorded(video);
  }

  void _resetForNewRecording() {
    if (_analyzing) return;
    setState(() {
      _lastVideo = null;
      _result = null;
      _analysisError = null;
      _uploadProgress = null;
      _recordIds.clear();
      _statusOverrides.clear();
      _recorderEpoch++;
    });
  }

  Future<void> _finishSession() async {
    if (_finishing || _analyzing) return;
    final id = _result?.attendance?.sessionId ?? _sessionId;
    if (id == null) {
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/professor');
      }
      return;
    }

    setState(() => _finishing = true);
    try {
      final service = context.read<AttendanceService>();
      final manualList = _result?.attendance?.manualVerification ?? const [];
      for (final m in manualList) {
        if (!_recordIds.containsKey(m.studentId)) {
          try {
            final record = await service.markAttendance(
              sessionId: id,
              studentId: m.studentId,
              status: AttendanceStatus.absent,
            );
            _recordIds[m.studentId] = record.id;
          } catch (_) {}
        }
      }
      await service.closeSession(id);
      if (!mounted) return;
      final attendance = _result?.attendance;
      var presentCount = 0;
      var absentCount = 0;
      if (attendance != null) {
        final seen = <int>{};
        for (final s in attendance.present) {
          seen.add(s.studentId);
          final st = _statusOverrides[s.studentId] ??
              s.attendanceStatus ??
              AttendanceStatus.present;
          if (st == AttendanceStatus.present) {
            presentCount++;
          } else {
            absentCount++;
          }
        }
        for (final s in attendance.absent) {
          if (!seen.add(s.studentId)) continue;
          final st = _statusOverrides[s.studentId] ??
              s.attendanceStatus ??
              AttendanceStatus.absent;
          if (st == AttendanceStatus.present) {
            presentCount++;
          } else {
            absentCount++;
          }
        }
        for (final m in attendance.manualVerification) {
          if (!seen.add(m.studentId)) continue;
          final st = _statusOverrides[m.studentId] ?? AttendanceStatus.absent;
          if (st == AttendanceStatus.present) {
            presentCount++;
          } else {
            absentCount++;
          }
        }
      }
      showSessionDoneBanner(
        context,
        present: presentCount,
        absent: absentCount,
      );
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/professor');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _finishing = false);
        showAppError(context, error);
      }
    }
  }

  Future<void> _toggleStudentStatus({
    required int studentId,
    required String studentName,
    required int? recordId,
    required AttendanceStatus? currentStatus,
  }) async {
    if (_togglingStudents.contains(studentId) || _analyzing) return;
    final activeSessionId = _result?.attendance?.sessionId ?? _sessionId;
    if (activeSessionId == null) return;

    final previousOverride = _statusOverrides[studentId];
    final nextStatus = currentStatus == AttendanceStatus.present
        ? AttendanceStatus.absent
        : AttendanceStatus.present;

    setState(() {
      _togglingStudents.add(studentId);
      _statusOverrides[studentId] = nextStatus;
    });
    try {
      final service = context.read<AttendanceService>();
      final existingRecordId = recordId ?? _recordIds[studentId];
      final AttendanceRecord record;
      if (existingRecordId != null) {
        record = await service.updateRecord(
          existingRecordId,
          status: nextStatus,
        );
      } else {
        record = await service.markAttendance(
          sessionId: activeSessionId,
          studentId: studentId,
          status: nextStatus,
        );
      }
      if (!mounted) return;
      setState(() {
        _recordIds[studentId] = record.id;
        _statusOverrides[studentId] = record.status;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          if (previousOverride != null) {
            _statusOverrides[studentId] = previousOverride;
          } else {
            _statusOverrides.remove(studentId);
          }
        });
        showAppError(context, error);
      }
    } finally {
      if (mounted) {
        setState(() => _togglingStudents.remove(studentId));
      }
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

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _result != null ? 'Présences détectées' : 'Enregistrement vidéo',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (widget.initialSessionId == null && _result == null)
            _buildCompactSessionSelector(context),
          if (_result != null)
            AiAttendanceReport(
              result: _result!,
              recordIds: _recordIds,
              statusOverrides: _statusOverrides,
              correcting: _togglingStudents.isNotEmpty,
              finishing: _finishing,
              onCorrect: _toggleStudentStatus,
              onFinish: _finishSession,
            )
          else if (_analyzing)
            _buildProcessingCard(context)
          else if (_analysisError != null)
            _buildAnalysisErrorCard(context)
          else if (_sessionId != null)
            LiveCameraRecorder(
              key: ValueKey('recorder_${_sessionId}_$_recorderEpoch'),
              autoStart: true,
              enabled: !_analyzing,
              onVideoRecorded: _handleVideoRecorded,
            ),
        ],
      ),
    );
  }

  Widget _buildCompactSessionSelector(BuildContext context) {
    final theme = Theme.of(context);
    if (_loadingSessions) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: AppLoading(label: 'Chargement de la séance…'),
      );
    }
    if (_sessionsError != null && _sessions.isEmpty) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _sessionsError!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _loadSessions,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }
    if (_sessions.isEmpty) {
      return const AppEmptyView(
        icon: Icons.event_busy_outlined,
        title: 'Aucune séance active',
        subtitle:
            'Démarrez une séance avec le bouton + Séance pour filmer la classe.',
      );
    }
    if (_sessions.length == 1) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<int>(
        initialValue: _sessionId,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Séance en cours',
          prefixIcon: Icon(Icons.event_note_outlined),
        ),
        items: [
          for (final s in _sessions)
            DropdownMenuItem(
              value: s.id,
              child: Text(
                '${s.courseName} · ${Formatters.time(s.startTime)}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (value) {
          if (value != null) setState(() => _sessionId = value);
        },
      ),
    );
  }

  Widget _buildProcessingCard(BuildContext context) {
    final theme = Theme.of(context);
    final uploading = _uploadProgress != null && _uploadProgress! < 1;
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            const SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(height: 16),
            Text(
              uploading
                  ? 'Compression et envoi de la vidéo…'
                  : 'Identification des étudiants…',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            if (_uploadProgress != null) ...[
              AppProgressBar(value: _uploadProgress!),
              const SizedBox(height: 6),
              Text(
                '${(_uploadProgress! * 100).toStringAsFixed(0)} %',
                style: theme.textTheme.bodySmall,
              ),
            ] else
              const LinearProgressIndicator(),
          ],
        ),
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
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(_analysisError!, style: theme.textTheme.bodySmall),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (_lastVideo != null)
                FilledButton.icon(
                  onPressed: _retryLastVideo,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Réessayer l’envoi'),
                ),
              OutlinedButton.icon(
                onPressed: _resetForNewRecording,
                icon: const Icon(Icons.videocam_outlined),
                label: const Text('Refilmer'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
