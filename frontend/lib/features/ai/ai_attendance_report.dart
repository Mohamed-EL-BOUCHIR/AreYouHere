import 'package:flutter/material.dart';

import '../../models/ai_video.dart';
import '../../models/attendance.dart';
import '../../widgets/common_widgets.dart';

typedef AttendanceCorrectionCallback = void Function({
  required int studentId,
  required String studentName,
  required int? recordId,
  required AttendanceStatus? currentStatus,
});

class AiAttendanceReport extends StatelessWidget {
  final VideoAnalysisResponse result;
  final Map<int, int> recordIds;
  final Map<int, AttendanceStatus> statusOverrides;
  final bool correcting;
  final bool finishing;
  final AttendanceCorrectionCallback onCorrect;
  final VoidCallback onFinish;

  const AiAttendanceReport({
    super.key,
    required this.result,
    required this.recordIds,
    required this.statusOverrides,
    required this.correcting,
    this.finishing = false,
    required this.onCorrect,
    required this.onFinish,
  });

  AttendanceStatus _effectiveStatus(
    int studentId,
    AttendanceStatus fallback,
  ) {
    return statusOverrides[studentId] ?? fallback;
  }

  @override
  Widget build(BuildContext context) {
    final attendance = result.attendance;
    final scheme = Theme.of(context).colorScheme;

    if (attendance == null) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Analyse terminée',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              'Aucun résultat de présence retourné pour cette vidéo.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: finishing ? null : onFinish,
              icon: const Icon(Icons.check),
              label: const Text('Terminer'),
            ),
          ],
        ),
      );
    }

    final absents = <AttendanceStudentResult>[];
    final presents = <AttendanceStudentResult>[];
    final seenStudentIds = <int>{};

    for (final s in attendance.absent) {
      seenStudentIds.add(s.studentId);
      final status = _effectiveStatus(
        s.studentId,
        s.attendanceStatus ?? AttendanceStatus.absent,
      );
      if (status == AttendanceStatus.present) {
        presents.add(s);
      } else {
        absents.add(s);
      }
    }
    for (final m in attendance.manualVerification) {
      if (!seenStudentIds.add(m.studentId)) continue;
      final asStudent = AttendanceStudentResult(
        studentId: m.studentId,
        studentNumber: m.studentNumber,
        studentName: m.studentName,
        similarityScore: m.similarityScore,
        detectedAt: m.detectedAt,
        attendanceRecordId: recordIds[m.studentId],
        attendanceStatus: AttendanceStatus.absent,
        alreadyRecorded: false,
      );
      final status = _effectiveStatus(m.studentId, AttendanceStatus.absent);
      if (status == AttendanceStatus.present) {
        presents.add(asStudent);
      } else {
        absents.add(asStudent);
      }
    }
    for (final s in attendance.present) {
      seenStudentIds.add(s.studentId);
      final status = _effectiveStatus(
        s.studentId,
        s.attendanceStatus ?? AttendanceStatus.present,
      );
      if (status == AttendanceStatus.absent) {
        absents.add(s);
      } else {
        presents.add(s);
      }
    }

    final busy = correcting || finishing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Résultat · ${attendance.courseCode}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  const StatusBadge(
                    label: 'Vidéo sauvegardée',
                    color: Color(0xFF2E7D32),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _CountPill(
                      label: 'Absents',
                      count: absents.length,
                      color: const Color(0xFFC62828),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CountPill(
                      label: 'Présents',
                      count: presents.length,
                      color: const Color(0xFF2E7D32),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 1. ABSENTS FIRST
        _SectionHeader(
          title: 'Absents',
          count: absents.length,
          color: const Color(0xFFC62828),
        ),
        const SizedBox(height: 6),
        if (absents.isEmpty)
          AppCard(
            child: Row(
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF2E7D32)),
                const SizedBox(width: 10),
                Text(
                  'Tout le monde est présent.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          )
        else
          ...absents.map((student) {
            final recordId =
                recordIds[student.studentId] ?? student.attendanceRecordId;
            return _QuickStudentTile(
              student: student,
              isPresent: false,
              busy: busy,
              onToggle: () => onCorrect(
                studentId: student.studentId,
                studentName: student.studentName,
                recordId: recordId,
                currentStatus: AttendanceStatus.absent,
              ),
            );
          }),

        const SizedBox(height: 18),

        // 2. PRESENTS BELOW
        _SectionHeader(
          title: 'Présents',
          count: presents.length,
          color: const Color(0xFF2E7D32),
        ),
        const SizedBox(height: 6),
        if (presents.isEmpty)
          AppCard(
            child: Text(
              'Aucun étudiant détecté comme présent.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          )
        else
          ...presents.map((student) {
            final recordId =
                recordIds[student.studentId] ?? student.attendanceRecordId;
            return _QuickStudentTile(
              student: student,
              isPresent: true,
              busy: busy,
              onToggle: () => onCorrect(
                studentId: student.studentId,
                studentName: student.studentName,
                recordId: recordId,
                currentStatus: AttendanceStatus.present,
              ),
            );
          }),

        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: busy ? null : onFinish,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: finishing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_circle_outline),
          label: Text(
            finishing ? 'Clôture…' : 'Terminer',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _CountPill({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final Color color;

  const _SectionHeader({
    required this.title,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            '$title ($count)',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _QuickStudentTile extends StatelessWidget {
  final AttendanceStudentResult student;
  final bool isPresent;
  final bool busy;
  final VoidCallback onToggle;

  const _QuickStudentTile({
    required this.student,
    required this.isPresent,
    required this.busy,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = isPresent
        ? const Color(0xFF2E7D32)
        : const Color(0xFFC62828);
    final initials = student.studentName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          leading: CircleAvatar(
            backgroundColor: accent.withValues(alpha: 0.14),
            foregroundColor: accent,
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          title: Text(
            student.studentName,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          trailing: TextButton.icon(
            onPressed: busy ? null : onToggle,
            style: TextButton.styleFrom(
              foregroundColor: isPresent
                  ? const Color(0xFFC62828)
                  : const Color(0xFF2E7D32),
              backgroundColor: (isPresent
                      ? const Color(0xFFC62828)
                      : const Color(0xFF2E7D32))
                  .withValues(alpha: 0.10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: Icon(
              isPresent ? Icons.close : Icons.check,
              size: 16,
            ),
            label: Text(
              isPresent ? 'Absent' : 'Présent',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        ),
      ),
    );
  }
}
