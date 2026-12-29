import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../providers/data_sync_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/theme_provider.dart';
import '../services/profile_service.dart';
import 'common_widgets.dart';

class RoleShell extends StatefulWidget {
  final StatefulNavigationShell navigationShell;
  final List<NavigationDestination> destinations;
  final List<String> titles;
  final Widget? floatingActionButton;
  final Widget? trailingAction;
  final bool floatingBottomBar;

  const RoleShell({
    super.key,
    required this.navigationShell,
    required this.destinations,
    required this.titles,
    this.floatingActionButton,
    this.trailingAction,
    this.floatingBottomBar = true,
  });

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NotificationProvider>().refresh();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<NotificationProvider>().refresh();
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Déconnexion',
      message: 'Voulez-vous vraiment vous déconnecter ?',
      confirmLabel: 'Se déconnecter',
    );
    if (!confirmed || !context.mounted) return;
    context.read<NotificationProvider>().reset();
    await context.read<AuthProvider>().logout();
    if (context.mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF09090B) : const Color(0xFFFAFAFA);

    return Scaffold(
      backgroundColor: bg,
      extendBodyBehindAppBar: false,
      appBar: _RoleTopBar(
        user: auth.user,
        themeMode: themeProvider.themeMode,
        onToggleTheme: () => context.read<ThemeProvider>().toggleTheme(context),
        onOpenProfile: () => context.push('/profile'),
        onLogout: () => _handleLogout(context),
      ),
      extendBody: widget.floatingBottomBar,
      body: widget.navigationShell,
      floatingActionButton: widget.floatingActionButton,
      bottomNavigationBar: widget.floatingBottomBar
          ? _FloatingBottomBar(
              selectedIndex: widget.navigationShell.currentIndex,
              destinations: widget.destinations,
              trailingAction: widget.trailingAction,
              onDestinationSelected: (index) {
                widget.navigationShell.goBranch(
                  index,
                  initialLocation: index == widget.navigationShell.currentIndex,
                );
                DataSyncProvider.instance.notifyDataChanged();
                context.read<NotificationProvider>().refresh();
              },
            )
          : NavigationBar(
              selectedIndex: widget.navigationShell.currentIndex,
              onDestinationSelected: (index) {
                widget.navigationShell.goBranch(
                  index,
                  initialLocation: index == widget.navigationShell.currentIndex,
                );
                DataSyncProvider.instance.notifyDataChanged();
                context.read<NotificationProvider>().refresh();
              },
              destinations: widget.destinations,
            ),
    );
  }
}

class _RoleTopBar extends StatelessWidget implements PreferredSizeWidget {
  final UserModel? user;
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;
  final VoidCallback onOpenProfile;
  final VoidCallback onLogout;

  const _RoleTopBar({
    required this.user,
    required this.themeMode,
    required this.onToggleTheme,
    required this.onOpenProfile,
    required this.onLogout,
  });

  @override
  Size get preferredSize => const Size.fromHeight(62);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark
        ? const Color(0xCC09090B)
        : const Color(0xCCFAFAFA);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFF0E1525).withValues(alpha: 0.07);
    final textColor =
        isDark ? const Color(0xFFFAFAFA) : const Color(0xFF0E1525);

    final displayName = user == null
        ? 'Mon compte'
        : (user!.role == Role.professor
            ? 'Pr. ${user!.fullName}'
            : user!.fullName);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            border: Border(bottom: BorderSide(color: border)),
          ),
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: 62,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    // Left: Profile photo + Name (opens account menu)
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: PopupMenuButton<String>(
                          tooltip: 'Compte',
                          offset: const Offset(0, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          onSelected: (value) {
                            switch (value) {
                              case 'profile':
                                onOpenProfile();
                                break;
                              case 'theme':
                                onToggleTheme();
                                break;
                              case 'logout':
                                onLogout();
                                break;
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'profile',
                              child: ListTile(
                                leading: Icon(Icons.person_outline),
                                title: Text('Profil'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            PopupMenuItem(
                              value: 'theme',
                              child: ListTile(
                                leading: Icon(
                                  isDark
                                      ? Icons.light_mode_outlined
                                      : Icons.dark_mode_outlined,
                                ),
                                title:
                                    Text(isDark ? 'Mode clair' : 'Mode sombre'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            PopupMenuItem(
                              value: 'logout',
                              child: ListTile(
                                leading: Icon(
                                  Icons.logout,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                                title: Text(
                                  'Déconnexion',
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox.square(
                                  dimension: 36,
                                  child: user == null
                                      ? CircleAvatar(
                                          radius: 18,
                                          backgroundColor: textColor,
                                          child: Icon(
                                            Icons.person_outline,
                                            size: 18,
                                            color: isDark
                                                ? const Color(0xFF09090B)
                                                : Colors.white,
                                          ),
                                        )
                                      : UserPhotoAvatar(
                                          key: ValueKey(
                                            'header_avatar_${user!.id}',
                                          ),
                                          firstName: user!.firstName,
                                          lastName: user!.lastName,
                                          radius: 18,
                                          color: isDark
                                              ? const Color(0xFF27272A)
                                              : const Color(0xFF0E1525),
                                          photoLoader: () => context
                                              .read<ProfileService>()
                                              .getMyPhoto(),
                                        ),
                                ),
                                const SizedBox(width: 11),
                                Flexible(
                                  child: Text(
                                    displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.2,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Right: Notifications only (theme toggle stays in account dropdown)
                    const NotificationBell(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingBottomBar extends StatefulWidget {
  final int selectedIndex;
  final List<NavigationDestination> destinations;
  final Widget? trailingAction;
  final ValueChanged<int> onDestinationSelected;

  const _FloatingBottomBar({
    required this.selectedIndex,
    required this.destinations,
    this.trailingAction,
    required this.onDestinationSelected,
  });

  @override
  State<_FloatingBottomBar> createState() => _FloatingBottomBarState();
}

class _FloatingBottomBarState extends State<_FloatingBottomBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _fromIndex;
  late int _toIndex;

  @override
  void initState() {
    super.initState();
    _fromIndex = widget.selectedIndex;
    _toIndex = widget.selectedIndex;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant _FloatingBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != _toIndex) {
      _fromIndex = _toIndex;
      _toIndex = widget.selectedIndex;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glassBg = isDark
        ? const Color(0xAD141418)
        : const Color(0xB3FFFFFF);
    final glassBorder = isDark
        ? const Color(0x38A1A1AA)
        : const Color(0x3D71717A);
    final activePill = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFF0E1525).withValues(alpha: 0.09);
    final activeColor =
        isDark ? const Color(0xFFFAFAFA) : const Color(0xFF0E1525);
    final inactiveColor =
        isDark ? const Color(0xFFA1A1AA) : const Color(0xFF64748B);

    final count = widget.destinations.length;
    final safeFrom = _fromIndex.clamp(0, count - 1);
    final safeTo = _toIndex.clamp(0, count - 1);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Row(
              mainAxisSize: MainAxisSize.max,
              children: [
                Expanded(
                  child: Container(
                    height: 60,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.55 : 0.12),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                          spreadRadius: -8,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: glassBg,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: glassBorder, width: 1),
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final itemWidth = constraints.maxWidth / count;
                              final maxHeight = constraints.maxHeight;
                              final movingRight = safeTo >= safeFrom;

                              return Stack(
                                children: [
                                  // Morphing liquid selection pill (leading edge stretches ahead, trailing catches up)
                                  AnimatedBuilder(
                                    animation: _controller,
                                    builder: (context, _) {
                                      final t = _controller.value;
                                      final fastT = const Interval(
                                        0.0,
                                        0.58,
                                        curve: Curves.easeOutCubic,
                                      ).transform(t);
                                      final slowT = const Interval(
                                        0.22,
                                        1.0,
                                        curve: Curves.easeOutCubic,
                                      ).transform(t);

                                      final leftT = movingRight ? slowT : fastT;
                                      final rightT = movingRight ? fastT : slowT;

                                      final fromLeft = safeFrom * itemWidth;
                                      final fromRight = fromLeft + itemWidth;
                                      final toLeft = safeTo * itemWidth;
                                      final toRight = toLeft + itemWidth;

                                      final left = lerpDouble(
                                        fromLeft,
                                        toLeft,
                                        leftT,
                                      )!;
                                      final right = lerpDouble(
                                        fromRight,
                                        toRight,
                                        rightT,
                                      )!;
                                      final width =
                                          (right - left).clamp(itemWidth * 0.6, constraints.maxWidth);

                                      // Subtle vertical compression during mid-stretch
                                      final stretchRatio =
                                          ((width - itemWidth) / (itemWidth * 1.4))
                                              .clamp(0.0, 1.0);
                                      final vInset = stretchRatio * 3.0;
                                      final height =
                                          (maxHeight - vInset * 2).clamp(24.0, maxHeight);

                                      return Positioned(
                                        left: left,
                                        top: vInset,
                                        width: width,
                                        height: height,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: activePill,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  // Tab buttons
                                  Row(
                                    children: [
                                      for (var i = 0; i < count; i++)
                                        _GlassBarItem(
                                          destination: widget.destinations[i],
                                          selected: i == safeTo,
                                          compact: count >= 5,
                                          activeColor: activeColor,
                                          inactiveColor: inactiveColor,
                                          onTap: () =>
                                              widget.onDestinationSelected(i),
                                        ),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.trailingAction != null) ...[
                  const SizedBox(width: 10),
                  widget.trailingAction!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassBarItem extends StatelessWidget {
  final NavigationDestination destination;
  final bool selected;
  final bool compact;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  const _GlassBarItem({
    required this.destination,
    required this.selected,
    this.compact = false,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? activeColor : inactiveColor;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.06 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: IconTheme(
                  data: IconThemeData(color: color, size: compact ? 18 : 20),
                  child: selected
                      ? (destination.selectedIcon ?? destination.icon)
                      : destination.icon,
                ),
              ),
              const SizedBox(height: 2),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: compact ? 9.5 : 10.5,
                  letterSpacing: -0.1,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
                child: Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Monochrome circular dock action button designed to sit beside the glass bar.
class DockAddButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String tooltip;

  const DockAddButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Nouvelle séance',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFFF4F4F5) : const Color(0xFF0E1525);
    final fg = isDark ? const Color(0xFF09090B) : const Color(0xFFFFFFFF);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.20)
        : const Color(0xFF0E1525).withValues(alpha: 0.15);

    return Tooltip(
      message: tooltip,
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.16),
              blurRadius: 24,
              offset: const Offset(0, 10),
              spreadRadius: -8,
            ),
          ],
        ),
        child: Material(
          color: bg,
          shape: CircleBorder(side: BorderSide(color: border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Icon(Icons.add_rounded, color: fg, size: 25),
          ),
        ),
      ),
    );
  }
}
