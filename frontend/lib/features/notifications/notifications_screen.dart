import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/app_notification.dart';
import '../../providers/notification_provider.dart';
import '../../services/notification_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class NotificationsScreen extends StatelessWidget {
  final bool standalone;

  const NotificationsScreen({super.key, this.standalone = true});

  @override
  Widget build(BuildContext context) {
    if (standalone) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: const NotificationsContent(),
      );
    }
    return const NotificationsContent();
  }
}

class NotificationsContent extends StatefulWidget {
  const NotificationsContent({super.key});

  @override
  State<NotificationsContent> createState() => _NotificationsContentState();
}

class _NotificationsContentState extends State<NotificationsContent> {
  final List<AppNotification> _items = [];
  bool _unreadOnly = false;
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

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _initialLoading = true;
        _error = null;
      });
    } else {
      if (_loadingMore || _page >= _pages) return;
      setState(() => _loadingMore = true);
    }
    try {
      final pageNumber = reset ? 1 : _page + 1;
      final result = await context.read<NotificationService>().list(
            unreadOnly: _unreadOnly ? true : null,
            page: pageNumber,
            size: 20,
          );
      if (!mounted) return;
      setState(() {
        if (reset) {
          _items
            ..clear()
            ..addAll(result.items);
        } else {
          _items.addAll(result.items);
        }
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

  Future<void> _markRead(int index) async {
    final item = _items[index];
    if (item.isRead) return;
    try {
      final updated = await context.read<NotificationService>().markRead(item.id);
      if (!mounted) return;
      setState(() {
        if (_unreadOnly) {
          _items.removeAt(index);
        } else {
          _items[index] = updated;
        }
      });
      await context.read<NotificationProvider>().refresh();
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _markAllRead() async {
    try {
      await context.read<NotificationService>().markAllRead();
      if (!mounted) return;
      showAppMessage(context, 'Toutes les notifications sont marquées comme lues.');
      await context.read<NotificationProvider>().refresh();
      await _load(reset: true);
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _delete(int index) async {
    final item = _items[index];
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la notification',
      message: 'Voulez-vous supprimer cette notification ?',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<NotificationService>().delete(item.id);
      if (!mounted) return;
      setState(() => _items.removeAt(index));
      await context.read<NotificationProvider>().refresh();
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Toutes')),
                    ButtonSegment(value: true, label: Text('Non lues')),
                  ],
                  selected: {_unreadOnly},
                  onSelectionChanged: (selection) {
                    setState(() => _unreadOnly = selection.first);
                    _load(reset: true);
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Tout marquer comme lu',
                onPressed: _items.isEmpty ? null : _markAllRead,
                icon: const Icon(Icons.done_all),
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

  Widget _buildBody() {
    if (_initialLoading) {
      return const AppLoading(label: 'Chargement des notifications…');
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
          SizedBox(height: 300, child: AppEmptyView(
            icon: Icons.notifications_none,
            title: 'Aucune notification',
          )),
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
        final item = _items[index];
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .primaryContainer
                  .withValues(alpha: 0.7),
              child: Icon(
                notificationIcon(item.type),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            title: Text(
              item.title,
              style: TextStyle(
                fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w800,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(item.message),
                const SizedBox(height: 6),
                Text(
                  Formatters.dateTime(item.createdAt),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            isThreeLine: true,
            onTap: () => _markRead(index),
            trailing: PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'read') _markRead(index);
                if (value == 'delete') _delete(index);
              },
              itemBuilder: (_) => [
                if (!item.isRead)
                  const PopupMenuItem(value: 'read', child: Text('Marquer comme lu')),
                const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
              ],
            ),
          ),
        );
      },
    );
  }
}
