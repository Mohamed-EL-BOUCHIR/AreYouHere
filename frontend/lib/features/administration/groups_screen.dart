import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/validators.dart';
import '../../models/profile.dart';
import '../../services/admin_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  late Future<List<AcademicGroup>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AdminService>().listGroups();
  }

  void _reload() {
    setState(() => _future = context.read<AdminService>().listGroups());
  }

  Future<void> _showGroupDialog({AcademicGroup? group}) async {
    final nameController = TextEditingController(text: group?.name ?? '');
    final descriptionController =
        TextEditingController(text: group?.description ?? '');
    final formKey = GlobalKey<FormState>();
    var saving = false;
    String? error;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(group == null ? 'Nouveau groupe' : 'Modifier le groupe'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Nom du groupe'),
                  validator: (value) =>
                      Validators.minLength(value, 2, field: 'Le nom'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descriptionController,
                  maxLines: 3,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Description (optionnel)',
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(dialogContext).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        final service = dialogContext.read<AdminService>();
                        if (group == null) {
                          await service.createGroup(
                            name: nameController.text,
                            description: descriptionController.text,
                          );
                        } else {
                          await service.updateGroup(
                            group.id,
                            name: nameController.text,
                            description: descriptionController.text,
                          );
                        }
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(true);
                        }
                      } catch (err) {
                        setDialogState(() {
                          saving = false;
                          error = err is ApiException
                              ? err.message
                              : err.toString();
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    descriptionController.dispose();
    if (saved == true && mounted) _reload();
  }

  Future<void> _deleteGroup(AcademicGroup group) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le groupe',
      message:
          'Supprimer le groupe « ${group.name} » ? Les étudiants associés seront détachés.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<AdminService>().deleteGroup(group.id);
      if (mounted) {
        showAppMessage(context, 'Groupe supprimé.');
        _reload();
      }
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Groupes académiques',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showGroupDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Groupe'),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: AsyncView<List<AcademicGroup>>(
              future: _future,
              onRetry: _reload,
              loadingLabel: 'Chargement des groupes…',
              builder: (context, groups) {
                if (groups.isEmpty) {
                  return ListView(
                    children: const [
                      SizedBox(
                        height: 360,
                        child: AppEmptyView(
                          icon: Icons.groups_outlined,
                          title: 'Aucun groupe académique',
                          subtitle: 'Créez un groupe pour y affecter des étudiants.',
                        ),
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: groups.length,
                  itemBuilder: (context, index) {
                    final group = groups[index];
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.groups_outlined),
                        ),
                        title: Text(
                          group.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: group.description == null ||
                                group.description!.trim().isEmpty
                            ? null
                            : Text(group.description!),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') {
                              _showGroupDialog(group: group);
                            } else if (value == 'delete') {
                              _deleteGroup(group);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.edit_outlined),
                                title: Text('Modifier'),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.delete_outline),
                                title: Text('Supprimer'),
                              ),
                            ),
                          ],
                        ),
                        onTap: () async {
                          await context.push('/admin/groups/${group.id}');
                          if (mounted) _reload();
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
