import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/attendance.dart';
import '../../models/course.dart';
import '../../models/justification.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/attendance_service.dart';
import '../../services/course_service.dart';
import '../../services/justification_service.dart';
import '../../widgets/async_view.dart';

enum _AttendanceFilter { all, present, absent }

class StudentAttendanceScreen extends StatefulWidget {
  const StudentAttendanceScreen({super.key});

  @override
  State<StudentAttendanceScreen> createState() => _StudentAttendanceScreenState();
}

class _StudentAttendanceScreenState extends State<StudentAttendanceScreen>
    with AutoRefreshMixin {
  final List<AttendanceRecord> _items = [];
  final Map<int, Justification> _justificationsByRecord = {};

  @override
  void onDataSync() => _load(reset: true);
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
        _initialLoading = _items.isEmpty;
        _error = null;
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
      };
      if (reset) {
        try {
          final justPage = await context
              .read<JustificationService>()
              .listMine(page: 1, size: 100);
          _justificationsByRecord
            ..clear()
            ..addEntries(
              justPage.items.map((j) => MapEntry(j.attendanceRecordId, j)),
            );
        } catch (_) {}
      }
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
    }
  }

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
                      labelText: 'Filtrer par module',
                      prefixIcon: Icon(Icons.filter_list),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Tous les modules'),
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
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            child: _buildList(scheme, isDark),
          ),
        ),
      ],
    );
  }

  Widget _buildList(ColorScheme scheme, bool isDark) {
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
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 116),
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
        final isPresent = record.status == AttendanceStatus.present;
        final canClaim = !isPresent;
        final badgeBg = isPresent
            ? (isDark ? const Color(0x2422C55E) : const Color(0xFFF0FDF4))
            : (isDark ? const Color(0x24EF4444) : const Color(0xFFFEF2F2));
        final badgeFg = isPresent
            ? (isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534))
            : (isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B));

        return Card(
          key: ValueKey('att_${record.id}_${isDark ? 'd' : 'l'}'),
          margin: const EdgeInsets.only(bottom: 10),
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        record.courseName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.15,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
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
                const SizedBox(height: 3),
                Text(
                  '${record.courseCode} · ${Formatters.date(record.sessionDate)}',
                  style: TextStyle(
                    fontSize: 12.2,
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (record.note != null && record.note!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Note : ${record.note}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (canClaim) ...[
                  const SizedBox(height: 10),
                  () {
                    final existing = _justificationsByRecord[record.id];
                    if (existing != null) {
                      final jStatus = existing.status;
                      final jBg = jStatus == JustificationStatus.approved
                          ? (isDark
                              ? const Color(0x2422C55E)
                              : const Color(0xFFF0FDF4))
                          : jStatus == JustificationStatus.pending
                              ? (isDark
                                  ? const Color(0x24F97316)
                                  : const Color(0xFFFFF7ED))
                              : (isDark
                                  ? const Color(0x24EF4444)
                                  : const Color(0xFFFEF2F2));
                      final jFg = jStatus == JustificationStatus.approved
                          ? (isDark
                              ? const Color(0xFF86EFAC)
                              : const Color(0xFF166534))
                          : jStatus == JustificationStatus.pending
                              ? (isDark
                                  ? const Color(0xFFFDBA74)
                                  : const Color(0xFF9A3412))
                              : (isDark
                                  ? const Color(0xFFFCA5A5)
                                  : const Color(0xFF991B1B));
                      return Material(
                        color: jBg,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () async {
                            await context
                                .push('/student/complaints/${existing.id}');
                            if (mounted) _load(reset: true);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Réclamation · ${justificationStatusLabel(jStatus)}',
                                  style: TextStyle(
                                    fontSize: 12.6,
                                    fontWeight: FontWeight.w600,
                                    color: jFg,
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 17,
                                  color: jFg,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    return SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () async {
                          final changed = await context.push<bool>(
                            '/student/complaints/new',
                            extra: record,
                          );
                          if (changed == true) _load(reset: true);
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text(
                          'Réclamer',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    );
                  }(),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
