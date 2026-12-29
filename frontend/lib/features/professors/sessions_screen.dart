import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/attendance.dart';
import '../../models/course.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/attendance_service.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen>
    with AutoRefreshMixin {
  late Future<List<AttendanceSession>> _future;

  @override
  void onDataSync() => _refresh();
  late Future<List<Course>> _coursesFuture;
  SessionStatus? _statusFilter;
  int? _courseFilter;

  @override
  void initState() {
    super.initState();
    _coursesFuture = context.read<CourseService>().myCourses();
    _future = _load();
  }

  Future<List<AttendanceSession>> _load() {
    final service = context.read<AttendanceService>();
    return fetchAllPages(
      (page) => service.listSessions(
        courseId: _courseFilter,
        status: _statusFilter,
        page: page,
        size: 100,
      ),
    );
  }

  void _refresh() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            children: [
              FutureBuilder<List<Course>>(
                future: _coursesFuture,
                builder: (context, snapshot) {
                  final courses = snapshot.data ?? const [];
                  return DropdownButtonFormField<int?>(
                    initialValue: _courseFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Filtrer par module',
                      prefixIcon: Icon(Icons.menu_book_outlined),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Tous les modules'),
                      ),
                      ...courses.map(
                        (course) => DropdownMenuItem<int?>(
                          value: course.id,
                          child: Text(course.name),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _courseFilter = value);
                      _refresh();
                    },
                  );
                },
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _statusChip('Toutes', null),
                    _statusChip('Clôturées', SessionStatus.closed),
                    _statusChip('En cours', SessionStatus.active),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              _refresh();
              await _future;
            },
            child: AsyncView<List<AttendanceSession>>(
              future: _future,
              onRetry: _refresh,
              loadingLabel: 'Chargement des séances…',
              builder: (context, rawSessions) {
                final sessions = rawSessions
                    .where((s) => s.status != SessionStatus.cancelled)
                    .toList();
                if (sessions.isEmpty) {
                  return ListView(
                    children: const [
                      SizedBox(
                        height: 320,
                        child: AppEmptyView(
                          icon: Icons.event_busy_outlined,
                          title: 'Aucune séance enregistrée',
                        ),
                      ),
                    ],
                  );
                }
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 116),
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < sessions.length; i++) ...[
                              () {
                                final session = sessions[i];
                                final isClosed =
                                    session.status == SessionStatus.closed;
                                final isActive =
                                    session.status == SessionStatus.active;
                                final badgeBg = isClosed
                                    ? (isDark
                                        ? const Color(0x2422C55E)
                                        : const Color(0xFFF0FDF4))
                                    : isActive
                                        ? (isDark
                                            ? const Color(0x24F97316)
                                            : const Color(0xFFFFF7ED))
                                        : scheme.surfaceContainer;
                                final badgeFg = isClosed
                                    ? (isDark
                                        ? const Color(0xFF86EFAC)
                                        : const Color(0xFF166534))
                                    : isActive
                                        ? (isDark
                                            ? const Color(0xFFFDBA74)
                                            : const Color(0xFF9A3412))
                                        : scheme.onSurfaceVariant;
                                return Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () async {
                                      await context.push<bool>(
                                        '/professor/sessions/${session.id}',
                                      );
                                      if (mounted) _refresh();
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 15,
                                        vertical: 13,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  session.courseName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w600,
                                                    letterSpacing: -0.15,
                                                    color: scheme.onSurface,
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  '${Formatters.date(session.sessionDate)} · '
                                                  '${Formatters.time(session.startTime)}',
                                                  style: TextStyle(
                                                    fontSize: 12.2,
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                    fontFeatures: const [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: badgeBg,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              sessionStatusLabel(
                                                session.status,
                                              ),
                                              style: TextStyle(
                                                fontSize: 11.2,
                                                fontWeight: FontWeight.w500,
                                                color: badgeFg,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            size: 18,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }(),
                              if (i < sessions.length - 1)
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: scheme.outlineVariant,
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusChip(String label, SessionStatus? status) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _statusFilter == status,
        onSelected: (_) {
          setState(() => _statusFilter = status);
          _refresh();
        },
      ),
    );
  }
}
