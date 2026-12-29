import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/attendance.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/attendance_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class SessionDetailScreen extends StatefulWidget {
  final int sessionId;

  const SessionDetailScreen({super.key, required this.sessionId});

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen>
    with AutoRefreshMixin {
  late Future<AttendanceSession> _future;
  bool _cancelling = false;

  @override
  void onDataSync() => _refresh();

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<AttendanceSession> _load() =>
      context.read<AttendanceService>().getSession(widget.sessionId);

  void _refresh() => setState(() {
        _future = _load();
      });

  Future<void> _deleteSession() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Annuler la séance',
      message:
          'Cette séance sera supprimée définitivement. Continuer ?',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await context.read<AttendanceService>().deleteSession(widget.sessionId);
      if (!mounted) return;
      showAppMessage(context, 'Séance supprimée.');
      context.pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _cancelling = false);
        showAppError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Résultats de la séance')),
      body: RefreshIndicator(
        onRefresh: () async {
          _refresh();
          await _future;
        },
        child: AsyncView<AttendanceSession>(
          future: _future,
          onRetry: _refresh,
          loadingLabel: 'Chargement des résultats…',
          builder: (context, session) {
            final absents = session.records
                .where((r) => r.status != AttendanceStatus.present)
                .toList();
            final presents = session.records
                .where((r) => r.status == AttendanceStatus.present)
                .toList();

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 156),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              session.courseName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          StatusBadge(
                            label: sessionStatusLabel(session.status),
                            color: sessionStatusColor(session.status),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${Formatters.date(session.sessionDate)} · ${Formatters.time(session.startTime)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryPill(
                              label: 'Absents',
                              count: absents.length,
                              color: const Color(0xFFC62828),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _SummaryPill(
                              label: 'Présents',
                              count: presents.length,
                              color: const Color(0xFF2E7D32),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (session.status == SessionStatus.active ||
                          session.status == SessionStatus.scheduled ||
                          session.status == SessionStatus.cancelled) ...[
                        const Divider(height: 18),
                        Builder(
                          builder: (context) {
                            final isDark = Theme.of(context).brightness ==
                                Brightness.dark;
                            final cancelColor = isDark
                                ? const Color(0xFFF87171)
                                : const Color(0xFFB91C1C);
                            final hasSavedVideo = session.hasVideo;
                            final isCancelled =
                                session.status == SessionStatus.cancelled;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (hasSavedVideo && !isCancelled) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 9,
                                    ),
                                    margin: const EdgeInsets.only(bottom: 10),
                                    decoration: BoxDecoration(
                                      color: scheme.surfaceContainer,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: scheme.outlineVariant,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.videocam_outlined,
                                          size: 16,
                                          color: scheme.onSurface,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Analyse vidéo IA déjà effectuée. Vérifiez les résultats puis terminez la séance.',
                                            style: TextStyle(
                                              fontSize: 12.2,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                if (!isCancelled) ...[
                                  if (hasSavedVideo)
                                    FilledButton.icon(
                                      onPressed: _cancelling
                                          ? null
                                          : () async {
                                              await context.push(
                                                '/professor/sessions/${session.id}/rollcall',
                                              );
                                              if (mounted) _refresh();
                                            },
                                      icon: const Icon(
                                        Icons.fact_check_outlined,
                                        size: 17,
                                      ),
                                      label: const Text('Vérifier & terminer'),
                                    )
                                  else
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: _cancelling
                                                ? null
                                                : () async {
                                                    await context.push(
                                                      '/professor/sessions/${session.id}/rollcall',
                                                    );
                                                    if (mounted) _refresh();
                                                  },
                                            icon: const Icon(
                                              Icons.checklist_outlined,
                                              size: 17,
                                            ),
                                            label: const Text('Continuer'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: _cancelling
                                                ? null
                                                : () async {
                                                    await context.push(
                                                      '/professor/ai?sessionId=${session.id}',
                                                    );
                                                    if (mounted) _refresh();
                                                  },
                                            icon: const Icon(
                                              Icons.videocam_outlined,
                                              size: 17,
                                            ),
                                            label: const Text('Vidéo (IA)'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  const SizedBox(height: 8),
                                ],
                                OutlinedButton.icon(
                                  onPressed:
                                      _cancelling ? null : _deleteSession,
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    foregroundColor: cancelColor,
                                    side: BorderSide(color: cancelColor),
                                  ),
                                  icon: _cancelling
                                      ? SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: cancelColor,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.delete_outline,
                                          size: 17,
                                        ),
                                  label: Text(
                                    isCancelled
                                        ? 'Supprimer la séance'
                                        : 'Annuler la séance',
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ] else
                        Row(
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 15,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Consultation uniquement. Une absence ne peut être rectifiée que via une réclamation.',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionHeader(title: 'Absents (${absents.length})'),
                if (absents.isEmpty)
                  AppCard(
                    child: Text(
                      'Aucun étudiant absent.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                else
                  ...absents.map((record) => _ReadOnlyRecordTile(record: record)),
                const SizedBox(height: 14),
                SectionHeader(title: 'Présents (${presents.length})'),
                if (presents.isEmpty)
                  AppCard(
                    child: Text(
                      'Aucun étudiant présent.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                else
                  ...presents.map((record) => _ReadOnlyRecordTile(record: record)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _SummaryPill({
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

class _ReadOnlyRecordTile extends StatelessWidget {
  final AttendanceRecord record;

  const _ReadOnlyRecordTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = attendanceStatusColor(record.status);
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
            backgroundColor: color.withValues(alpha: 0.14),
            foregroundColor: color,
            child: Icon(
              record.status == AttendanceStatus.present
                  ? Icons.check
                  : Icons.close,
              size: 18,
            ),
          ),
          title: Text(
            record.studentName,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(record.studentNumber),
          trailing: StatusBadge(
            label: attendanceStatusLabel(record.status),
            color: color,
          ),
        ),
      ),
    );
  }
}
