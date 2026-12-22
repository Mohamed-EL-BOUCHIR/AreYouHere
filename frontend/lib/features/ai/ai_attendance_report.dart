import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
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
  final AttendanceCorrectionCallback onCorrect;
  final VoidCallback onOpenSession;
  final VoidCallback onNewAnalysis;

  const AiAttendanceReport({
    super.key,
    required this.result,
    required this.recordIds,
    required this.statusOverrides,
    required this.correcting,
    required this.onCorrect,
    required this.onOpenSession,
    required this.onNewAnalysis,
  });

  @override
  Widget build(BuildContext context) {
    final attendance = result.attendance;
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
                      'Rapport de présence',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const StatusBadge(
                    label: 'Analyse terminée',
                    color: Color(0xFF2E7D32),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                attendance == null
                    ? 'Analyse terminée sans résultat de présence.'
                    : 'Séance #${attendance.sessionId} • ${attendance.courseCode}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                attendance == null
                    ? 'Le serveur n’a pas retourné de résultat d’émargement pour cette vidéo.'
                    : 'Les présences ont été appliquées à la fin du traitement complet de la vidéo.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (attendance != null)
                    FilledButton.tonalIcon(
                      onPressed: onOpenSession,
                      icon: const Icon(Icons.event_note_outlined),
                      label: const Text('Ouvrir la séance'),
                    ),
                  OutlinedButton.icon(
                    onPressed: onNewAnalysis,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Nouvelle analyse'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (attendance != null) ...[
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  SizedBox(
                    width: width,
                    child: StatCard(
                      label: 'Présents',
                      value: '${attendance.present.length}',
                      icon: Icons.check_circle_outline,
                      color: const Color(0xFF2E7D32),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: StatCard(
                      label: 'Absents',
                      value: '${attendance.absent.length}',
                      icon: Icons.cancel_outlined,
                      color: const Color(0xFFC62828),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: StatCard(
                      label: 'Visages inconnus',
                      value: '${attendance.unknownFaces.length}',
                      icon: Icons.person_search_outlined,
                      color: const Color(0xFFEF6C00),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: StatCard(
                      label: 'À vérifier',
                      value: '${attendance.manualVerification.length}',
                      icon: Icons.fact_check_outlined,
                      color: const Color(0xFF6A1B9A),
                    ),
                  ),
                ],
              );
            },
          ),
          if (attendance.present.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: _NoticeCard(
                icon: Icons.warning_amber_rounded,
                color: Color(0xFFEF6C00),
                message:
                    'Aucun étudiant reconnu dans cette vidéo. Les étudiants non détectés ont été marqués absents ; vérifiez la vidéo ou corrigez la séance si nécessaire.',
              ),
            ),
          if (attendance.unknownFaces.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: _NoticeCard(
                icon: Icons.help_outline,
                color: Color(0xFF1565C0),
                message:
                    'Des visages inconnus ont été détectés. Ils ne sont jamais comptés comme absents et n’ont pas modifié les présences.',
              ),
            ),
          if (attendance.present.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Les scores de similarité (SFace) indiquent une proximité faciale, pas une probabilité d’identité.',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          const SizedBox(height: 4),
          _ReportSection(
            title: 'Présents',
            icon: Icons.check_circle_outline,
            color: const Color(0xFF2E7D32),
            count: attendance.present.length,
            emptyLabel: 'Aucun étudiant identifié comme présent.',
            children: attendance.present
                .map(
                  (student) => _StudentResultCard(
                    student: student,
                    accentColor: const Color(0xFF2E7D32),
                    effectiveStatus: statusOverrides[student.studentId] ??
                        student.attendanceStatus ??
                        AttendanceStatus.present,
                    wasCorrected: statusOverrides.containsKey(student.studentId),
                    correcting: correcting,
                    onCorrect: () => onCorrect(
                      studentId: student.studentId,
                      studentName: student.studentName,
                      recordId: recordIds[student.studentId] ??
                          student.attendanceRecordId,
                      currentStatus: statusOverrides[student.studentId] ??
                          student.attendanceStatus ??
                          AttendanceStatus.present,
                    ),
                  ),
                )
                .toList(),
          ),
          _ReportSection(
            title: 'Absents',
            icon: Icons.cancel_outlined,
            color: const Color(0xFFC62828),
            count: attendance.absent.length,
            emptyLabel: 'Aucun étudiant absent.',
            children: attendance.absent
                .map(
                  (student) => _StudentResultCard(
                    student: student,
                    accentColor: const Color(0xFFC62828),
                    effectiveStatus: statusOverrides[student.studentId] ??
                        student.attendanceStatus ??
                        AttendanceStatus.absent,
                    wasCorrected: statusOverrides.containsKey(student.studentId),
                    correcting: correcting,
                    onCorrect: () => onCorrect(
                      studentId: student.studentId,
                      studentName: student.studentName,
                      recordId: recordIds[student.studentId] ??
                          student.attendanceRecordId,
                      currentStatus: statusOverrides[student.studentId] ??
                          student.attendanceStatus ??
                          AttendanceStatus.absent,
                    ),
                  ),
                )
                .toList(),
          ),
          _ReportSection(
            title: 'Visages inconnus',
            icon: Icons.person_search_outlined,
            color: const Color(0xFFEF6C00),
            count: attendance.unknownFaces.length,
            emptyLabel: 'Aucun visage inconnu détecté.',
            description:
                'Visages détectés qui ne correspondent à aucun étudiant inscrit. Ils ne sont pas comptés comme absents.',
            children: attendance.unknownFaces
                .asMap()
                .entries
                .map(
                  (entry) => _UnknownFaceCard(
                    index: entry.key + 1,
                    face: entry.value,
                  ),
                )
                .toList(),
          ),
          _ReportSection(
            title: 'Vérification manuelle',
            icon: Icons.fact_check_outlined,
            color: const Color(0xFF6A1B9A),
            count: attendance.manualVerification.length,
            emptyLabel: 'Aucune vérification manuelle requise.',
            description:
                'Résultats ambigus ou sans photo de référence : aucune présence n’est enregistrée automatiquement pour ces étudiants.',
            children: attendance.manualVerification
                .map(
                  (manual) => _ManualVerificationCard(
                    manual: manual,
                    accentColor: const Color(0xFF6A1B9A),
                    effectiveStatus: statusOverrides[manual.studentId],
                    correcting: correcting,
                    onCorrect: () => onCorrect(
                      studentId: manual.studentId,
                      studentName: manual.studentName,
                      recordId: recordIds[manual.studentId],
                      currentStatus: statusOverrides[manual.studentId],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 8),
        _TechnicalDetails(result: result),
      ],
    );
  }
}

class _ReportSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final int count;
  final String emptyLabel;
  final String? description;
  final List<Widget> children;

  const _ReportSection({
    required this.title,
    required this.icon,
    required this.color,
    required this.count,
    required this.emptyLabel,
    this.description,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              StatusBadge(label: '$count', color: color),
            ],
          ),
        ),
        if (description != null) ...[
          Text(description!, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
        ],
        if (children.isEmpty)
          AppCard(
            child: Text(emptyLabel, style: Theme.of(context).textTheme.bodySmall),
          )
        else
          ...children,
      ],
    );
  }
}

class _StudentResultCard extends StatelessWidget {
  final AttendanceStudentResult student;
  final Color accentColor;
  final AttendanceStatus effectiveStatus;
  final bool wasCorrected;
  final bool correcting;
  final VoidCallback onCorrect;

  const _StudentResultCard({
    required this.student,
    required this.accentColor,
    required this.effectiveStatus,
    required this.wasCorrected,
    required this.correcting,
    required this.onCorrect,
  });

  @override
  Widget build(BuildContext context) {
    final names = student.studentName.trim().split(RegExp(r'\s+'));
    final firstName = names.isNotEmpty ? names.first : '';
    final lastName = names.length > 1 ? names.last : '';
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppAvatar(
              firstName: firstName,
              lastName: lastName,
              radius: 22,
              color: accentColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          student.studentName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(
                        label: attendanceStatusLabel(effectiveStatus),
                        color: attendanceStatusColor(effectiveStatus),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    student.studentNumber,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (student.similarityScore != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Similarité : ${_formatScore(student.similarityScore!)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  if (student.detectedAt != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Détecté à ${_formatTimestamp(student.detectedAt!)} dans la vidéo',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  if (student.alreadyRecorded || wasCorrected) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (student.alreadyRecorded)
                          const StatusBadge(
                            label: 'Déjà enregistré',
                            color: Color(0xFF546E7A),
                          ),
                        if (wasCorrected)
                          const StatusBadge(
                            label: 'Corrigé',
                            color: Color(0xFF1565C0),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Corriger la présence',
              onPressed: correcting ? null : onCorrect,
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnknownFaceCard extends StatelessWidget {
  final int index;
  final UnknownFaceResult face;

  const _UnknownFaceCard({required this.index, required this.face});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.person_search_outlined, color: Color(0xFFEF6C00)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Visage inconnu #$index',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Image ${face.frameIndex} • ${_formatTimestamp(face.timestamp)} dans la vidéo',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    face.bestSimilarityScore == null
                        ? 'Aucun score de similarité fourni'
                        : 'Meilleur score de similarité : ${_formatScore(face.bestSimilarityScore!)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualVerificationCard extends StatelessWidget {
  final ManualVerificationResult manual;
  final Color accentColor;
  final AttendanceStatus? effectiveStatus;
  final bool correcting;
  final VoidCallback onCorrect;

  const _ManualVerificationCard({
    required this.manual,
    required this.accentColor,
    required this.effectiveStatus,
    required this.correcting,
    required this.onCorrect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = manual.studentName.trim().split(RegExp(r'\s+'));
    final firstName = names.isNotEmpty ? names.first : '';
    final lastName = names.length > 1 ? names.last : '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppAvatar(
                  firstName: firstName,
                  lastName: lastName,
                  radius: 22,
                  color: accentColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              manual.studentName,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(
                            label: effectiveStatus == null
                                ? 'À vérifier'
                                : '${attendanceStatusLabel(effectiveStatus!)} (corrigé)',
                            color: effectiveStatus == null
                                ? accentColor
                                : attendanceStatusColor(effectiveStatus!),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        manual.studentNumber,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  _manualReasonLabel(manual.reason),
                  style: theme.textTheme.bodySmall,
                ),
                if (manual.similarityScore != null)
                  Text(
                    'Similarité : ${_formatScore(manual.similarityScore!)}',
                    style: theme.textTheme.bodySmall,
                  ),
                if (manual.detectedAt != null)
                  Text(
                    'Détecté à ${_formatTimestamp(manual.detectedAt!)}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: correcting ? null : onCorrect,
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: Text(
                  effectiveStatus == null
                      ? 'Marquer / corriger'
                      : 'Modifier la présence',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String message;

  const _NoticeCard({
    required this.icon,
    required this.color,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _TechnicalDetails extends StatelessWidget {
  final VideoAnalysisResponse result;

  const _TechnicalDetails({required this.result});

  @override
  Widget build(BuildContext context) {
    final report = result.analysis;
    return AppCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        leading: const Icon(Icons.tune_outlined),
        title: const Text('Détails techniques'),
        subtitle: Text(
          '${report.framesProcessed} image(s) traitée(s) • '
          '${report.totalFaceDetections} visage(s) détecté(s)',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          InfoRow(label: 'Statut', value: result.status),
          InfoRow(label: 'Vidéo', value: report.video),
          InfoRow(
            label: 'FPS vidéo / cible',
            value: '${report.videoFps.toStringAsFixed(2)} / ${report.targetFps}',
          ),
          InfoRow(
            label: 'Images lues / traitées',
            value: '${report.framesRead} / ${report.framesProcessed}',
          ),
          InfoRow(
            label: 'Détections de visages',
            value: '${report.totalFaceDetections}',
          ),
          InfoRow(
            label: 'Embeddings valides / échoués',
            value: '${report.validEmbeddings} / ${report.failedEmbeddings}',
          ),
          InfoRow(
            label: 'Taux d’extraction',
            value: report.extractionSuccessRate == null
                ? '—'
                : Formatters.percent(report.extractionSuccessRate),
          ),
          InfoRow(
            label: 'Temps détection',
            value: '${report.detectionTimeSeconds.toStringAsFixed(2)} s',
          ),
          InfoRow(
            label: 'Temps reconnaissance',
            value: '${report.recognitionTimeSeconds.toStringAsFixed(2)} s',
          ),
          InfoRow(
            label: 'Temps total',
            value: '${report.totalProcessingTimeSeconds.toStringAsFixed(2)} s',
          ),
          if (report.frames.isNotEmpty) ...[
            const Divider(height: 24),
            Text(
              'Détail par image (${report.frames.length})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            ...report.frames.take(50).map(
                  (frame) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Image ${frame.frameIndex} • '
                      '${_formatTimestamp(frame.timestamp)}',
                    ),
                    subtitle: Text(
                      '${frame.faceCount} visage(s) • '
                      '${frame.validEmbeddings} valide(s) • '
                      '${frame.failedEmbeddings} échoué(s)',
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

String _formatScore(double value) {
  return value.toString();
}

String _formatTimestamp(double seconds) {
  final minutes = seconds ~/ 60;
  final remaining = seconds - minutes * 60;
  final secondsText = remaining.toStringAsFixed(1).padLeft(4, '0');
  return '${Formatters.twoDigits(minutes)}:$secondsText';
}

String _manualReasonLabel(String reason) {
  switch (reason) {
    case 'ambiguous_match':
      return 'Correspondance ambiguë entre plusieurs étudiants.';
    case 'reference_photo_unavailable':
      return 'Photo de référence indisponible pour cet étudiant.';
    default:
      return reason.trim().isEmpty
          ? 'Vérification manuelle requise.'
          : reason;
  }
}
