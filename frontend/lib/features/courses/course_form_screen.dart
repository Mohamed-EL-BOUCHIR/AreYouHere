import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/validators.dart';
import '../../models/course.dart';
import '../../models/profile.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/admin_service.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/user_picker_dialog.dart';

class CourseFormScreen extends StatefulWidget {
  final Course? course;

  const CourseFormScreen({super.key, this.course});

  @override
  State<CourseFormScreen> createState() => _CourseFormScreenState();
}

class _CourseFormScreenState extends State<CourseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  bool _isActive = true;
  int? _professorId;
  String? _professorName;
  int? _academicGroupId;
  List<AcademicGroup> _groups = const [];
  bool _loadingGroups = true;
  bool _saving = false;

  bool get _isAdmin => context.read<AuthProvider>().user?.role == Role.admin;
  bool get _isEdit => widget.course != null;

  @override
  void initState() {
    super.initState();
    final course = widget.course;
    _codeController = TextEditingController(text: course?.code ?? '');
    _nameController = TextEditingController(text: course?.name ?? '');
    _descriptionController =
        TextEditingController(text: course?.description ?? '');
    _isActive = course?.isActive ?? true;
    _professorId = course?.professorId;
    _professorName = course?.professorName;
    _academicGroupId = course?.academicGroupId;
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    if (!_isAdmin) {
      setState(() => _loadingGroups = false);
      return;
    }
    try {
      final groups = await context.read<AdminService>().listGroups();
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _loadingGroups = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingGroups = false);
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _chooseProfessor() async {
    final professor = await showDialog<AdminUser>(
      context: context,
      builder: (_) => const UserPickerDialog(
        role: Role.professor,
        title: 'Assigner un professeur',
      ),
    );
    if (professor == null || !mounted) return;
    setState(() {
      _professorId = professor.professor?.id;
      _professorName = professor.fullName;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final service = context.read<CourseService>();
    final description = _descriptionController.text.trim();
    try {
      if (_isEdit) {
        final course = widget.course!;
        await service.updateCourse(
          course.id,
          code: _codeController.text.trim(),
          name: _nameController.text.trim(),
          description: description,
          credits: 0,
          isActive: _isActive,
          academicGroupId: _academicGroupId,
          updateAcademicGroup: true,
        );
        if (_professorId != course.professorId) {
          await service.assignProfessor(course.id, _professorId);
        }
      } else {
        await service.createCourse(
          code: _codeController.text.trim(),
          name: _nameController.text.trim(),
          description: description,
          credits: 0,
          isActive: _isActive,
          professorId: _professorId,
          academicGroupId: _academicGroupId,
        );
      }
      if (mounted) {
        showAppMessage(
          context,
          _isEdit ? 'Module mis à jour.' : 'Module créé.',
        );
        context.pop(true);
      }
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Accès refusé')),
        body: const AppEmptyView(
          icon: Icons.lock_outline,
          title: 'Réservé à l’administrateur',
          subtitle:
              'Seul l’administrateur peut créer ou modifier les modules.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Modifier le module' : 'Nouveau module'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 148),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: Column(
                  children: [
                    TextFormField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Code du module',
                        hintText: 'INF301',
                      ),
                      validator: (value) =>
                          Validators.minLength(value, 2, field: 'Le code'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nom du module',
                      ),
                      validator: (value) =>
                          Validators.minLength(value, 2, field: 'Le nom'),
                    ),
                    const SizedBox(height: 14),
                    if (_loadingGroups)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: LinearProgressIndicator(),
                      )
                    else
                      DropdownButtonFormField<int?>(
                        initialValue: _groups.any((g) => g.id == _academicGroupId)
                            ? _academicGroupId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Filière (unique par module)',
                          prefixIcon: Icon(Icons.groups_outlined),
                        ),
                        items: [
                          ..._groups.map(
                            (group) => DropdownMenuItem<int?>(
                              value: group.id,
                              child: Text(group.name),
                            ),
                          ),
                        ],
                        validator: (value) => value == null
                            ? 'Veuillez sélectionner une filière.'
                            : null,
                        onChanged: (value) =>
                            setState(() => _academicGroupId = value),
                      ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 3,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        labelText: 'Description (optionnelle)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Module actif'),
                      value: _isActive,
                      onChanged: (value) => setState(() => _isActive = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Professeur assigné',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.co_present_outlined),
                      title: Text(
                        _professorId == null
                            ? 'Non assigné'
                            : (_professorName ?? 'Professeur #$_professorId'),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: _saving ? null : _chooseProfessor,
                            child: const Text('Choisir'),
                          ),
                          if (_professorId != null)
                            IconButton(
                              tooltip: 'Retirer',
                              onPressed: _saving
                                  ? null
                                  : () => setState(() {
                                        _professorId = null;
                                        _professorName = null;
                                      }),
                              icon: const Icon(Icons.close),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isEdit ? 'Enregistrer' : 'Créer le module'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
