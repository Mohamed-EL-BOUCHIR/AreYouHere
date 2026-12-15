import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';
import '../../widgets/one_dark_badge.dart';
import '../../widgets/scan_face_icon.dart';

import 'assignment_screen.dart';
import 'facial_enrollment_screen.dart';
import 'user_form_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  final VoidCallback onLogout;

  const AdminDashboardScreen({super.key, required this.onLogout});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final AppRepository _repo = AppRepository();
  UserRole? _selectedRoleFilter;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    setState(() {});
  }

  void _confirmDeleteUser(AppUser user) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer l\'utilisateur ?'),
        content: Text('Voulez-vous vraiment supprimer "${user.fullName}" (${user.role.displayName}) ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: OneDarkColors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await _repo.deleteUser(user.uid);
              _refresh();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Utilisateur ${user.fullName} supprimé.')),
                );
              }
            },
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final users = _repo.getUsers(
      roleFilter: _selectedRoleFilter,
      searchQuery: _searchQuery,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('ESPACE ADMIN • GESTION COMPTES'),
        actions: [
          IconButton(
            tooltip: 'Basculer le thème',
            icon: Icon(themeNotifier.value == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode),
            onPressed: () => themeNotifier.toggleTheme(),
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout, color: OneDarkColors.red),
            onPressed: widget.onLogout,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Action & Quick Navigation Bar
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const UserFormScreen()),
                    );
                    _refresh();
                  },
                  icon: const Icon(Icons.person_add),
                  label: const Text('Nouveau compte'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AssignmentScreen()),
                    );
                    _refresh();
                  },
                  icon: const Icon(Icons.assignment_ind),
                  label: const Text('Affectation Étudiants - Profs'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Search and Filter Bar
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Rechercher par nom, prénom ou email...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                      ),
                      onChanged: (val) {
                        setState(() => _searchQuery = val);
                      },
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          const Text(
                            'Filtrer par rôle: ',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            label: const Text('Tous'),
                            selected: _selectedRoleFilter == null,
                            onSelected: (_) => setState(() => _selectedRoleFilter = null),
                          ),
                          const SizedBox(width: 6),
                          FilterChip(
                            label: const Text('Admins'),
                            selected: _selectedRoleFilter == UserRole.ADMIN,
                            onSelected: (_) => setState(() => _selectedRoleFilter = UserRole.ADMIN),
                          ),
                          const SizedBox(width: 6),
                          FilterChip(
                            label: const Text('Professeurs'),
                            selected: _selectedRoleFilter == UserRole.PROF,
                            onSelected: (_) => setState(() => _selectedRoleFilter = UserRole.PROF),
                          ),
                          const SizedBox(width: 6),
                          FilterChip(
                            label: const Text('Étudiants'),
                            selected: _selectedRoleFilter == UserRole.ETUDIANT,
                            onSelected: (_) => setState(() => _selectedRoleFilter = UserRole.ETUDIANT),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Users List Count Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Utilisateurs (${users.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // User List
            Expanded(
              child: users.isEmpty
                  ? Center(
                      child: Text(
                        'Aucun utilisateur trouvé.',
                        style: TextStyle(
                          color: isDark ? OneDarkColors.darkTextMuted : OneDarkColors.lightTextMuted,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: users.length,
                      itemBuilder: (context, index) {
                        final user = users[index];
                        final studentPhotos = user.role == UserRole.ETUDIANT
                            ? _repo.getStudentPhotos(user.uid)
                            : [];

                        return Card(
                          child: ListTile(
                            title: Row(
                              children: [
                                Text(
                                  user.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                StatusBadge.role(user.role),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(user.email),
                                  if (user.role == UserRole.ETUDIANT) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          studentPhotos.isNotEmpty
                                              ? Icons.check_circle
                                              : Icons.warning_amber_rounded,
                                          size: 14,
                                          color: studentPhotos.isNotEmpty
                                              ? OneDarkColors.green
                                              : OneDarkColors.yellow,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          studentPhotos.isNotEmpty
                                              ? 'Enrôlement effectué (${studentPhotos.length} photos/embeddings)'
                                              : 'Enrôlement facial manquant (0 photos)',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: studentPhotos.isNotEmpty
                                                ? OneDarkColors.green
                                                : OneDarkColors.yellow,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (user.role == UserRole.ETUDIANT)
                                  IconButton(
                                    tooltip: 'Enrôlement facial (Caméra/Galerie)',
                                    icon: const ScanFaceIcon(size: 20, color: OneDarkColors.blue),
                                    onPressed: () async {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => FacialEnrollmentScreen(student: user),
                                        ),
                                      );
                                      _refresh();
                                    },
                                  ),
                                IconButton(
                                  tooltip: 'Modifier',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => UserFormScreen(userToEdit: user),
                                      ),
                                    );
                                    _refresh();
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Supprimer',
                                  icon: const Icon(Icons.delete_outline, color: OneDarkColors.red),
                                  onPressed: () => _confirmDeleteUser(user),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
