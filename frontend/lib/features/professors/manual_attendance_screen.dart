import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../models/attendance.dart';
import '../../models/profile.dart';
import '../../services/attendance_service.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/dashboard_candy.dart';

class _RollCallBundle {
  final AttendanceSession session;
  final List<StudentProfile> students;

  const _RollCallBundle({required this.session, required this.students});
}

class ManualAttendanceScreen extends StatefulWidget {
  final int sessionId;

  const ManualAttendanceScreen({super.key, required this.sessionId});

  @override
  State<ManualAttendanceScreen> createState() => _ManualAttendanceScreenState();
}

class _ManualAttendanceScreenState extends State<ManualAttendanceScreen> {
  late Future<_RollCallBundle> _future;
  final Map<int, AttendanceStatus> _statuses = {};
  final Map<int, int> _existingRecordIds = {};
  bool _initialized = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_RollCallBundle> _load() async {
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
    if (!_initialized) {
      for (final record in session.records) {
        _existingRecordIds[record.studentId] = record.id;
        _statuses[record.studentId] = record.status;
      }
      for (final student in students) {
        _statuses.putIfAbsent(student.id, () => AttendanceStatus.present);
      }
      _initialized = true;
    }
    return _RollCallBundle(session: session, students: students);
  }

  void _toggle(int studentId) {
    if (_submitting) return;
    setState(() {
      final current = _statuses[studentId] ?? AttendanceStatus.present;
      _statuses[studentId] = current == AttendanceStatus.present
          ? AttendanceStatus.absent
          : AttendanceStatus.present;
    });
  }

  Future<void> _finish(_RollCallBundle bundle) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final service = context.read<AttendanceService>();
      for (final student in bundle.students) {
        final targetStatus = _statuses[student.id] ?? AttendanceStatus.present;
        final existingId = _existingRecordIds[student.id];
        if (existingId != null) {
          await service.updateRecord(existingId, status: targetStatus);
        } else {
          final created = await service.markAttendance(
            sessionId: widget.sessionId,
            studentId: student.id,
            status: targetStatus,
          );
          _existingRecordIds[student.id] = created.id;
        }
      }
      await service.closeSession(widget.sessionId);
      if (!mounted) return;
      final presentCount = bundle.students
          .where(
            (s) =>
                (_statuses[s.id] ?? AttendanceStatus.present) ==
                AttendanceStatus.present,
          )
          .length;
      final absentCount = bundle.students.length - presentCount;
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
        setState(() => _submitting = false);
        showAppError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Appel manuel')),
      body: AsyncView<_RollCallBundle>(
        future: _future,
        onRetry: () => setState(() {
          _future = _load();
        }),
        loadingLabel: 'Chargement de la liste…',
        builder: (context, bundle) {
          final absentCount = bundle.students
              .where(
                (s) =>
                    (_statuses[s.id] ?? AttendanceStatus.present) ==
                    AttendanceStatus.absent,
              )
              .length;
          final presentCount = bundle.students.length - absentCount;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bundle.session.courseName,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bundle.session.hasVideo
                            ? 'Résultats de l’analyse vidéo IA chargés. Vérifiez les statuts puis terminez.'
                            : 'Appuyez sur un étudiant pour basculer Présent / Absent.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                      if (bundle.session.hasVideo) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.videocam_outlined,
                              size: 14,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Analyse vidéo IA utilisée pour cette séance',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          StatusBadge(
                            label: '$absentCount absent(s)',
                            color: const Color(0xFFC62828),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(
                            label: '$presentCount présent(s)',
                            color: const Color(0xFF2E7D32),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: bundle.students.isEmpty
                    ? const AppEmptyView(
                        icon: Icons.people_outline,
                        title: 'Aucun étudiant inscrit',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: bundle.students.length,
                        itemBuilder: (context, index) {
                          final student = bundle.students[index];
                          final isPresent =
                              (_statuses[student.id] ??
                                  AttendanceStatus.present) ==
                              AttendanceStatus.present;
                          final accent = isPresent
                              ? const Color(0xFF2E7D32)
                              : const Color(0xFFC62828);
                          final fullName =
                              student.user?.fullName ?? student.studentNumber;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: scheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(16),
                              child: ListTile(
                                onTap: () => _toggle(student.id),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: accent.withValues(alpha: 0.35),
                                  ),
                                ),
                                leading: CircleAvatar(
                                  backgroundColor:
                                      accent.withValues(alpha: 0.14),
                                  foregroundColor: accent,
                                  child: Icon(
                                    isPresent ? Icons.check : Icons.close,
                                    size: 18,
                                  ),
                                ),
                                title: Text(
                                  fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(student.studentNumber),
                                trailing: StatusBadge(
                                  label: isPresent ? 'Présent' : 'Absent',
                                  color: accent,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : () => _finish(bundle),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: Text(
                        _submitting ? 'Clôture…' : 'Terminer',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
