import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/status_utils.dart';
import '../../models/profile.dart';
import '../../models/user.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/admin_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen>
    with AutoRefreshMixin {
  final _searchController = TextEditingController();

  @override
  void onDataSync() => _load(reset: true);
  final List<AdminUser> _items = [];
  Role? _roleFilter;
  bool _initialLoading = true;
  bool _loadingMore = false;
  String? _error;
  int _page = 1;
  int _pages = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _initialLoading = _items.isEmpty;
        _error = null;
      });
    } else {
      if (_loadingMore || _page >= _pages) return;
      setState(() => _loadingMore = true);
    }
    try {
      final pageNumber = reset ? 1 : _page + 1;
      final result = await context.read<AdminService>().listUsers(
            role: _roleFilter,
            search: _searchController.text.trim().isEmpty
                ? null
                : _searchController.text.trim(),
            page: pageNumber,
            size: 20,
          );
      if (!mounted) return;
      setState(() {
        if (reset) {
          _items.clear();
        }
        _items.addAll(result.items);
        _page = result.page;
        _pages = result.pages;
        _initialLoading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initialLoading = false;
        _loadingMore = false;
        _error = error.toString();
      });
      if (_items.isNotEmpty) showAppError(context, error);
    }
  }

  Future<void> _chooseRoleAndCreate() async {
    final role = await showModalBottomSheet<Role>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Créer un compte',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: const Text('Étudiant'),
                subtitle: const Text('Une photo de profil est obligatoire'),
                onTap: () => Navigator.of(sheetContext).pop(Role.student),
              ),
              ListTile(
                leading: const Icon(Icons.co_present_outlined),
                title: const Text('Professeur'),
                subtitle: const Text('Photo de profil optionnelle'),
                onTap: () => Navigator.of(sheetContext).pop(Role.professor),
              ),
            ],
          ),
        ),
      ),
    );
    if (role == null || !mounted) return;
    final changed = await context.push<bool>(
      '/admin/accounts/new?role=${role == Role.student ? 'student' : 'professor'}',
    );
    if (changed == true) _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _load(reset: true),
                      decoration: InputDecoration(
                        hintText: 'Nom, email…',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          onPressed: () => _load(reset: true),
                          icon: const Icon(Icons.arrow_forward),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _chooseRoleAndCreate,
                    icon: const Icon(Icons.person_add_alt),
                    label: const Text('Créer'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _roleChip('Tous', null),
                    _roleChip('Étudiants', Role.student),
                    _roleChip('Professeurs', Role.professor),
                    _roleChip('Administrateurs', Role.admin),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            child: _buildBody(),
          ),
        ),
      ],
    );
  }

  Widget _roleChip(String label, Role? role) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _roleFilter == role,
        onSelected: (_) {
          setState(() => _roleFilter = role);
          _load(reset: true);
        },
      ),
    );
  }

  Widget _buildBody() {
    if (_initialLoading) {
      return const AppLoading(label: 'Chargement des comptes…');
    }
    if (_error != null && _items.isEmpty) {
      return ListView(
        children: [
          SizedBox(
            height: 400,
            child: AppErrorView(
              message: _error!,
              onRetry: () => _load(reset: true),
            ),
          ),
        ],
      );
    }
    if (_items.isEmpty) {
      return ListView(
        children: const [
          SizedBox(
            height: 320,
            child: AppEmptyView(
              icon: Icons.people_outline,
              title: 'Aucun compte',
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 148),
      itemCount: _items.length + (_page < _pages ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _items.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: _loadingMore
                  ? const CircularProgressIndicator()
                  : OutlinedButton(
                      onPressed: () => _load(),
                      child: const Text('Charger plus'),
                    ),
            ),
          );
        }
        final user = _items[index];
        final identifier = user.student?.studentNumber ??
            user.professor?.employeeNumber ??
            '';
        return Card(
          child: ListTile(
            leading: UserPhotoAvatar(
              firstName: user.firstName,
              lastName: user.lastName,
              radius: 22,
              color: roleColor(user.role),
              photoLoader: () =>
                  context.read<AdminService>().getUserPhoto(user.id),
            ),
            title: Text(
              user.fullName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 2),
                Text(user.email),
                if (identifier.isNotEmpty) Text(identifier),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    UserRoleBadge(role: user.role),
                    StatusBadge(
                      label: user.isActive ? 'Actif' : 'Inactif',
                      color: user.isActive
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFFC62828),
                    ),
                  ],
                ),
              ],
            ),
            isThreeLine: true,
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final changed = await context.push<bool>(
                '/admin/accounts/${user.id}',
              );
              if (changed == true) _load(reset: true);
            },
          ),
        );
      },
    );
  }
}
