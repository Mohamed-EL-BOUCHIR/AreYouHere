import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../models/course.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key});

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  late Future<List<Course>> _future;
  final _searchController = TextEditingController();
  bool? _activeFilter;

  bool get _isAdmin => context.read<AuthProvider>().user?.role == Role.admin;
  bool get _isProfessor => context.read<AuthProvider>().user?.role == Role.professor;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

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

  void _refresh() => setState(() => _future = _load());

  String get _detailPath {
    final prefix = _isAdmin ? '/admin' : (_isProfessor ? '/professor' : '/student');
    return '$prefix/courses';
  }

  @override
  Widget build(BuildContext context) {
    final role = context.read<AuthProvider>().user?.role;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            children: [
              if (_isAdmin) ...[
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _refresh(),
                  decoration: InputDecoration(
                    hintText: 'Rechercher un cours…',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      onPressed: _refresh,
                      icon: const Icon(Icons.arrow_forward),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  if (_isAdmin)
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
                    )
                  else
                    const Spacer(),
                  if (role == Role.professor || role == Role.admin)
                    FilledButton.icon(
                      onPressed: () async {
                        final changed = await context.push<bool>('$_detailPath/new');
                        if (changed == true) _refresh();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Nouveau cours'),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: AsyncView<List<Course>>(
              future: _future,
              onRetry: _refresh,
              loadingLabel: 'Chargement des cours…',
              builder: (context, courses) {
                if (courses.isEmpty) {
                  return ListView(
                    children: const [
                      SizedBox(
                        height: 360,
                        child: AppEmptyView(
                          icon: Icons.menu_book_outlined,
                          title: 'Aucun cours',
                          subtitle: 'Aucun cours n’est disponible pour le moment.',
                        ),
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: courses.length,
                  itemBuilder: (context, index) {
                    final course = courses[index];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            course.code.isEmpty ? '?' : course.code.substring(0, 1),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        title: Text(
                          '${course.code} • ${course.name}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 3),
                            Text(
                              '${course.credits} crédit(s)'
                              '${course.professorName != null ? ' • ${course.professorName}' : ''}',
                            ),
                            const SizedBox(height: 6),
                            StatusBadge(
                              label: course.isActive ? 'Actif' : 'Inactif',
                              color: course.isActive
                                  ? const Color(0xFF2E7D32)
                                  : const Color(0xFF757575),
                            ),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          final changed =
                              await context.push<bool>('$_detailPath/${course.id}');
                          if (changed == true) _refresh();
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
}
