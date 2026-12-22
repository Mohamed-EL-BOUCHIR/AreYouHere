import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../models/dashboard_stats.dart';
import '../../services/admin_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late Future<DashboardStats> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AdminService>().dashboard();
  }

  void _refresh() {
    setState(() => _future = context.read<AdminService>().dashboard());
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: AsyncView<DashboardStats>(
        future: _future,
        onRetry: _refresh,
        loadingLabel: 'Chargement des statistiques…',
        builder: (context, stats) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.insights_outlined),
                        const SizedBox(width: 8),
                        Text(
                          'Statistiques globales',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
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
                                label: 'Étudiants',
                                value: '${stats.totalStudents}',
                                icon: Icons.school_outlined,
                                color: const Color(0xFF1565C0),
                              ),
                            ),
                            SizedBox(
                              width: width,
                              child: StatCard(
                                label: 'Professeurs',
                                value: '${stats.totalProfessors}',
                                icon: Icons.co_present_outlined,
                                color: const Color(0xFF00695C),
                              ),
                            ),
                            SizedBox(
                              width: width,
                              child: StatCard(
                                label: 'Cours',
                                value: '${stats.totalCourses}',
                                icon: Icons.menu_book_outlined,
                                color: const Color(0xFF6A1B9A),
                              ),
                            ),
                            SizedBox(
                              width: width,
                              child: StatCard(
                                label: 'Séances',
                                value: '${stats.totalSessions}',
                                icon: Icons.event_note_outlined,
                                color: const Color(0xFFEF6C00),
                              ),
                            ),
                            SizedBox(
                              width: width,
                              child: StatCard(
                                label: 'Présences enregistrées',
                                value: '${stats.totalAttendanceRecords}',
                                icon: Icons.fact_check_outlined,
                                color: const Color(0xFF2E7D32),
                              ),
                            ),
                            SizedBox(
                              width: width,
                              child: StatCard(
                                label: 'Absences',
                                value: '${stats.totalAbsences}',
                                icon: Icons.cancel_outlined,
                                color: const Color(0xFFC62828),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: 'Taux globaux'),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Taux de présence',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        Text(
                          Formatters.percent(stats.attendanceRate),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AppProgressBar(
                      value: Formatters.fraction(stats.attendanceRate),
                      color: const Color(0xFF2E7D32),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Taux d’absence',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        Text(
                          Formatters.percent(stats.absenceRate),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AppProgressBar(
                      value: Formatters.fraction(stats.absenceRate),
                      color: const Color(0xFFC62828),
                    ),
                    const Divider(height: 28),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _LegendDot(
                          label: 'Présents : ${stats.present}',
                          color: const Color(0xFF2E7D32),
                        ),
                        _LegendDot(
                          label: 'Absents : ${stats.absent}',
                          color: const Color(0xFFC62828),
                        ),
                        _LegendDot(
                          label: 'Retards : ${stats.late}',
                          color: const Color(0xFFEF6C00),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: 'Accès rapides'),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => context.go('/admin/accounts'),
                          icon: const Icon(Icons.people_outline),
                          label: const Text('Comptes'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go('/admin/courses'),
                          icon: const Icon(Icons.menu_book_outlined),
                          label: const Text('Cours'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go('/admin/groups'),
                          icon: const Icon(Icons.groups_outlined),
                          label: const Text('Groupes'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final String label;
  final Color color;

  const _LegendDot({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
