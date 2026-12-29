import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/page_utils.dart';
import '../../models/profile.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/admin_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class GroupDetailScreen extends StatefulWidget {
  final int groupId;

  const GroupDetailScreen({super.key, required this.groupId});

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen>
    with AutoRefreshMixin {
  late Future<_GroupData> _future;

  @override
  void onDataSync() => _reload();

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_GroupData> _load() async {
    final service = context.read<AdminService>();
    final group = await service.getGroup(widget.groupId);
    final students = await fetchAllPages(
      (page) => service.groupStudents(widget.groupId, page: page, size: 100),
    );
    return _GroupData(group: group, students: students);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('Détail de la filière')),
      body: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await _future;
        },
        child: AsyncView<_GroupData>(
          future: _future,
          onRetry: _reload,
          loadingLabel: 'Chargement de la filière…',
          builder: (context, data) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
              children: [
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              data.group.name,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${data.students.length} étudiant(s)',
                              style: TextStyle(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w500,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (data.group.description != null &&
                          data.group.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          data.group.description!,
                          style: TextStyle(
                            fontSize: 13.2,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
                  child: Text(
                    'Étudiants de la filière',
                    style: TextStyle(
                      fontSize: 12.8,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (data.students.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: const AppEmptyView(
                      icon: Icons.people_outline,
                      title: 'Aucun étudiant dans cette filière',
                    ),
                  )
                else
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
                          for (var i = 0; i < data.students.length; i++) ...[
                            () {
                              final student = data.students[i];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    AppAvatar(
                                      firstName: student.user?.firstName ?? '',
                                      lastName: student.user?.lastName ?? '',
                                      radius: 19,
                                      color: isDark
                                          ? const Color(0xFF27272A)
                                          : const Color(0xFF0E1525),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            student.user?.fullName ??
                                                student.studentNumber,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: scheme.onSurface,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            student.user?.email != null
                                                ? '${student.studentNumber} · ${student.user!.email}'
                                                : student.studentNumber,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }(),
                            if (i < data.students.length - 1)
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
    );
  }
}

class _GroupData {
  final AcademicGroup group;
  final List<StudentProfile> students;

  const _GroupData({required this.group, required this.students});
}
