import 'package:flutter/material.dart';

import '../../models/app_notification.dart';
import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';

class StudentNotificationsScreen extends StatefulWidget {
  final AppUser studentUser;

  const StudentNotificationsScreen({super.key, required this.studentUser});

  @override
  State<StudentNotificationsScreen> createState() =>
      _StudentNotificationsScreenState();
}

class _StudentNotificationsScreenState
    extends State<StudentNotificationsScreen> {
  final AppRepository _repo = AppRepository();
  bool _unreadOnly = false;
  bool _busy = false;

  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _background =>
      _dark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8);
  Color get _surface => _dark ? const Color(0xFF1E293B) : Colors.white;
  Color get _primary => _dark ? Colors.white : const Color(0xFF0F172A);
  Color get _muted => _dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get _border =>
      _dark ? const Color(0xFF334155) : const Color(0xFFE6E8EC);
  Color get _accent =>
      _dark ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5);

  String _date(DateTime value) {
    final d = value.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _markRead([AppNotification? item]) async {
    if (_busy || (item?.lue ?? false)) return;
    setState(() => _busy = true);
    try {
      if (item == null) {
        await _repo.markAllNotificationsAsRead(widget.studentUser.uid);
      } else {
        await _repo.markNotificationAsRead(item.idNotification);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update notifications. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = List<AppNotification>.of(
      _repo.getNotificationsForUser(widget.studentUser.uid),
    )..sort((a, b) => b.dateCreation.compareTo(a.dateCreation));
    final unread = all.where((n) => !n.lue).length;
    final visible = _unreadOnly ? all.where((n) => !n.lue).toList() : all;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _primary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'My attendance',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: _dark ? 'Light mode' : 'Dark mode',
            onPressed: () => themeNotifier.toggleTheme(),
            icon: Icon(
              _dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              color: _muted,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              children: [
                Text(
                  'Notifications',
                  style: TextStyle(
                    color: _primary,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  unread == 0
                      ? "You're all caught up"
                      : '$unread unread ${unread == 1 ? 'notification' : 'notifications'}',
                  style: TextStyle(color: _muted, fontSize: 13),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _dark
                        ? const Color(0xFF172033)
                        : const Color(0xFFE9EBEF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: _tab('All (${all.length})', false)),
                      Expanded(child: _tab('Unread ($unread)', true)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (unread > 0)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _busy ? null : () => _markRead(),
                      icon: Icon(Icons.done_all, size: 18, color: _accent),
                      label: Text(
                        'Mark all as read',
                        style: TextStyle(
                          color: _accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                if (visible.isEmpty)
                  _emptyState(all.isEmpty)
                else ...[
                  for (final notification in visible) ...[
                    _notificationCard(notification),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(String label, bool unread) {
    final selected = _unreadOnly == unread;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? _surface : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _unreadOnly = unread),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? _primary : _muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState(bool allEmpty) => Container(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
    decoration: BoxDecoration(
      color: _surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _border),
    ),
    child: Column(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: _accent.withValues(alpha: .12),
          child: Icon(
            Icons.notifications_none_rounded,
            size: 28,
            color: _accent,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          allEmpty ? 'No notifications yet' : 'No unread notifications',
          style: TextStyle(
            color: _primary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          allEmpty
              ? 'Attendance alerts and complaint updates will appear here.'
              : 'You have read all your notifications.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 13, height: 1.5),
        ),
        if (!allEmpty) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() => _unreadOnly = false),
            child: Text(
              'View all notifications',
              style: TextStyle(color: _accent),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _notificationCard(AppNotification item) {
    IconData icon = Icons.notifications_none_rounded;
    Color color = _accent;
    String title = 'Notification';
    switch (item.type) {
      case 'ABSENCE':
        icon = Icons.warning_amber_rounded;
        color = _dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
        title = 'Absence recorded';
        break;
      case 'RECLAMATION_ACCEPTED':
        icon = Icons.check_circle_outline;
        color = _dark ? const Color(0xFF86EFAC) : const Color(0xFF15803D);
        title = 'Complaint accepted';
        break;
      case 'RECLAMATION_REFUSED':
        icon = Icons.cancel_outlined;
        color = _dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
        title = 'Complaint rejected';
        break;
    }
    return Material(
      color: _surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: item.lue ? _border : _accent.withValues(alpha: .55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy || item.lue ? null : () => _markRead(item),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withValues(alpha: .13),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: _primary,
                        fontSize: 14,
                        fontWeight: item.lue
                            ? FontWeight.w500
                            : FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.message,
                      style: TextStyle(
                        color: _primary,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _date(item.dateCreation),
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                    if (!item.lue) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Tap to mark as read',
                        style: TextStyle(color: _accent, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              if (!item.lue) ...[
                const SizedBox(width: 8),
                Semantics(
                  label: 'Unread',
                  child: Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      color: _accent,
                      shape: BoxShape.circle,
                    ),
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
