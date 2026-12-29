import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../models/course.dart';
import '../../models/profile.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class _CourseDetailBundle {
  final Course course;
  final List<StudentProfile> students;

  const _CourseDetailBundle({
    required this.course,
    required this.students,
  });
}

class CourseDetailScreen extends StatefulWidget {
  final int courseId;

  const CourseDetailScreen({super.key, required this.courseId});

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen>
    with AutoRefreshMixin {
  late Future<_CourseDetailBundle> _future;

  Role? get _role => context.read<AuthProvider>().user?.role;
  bool get _isAdmin => _role == Role.admin;
  bool get _isProfessor => _role == Role.professor;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void onDataSync() => _refresh();

  Future<_CourseDetailBundle> _load() async {
    final role = _role;
    final service = context.read<CourseService>();
    final course = await service.getCourse(widget.courseId);
    if (role == null || role == Role.student) {
      return _CourseDetailBundle(
        course: course,
        students: const [],
      );
    }
    final students = await fetchAllPages(
      (page) => service.courseStudents(widget.courseId, page: page, size: 100),
    );
    return _CourseDetailBundle(
      course: course,
      students: students,
    );
  }

  void _refresh() => setState(() {
        _future = _load();
      });

  Future<void> _delete() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le module',
      message: 'Cette action est irréversible. Continuer ?',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<CourseService>().deleteCourse(widget.courseId);
      if (mounted) {
        showAppMessage(context, 'Module supprimé.');
        context.pop(true);
      }
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Détails du module'),
        actions: [
          if (_isAdmin) ...[
            IconButton(
              tooltip: 'Modifier',
              onPressed: () async {
                final current = await _future;
                if (!context.mounted) return;
                final changed = await context.push<bool>(
                  '/admin/courses/${widget.courseId}/edit',
                  extra: current.course,
                );
                if (changed == true && mounted) _refresh();
              },
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Supprimer',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _refresh();
          await _future;
        },
        child: AsyncView<_CourseDetailBundle>(
          future: _future,
          onRetry: _refresh,
          loadingLabel: 'Chargement du module…',
          builder: (context, bundle) {
            final course = bundle.course;
            final filiereLabel = course.academicGroupName ??
                (bundle.students.isNotEmpty
                    ? bundle.students.first.academicGroup?.name
                    : null) ??
                'Non assignée';
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 156),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              course.code,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          StatusBadge(
                            label: course.isActive ? 'Actif' : 'Inactif',
                            color: course.isActive
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFF757575),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        course.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (course.description != null &&
                          course.description!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(course.description!),
                      ],
                      const Divider(height: 24),
                      InfoRow(
                        label: 'Filière',
                        value: filiereLabel,
                      ),
                      InfoRow(
                        label: 'Professeur',
                        value: course.professorName ?? 'Non assigné',
                      ),
                    ],
                  ),
                ),
                if (_isProfessor || _isAdmin) ...[
                  SectionHeader(
                    title: 'Étudiants de la filière (${bundle.students.length})',
                  ),
                  if (bundle.students.isEmpty)
                    const AppCard(
                      child: AppEmptyView(
                        icon: Icons.group_off_outlined,
                        title: 'Aucun étudiant dans cette filière',
                      ),
                    )
                  else
                    ...bundle.students.map(
                      (student) => Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text(
                              student.studentNumber.isEmpty
                                  ? '?'
                                  : student.studentNumber.substring(
                                      0,
                                      student.studentNumber.length > 2
                                          ? 2
                                          : student.studentNumber.length,
                                    ),
                            ),
                          ),
                          title: Text(
                            student.user?.fullName ?? 'Étudiant',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${student.studentNumber}'
                            '${student.academicGroup != null ? ' • ${student.academicGroup!.name}' : ''}',
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
