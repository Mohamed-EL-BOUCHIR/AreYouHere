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
import '../../widgets/common_widgets.dart';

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

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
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
            onRefresh: () async => _refresh(),
            child: AsyncView<List<AttendanceSession>>(
              future: _future,
              onRetry: _refresh,
              loadingLabel: 'Chargement des séances…',
              builder: (context, sessions) {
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
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 156),
                  itemCount: sessions.length,
                  itemBuilder: (context, index) {
                    final session = sessions[index];
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.event_outlined,
                          color: sessionStatusColor(session.status),
                        ),
                        title: Text(
                          session.courseName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              '${Formatters.date(session.sessionDate)} · '
                              '${Formatters.time(session.startTime)}',
                            ),
                            const SizedBox(height: 6),
                            StatusBadge(
                              label: sessionStatusLabel(session.status),
                              color: sessionStatusColor(session.status),
                            ),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await context.push<bool>(
                            '/professor/sessions/${session.id}',
                          );
                          if (mounted) _refresh();
                        },
                      ),
                    );
                  },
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
