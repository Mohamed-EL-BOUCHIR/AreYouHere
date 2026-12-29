import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../models/attendance.dart';
import '../../models/justification.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/attendance_service.dart';
import '../../services/justification_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/dashboard_candy.dart';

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

class _StudentPalette {
  final Color bg;
  final Color surface;
  final Color ink;
  final Color text;
  final Color textMuted;
  final Color textSubtle;
  final Color border;
  final Color barTrack;
  final Color barWarn;
  final Color okText;
  final Color okBg;
  final Color errText;
  final Color errBg;

  const _StudentPalette({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.text,
    required this.textMuted,
    required this.textSubtle,
    required this.border,
    required this.barTrack,
    required this.barWarn,
    required this.okText,
    required this.okBg,
    required this.errText,
    required this.errBg,
  });

  factory _StudentPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const _StudentPalette(
        bg: Color(0xFF09090B),
        surface: Color(0xFF111114),
        ink: Color(0xFFF4F4F5),
        text: Color(0xFFFAFAFA),
        textMuted: Color(0xFFA1A1AA),
        textSubtle: Color(0xFF71717A),
        border: Color(0xFF27272A),
        barTrack: Color(0xFF27272A),
        barWarn: Color(0xFFFBBF24),
        okText: Color(0xFF86EFAC),
        okBg: Color(0x2422C55E),
        errText: Color(0xFFFCA5A5),
        errBg: Color(0x24EF4444),
      );
    }
    return const _StudentPalette(
      bg: Color(0xFFFAFAFA),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF0E1525),
      text: Color(0xFF0E1525),
      textMuted: Color(0xFF64748B),
      textSubtle: Color(0xFF94A3B8),
      border: Color(0xFFE4E4E7),
      barTrack: Color(0xFFECECEF),
      barWarn: Color(0xFFB45309),
      okText: Color(0xFF166534),
      okBg: Color(0xFFF0FDF4),
      errText: Color(0xFF991B1B),
      errBg: Color(0xFFFEF2F2),
    );
  }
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

  void _refresh() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    final p = _StudentPalette.of(context);
    return ColoredBox(
      color: p.bg,
      child: RefreshIndicator(
        color: p.ink,
        onRefresh: () async {
          _refresh();
          await _future;
        },
        child: AsyncView<_StudentHomeData>(
          future: _future,
          onRetry: _refresh,
          loadingLabel: 'Chargement du tableau de bord…',
          builder: (context, data) {
            final overall = data.report.overall;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 116),
              children: [
                // Animated attendance ring hero card
                AttendanceRingCard(
                  rate: overall.attendanceRate,
                  title: 'Taux de présence',
                  subtitle:
                      '${overall.present} présent(s) sur ${overall.totalRecords} séance(s) ce semestre.',
                  surface: p.surface,
                  border: p.border,
                  ink: p.ink,
                  track: p.barTrack,
                  text: p.text,
                  muted: p.textMuted,
                ),
                const SizedBox(height: 10),
                // Strictly equal-size 2x2 KPI grid
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _KpiCard(
                          palette: p,
                          label: 'Taux de présence',
                          value: Formatters.percent(overall.attendanceRate),
                          meta: '${overall.present} présent(s)',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiCard(
                          palette: p,
                          label: 'Absences',
                          value: '${overall.absent}',
                          meta: 'Non justifiées / total',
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
                          label: 'Enregistrements',
                          value: '${overall.totalRecords}',
                          meta: 'Ce semestre',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiCard(
                          palette: p,
                          label: 'Réclamations',
                          value: '${data.pendingJustifications}',
                          meta: 'En attente',
                        ),
                      ),
                    ],
                  ),
                ),

                if (data.report.perCourse.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _SectionHead(
                    palette: p,
                    title: 'Présence par module',
                  ),
                  _GroupedCard(
                    palette: p,
                    children: [
                      for (final course in data.report.perCourse)
                        _ModuleStatRow(
                          palette: p,
                          code: course.courseCode,
                          name: course.courseName,
                          rate: course.stats.attendanceRate,
                          total: course.stats.totalRecords,
                          absent: course.stats.absent,
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 24),
                _SectionHead(
                  palette: p,
                  title: 'Dernières présences',
                  actionLabel: 'Tout voir',
                  onAction: () => context.go('/student/attendance'),
                ),
                if (data.recent.isEmpty)
                  _GroupedCard(
                    palette: p,
                    children: const [
                      Padding(
                        padding: EdgeInsets.all(20),
                        child: AppEmptyView(
                          icon: Icons.fact_check_outlined,
                          title: 'Aucun enregistrement de présence',
                        ),
                      ),
                    ],
                  )
                else
                  _GroupedCard(
                    palette: p,
                    children: [
                      for (final record in data.recent)
                        _AttendanceRow(palette: p, record: record),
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
  final _StudentPalette palette;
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
  final _StudentPalette palette;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHead({
    required this.palette,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12.8,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              color: palette.textMuted,
            ),
          ),
          if (actionLabel != null && onAction != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: palette.text,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  final _StudentPalette palette;
  final List<Widget> children;

  const _GroupedCard({
    required this.palette,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i < children.length - 1)
                Divider(height: 1, thickness: 1, color: palette.border),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModuleStatRow extends StatelessWidget {
  final _StudentPalette palette;
  final String code;
  final String name;
  final double rate;
  final int total;
  final int absent;

  const _ModuleStatRow({
    required this.palette,
    required this.code,
    required this.name,
    required this.rate,
    required this.total,
    required this.absent,
  });

  @override
  Widget build(BuildContext context) {
    final fillColor = rate >= 75 ? palette.ink : palette.barWarn;
    final fraction = Formatters.fraction(rate).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Text(
                      code,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.2,
                        fontWeight: FontWeight.w500,
                        color: palette.textSubtle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.15,
                          color: palette.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                Formatters.percent(rate),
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
                widthFactor: fraction,
                child: Container(color: fillColor),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$total séance(s) · $absent absence(s)',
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

class _AttendanceRow extends StatelessWidget {
  final _StudentPalette palette;
  final AttendanceRecord record;

  const _AttendanceRow({
    required this.palette,
    required this.record,
  });

  @override
  Widget build(BuildContext context) {
    final isPresent = record.status == AttendanceStatus.present;
    final badgeFg = isPresent ? palette.okText : palette.errText;
    final badgeBg = isPresent ? palette.okBg : palette.errBg;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.courseName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.15,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${record.courseCode} · ${Formatters.date(record.sessionDate)}',
                  style: TextStyle(
                    fontSize: 12.2,
                    color: palette.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              isPresent ? 'Présent' : 'Absent',
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w500,
                color: badgeFg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
