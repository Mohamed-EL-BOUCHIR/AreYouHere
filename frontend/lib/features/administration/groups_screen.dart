import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/validators.dart';
import '../../models/profile.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/admin_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> with AutoRefreshMixin {
  late Future<List<AcademicGroup>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AdminService>().listGroups();
  }

  @override
  void onDataSync() => _reload();

  void _reload() {
    setState(() {
      _future = context.read<AdminService>().listGroups();
    });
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
          title: Text(
            group == null ? 'Nouvelle filière' : 'Modifier la filière',
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration:
                      const InputDecoration(labelText: 'Nom de la filière'),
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
              onPressed:
                  saving ? null : () => Navigator.of(dialogContext).pop(false),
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
      title: 'Supprimer la filière',
      message:
          'Supprimer la filière « ${group.name} » ? Les étudiants associés seront détachés.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<AdminService>().deleteGroup(group.id);
      if (mounted) {
        showAppMessage(context, 'Filière supprimée.');
        _reload();
      }
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Filières',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showGroupDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Filière'),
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
              loadingLabel: 'Chargement des filières…',
              builder: (context, groups) {
                if (groups.isEmpty) {
                  return ListView(
                    children: const [
                      SizedBox(
                        height: 360,
                        child: AppEmptyView(
                          icon: Icons.groups_outlined,
                          title: 'Aucune filière',
                          subtitle:
                              'Créez une filière pour y affecter des étudiants et des modules.',
                        ),
                      ),
                    ],
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 116),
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
                            for (var i = 0; i < groups.length; i++) ...[
                              () {
                                final group = groups[i];
                                final hasDesc = group.description != null &&
                                    group.description!.trim().isNotEmpty;
                                return Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () async {
                                      await context
                                          .push('/admin/groups/${group.id}');
                                      if (mounted) _reload();
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        15,
                                        13,
                                        6,
                                        13,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  group.name,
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
                                                if (hasDesc) ...[
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    group.description!,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12.2,
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            iconSize: 19,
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
                                                  contentPadding:
                                                      EdgeInsets.zero,
                                                  leading: Icon(
                                                    Icons.edit_outlined,
                                                  ),
                                                  title: Text('Modifier'),
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'delete',
                                                child: ListTile(
                                                  contentPadding:
                                                      EdgeInsets.zero,
                                                  leading: Icon(
                                                    Icons.delete_outline,
                                                  ),
                                                  title: Text('Supprimer'),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }(),
                              if (i < groups.length - 1)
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
