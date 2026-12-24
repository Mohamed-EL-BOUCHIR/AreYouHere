import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/files/video_files.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/validators.dart';
import '../../models/profile.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/admin_service.dart';
import '../../shared/photo_crop_dialog.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class AccountFormScreen extends StatefulWidget {
  final int? userId;
  final Role? initialRole;

  const AccountFormScreen({super.key, this.userId, this.initialRole});

  bool get isEdit => userId != null;

  @override
  State<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends State<AccountFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _studentNumberController = TextEditingController();
  final _employeeNumberController = TextEditingController();
  final _departmentController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  AdminUser? _user;
  List<AcademicGroup> _groups = const [];
  Role _role = Role.student;
  bool _isActive = true;
  int? _groupId;
  XFile? _photo;
  Uint8List? _rawSourceBytes;
  Uint8List? _photoBytes;
  String? _photoName;
  bool _removePhoto = false;
  bool _groupsLoaded = false;

  @override
  void initState() {
    super.initState();
    _role = widget.initialRole ?? Role.student;
    _initialize();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _studentNumberController.dispose();
    _employeeNumberController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final service = context.read<AdminService>();
      AdminUser? user;
      if (widget.userId != null) {
        user = await service.getUser(widget.userId!);
      }
      if (!mounted) return;
      if (user != null) {
        _user = user;
        _role = user.role;
        _emailController.text = user.email;
        _firstNameController.text = user.firstName;
        _lastNameController.text = user.lastName;
        _isActive = user.isActive;
        if (user.student != null) {
          _studentNumberController.text = user.student!.studentNumber;
          _groupId = user.student!.academicGroup?.id;
        }
        if (user.professor != null) {
          _employeeNumberController.text = user.professor!.employeeNumber;
          _departmentController.text = user.professor!.department ?? '';
        }
      }
      final groups = _role == Role.student
          ? await service.listGroups()
          : const <AcademicGroup>[];
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _groupsLoaded = _role == Role.student;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _ensureGroupsLoaded() async {
    if (_groupsLoaded) return;
    try {
      final groups = await context.read<AdminService>().listGroups();
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _groupsLoaded = true;
      });
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      final rawBytes = await picked.readAsBytes();
      if (!mounted) return;
      final cropped = await showPhotoCropDialog(context, rawBytes);
      if (cropped == null || !mounted) return;
      setState(() {
        _rawSourceBytes = rawBytes;
        _photo = cropped.file;
        _photoBytes = cropped.bytes;
        _photoName =
            '${picked.name} · compressée (${formatFileSize(cropped.bytes.length)})';
        _removePhoto = false;
      });
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _recropPhoto() async {
    final source = _rawSourceBytes;
    if (source == null) return;
    try {
      final cropped = await showPhotoCropDialog(context, source);
      if (cropped == null || !mounted) return;
      setState(() {
        _photo = cropped.file;
        _photoBytes = cropped.bytes;
        _photoName =
            'Photo recadrée · compressée (${formatFileSize(cropped.bytes.length)})';
      });
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!widget.isEdit && _role == Role.student && _photo == null) {
      showAppError(
        context,
        const ApiException('Une photo de profil est obligatoire pour un étudiant.'),
      );
      return;
    }
    setState(() => _saving = true);
    final service = context.read<AdminService>();
    try {
      if (widget.isEdit) {
        final user = _user!;
        await service.updateUser(
          user.id,
          email: _emailController.text,
          password: _passwordController.text.isEmpty ? null : _passwordController.text,
          firstName: _firstNameController.text,
          lastName: _lastNameController.text,
          isActive: _isActive,
          studentNumber: _role == Role.student ? _studentNumberController.text : null,
          academicGroupId:
              _role == Role.student && _groupId != null ? _groupId : null,
          clearAcademicGroup: _role == Role.student && _groupId == null,
          employeeNumber:
              _role == Role.professor ? _employeeNumberController.text : null,
          department: _role == Role.professor ? _departmentController.text : null,
          photo: _photo,
          removePhoto: _role == Role.professor && _removePhoto,
        );
      } else {
        await service.createUser(
          role: _role,
          email: _emailController.text,
          password: _passwordController.text,
          firstName: _firstNameController.text,
          lastName: _lastNameController.text,
          isActive: _isActive,
          studentNumber:
              _role == Role.student ? _studentNumberController.text : null,
          academicGroupId:
              _role == Role.student ? _groupId : null,
          employeeNumber:
              _role == Role.professor ? _employeeNumberController.text : null,
          department:
              _role == Role.professor ? _departmentController.text : null,
          photo: _photo,
        );
      }
      if (!mounted) return;
      showAppMessage(
        context,
        widget.isEdit ? 'Compte mis à jour.' : 'Compte créé.',
      );
      context.pop(true);
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final user = _user;
    if (user == null) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le compte',
      message: 'Supprimer définitivement le compte de ${user.fullName} ?',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<AdminService>().deleteUser(user.id);
      if (!mounted) return;
      showAppMessage(context, 'Compte supprimé.');
      context.pop(true);
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEdit ? 'Modifier le compte' : 'Créer un compte';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: _loading
          ? const AppLoading(label: 'Chargement du compte…')
          : _loadError != null
              ? AppErrorView(message: _loadError!, onRetry: () {
                  setState(() {
                    _loading = true;
                    _loadError = null;
                  });
                  _initialize();
                })
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 148),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!widget.isEdit) ...[
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SectionHeader(title: 'Rôle du compte'),
                                SegmentedButton<Role>(
                                  segments: const [
                                    ButtonSegment(
                                      value: Role.student,
                                      label: Text('Étudiant'),
                                      icon: Icon(Icons.school_outlined),
                                    ),
                                    ButtonSegment(
                                      value: Role.professor,
                                      label: Text('Professeur'),
                                      icon: Icon(Icons.co_present_outlined),
                                    ),
                                  ],
                                  selected: {_role},
                                  onSelectionChanged: (selection) {
                                    setState(() => _role = selection.first);
                                    if (_role == Role.student) {
                                      _ensureGroupsLoaded();
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        AppCard(
                          child: Column(
                            children: [
                              if (widget.isEdit)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.badge_outlined),
                                  title: const Text('Rôle'),
                                  trailing: UserRoleBadge(role: _role),
                                ),
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(labelText: 'Email'),
                                validator: Validators.email,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _firstNameController,
                                decoration: const InputDecoration(labelText: 'Prénom'),
                                validator: (value) =>
                                    Validators.required(value, field: 'Le prénom'),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _lastNameController,
                                decoration: const InputDecoration(labelText: 'Nom'),
                                validator: (value) =>
                                    Validators.required(value, field: 'Le nom'),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _passwordController,
                                obscureText: true,
                                decoration: InputDecoration(
                                  labelText: widget.isEdit
                                      ? 'Nouveau mot de passe (optionnel)'
                                      : 'Mot de passe',
                                  helperText: widget.isEdit
                                      ? 'Laisser vide pour conserver le mot de passe actuel'
                                      : null,
                                ),
                                validator: (value) {
                                  if (widget.isEdit && (value == null || value.isEmpty)) {
                                    return null;
                                  }
                                  return Validators.password(value);
                                },
                              ),
                              const SizedBox(height: 8),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Compte actif'),
                                value: _isActive,
                                onChanged: (_user != null &&
                                        _user!.id ==
                                            context.read<AuthProvider>().user?.id)
                                    ? null
                                    : (value) => setState(() => _isActive = value),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_role == Role.student) ...[
                          AppCard(
                            child: Column(
                              children: [
                                TextFormField(
                                  controller: _studentNumberController,
                                  decoration: const InputDecoration(
                                    labelText: 'Numéro étudiant',
                                  ),
                                  validator: (value) => Validators.minLength(
                                    value,
                                    2,
                                    field: 'Le numéro étudiant',
                                  ),
                                ),
                                const SizedBox(height: 14),
                                DropdownButtonFormField<int?>(
                                  initialValue: _groups.any((g) => g.id == _groupId)
                                      ? _groupId
                                      : null,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Filière',
                                  ),
                                  items: [
                                    const DropdownMenuItem<int?>(
                                      value: null,
                                      child: Text('Aucune filière'),
                                    ),
                                    ..._groups.map(
                                      (group) => DropdownMenuItem<int?>(
                                        value: group.id,
                                        child: Text(group.name),
                                      ),
                                    ),
                                  ],
                                  onChanged: (value) => setState(() => _groupId = value),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_role == Role.professor) ...[
                          AppCard(
                            child: Column(
                              children: [
                                TextFormField(
                                  controller: _employeeNumberController,
                                  decoration: const InputDecoration(
                                    labelText: 'Numéro employé',
                                  ),
                                  validator: (value) => Validators.minLength(
                                    value,
                                    2,
                                    field: 'Le numéro employé',
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _departmentController,
                                  maxLength: 150,
                                  decoration: const InputDecoration(
                                    labelText: 'Département (optionnel)',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_role != Role.admin) ...[
                          const SizedBox(height: 12),
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SectionHeader(title: 'Photo de profil'),
                                if (widget.isEdit &&
                                    _user?.photoPath != null &&
                                    _photo == null &&
                                    !_removePhoto) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        UserPhotoAvatar(
                                          firstName: _user!.firstName,
                                          lastName: _user!.lastName,
                                          radius: 28,
                                          photoLoader: () => context
                                              .read<AdminService>()
                                              .getUserPhoto(_user!.id),
                                        ),
                                        const SizedBox(width: 10),
                                        const Expanded(
                                          child: Text(
                                            'Une photo est déjà enregistrée.',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                if (_photo != null && _photoBytes != null)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 30,
                                          backgroundImage:
                                              MemoryImage(_photoBytes!),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            _photoName ??
                                                'Nouvelle photo recadrée.',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _saving ? null : _pickPhoto,
                                      icon: const Icon(
                                        Icons.photo_library_outlined,
                                      ),
                                      label: Text(
                                        _photo == null
                                            ? 'Choisir une image'
                                            : 'Changer l’image',
                                      ),
                                    ),
                                    if (_rawSourceBytes != null)
                                      TextButton.icon(
                                        onPressed:
                                            _saving ? null : _recropPhoto,
                                        icon: const Icon(
                                          Icons.crop_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Recadrer'),
                                      ),
                                    if (_photo != null)
                                      IconButton(
                                        tooltip: 'Retirer',
                                        onPressed: () => setState(() {
                                          _photo = null;
                                          _rawSourceBytes = null;
                                          _photoBytes = null;
                                          _photoName = null;
                                        }),
                                        icon: const Icon(Icons.close),
                                      ),
                                  ],
                                ),
                                if (_role == Role.student)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      'Obligatoire pour un étudiant. Recadrée et compressée automatiquement (max 5 Mo après compression).',
                                      style: Theme.of(context).textTheme.labelSmall,
                                    ),
                                  ),
                                if (_role == Role.professor &&
                                    widget.isEdit &&
                                    _user?.photoPath != null)
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text('Supprimer la photo actuelle'),
                                    value: _removePhoto,
                                    onChanged: (value) => setState(() {
                                      _removePhoto = value;
                                      if (value) {
                                        _photo = null;
                                        _rawSourceBytes = null;
                                        _photoBytes = null;
                                        _photoName = null;
                                      }
                                    }),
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
                              : Text(widget.isEdit ? 'Enregistrer' : 'Créer le compte'),
                        ),
                        if (widget.isEdit &&
                            _user != null &&
                            _user!.id != context.read<AuthProvider>().user?.id) ...[
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: _saving ? null : _delete,
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Supprimer le compte'),
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
    );
  }
}
