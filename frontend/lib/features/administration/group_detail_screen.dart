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
    setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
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
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 148),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.groups_outlined),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              data.group.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      if (data.group.description != null &&
                          data.group.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(data.group.description!),
                      ],
                      const SizedBox(height: 12),
                      StatusBadge(
                        label: '${data.students.length} étudiant(s)',
                        color: const Color(0xFF1565C0),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const SectionHeader(title: 'Étudiants de la filière'),
                if (data.students.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: AppEmptyView(
                      icon: Icons.people_outline,
                      title: 'Aucun étudiant dans cette filière',
                    ),
                  )
                else
                  ...data.students.map(
                    (student) => Card(
                      child: ListTile(
                        leading: AppAvatar(
                          firstName: student.user?.firstName ?? '',
                          lastName: student.user?.lastName ?? '',
                          radius: 20,
                          color: const Color(0xFF1565C0),
                        ),
                        title: Text(
                          student.user?.fullName ?? student.studentNumber,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(student.studentNumber),
                            if (student.user?.email != null)
                              Text(student.user!.email),
                          ],
                        ),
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
