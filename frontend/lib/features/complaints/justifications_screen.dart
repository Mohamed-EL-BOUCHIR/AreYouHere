import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/justification.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/justification_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class JustificationsScreen extends StatefulWidget {
  const JustificationsScreen({super.key});

  @override
  State<JustificationsScreen> createState() => _JustificationsScreenState();
}

class _JustificationsScreenState extends State<JustificationsScreen> {
  late Future<List<Justification>> _future;
  JustificationStatus? _statusFilter;

  Role? get _role => context.read<AuthProvider>().user?.role;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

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

  void _refresh() => setState(() => _future = _load());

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
    final role = context.read<AuthProvider>().user?.role;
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
                          selected: _statusFilter == JustificationStatus.pending,
                          onSelected: (_) {
                            setState(
                              () => _statusFilter = JustificationStatus.pending,
                            );
                            _refresh();
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Approuvées'),
                          selected: _statusFilter == JustificationStatus.approved,
                          onSelected: (_) {
                            setState(
                              () => _statusFilter = JustificationStatus.approved,
                            );
                            _refresh();
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Rejetées'),
                          selected: _statusFilter == JustificationStatus.rejected,
                          onSelected: (_) {
                            setState(
                              () => _statusFilter = JustificationStatus.rejected,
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
                        final changed = await context.push<bool>(
                          '/student/complaints/new',
                        );
                        if (changed == true) _refresh();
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
            onRefresh: () async => _refresh(),
            child: AsyncView<List<Justification>>(
              future: _future,
              onRetry: _refresh,
              loadingLabel: 'Chargement des réclamations…',
              builder: (context, items) {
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
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.description_outlined,
                          color: justificationStatusColor(item.status),
                        ),
                        title: Text(
                          '${item.attendanceRecord.courseCode} • '
                          '${Formatters.date(item.attendanceRecord.sessionDate)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (role != Role.student) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${item.studentName} (${item.studentNumber})',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ],
                            const SizedBox(height: 2),
                            Text(
                              item.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                StatusBadge(
                                  label: justificationStatusLabel(item.status),
                                  color: justificationStatusColor(item.status),
                                ),
                                if (item.documentAvailable)
                                  const StatusBadge(
                                    label: 'Document',
                                    color: Color(0xFF00695C),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          final changed = await context.push<bool>(
                            '$_basePath/${item.id}',
                          );
                          if (changed == true) _refresh();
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
