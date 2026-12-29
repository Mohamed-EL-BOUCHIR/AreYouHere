import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/attendance.dart';
import '../../models/profile.dart';
import '../../services/attendance_service.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';
import 'package:go_router/go_router.dart';

class _SessionDetailBundle {
  final AttendanceSession session;
  final List<StudentProfile> students;

  const _SessionDetailBundle({required this.session, required this.students});
}

class SessionDetailScreen extends StatefulWidget {
  final int sessionId;

  const SessionDetailScreen({super.key, required this.sessionId});

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  late Future<_SessionDetailBundle> _future;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_SessionDetailBundle> _load() async {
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
    return _SessionDetailBundle(session: session, students: students);
  }

  void _refresh() => setState(() => _future = _load());

  Future<void> _start() async {
    setState(() => _working = true);
    try {
      await context.read<AttendanceService>().startSession(widget.sessionId);
      if (!mounted) return;
      showAppMessage(context, 'Séance démarrée.');
      _refresh();
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _close() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Clôturer la séance',
      message: 'Une fois clôturée, les présences ne pourront plus être modifiées.',
      confirmLabel: 'Clôturer',
    );
    if (!confirmed || !mounted) return;
    setState(() => _working = true);
    try {
      await context.read<AttendanceService>().closeSession(widget.sessionId);
      if (!mounted) return;
      showAppMessage(context, 'Séance clôturée.');
      _refresh();
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _markAttendance(_SessionDetailBundle bundle) async {
    final markedIds = bundle.session.records.map((r) => r.studentId).toSet();
    final remaining = bundle.students
        .where((student) => !markedIds.contains(student.id))
        .toList();
    if (remaining.isEmpty) {
      showAppMessage(context, 'Tous les étudiants inscrits ont déjà un enregistrement.');
      return;
    }
    final result = await showDialog<_MarkPayload>(
      context: context,
      builder: (_) => _MarkAttendanceDialog(students: remaining),
    );
    if (result == null || !mounted) return;
    try {
      await context.read<AttendanceService>().markAttendance(
            sessionId: widget.sessionId,
            studentId: result.studentId,
            status: result.status,
            note: result.note,
          );
      if (!mounted) return;
      showAppMessage(context, 'Présence enregistrée.');
      _refresh();
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _editRecord(AttendanceRecord record) async {
    final result = await showDialog<_MarkPayload>(
      context: context,
      builder: (_) => _EditRecordDialog(record: record),
    );
    if (result == null || !mounted) return;
    try {
      await context.read<AttendanceService>().updateRecord(
            record.id,
            status: result.status,
            note: result.note,
          );
      if (!mounted) return;
      showAppMessage(context, 'Enregistrement mis à jour.');
      _refresh();
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Détail de la séance')),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: AsyncView<_SessionDetailBundle>(
          future: _future,
          onRetry: _refresh,
          loadingLabel: 'Chargement de la séance…',
          builder: (context, bundle) {
            final session = bundle.session;
            final present = session.records.where((r) => r.status == AttendanceStatus.present).length;
            final absent = session.records.where((r) => r.status == AttendanceStatus.absent).length;
            final late = session.records.where((r) => r.status == AttendanceStatus.late).length;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${session.courseCode} • ${session.courseName}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge(
                            label: sessionStatusLabel(session.status),
                            color: sessionStatusColor(session.status),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      InfoRow(
                        label: 'Date',
                        value: Formatters.date(session.sessionDate),
                      ),
                      InfoRow(
                        label: 'Horaire',
                        value: '${Formatters.time(session.startTime)}'
                            '${session.endTime != null ? ' - ${Formatters.time(session.endTime)}' : ''}',
                      ),
                      InfoRow(
                        label: 'Présents / absents / retards',
                        value: '$present / $absent / $late',
                      ),
                      if (session.closedAt != null)
                        InfoRow(
                          label: 'Clôturée le',
                          value: Formatters.dateTime(session.closedAt),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (session.status == SessionStatus.scheduled)
                  FilledButton.icon(
                    onPressed: _working ? null : _start,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Démarrer la séance'),
                  ),
                if (session.status == SessionStatus.active) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _working
                          ? null
                          : () async {
                              final changed = await context.push<bool>(
                                '/professor/sessions/${widget.sessionId}/voice-roll-call',
                              );

                              if (changed == true && mounted) {
                                _refresh();
                              }
                            },
                      icon: const Icon(Icons.record_voice_over),
                      label: const Text('Démarrer l’appel vocal'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _working ? null : () => _markAttendance(bundle),
                          icon: const Icon(Icons.person_add_alt),
                          label: const Text('Marquer une présence'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _working ? null : _close,
                        icon: const Icon(Icons.lock_outline),
                        label: const Text('Clôturer'),
                      ),
                    ],
                  ),
                ],
                SectionHeader(title: 'Enregistrements (${session.records.length})'),
                if (session.records.isEmpty)
                  const AppCard(
                    child: AppEmptyView(
                      icon: Icons.fact_check_outlined,
                      title: 'Aucun enregistrement',
                      subtitle: 'Marquez les présences des étudiants inscrits.',
                    ),
                  )
                else
                  ...session.records.map(
                    (record) => Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.person_outline,
                          color: attendanceStatusColor(record.status),
                        ),
                        title: Text(
                          record.studentName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(record.studentNumber),
                            if (record.note != null && record.note!.isNotEmpty)
                              Text('Note : ${record.note}'),
                            const SizedBox(height: 4),
                            StatusBadge(
                              label: attendanceStatusLabel(record.status),
                              color: attendanceStatusColor(record.status),
                            ),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: session.status == SessionStatus.active
                            ? IconButton(
                                tooltip: 'Modifier',
                                onPressed: () => _editRecord(record),
                                icon: const Icon(Icons.edit_outlined),
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MarkPayload {
  final int studentId;
  final AttendanceStatus status;
  final String? note;

  const _MarkPayload({required this.studentId, required this.status, this.note});
}

class _MarkAttendanceDialog extends StatefulWidget {
  final List<StudentProfile> students;

  const _MarkAttendanceDialog({required this.students});

  @override
  State<_MarkAttendanceDialog> createState() => _MarkAttendanceDialogState();
}

class _MarkAttendanceDialogState extends State<_MarkAttendanceDialog> {
  int? _studentId;
  AttendanceStatus _status = AttendanceStatus.present;
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Marquer une présence'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _studentId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Étudiant'),
              items: widget.students
                  .map(
                    (student) => DropdownMenuItem<int>(
                      value: student.id,
                      child: Text(
                        '${student.user?.fullName ?? 'Étudiant'} (${student.studentNumber})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _studentId = value),
            ),
            const SizedBox(height: 12),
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
            if (_studentId == null) return;
            Navigator.of(context).pop(
              _MarkPayload(
                studentId: _studentId!,
                status: _status,
                note: _noteController.text,
              ),
            );
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

class _EditRecordDialog extends StatefulWidget {
  final AttendanceRecord record;

  const _EditRecordDialog({required this.record});

  @override
  State<_EditRecordDialog> createState() => _EditRecordDialogState();
}

class _EditRecordDialogState extends State<_EditRecordDialog> {
  late AttendanceStatus _status;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _status = widget.record.status;
    _noteController = TextEditingController(text: widget.record.note ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.record.studentName),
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
              decoration: const InputDecoration(labelText: 'Note'),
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
          onPressed: () => Navigator.of(context).pop(
            _MarkPayload(
              studentId: widget.record.studentId,
              status: _status,
              note: _noteController.text,
            ),
          ),
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
