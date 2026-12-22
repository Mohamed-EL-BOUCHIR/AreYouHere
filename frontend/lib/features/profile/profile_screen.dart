import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/profile.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/profile_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';
import '../../shared/change_password_dialog.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<_ProfileBundle> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_ProfileBundle> _load() async {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user == null) throw StateError('Utilisateur non connecté');
    final profileService = context.read<ProfileService>();
    if (user.role == Role.student) {
      final profile = await profileService.getStudentProfile();
      return _ProfileBundle(user: profile.user ?? user, student: profile);
    }
    if (user.role == Role.professor) {
      final profile = await profileService.getProfessorProfile();
      return _ProfileBundle(user: profile.user ?? user, professor: profile);
    }
    return _ProfileBundle(user: user);
  }

  void _refresh() {
    setState(() => _future = _load());
  }

  Future<void> _changePassword() async {
    await showDialog<bool>(
      context: context,
      builder: (_) => const ChangePasswordDialog(),
    );
  }

  Future<void> _logout() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Déconnexion',
      message: 'Voulez-vous vraiment vous déconnecter ?',
      confirmLabel: 'Se déconnecter',
    );
    if (!confirmed || !mounted) return;
    context.read<NotificationProvider>().reset();
    await context.read<AuthProvider>().logout();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: AsyncView<_ProfileBundle>(
          future: _future,
          onRetry: _refresh,
          loadingLabel: 'Chargement du profil…',
          builder: (context, bundle) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ProfileHeader(user: bundle.user),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: 'Informations du compte'),
                    InfoRow(label: 'Nom complet', value: bundle.user.fullName),
                    InfoRow(label: 'Email', value: bundle.user.email),
                    InfoRow(label: 'Rôle', value: roleLabel(bundle.user.role)),
                    InfoRow(
                      label: 'Statut',
                      value: bundle.user.isActive ? 'Actif' : 'Inactif',
                    ),
                    InfoRow(
                      label: 'Dernière connexion',
                      value: Formatters.dateTime(bundle.user.lastLoginAt),
                    ),
                    if (bundle.student != null) ...[
                      const Divider(height: 20),
                      InfoRow(
                        label: 'Numéro étudiant',
                        value: bundle.student!.studentNumber,
                      ),
                      InfoRow(
                        label: 'Groupe académique',
                        value: bundle.student!.academicGroup?.name ?? 'Non assigné',
                      ),
                    ],
                    if (bundle.professor != null) ...[
                      const Divider(height: 20),
                      InfoRow(
                        label: 'Numéro employé',
                        value: bundle.professor!.employeeNumber,
                      ),
                      InfoRow(
                        label: 'Département',
                        value: bundle.professor!.department ?? 'Non renseigné',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.lock_reset),
                      title: const Text('Changer le mot de passe'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _changePassword,
                    ),
                    const Divider(height: 1),
                    Consumer<ThemeProvider>(
                      builder: (context, themeProvider, _) => ListTile(
                        leading: Icon(
                          themeProvider.themeMode == ThemeMode.dark
                              ? Icons.dark_mode
                              : Icons.light_mode,
                        ),
                        title: const Text('Mode sombre'),
                        trailing: Switch(
                          value: themeProvider.themeMode == ThemeMode.dark,
                          onChanged: (value) => themeProvider.setThemeMode(
                            value ? ThemeMode.dark : ThemeMode.light,
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.logout,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      title: Text(
                        'Déconnexion',
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                      onTap: _logout,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileBundle {
  final UserModel user;
  final StudentProfile? student;
  final ProfessorProfile? professor;

  const _ProfileBundle({required this.user, this.student, this.professor});
}

class _ProfileHeader extends StatelessWidget {
  final UserModel user;

  const _ProfileHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Row(
        children: [
          UserPhotoAvatar(
            firstName: user.firstName,
            lastName: user.lastName,
            radius: 32,
            color: roleColor(user.role),
            photoLoader: () => context.read<ProfileService>().getMyPhoto(),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                UserRoleBadge(role: user.role),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
