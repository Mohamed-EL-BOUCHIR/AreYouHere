import 'package:flutter/material.dart';

import '../../models/complaint.dart';
import '../../models/presence.dart';
import '../../models/session.dart';
import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';
import 'admin_accounts_screen.dart';
import 'assignment_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final AppRepository _repo = AppRepository();
  int _selectedTab = 0;

  static const _accent = Color(0xFF4F46E5);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8);
    final surface = dark ? const Color(0xFF1E293B) : Colors.white;
    final muted = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final border = dark ? const Color(0xFF334155) : const Color(0xFFE6E8EC);

    final Widget page;
    switch (_selectedTab) {
      case 1:
        page = AdminAccountsScreen(onLogout: widget.onLogout);
        break;
      case 2:
        page = _repo.getUsers(roleFilter: UserRole.PROF).isEmpty
            ? const Center(child: Text('Create a teacher account first.'))
            : AssignmentScreen(embedded: true, onLogout: widget.onLogout);
        break;
      default:
        page = _buildOverview(dark);
    }

    return Scaffold(
      backgroundColor: background,
      body: page,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: border)),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedTab,
          onTap: (index) => setState(() => _selectedTab = index),
          type: BottomNavigationBarType.fixed,
          backgroundColor: surface,
          elevation: 0,
          selectedItemColor: dark ? const Color(0xFF818CF8) : _accent,
          unselectedItemColor: muted,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard_rounded),
              label: 'Dashboard',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people_outline),
              activeIcon: Icon(Icons.people),
              label: 'Accounts',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_add_alt),
              label: 'Assign',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverview(bool dark) {
    final primary = dark ? Colors.white : const Color(0xFF0F172A);
    final muted = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final students = _repo.getUsers(roleFilter: UserRole.ETUDIANT);
    final teachers = _repo.getUsers(roleFilter: UserRole.PROF);
    final byTeacher = <String, List<Presence>>{};
    final absences = <String, int>{};
    var openComplaints = 0;

    for (final teacher in teachers) {
      final records = <Presence>[];
      for (final session in _repo.getSessionsForProf(teacher.uid)) {
        if (session.statut != SessionStatus.TERMINEE) continue;
        records.addAll(_repo.getPresencesForSession(session.idSeance));
      }
      byTeacher[teacher.uid] = records;
      openComplaints += _repo
          .getComplaintsForProf(teacher.uid)
          .where((c) => c.statut == ComplaintStatus.EN_ATTENTE)
          .length;
      for (final record in records) {
        if (record.statut == PresenceStatus.ABSENT) {
          absences.update(
            record.uidEtudiant,
            (count) => count + 1,
            ifAbsent: () => 1,
          );
        }
      }
    }

    final attendance = _attendanceRate(byTeacher.values.expand((r) => r));
    final ranked = students.where((s) => (absences[s.uid] ?? 0) > 0).toList()
      ..sort((a, b) => absences[b.uid]!.compareTo(absences[a.uid]!));

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dashboard',
                            style: TextStyle(
                              color: primary,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Whole school · All recorded sessions',
                            style: TextStyle(color: muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Switch theme',
                      onPressed: () => themeNotifier.toggleTheme(),
                      icon: Icon(
                        dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        color: muted,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sign out',
                      onPressed: widget.onLogout,
                      icon: const Icon(
                        Icons.logout,
                        color: Color(0xFFE5484D),
                        size: 20,
                      ),
                    ),
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: primary,
                      foregroundColor: dark
                          ? const Color(0xFF0F172A)
                          : Colors.white,
                      child: const Text(
                        'AD',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _metric(
                        dark,
                        'Students',
                        '${students.length}',
                        'Registered accounts',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _metric(
                        dark,
                        'Teachers',
                        '${teachers.length}',
                        'Registered accounts',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _metric(
                        dark,
                        'Attendance',
                        _percent(attendance),
                        'Completed sessions',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _metric(
                        dark,
                        'Complaints',
                        '$openComplaints',
                        'Awaiting a response',
                        detailColor: dark
                            ? const Color(0xFFFBBF24)
                            : const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _card(
                  dark,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Attendance by teacher',
                        style: TextStyle(
                          color: primary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (teachers.isEmpty)
                        Text(
                          'No teachers registered yet.',
                          style: TextStyle(color: muted),
                        ),
                      for (final teacher in teachers)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _attendanceRow(
                            dark,
                            teacher.fullName,
                            _attendanceRate(
                              byTeacher[teacher.uid] ?? const <Presence>[],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Most absences',
                  style: TextStyle(
                    color: primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                _card(
                  dark,
                  child: ranked.isEmpty
                      ? Text(
                          'No absences recorded in completed sessions.',
                          style: TextStyle(color: muted),
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < ranked.take(3).length; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 18,
                                  color: dark
                                      ? const Color(0xFF334155)
                                      : const Color(0xFFE6E8EC),
                                ),
                              _absenceRow(
                                dark,
                                ranked[i],
                                absences[ranked[i].uid]!,
                              ),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double? _attendanceRate(Iterable<Presence> records) {
    final known = records.where(
      (r) =>
          r.statut == PresenceStatus.PRESENT ||
          r.statut == PresenceStatus.ABSENT,
    );
    final total = known.length;
    if (total == 0) return null;
    return known.where((r) => r.statut == PresenceStatus.PRESENT).length /
        total;
  }

  String _percent(double? rate) =>
      rate == null ? '—' : '${(rate * 100).round()}%';

  Widget _card(bool dark, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1E293B) : Colors.white,
        border: Border.all(
          color: dark ? const Color(0xFF334155) : const Color(0xFFE6E8EC),
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }

  Widget _metric(
    bool dark,
    String label,
    String value,
    String detail, {
    Color? detailColor,
  }) {
    final muted = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    return _card(
      dark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: muted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: dark ? Colors.white : const Color(0xFF0F172A),
              fontSize: 26,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: detailColor ?? muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _attendanceRow(bool dark, String name, double? rate) {
    final color = rate != null && rate < .75
        ? const Color(0xFFE5484D)
        : _accent;
    final textColor = dark ? Colors.white : const Color(0xFF0F172A);
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: textColor, fontSize: 12),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: rate ?? 0,
              minHeight: 8,
              backgroundColor: dark
                  ? const Color(0xFF334155)
                  : const Color(0xFFEEF0F3),
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 40,
          child: Text(
            _percent(rate),
            textAlign: TextAlign.end,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _absenceRow(bool dark, AppUser student, int count) {
    final initials = [student.prenom, student.nom]
        .where((s) => s.trim().isNotEmpty)
        .map((s) => s.trim()[0].toUpperCase())
        .join();
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: const Color(0xFFEEF2FF),
          foregroundColor: _accent,
          child: Text(
            initials,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            student.fullName,
            style: TextStyle(
              color: dark ? Colors.white : const Color(0xFF0F172A),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(
            '$count ${count == 1 ? 'absence' : 'absences'}',
            style: const TextStyle(
              color: Color(0xFFB91C1C),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
