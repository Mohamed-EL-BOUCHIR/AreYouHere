import 'package:flutter/material.dart';

import '../../models/ai_video.dart';
import '../../models/attendance.dart';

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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    if (attendance == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Analyse terminée',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15.5,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Aucun résultat de présence retourné pour cette vidéo.',
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: finishing ? null : onFinish,
              icon: const Icon(Icons.check, size: 18),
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
    final okFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    final okBg = isDark ? const Color(0x2422C55E) : const Color(0xFFF0FDF4);
    final errFg = isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
    final errBg = isDark ? const Color(0x24EF4444) : const Color(0xFFFEF2F2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Compact summary card
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Résultat · ${attendance.courseCode}',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: okBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Vidéo sauvegardée',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: okFg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _SummaryBox(
                      label: 'Absents',
                      value: '${absents.length}',
                      color: errFg,
                      borderColor: scheme.outlineVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SummaryBox(
                      label: 'Présents',
                      value: '${presents.length}',
                      color: okFg,
                      borderColor: scheme.outlineVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Appuyez sur un étudiant pour inverser son statut avant de clôturer.',
                style: TextStyle(
                  fontSize: 12.2,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Grouped Absents
        _SectionLabel(label: 'Absents (${absents.length})', color: errFg),
        const SizedBox(height: 8),
        _GroupedList(
          scheme: scheme,
          children: absents.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.all(15),
                    child: Text(
                      'Tout le monde est présent.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ]
              : [
                  for (final student in absents)
                    _StudentToggleRow(
                      student: student,
                      isPresent: false,
                      busy: busy,
                      okFg: okFg,
                      okBg: okBg,
                      errFg: errFg,
                      errBg: errBg,
                      onToggle: () => onCorrect(
                        studentId: student.studentId,
                        studentName: student.studentName,
                        recordId: recordIds[student.studentId] ??
                            student.attendanceRecordId,
                        currentStatus: AttendanceStatus.absent,
                      ),
                    ),
                ],
        ),

        const SizedBox(height: 20),

        // Grouped Presents
        _SectionLabel(label: 'Présents (${presents.length})', color: okFg),
        const SizedBox(height: 8),
        _GroupedList(
          scheme: scheme,
          children: presents.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.all(15),
                    child: Text(
                      'Aucun étudiant détecté comme présent.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ]
              : [
                  for (final student in presents)
                    _StudentToggleRow(
                      student: student,
                      isPresent: true,
                      busy: busy,
                      okFg: okFg,
                      okBg: okBg,
                      errFg: errFg,
                      errBg: errBg,
                      onToggle: () => onCorrect(
                        studentId: student.studentId,
                        studentName: student.studentName,
                        recordId: recordIds[student.studentId] ??
                            student.attendanceRecordId,
                        currentStatus: AttendanceStatus.present,
                      ),
                    ),
                ],
        ),

        const SizedBox(height: 22),
        SizedBox(
          height: 46,
          child: FilledButton(
            onPressed: busy ? null : onFinish,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: finishing
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text('Clôture…'),
                    ],
                  )
                : const Text(
                    'Terminer',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
          ),
        ),
      ],
    );
  }
}

class _SummaryBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color borderColor;

  const _SummaryBox({
    required this.label,
    required this.value,
    required this.color,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.8,
              fontWeight: FontWeight.w500,
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  final Color color;

  const _SectionLabel({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.8,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupedList extends StatelessWidget {
  final ColorScheme scheme;
  final List<Widget> children;

  const _GroupedList({required this.scheme, required this.children});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i < children.length - 1)
                Divider(height: 1, thickness: 1, color: scheme.outlineVariant),
            ],
          ],
        ),
      ),
    );
  }
}

class _StudentToggleRow extends StatelessWidget {
  final AttendanceStudentResult student;
  final bool isPresent;
  final bool busy;
  final Color okFg;
  final Color okBg;
  final Color errFg;
  final Color errBg;
  final VoidCallback onToggle;

  const _StudentToggleRow({
    required this.student,
    required this.isPresent,
    required this.busy,
    required this.okFg,
    required this.okBg,
    required this.errFg,
    required this.errBg,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final targetColor = isPresent ? errFg : okFg;
    final targetLabel = isPresent ? 'Marquer absent' : 'Présent';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: busy ? null : onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      student.studentNumber,
                      style: TextStyle(
                        fontSize: 11.8,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: targetColor.withValues(alpha: 0.7)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.swap_horiz_rounded,
                      size: 14,
                      color: targetColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      targetLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: targetColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
