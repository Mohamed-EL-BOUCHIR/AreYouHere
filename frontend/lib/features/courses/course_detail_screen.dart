import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../models/course.dart';
import '../../models/profile.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/user_picker_dialog.dart';

class _CourseDetailBundle {
  final Course course;
  final List<StudentProfile> students;
  final Set<int> enrolledStudentIds;

  const _CourseDetailBundle({
    required this.course,
    required this.students,
    required this.enrolledStudentIds,
  });
}

class CourseDetailScreen extends StatefulWidget {
  final int courseId;

  const CourseDetailScreen({super.key, required this.courseId});

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  late Future<_CourseDetailBundle> _future;

  Role? get _role => context.read<AuthProvider>().user?.role;
  bool get _isAdmin => _role == Role.admin;
  bool get _isProfessor => _role == Role.professor;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_CourseDetailBundle> _load() async {
    final role = _role;
    final service = context.read<CourseService>();
    final course = await service.getCourse(widget.courseId);
    if (role == null || role == Role.student) {
      return _CourseDetailBundle(
        course: course,
        students: const [],
        enrolledStudentIds: const {},
      );
    }
    final students = await fetchAllPages(
      (page) => service.courseStudents(widget.courseId, page: page, size: 100),
    );
    var enrolledIds = students.map((s) => s.id).toSet();
    if (role == Role.admin) {
      final enrollments = await fetchAllPages(
        (page) => service.courseEnrollments(widget.courseId, page: page, size: 100),
      );
      enrolledIds = enrollments.map((e) => e.studentId).toSet();
    }
    return _CourseDetailBundle(
      course: course,
      students: students,
      enrolledStudentIds: enrolledIds,
    );
  }

  void _refresh() => setState(() => _future = _load());

  Future<void> _delete() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le cours',
      message: 'Cette action est irréversible. Continuer ?',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<CourseService>().deleteCourse(widget.courseId);
      if (mounted) {
        showAppMessage(context, 'Cours supprimé.');
        context.pop(true);
      }
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _enrollStudent() async {
    final bundle = await _future;
    if (!mounted) return;
    final student = await showDialog<AdminUser>(
      context: context,
      builder: (_) => UserPickerDialog(
        role: Role.student,
        title: 'Inscrire un étudiant',
        excludedProfileIds: bundle.enrolledStudentIds,
      ),
    );
    if (student == null || !mounted || student.student == null) return;
    try {
      await context
          .read<CourseService>()
          .addEnrollment(widget.courseId, student.student!.id);
      if (mounted) {
        showAppMessage(context, 'Étudiant inscrit au cours.');
        _refresh();
      }
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _removeEnrollment(StudentProfile student) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Retirer l’étudiant',
      message: 'Retirer ${student.user?.fullName ?? student.studentNumber} de ce cours ?',
      confirmLabel: 'Retirer',
    );
    if (!confirmed || !mounted) return;
    try {
      await context
          .read<CourseService>()
          .removeEnrollment(widget.courseId, student.id);
      if (mounted) {
        showAppMessage(context, 'Inscription supprimée.');
        _refresh();
      }
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefix = _isAdmin ? '/admin' : (_isProfessor ? '/professor' : '/student');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Détails du cours'),
        actions: [
          if (_isProfessor || _isAdmin)
            IconButton(
              tooltip: 'Modifier',
              onPressed: () async {
                final current = await _future;
                if (!context.mounted) return;
                final changed = await context.push<bool>(
                  '$prefix/courses/${widget.courseId}/edit',
                  extra: current.course,
                );
                if (changed == true) _refresh();
              },
              icon: const Icon(Icons.edit_outlined),
            ),
          if (_isAdmin)
            IconButton(
              tooltip: 'Supprimer',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: AsyncView<_CourseDetailBundle>(
          future: _future,
          onRetry: _refresh,
          loadingLabel: 'Chargement du cours…',
          builder: (context, bundle) {
            final course = bundle.course;
            return ListView(
              padding: const EdgeInsets.all(16),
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
                      InfoRow(label: 'Crédits', value: '${course.credits}'),
                      InfoRow(
                        label: 'Professeur',
                        value: course.professorName ?? 'Non assigné',
                      ),
                    ],
                  ),
                ),
                if (_isProfessor || _isAdmin) ...[
                  SectionHeader(
                    title: 'Étudiants inscrits (${bundle.students.length})',
                    action: _isAdmin
                        ? TextButton.icon(
                            onPressed: _enrollStudent,
                            icon: const Icon(Icons.person_add_alt),
                            label: const Text('Inscrire'),
                          )
                        : null,
                  ),
                  if (bundle.students.isEmpty)
                    const AppCard(
                      child: AppEmptyView(
                        icon: Icons.group_off_outlined,
                        title: 'Aucun étudiant inscrit',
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
                          trailing: _isAdmin
                              ? IconButton(
                                  tooltip: 'Retirer du cours',
                                  onPressed: () => _removeEnrollment(student),
                                  icon: const Icon(Icons.person_remove_outlined),
                                )
                              : null,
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
