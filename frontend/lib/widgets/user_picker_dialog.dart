import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/profile.dart';
import '../models/user.dart';
import '../services/admin_service.dart';
import 'async_view.dart';

class UserPickerDialog extends StatefulWidget {
  final Role role;
  final String title;
  final Set<int> excludedProfileIds;
  final int? requiredGroupId;
  final String searchHint;

  const UserPickerDialog({
    super.key,
    required this.role,
    required this.title,
    this.excludedProfileIds = const {},
    this.requiredGroupId,
    this.searchHint = 'Nom ou email…',
  });

  @override
  State<UserPickerDialog> createState() => _UserPickerDialogState();
}

class _UserPickerDialogState extends State<UserPickerDialog> {
  final _searchController = TextEditingController();
  final List<AdminUser> _items = [];
  bool _loading = true;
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
    if (!reset && (_loadingMore || _page >= _pages)) return;
    setState(() {
      if (reset) {
        _loading = true;
        _error = null;
      } else {
        _loadingMore = true;
      }
    });
    try {
      final result = await context.read<AdminService>().listUsers(
            role: widget.role,
            search: _searchController.text.trim().isEmpty
                ? null
                : _searchController.text.trim(),
            page: reset ? 1 : _page + 1,
            size: 20,
          );
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(result.items.where((user) {
          final profileId = widget.role == Role.student
              ? user.student?.id
              : user.professor?.id;
          if (profileId == null ||
              widget.excludedProfileIds.contains(profileId)) {
            return false;
          }
          if (widget.role == Role.student && widget.requiredGroupId != null) {
            return user.student?.academicGroup?.id == widget.requiredGroupId;
          }
          return true;
        }));
        _page = result.page;
        _pages = result.pages;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        height: 460,
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(reset: true),
              decoration: InputDecoration(
                hintText: widget.searchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Rechercher',
                  onPressed: () => _load(reset: true),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const AppLoading(label: 'Chargement…');
    }
    if (_error != null && _items.isEmpty) {
      return AppErrorView(
        message: _error!,
        onRetry: () => _load(reset: true),
      );
    }
    if (_items.isEmpty) {
      return const AppEmptyView(
        icon: Icons.search_off,
        title: 'Aucun résultat',
      );
    }
    return ListView.builder(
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
        final subtitle = widget.role == Role.student
            ? '${user.student?.studentNumber ?? ''} • ${user.email}'
            : '${user.professor?.employeeNumber ?? ''} • ${user.email}';
        return ListTile(
          leading: CircleAvatar(
            child: Text(
              (user.firstName.isNotEmpty ? user.firstName[0] : '?').toUpperCase(),
            ),
          ),
          title: Text(user.fullName),
          subtitle: Text(subtitle),
          onTap: () => Navigator.of(context).pop(user),
        );
      },
    );
  }
}
