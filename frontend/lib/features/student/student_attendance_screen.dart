import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/attendance.dart';
import '../../models/course.dart';
import '../../services/attendance_service.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

enum _AttendanceFilter { all, present, absent, late }

class StudentAttendanceScreen extends StatefulWidget {
  const StudentAttendanceScreen({super.key});

  @override
  State<StudentAttendanceScreen> createState() => _StudentAttendanceScreenState();
}

class _StudentAttendanceScreenState extends State<StudentAttendanceScreen> {
  final List<AttendanceRecord> _items = [];
  late Future<List<Course>> _coursesFuture;
  _AttendanceFilter _filter = _AttendanceFilter.all;
  int? _courseId;
  bool _initialLoading = true;
  bool _loadingMore = false;
  String? _error;
  int _page = 1;
  int _pages = 0;

  @override
  void initState() {
    super.initState();
    _coursesFuture = context.read<CourseService>().myCourses();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _initialLoading = true;
        _error = null;
        if (_items.isNotEmpty) _items.clear();
      });
    } else {
      if (_loadingMore || _page >= _pages) return;
      setState(() => _loadingMore = true);
    }
    try {
      final service = context.read<AttendanceService>();
      final pageNumber = reset ? 1 : _page + 1;
      final result = switch (_filter) {
        _AttendanceFilter.all => await service.myAttendance(
            courseId: _courseId,
            page: pageNumber,
            size: 20,
          ),
        _AttendanceFilter.present => await service.myPresences(
            courseId: _courseId,
            page: pageNumber,
            size: 20,
          ),
        _AttendanceFilter.absent => await service.myAbsences(
            courseId: _courseId,
            page: pageNumber,
            size: 20,
          ),
        _AttendanceFilter.late => await service.myLates(
            courseId: _courseId,
            page: pageNumber,
            size: 20,
          ),
      };
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(result.items);
        _page = result.page;
        _pages = result.pages;
        _initialLoading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initialLoading = false;
        _loadingMore = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _selectCourse(int? value) async {
    setState(() => _courseId = value);
    await _load(reset: true);
  }

  Future<void> _selectFilter(_AttendanceFilter filter) async {
    if (_filter == filter) return;
    setState(() => _filter = filter);
    await _load(reset: true);
  }

  String _filterLabel(_AttendanceFilter value) {
    switch (value) {
      case _AttendanceFilter.all:
        return 'Toutes';
      case _AttendanceFilter.present:
        return 'Présences';
      case _AttendanceFilter.absent:
        return 'Absences';
      case _AttendanceFilter.late:
        return 'Retards';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FutureBuilder<List<Course>>(
                future: _coursesFuture,
                builder: (context, snapshot) {
                  final courses = snapshot.data ?? const [];
                  return DropdownButtonFormField<int?>(
                    initialValue: _courseId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Filtrer par cours',
                      prefixIcon: Icon(Icons.filter_list),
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
                    onChanged: _selectCourse,
                  );
                },
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _AttendanceFilter.values.map((filter) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_filterLabel(filter)),
                        selected: _filter == filter,
                        onSelected: (_) => _selectFilter(filter),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: _buildList(),
        )),
      ],
    );
  }

  Widget _buildList() {
    if (_initialLoading) {
      return const AppLoading(label: 'Chargement des présences…');
    }
    if (_error != null && _items.isEmpty) {
      return ListView(
        children: [
          SizedBox(
            height: 400,
            child: AppErrorView(
              message: _error!,
              onRetry: () => _load(reset: true),
            ),
          ),
        ],
      );
    }
    if (_items.isEmpty) {
      return ListView(
        children: const [
          SizedBox(
            height: 320,
            child: AppEmptyView(
              icon: Icons.fact_check_outlined,
              title: 'Aucun enregistrement',
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length + (_page < _pages ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _items.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: _loadingMore
                  ? const CircularProgressIndicator()
                  : OutlinedButton(
                      onPressed: () => _load(),
                      child: const Text('Charger plus'),
                    ),
            ),
          );
        }
        final record = _items[index];
        final canClaim = record.status != AttendanceStatus.present;
        return Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${record.courseCode} • ${record.courseName}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    StatusBadge(
                      label: attendanceStatusLabel(record.status),
                      color: attendanceStatusColor(record.status),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 15),
                    const SizedBox(width: 6),
                    Text(Formatters.date(record.sessionDate)),
                  ],
                ),
                if (record.note != null && record.note!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Note : ${record.note}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (canClaim) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () async {
                        final changed = await context.push<bool>(
                          '/student/complaints/new',
                          extra: record,
                        );
                        if (changed == true) _load(reset: true);
                      },
                      icon: const Icon(Icons.description_outlined, size: 18),
                      label: const Text('Réclamer'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
