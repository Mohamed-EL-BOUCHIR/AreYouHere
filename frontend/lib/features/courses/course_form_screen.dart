import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/validators.dart';
import '../../models/course.dart';
import '../../models/profile.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/course_service.dart';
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
  late final TextEditingController _creditsController;
  bool _isActive = true;
  int? _professorId;
  String? _professorName;
  bool _saving = false;

  bool get _isAdmin => context.read<AuthProvider>().user?.role == Role.admin;
  bool get _isEdit => widget.course != null;

  @override
  void initState() {
    super.initState();
    final course = widget.course;
    _codeController = TextEditingController(text: course?.code ?? '');
    _nameController = TextEditingController(text: course?.name ?? '');
    _descriptionController = TextEditingController(text: course?.description ?? '');
    _creditsController = TextEditingController(text: (course?.credits ?? 0).toString());
    _isActive = course?.isActive ?? true;
    _professorId = course?.professorId;
    _professorName = course?.professorName;
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _creditsController.dispose();
    super.dispose();
  }

  Future<void> _chooseProfessor() async {
    final professor = await showDialog<AdminUser>(
      context: context,
      builder: (_) => const UserPickerDialog(
        role: Role.professor,
        title: 'Choisir un professeur',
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
    final credits = int.tryParse(_creditsController.text.trim()) ?? 0;
    final description = _descriptionController.text.trim();
    try {
      if (_isEdit) {
        final course = widget.course!;
        await service.updateCourse(
          course.id,
          code: _codeController.text.trim(),
          name: _nameController.text.trim(),
          description: description,
          credits: credits,
          isActive: _isActive,
        );
        if (_isAdmin && _professorId != course.professorId) {
          await service.assignProfessor(course.id, _professorId);
        }
      } else {
        await service.createCourse(
          code: _codeController.text.trim(),
          name: _nameController.text.trim(),
          description: description,
          credits: credits,
          isActive: _isActive,
          professorId: _isAdmin ? _professorId : null,
        );
      }
      if (mounted) {
        showAppMessage(context, _isEdit ? 'Cours mis à jour.' : 'Cours créé.');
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
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Modifier le cours' : 'Nouveau cours')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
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
                        labelText: 'Code du cours',
                        hintText: 'CS101',
                      ),
                      validator: (value) =>
                          Validators.minLength(value, 2, field: 'Le code'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nom du cours',
                      ),
                      validator: (value) =>
                          Validators.minLength(value, 2, field: 'Le nom'),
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
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _creditsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Crédits',
                        hintText: '0',
                      ),
                      validator: (value) => Validators.numberRange(
                        value,
                        min: 0,
                        max: 60,
                        field: 'Les crédits',
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Cours actif'),
                      value: _isActive,
                      onChanged: (value) => setState(() => _isActive = value),
                    ),
                  ],
                ),
              ),
              if (_isAdmin) ...[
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
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isEdit ? 'Enregistrer' : 'Créer le cours'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
