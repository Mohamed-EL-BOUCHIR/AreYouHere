import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/attendance.dart';
import '../../models/justification.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/attendance_service.dart';
import '../../services/justification_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class _StudentHomeData {
  final AttendanceReport report;
  final List<AttendanceRecord> recent;
  final int pendingJustifications;

  const _StudentHomeData({
    required this.report,
    required this.recent,
    required this.pendingJustifications,
  });
}

class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen>
    with AutoRefreshMixin {
  late Future<_StudentHomeData> _future;

  @override
  void onDataSync() => _refresh();

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_StudentHomeData> _load() async {
    final attendance = context.read<AttendanceService>();
    final justifications = context.read<JustificationService>();
    final report = await attendance.myStats();
    final recent = await attendance.myAttendance(page: 1, size: 5);
    final pending = await justifications.listMine(
      status: JustificationStatus.pending,
      page: 1,
      size: 1,
    );
    return _StudentHomeData(
      report: report,
      recent: recent.items,
      pendingJustifications: pending.total,
    );
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: AsyncView<_StudentHomeData>(
        future: _future,
        onRetry: _refresh,
        loadingLabel: 'Chargement du tableau de bord…',
        builder: (context, data) {
          final overall = data.report.overall;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 148),
            children: [
              AppCard(
                child: Row(
                  children: [
                    AppAvatar(
                      firstName: user?.firstName ?? '',
                      lastName: user?.lastName ?? '',
                      radius: 26,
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
                            'Voici votre suivi de présence',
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
                          subtitle: '${overall.present} présence(s)',
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: StatCard(
                          label: 'Absences',
                          value: '${overall.absent}',
                          icon: Icons.cancel_outlined,
                          color: const Color(0xFFC62828),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: StatCard(
                          label: 'Enregistrements',
                          value: '${overall.totalRecords}',
                          icon: Icons.fact_check_outlined,
                          color: const Color(0xFF1565C0),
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
              if (data.report.perCourse.isNotEmpty) ...[
                const SectionHeader(title: 'Présence par module'),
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
                          '${course.stats.totalRecords} enregistrement(s) • '
                          '${course.stats.absent} absence(s)',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              SectionHeader(
                title: 'Dernières présences',
                action: TextButton(
                  onPressed: () => context.go('/student/attendance'),
                  child: const Text('Tout voir'),
                ),
              ),
              if (data.recent.isEmpty)
                const AppCard(
                  child: AppEmptyView(
                    icon: Icons.fact_check_outlined,
                    title: 'Aucun enregistrement de présence',
                  ),
                )
              else
                ...data.recent.map(
                  (record) => Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.event_available_outlined,
                        color: attendanceStatusColor(record.status),
                      ),
                      title: Text(
                        '${record.courseCode} • ${record.courseName}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(Formatters.date(record.sessionDate)),
                      trailing: StatusBadge(
                        label: attendanceStatusLabel(record.status),
                        color: attendanceStatusColor(record.status),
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
