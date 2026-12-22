import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/attendance.dart';
import '../../models/course.dart';
import '../../services/attendance_service.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  late Future<List<AttendanceSession>> _future;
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
              Row(
                children: [
                  Expanded(
                    child: FutureBuilder<List<Course>>(
                      future: _coursesFuture,
                      builder: (context, snapshot) {
                        final courses = snapshot.data ?? const [];
                        return DropdownButtonFormField<int?>(
                          initialValue: _courseFilter,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Cours',
                            prefixIcon: Icon(Icons.menu_book_outlined),
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Tous les cours'),
                            ),
                            ...courses.map(
                              (course) => DropdownMenuItem<int?>(
                                value: course.id,
                                child: Text('${course.code} • ${course.name}'),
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
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () async {
                      final changed = await context.push<bool>(
                        '/professor/sessions/new',
                      );
                      if (changed == true) _refresh();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Séance'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _statusChip('Toutes', null),
                    _statusChip('Planifiées', SessionStatus.scheduled),
                    _statusChip('En cours', SessionStatus.active),
                    _statusChip('Clôturées', SessionStatus.closed),
                    _statusChip('Annulées', SessionStatus.cancelled),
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
                        height: 340,
                        child: AppEmptyView(
                          icon: Icons.event_busy_outlined,
                          title: 'Aucune séance',
                        ),
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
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
                          '${session.courseCode} • ${session.courseName}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              '${Formatters.date(session.sessionDate)} • '
                              '${Formatters.time(session.startTime)}'
                              '${session.endTime != null ? ' - ${Formatters.time(session.endTime)}' : ''}',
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
