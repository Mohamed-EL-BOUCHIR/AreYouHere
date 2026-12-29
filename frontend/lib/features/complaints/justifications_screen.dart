import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/justification.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/justification_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class JustificationsScreen extends StatefulWidget {
  const JustificationsScreen({super.key});

  @override
  State<JustificationsScreen> createState() => _JustificationsScreenState();
}

class _JustificationsScreenState extends State<JustificationsScreen>
    with AutoRefreshMixin {
  late Future<List<Justification>> _future;
  JustificationStatus? _statusFilter;
  final Set<int> _reviewingIds = {};

  Role? get _role => context.read<AuthProvider>().user?.role;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void onDataSync() => _refresh();

  Future<List<Justification>> _load() async {
    final role = _role;
    if (role == null) return const [];
    final service = context.read<JustificationService>();
    if (role == Role.student) {
      return fetchAllPages(
        (page) => service.listMine(
          status: _statusFilter,
          page: page,
          size: 100,
        ),
      );
    }
    return fetchAllPages(
      (page) => service.listForReview(
        status: _statusFilter,
        page: page,
        size: 100,
      ),
    );
  }

  void _refresh() => setState(() {
        _future = _load();
      });

  Future<void> _quickReview(
    Justification item,
    JustificationStatus decision,
  ) async {
    if (_reviewingIds.contains(item.id)) return;
    setState(() => _reviewingIds.add(item.id));
    try {
      final updated = await context.read<JustificationService>().review(
            item.id,
            status: decision,
            response: decision == JustificationStatus.rejected
                ? 'Réclamation rejetée.'
                : null,
            markPresent: decision == JustificationStatus.approved,
          );
      DataSyncProvider.instance.cacheJustification(updated);
      if (!mounted) return;
      showAppMessage(
        context,
        decision == JustificationStatus.approved
            ? 'Réclamation approuvée : étudiant marqué présent.'
            : 'Réclamation rejetée.',
      );
      _refresh();
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _reviewingIds.remove(item.id));
    }
  }

  String get _basePath {
    switch (_role) {
      case Role.professor:
        return '/professor/complaints';
      case Role.admin:
        return '/admin/complaints';
      case Role.student:
      case null:
        return '/student/complaints';
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AuthProvider>().user?.role;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: const Text('Toutes'),
                          selected: _statusFilter == null,
                          onSelected: (_) {
                            setState(() => _statusFilter = null);
                            _refresh();
                          },
                        ),
                        ChoiceChip(
                          label: const Text('En attente'),
                          selected:
                              _statusFilter == JustificationStatus.pending,
                          onSelected: (_) {
                            setState(
                              () =>
                                  _statusFilter = JustificationStatus.pending,
                            );
                            _refresh();
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Approuvées'),
                          selected:
                              _statusFilter == JustificationStatus.approved,
                          onSelected: (_) {
                            setState(
                              () =>
                                  _statusFilter = JustificationStatus.approved,
                            );
                            _refresh();
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Rejetées'),
                          selected:
                              _statusFilter == JustificationStatus.rejected,
                          onSelected: (_) {
                            setState(
                              () =>
                                  _statusFilter = JustificationStatus.rejected,
                            );
                            _refresh();
                          },
                        ),
                      ],
                    ),
                  ),
                  if (role == Role.student)
                    FilledButton.icon(
                      onPressed: () async {
                        await context.push<bool>('/student/complaints/new');
                        if (mounted) _refresh();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Réclamer'),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              _refresh();
              await _future;
            },
            child: AsyncView<List<Justification>>(
              future: _future,
              onRetry: _refresh,
              loadingLabel: 'Chargement des réclamations…',
              builder: (context, rawItems) {
                final items = rawItems
                    .map(
                      (raw) =>
                          DataSyncProvider.instance
                              .cachedJustification(raw.id) ??
                          raw,
                    )
                    .where(
                      (it) =>
                          _statusFilter == null || it.status == _statusFilter,
                    )
                    .toList();

                if (items.isEmpty) {
                  return ListView(
                    children: const [
                      SizedBox(
                        height: 360,
                        child: AppEmptyView(
                          icon: Icons.description_outlined,
                          title: 'Aucune réclamation',
                        ),
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 116),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final canQuickReview = role == Role.professor &&
                        item.status == JustificationStatus.pending;
                    final busy = _reviewingIds.contains(item.id);
                    final isApproved =
                        item.status == JustificationStatus.approved;
                    final isPending =
                        item.status == JustificationStatus.pending;
                    final badgeBg = isApproved
                        ? (isDark
                            ? const Color(0x2422C55E)
                            : const Color(0xFFF0FDF4))
                        : isPending
                            ? (isDark
                                ? const Color(0x24F97316)
                                : const Color(0xFFFFF7ED))
                            : (isDark
                                ? const Color(0x24EF4444)
                                : const Color(0xFFFEF2F2));
                    final badgeFg = isApproved
                        ? (isDark
                            ? const Color(0xFF86EFAC)
                            : const Color(0xFF166534))
                        : isPending
                            ? (isDark
                                ? const Color(0xFFFDBA74)
                                : const Color(0xFF9A3412))
                            : (isDark
                                ? const Color(0xFFFCA5A5)
                                : const Color(0xFF991B1B));
                    return Card(
                      key: ValueKey('just_${item.id}_${isDark ? 'd' : 'l'}'),
                      margin: const EdgeInsets.only(bottom: 10),
                      clipBehavior: Clip.antiAlias,
                      color: scheme.surfaceContainerLow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: scheme.outlineVariant),
                      ),
                      child: InkWell(
                        onTap: () async {
                          await context.push<bool>('$_basePath/${item.id}');
                          if (mounted) _refresh();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      role != Role.student
                                          ? item.studentName
                                          : '${item.attendanceRecord.courseCode} · ${Formatters.date(item.attendanceRecord.sessionDate)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.15,
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      justificationStatusLabel(item.status),
                                      style: TextStyle(
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w500,
                                        color: badgeFg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                role != Role.student
                                    ? '${item.attendanceRecord.courseCode} · ${Formatters.date(item.attendanceRecord.sessionDate)} · ${item.studentNumber}'
                                    : item.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.2,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              if (role != Role.student) ...[
                                const SizedBox(height: 6),
                                Text(
                                  item.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.2,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ],
                              if (item.documentAvailable ||
                                  (item.attendanceRecord.sessionHasVideo &&
                                      role == Role.professor)) ...[
                                const SizedBox(height: 9),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (item.documentAvailable)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.surfaceContainer,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'Document joint',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    if (item.attendanceRecord.sessionHasVideo &&
                                        role == Role.professor)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.surfaceContainer,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'Vidéo séance',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                              if (canQuickReview) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: busy
                                            ? null
                                            : () => _quickReview(
                                                  item,
                                                  JustificationStatus.rejected,
                                                ),
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          foregroundColor: isDark
                                              ? const Color(0xFFF87171)
                                              : const Color(0xFFB91C1C),
                                          side: BorderSide(
                                            color: isDark
                                                ? const Color(0xFFF87171)
                                                : const Color(0xFFB91C1C),
                                          ),
                                          minimumSize: const Size(0, 38),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                        ),
                                        child: const Text(
                                          'Rejeter',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: busy
                                            ? null
                                            : () => _quickReview(
                                                  item,
                                                  JustificationStatus.approved,
                                                ),
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          foregroundColor: isDark
                                              ? const Color(0xFF4ADE80)
                                              : const Color(0xFF15803D),
                                          side: BorderSide(
                                            color: isDark
                                                ? const Color(0xFF4ADE80)
                                                : const Color(0xFF15803D),
                                          ),
                                          minimumSize: const Size(0, 38),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                        ),
                                        child: const Text(
                                          'Approuver',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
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
