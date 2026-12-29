import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../models/dashboard_stats.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/admin_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/dashboard_candy.dart';

class _AdminPalette {
  final Color bg;
  final Color surface;
  final Color ink;
  final Color text;
  final Color textMuted;
  final Color textSubtle;
  final Color border;
  final Color barTrack;
  final Color barOk;
  final Color barErr;

  const _AdminPalette({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.text,
    required this.textMuted,
    required this.textSubtle,
    required this.border,
    required this.barTrack,
    required this.barOk,
    required this.barErr,
  });

  factory _AdminPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const _AdminPalette(
        bg: Color(0xFF09090B),
        surface: Color(0xFF111114),
        ink: Color(0xFFF4F4F5),
        text: Color(0xFFFAFAFA),
        textMuted: Color(0xFFA1A1AA),
        textSubtle: Color(0xFF71717A),
        border: Color(0xFF27272A),
        barTrack: Color(0xFF27272A),
        barOk: Color(0xFFF4F4F5),
        barErr: Color(0xFFF87171),
      );
    }
    return const _AdminPalette(
      bg: Color(0xFFFAFAFA),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF0E1525),
      text: Color(0xFF0E1525),
      textMuted: Color(0xFF64748B),
      textSubtle: Color(0xFF94A3B8),
      border: Color(0xFFE4E4E7),
      barTrack: Color(0xFFECECEF),
      barOk: Color(0xFF0E1525),
      barErr: Color(0xFFB91C1C),
    );
  }
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with AutoRefreshMixin {
  late Future<DashboardStats> _future;

  @override
  void onDataSync() => _refresh();

  @override
  void initState() {
    super.initState();
    _future = context.read<AdminService>().dashboard();
  }

  void _refresh() {
    setState(() {
      _future = context.read<AdminService>().dashboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _AdminPalette.of(context);
    return ColoredBox(
      color: p.bg,
      child: RefreshIndicator(
        color: p.ink,
        onRefresh: () async {
          _refresh();
          await _future;
        },
        child: AsyncView<DashboardStats>(
          future: _future,
          onRetry: _refresh,
          loadingLabel: 'Chargement des statistiques…',
          builder: (context, stats) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 116),
              children: [
                // Animated attendance ring hero card
                AttendanceRingCard(
                  rate: stats.attendanceRate,
                  title: 'Taux de présence global',
                  subtitle:
                      '${stats.present} présent(s) · ${stats.absent} absent(s) sur ${stats.totalAttendanceRecords} enregistrement(s).',
                  surface: p.surface,
                  border: p.border,
                  ink: p.ink,
                  track: p.barTrack,
                  text: p.text,
                  muted: p.textMuted,
                ),
                const SizedBox(height: 10),
                // Strictly equal-size 2x3 KPI grid
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _KpiCard(
                          palette: p,
                          label: 'Étudiants',
                          value: '${stats.totalStudents}',
                          meta: 'Inscrits',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiCard(
                          palette: p,
                          label: 'Professeurs',
                          value: '${stats.totalProfessors}',
                          meta: 'Actifs',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _KpiCard(
                          palette: p,
                          label: 'Modules',
                          value: '${stats.totalCourses}',
                          meta: 'Assignés',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiCard(
                          palette: p,
                          label: 'Séances',
                          value: '${stats.totalSessions}',
                          meta: 'Enregistrées',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _KpiCard(
                          palette: p,
                          label: 'Présences',
                          value: '${stats.totalAttendanceRecords}',
                          meta: '${stats.present} présent(s)',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiCard(
                          palette: p,
                          label: 'Absences',
                          value: '${stats.totalAbsences}',
                          meta: '${stats.absent} absent(s)',
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                _SectionHead(palette: p, title: 'Taux globaux'),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _RateRow(
                        palette: p,
                        label: 'Taux de présence',
                        value: Formatters.percent(stats.attendanceRate),
                        fraction: Formatters.fraction(stats.attendanceRate),
                        fillColor: p.barOk,
                      ),
                      const SizedBox(height: 14),
                      _RateRow(
                        palette: p,
                        label: 'Taux d’absence',
                        value: Formatters.percent(stats.absenceRate),
                        fraction: Formatters.fraction(stats.absenceRate),
                        fillColor: p.barErr,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                _SectionHead(palette: p, title: 'Accès rapides'),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.go('/admin/accounts'),
                        child: const Text('Comptes'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.go('/admin/courses'),
                        child: const Text('Modules'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.go('/admin/groups'),
                        child: const Text('Filières'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final _AdminPalette palette;
  final String label;
  final String value;
  final String meta;

  const _KpiCard({
    required this.palette,
    required this.label,
    required this.value,
    required this.meta,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 112),
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: FontWeight.w500,
              color: palette.textMuted,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.9,
                height: 1.05,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: palette.text,
              ),
            ),
          ),
          Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.8,
              color: palette.textSubtle,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHead extends StatelessWidget {
  final _AdminPalette palette;
  final String title;

  const _SectionHead({required this.palette, required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12.8,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
          color: palette.textMuted,
        ),
      ),
    );
  }
}

class _RateRow extends StatelessWidget {
  final _AdminPalette palette;
  final String label;
  final String value;
  final double fraction;
  final Color fillColor;

  const _RateRow({
    required this.palette,
    required this.label,
    required this.value,
    required this.fraction,
    required this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13.2,
                fontWeight: FontWeight.w500,
                color: palette.text,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 13.6,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: palette.text,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 4,
            color: palette.barTrack,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction.clamp(0.0, 1.0),
              child: Container(color: fillColor),
            ),
          ),
        ),
      ],
    );
  }
}
