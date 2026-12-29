import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/attendance.dart';
import '../../models/justification.dart';
import '../../providers/auth_provider.dart';
import '../../services/attendance_service.dart';
import '../../services/justification_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class _ProfessorHomeData {
  final AttendanceReport report;
  final List<AttendanceSession> recentSessions;
  final int totalSessions;
  final int pendingJustifications;

  const _ProfessorHomeData({
    required this.report,
    required this.recentSessions,
    required this.totalSessions,
    required this.pendingJustifications,
  });
}

class ProfessorHomeScreen extends StatefulWidget {
  const ProfessorHomeScreen({super.key});

  @override
  State<ProfessorHomeScreen> createState() => _ProfessorHomeScreenState();
}

class _ProfessorHomeScreenState extends State<ProfessorHomeScreen> {
  late Future<_ProfessorHomeData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_ProfessorHomeData> _load() async {
    final attendance = context.read<AttendanceService>();
    final justifications = context.read<JustificationService>();
    final report = await attendance.stats();
    final sessions = await attendance.listSessions(page: 1, size: 5);
    final pending = await justifications.listForReview(
      status: JustificationStatus.pending,
      page: 1,
      size: 1,
    );
    return _ProfessorHomeData(
      report: report,
      recentSessions: sessions.items,
      totalSessions: sessions.total,
      pendingJustifications: pending.total,
    );
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: AsyncView<_ProfessorHomeData>(
        future: _future,
        onRetry: _refresh,
        loadingLabel: 'Chargement du tableau de bord…',
        builder: (context, data) {
          final overall = data.report.overall;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Row(
                  children: [
                    AppAvatar(
                      firstName: user?.firstName ?? '',
                      lastName: user?.lastName ?? '',
                      radius: 26,
                      color: const Color(0xFF00695C),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bonjour, ${user?.firstName ?? ''}',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Vue d’ensemble de vos cours et séances',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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
                          label: 'Taux de présence',
                          value: Formatters.percent(overall.attendanceRate),
                          icon: Icons.check_circle_outline,
                          color: const Color(0xFF2E7D32),
                          subtitle: '${overall.absent} absence(s)',
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: StatCard(
                          label: 'Séances',
                          value: '${data.totalSessions}',
                          icon: Icons.event_note_outlined,
                          color: const Color(0xFF1565C0),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: StatCard(
                          label: 'Enregistrements',
                          value: '${overall.totalRecords}',
                          icon: Icons.fact_check_outlined,
                          color: const Color(0xFF6A1B9A),
                          subtitle: '${overall.late} retard(s)',
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: StatCard(
                          label: 'Réclamations en attente',
                          value: '${data.pendingJustifications}',
                          icon: Icons.description_outlined,
                          color: const Color(0xFFEF6C00),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: 'Actions rapides'),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => context
                              .push<bool>('/professor/sessions/new')
                              .then((changed) {
                            if (changed == true) _refresh();
                          }),
                          icon: const Icon(Icons.add),
                          label: const Text('Nouvelle séance'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go('/professor/ai'),
                          icon: const Icon(Icons.auto_awesome_outlined),
                          label: const Text('Présence intelligente'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go('/professor/complaints'),
                          icon: const Icon(Icons.description_outlined),
                          label: const Text('Réclamations'),
                        ),
                         // Nouveau bouton de test de reconnaissance vocale
                        OutlinedButton.icon(
                          onPressed: () => context.push('/professor/speech-test'),
                          icon: const Icon(Icons.mic),
                          label: const Text('Test vocal'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (data.report.perCourse.isNotEmpty) ...[
                const SectionHeader(title: 'Statistiques par cours'),
                ...data.report.perCourse.map(
                  (course) => AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${course.courseCode} • ${course.courseName}',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            Text(
                              Formatters.percent(course.stats.attendanceRate),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        AppProgressBar(
                          value: Formatters.fraction(course.stats.attendanceRate),
                          color: course.stats.attendanceRate >= 75
                              ? const Color(0xFF2E7D32)
                              : const Color(0xFFEF6C00),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${course.stats.present} présent(s) • '
                          '${course.stats.absent} absent(s) • '
                          '${course.stats.late} retard(s)',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              SectionHeader(
                title: 'Séances récentes',
                action: TextButton(
                  onPressed: () => context.go('/professor/sessions'),
                  child: const Text('Tout voir'),
                ),
              ),
              if (data.recentSessions.isEmpty)
                const AppCard(
                  child: AppEmptyView(
                    icon: Icons.event_busy_outlined,
                    title: 'Aucune séance',
                    subtitle: 'Créez votre première séance de présence.',
                  ),
                )
              else
                ...data.recentSessions.map(
                  (session) => Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.event_outlined,
                        color: sessionStatusColor(session.status),
                      ),
                      title: Text(
                        '${session.courseCode} • ${session.courseName}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${Formatters.date(session.sessionDate)} • '
                        '${Formatters.time(session.startTime)}'
                        '${session.endTime != null ? ' - ${Formatters.time(session.endTime)}' : ''}',
                      ),
                      trailing: StatusBadge(
                        label: sessionStatusLabel(session.status),
                        color: sessionStatusColor(session.status),
                      ),
                      onTap: () async {
                        final changed = await context.push<bool>(
                          '/professor/sessions/${session.id}',
                        );
                        if (changed == true) _refresh();
                      },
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
