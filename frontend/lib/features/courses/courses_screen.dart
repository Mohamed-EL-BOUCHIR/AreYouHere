import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../models/course.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';

class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key});

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> with AutoRefreshMixin {
  late Future<List<Course>> _future;
  final _searchController = TextEditingController();
  bool? _activeFilter;

  bool get _isAdmin => context.read<AuthProvider>().user?.role == Role.admin;
  bool get _isProfessor =>
      context.read<AuthProvider>().user?.role == Role.professor;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void onDataSync() => _refresh();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Course>> _load() async {
    final service = context.read<CourseService>();
    if (_isAdmin) {
      return fetchAllPages(
        (page) => service.listCourses(
          search: _searchController.text.trim().isEmpty
              ? null
              : _searchController.text.trim(),
          isActive: _activeFilter,
          page: page,
          size: 100,
        ),
      );
    }
    return service.myCourses();
  }

  void _refresh() => setState(() {
        _future = _load();
      });

  String get _detailPath {
    final prefix =
        _isAdmin ? '/admin' : (_isProfessor ? '/professor' : '/student');
    return '$prefix/courses';
  }

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AuthProvider>().user?.role;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        if (role == Role.admin)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _refresh(),
                  decoration: InputDecoration(
                    hintText: 'Rechercher un module…',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      onPressed: _refresh,
                      icon: const Icon(Icons.arrow_forward),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: const Text('Tous'),
                              selected: _activeFilter == null,
                              onSelected: (_) {
                                setState(() => _activeFilter = null);
                                _refresh();
                              },
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('Actifs'),
                              selected: _activeFilter == true,
                              onSelected: (_) {
                                setState(() => _activeFilter = true);
                                _refresh();
                              },
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('Inactifs'),
                              selected: _activeFilter == false,
                              onSelected: (_) {
                                setState(() => _activeFilter = false);
                                _refresh();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () async {
                        final changed =
                            await context.push<bool>('$_detailPath/new');
                        if (changed == true && mounted) _refresh();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Nouveau module'),
                    ),
                  ],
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
            child: AsyncView<List<Course>>(
              future: _future,
              onRetry: _refresh,
              loadingLabel: 'Chargement des modules…',
              builder: (context, courses) {
                if (courses.isEmpty) {
                  return ListView(
                    children: const [
                      SizedBox(
                        height: 360,
                        child: AppEmptyView(
                          icon: Icons.menu_book_outlined,
                          title: 'Aucun module',
                          subtitle:
                              'Aucun module n’est assigné pour le moment.',
                        ),
                      ),
                    ],
                  );
                }
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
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
                            for (var i = 0; i < courses.length; i++) ...[
                              () {
                                final course = courses[i];
                                final details = <String>[
                                  course.code,
                                  if (course.academicGroupName != null)
                                    course.academicGroupName!,
                                  if (course.professorName != null &&
                                      role == Role.admin)
                                    'Prof. ${course.professorName}',
                                ];
                                return Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () async {
                                      final changed = await context.push<bool>(
                                        '$_detailPath/${course.id}',
                                      );
                                      if (changed == true && mounted) {
                                        _refresh();
                                      }
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 15,
                                        vertical: 14,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  course.name,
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
                                                  details.join(' · '),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12.2,
                                                    color:
                                                        scheme.onSurfaceVariant,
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
                                              color: course.isActive
                                                  ? scheme.surfaceContainer
                                                  : scheme
                                                      .surfaceContainerHighest,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              course.isActive
                                                  ? 'Actif'
                                                  : 'Inactif',
                                              style: TextStyle(
                                                fontSize: 11.2,
                                                fontWeight: FontWeight.w500,
                                                color: course.isActive
                                                    ? scheme.onSurface
                                                    : scheme.onSurfaceVariant,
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
                              if (i < courses.length - 1)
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
}
