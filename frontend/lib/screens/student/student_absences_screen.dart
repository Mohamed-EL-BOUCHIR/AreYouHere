import 'package:flutter/material.dart';

import '../../models/complaint.dart';
import '../../models/presence.dart';
import '../../models/session.dart';
import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';
import 'student_create_complaint_screen.dart';
import 'student_notifications_screen.dart';

class StudentAbsencesScreen extends StatefulWidget {
  final AppUser studentUser;
  final VoidCallback onLogout;

  const StudentAbsencesScreen({
    super.key,
    required this.studentUser,
    required this.onLogout,
  });

  @override
  State<StudentAbsencesScreen> createState() => _StudentAbsencesScreenState();
}

class _StudentAbsencesScreenState extends State<StudentAbsencesScreen> {
  final AppRepository _repo = AppRepository();
  String _teacherFilter = '';
  static const _accent = Color(0xFF4F46E5);
  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _background =>
      _dark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8);
  Color get _surface => _dark ? const Color(0xFF1E293B) : Colors.white;
  Color get _primary => _dark ? Colors.white : const Color(0xFF0F172A);
  Color get _muted => _dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get _border =>
      _dark ? const Color(0xFF334155) : const Color(0xFFE6E8EC);
  Color get _accentText => _dark ? const Color(0xFFA5B4FC) : _accent;

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            StudentNotificationsScreen(studentUser: widget.studentUser),
      ),
    );
    _refresh();
  }

  Future<void> _openComplaint(
    Presence presence,
    AttendanceSession session,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            StudentCreateComplaintScreen(presence: presence, session: session),
      ),
    );
    _refresh();
  }

  String _initials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    return words
        .take(2)
        .map((w) => String.fromCharCode(w.runes.first).toUpperCase())
        .join();
  }

  String _date(DateTime date) {
    final local = date.toLocal();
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
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '${local.day} ${months[local.month - 1]} ${local.year} · $time';
  }

  String _title(AttendanceSession session) {
    final title = session.title?.trim() ?? '';
    return title.isEmpty ? 'Attendance session' : title;
  }

  String _teacherName(AttendanceSession session) =>
      _repo.getUserById(session.uidProf)?.fullName ??
      session.profNom ??
      'Teacher';

  bool _canComplain(Map<String, dynamic> record) {
    final p = record['presence'] as Presence;
    final s = record['session'] as AttendanceSession;
    // Preserve existing UI behavior: display an existing complaint instead of a new button.
    return s.statut == SessionStatus.TERMINEE &&
        p.statut == PresenceStatus.ABSENT &&
        record['complaint'] == null;
  }

  @override
  Widget build(BuildContext context) {
    final all = _repo
        .getStudentPresencesWithSession(widget.studentUser.uid)
        .where(
          (r) =>
              (r['session'] as AttendanceSession).statut ==
              SessionStatus.TERMINEE,
        )
        .toList();
    final present = all
        .where(
          (r) => (r['presence'] as Presence).statut == PresenceStatus.PRESENT,
        )
        .length;
    final absent = all
        .where(
          (r) => (r['presence'] as Presence).statut == PresenceStatus.ABSENT,
        )
        .length;
    final decided = present + absent;
    final rate = decided == 0 ? '—' : '${(100 * present / decided).round()}%';
    final unread = _repo
        .getNotificationsForUser(widget.studentUser.uid)
        .where((n) => !n.lue)
        .length;
    final teachers = <String, String>{};
    for (final row in all) {
      final session = row['session'] as AttendanceSession;
      if (session.uidProf.isNotEmpty) {
        teachers[session.uidProf] = _teacherName(session);
      }
    }
    for (final assignment in _repo.getAssignments()) {
      if (assignment.uidEtudiant == widget.studentUser.uid) {
        final teacher = _repo.getUserById(assignment.uidProf);
        if (teacher != null) teachers[teacher.uid] = teacher.fullName;
      }
    }
    final filter = teachers.containsKey(_teacherFilter) ? _teacherFilter : '';
    final filtered = all
        .where(
          (r) =>
              filter.isEmpty ||
              (r['session'] as AttendanceSession).uidProf == filter,
        )
        .toList();
    final actionable = all.where(_canComplain).toList();
    final recent = actionable.isEmpty ? null : actionable.first;
    final history = filtered
        .where(
          (r) =>
              recent == null ||
              (r['presence'] as Presence).idPresence !=
                  (recent['presence'] as Presence).idPresence,
        )
        .toList();
    final firstName = widget.studentUser.prenom.trim();

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hi ${firstName.isEmpty ? 'student' : firstName}',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: _primary,
                              letterSpacing: -.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$absent ${absent == 1 ? 'absence' : 'absences'} · All recorded sessions',
                            style: TextStyle(fontSize: 13, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: _openNotifications,
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            Icons.notifications_none_rounded,
                            color: _muted,
                            size: 23,
                          ),
                          if (unread > 0)
                            Positioned(
                              top: -5,
                              right: -6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE5484D),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  unread > 99 ? '99+' : '$unread',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Account options',
                      color: _surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      onSelected: (value) {
                        if (value == 'theme') {
                          themeNotifier.toggleTheme();
                        } else if (value == 'logout') {
                          widget.onLogout();
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'theme',
                          child: Row(
                            children: [
                              Icon(
                                _dark
                                    ? Icons.light_mode_outlined
                                    : Icons.dark_mode_outlined,
                                color: _muted,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                _dark ? 'Light mode' : 'Dark mode',
                                style: TextStyle(color: _primary),
                              ),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'logout',
                          child: Row(
                            children: [
                              Icon(Icons.logout, color: Color(0xFFE5484D)),
                              SizedBox(width: 10),
                              Text(
                                'Sign out',
                                style: TextStyle(color: Color(0xFFE5484D)),
                              ),
                            ],
                          ),
                        ),
                      ],
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: _primary,
                        foregroundColor: _background,
                        child: Text(
                          _initials(widget.studentUser.fullName),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _metric('Attendance', rate)),
                    const SizedBox(width: 8),
                    Expanded(child: _metric('Absences', '$absent')),
                    const SizedBox(width: 8),
                    Expanded(child: _metric('Sessions', '${all.length}')),
                  ],
                ),
                if (recent != null) ...[
                  const SizedBox(height: 16),
                  _card(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Absence to review',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _recordHeader(recent),
                        const SizedBox(height: 12),
                        _action(
                          'Send a complaint',
                          () => _openComplaint(
                            recent['presence'] as Presence,
                            recent['session'] as AttendanceSession,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Attendance by teacher',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (teachers.isEmpty)
                        Text(
                          'No teachers or attendance records yet.',
                          style: TextStyle(color: _muted, fontSize: 13),
                        ),
                      for (final entry in teachers.entries) ...[
                        _teacherRate(entry.key, entry.value, all),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Session history',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _primary,
                  ),
                ),
                const SizedBox(height: 10),
                _card(
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: filter,
                      isExpanded: true,
                      dropdownColor: _surface,
                      iconEnabledColor: _muted,
                      style: TextStyle(fontSize: 14, color: _primary),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('All teachers'),
                        ),
                        ...teachers.entries.map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _teacherFilter = value ?? ''),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 0,
                  ),
                ),
                const SizedBox(height: 12),
                if (history.isEmpty)
                  _card(
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Column(
                        children: [
                          Icon(
                            Icons.event_note_outlined,
                            size: 30,
                            color: _muted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            filtered.isEmpty
                                ? 'No completed sessions yet'
                                : 'No other sessions',
                            style: TextStyle(
                              color: _primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            filtered.isEmpty
                                ? 'Attendance records will appear here.'
                                : 'This absence is shown above.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  _card(
                    Column(
                      children: [
                        for (var i = 0; i < history.length; i++) ...[
                          if (i > 0) Divider(color: _border, height: 22),
                          _record(history[i]),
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

  Widget _card(
    Widget child, {
    EdgeInsetsGeometry padding = const EdgeInsets.all(14),
  }) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: _surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _border),
    ),
    child: child,
  );

  Widget _metric(String label, String value) => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: _muted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: _primary,
            ),
          ),
        ),
      ],
    ),
    padding: const EdgeInsets.all(12),
  );

  Widget _action(String label, VoidCallback onPressed) => SizedBox(
    height: 50,
    width: double.infinity,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: _primary,
        foregroundColor: _background,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
  );

  Widget _teacherRate(String uid, String name, List<Map<String, dynamic>> all) {
    final rows = all
        .where((r) => (r['session'] as AttendanceSession).uidProf == uid)
        .toList();
    final present = rows
        .where(
          (r) => (r['presence'] as Presence).statut == PresenceStatus.PRESENT,
        )
        .length;
    final absent = rows
        .where(
          (r) => (r['presence'] as Presence).statut == PresenceStatus.ABSENT,
        )
        .length;
    final rate = present + absent == 0 ? null : present / (present + absent);
    return Row(
      children: [
        Expanded(
          flex: 4,
          child: Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _primary, fontSize: 13),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 5,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: rate ?? 0.0,
              minHeight: 8,
              color: rate != null && rate < .75
                  ? const Color(0xFFE5484D)
                  : _accent,
              backgroundColor: _dark
                  ? const Color(0xFF334155)
                  : const Color(0xFFEEF0F3),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 40,
          child: Text(
            rate == null ? '—' : '${(rate * 100).round()}%',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: _primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _recordHeader(Map<String, dynamic> row) {
    final p = row['presence'] as Presence;
    final s = row['session'] as AttendanceSession;
    final title = _title(s);
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: const Color(0xFFEEF2FF),
          foregroundColor: _accent,
          child: Text(
            _initials(title),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: _primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _teacherName(s),
                style: TextStyle(color: _muted, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                _date(s.dateHeureClient),
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        _status(p.statut),
      ],
    );
  }

  Widget _status(PresenceStatus status) {
    switch (status) {
      case PresenceStatus.PRESENT:
        return _pill(
          'Present',
          const Color(0xFF15803D),
          const Color(0xFFDCFCE7),
        );
      case PresenceStatus.ABSENT:
        return _pill(
          'Absent',
          const Color(0xFFB91C1C),
          const Color(0xFFFEE2E2),
        );
      case PresenceStatus.A_VERIFIER:
        return _pill(
          'To review',
          const Color(0xFF92400E),
          const Color(0xFFFEF3C7),
        );
    }
  }

  Widget _pill(String text, Color foreground, Color background) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(100),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: foreground,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _record(Map<String, dynamic> row) {
    final complaint = row['complaint'] as Complaint?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _recordHeader(row),
        if (complaint != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Your complaint',
                      style: TextStyle(
                        color: _primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (complaint.statut == ComplaintStatus.EN_ATTENTE)
                      _pill(
                        'Pending',
                        const Color(0xFF92400E),
                        const Color(0xFFFEF3C7),
                      )
                    else if (complaint.statut == ComplaintStatus.ACCEPTEE)
                      _pill(
                        'Accepted',
                        const Color(0xFF15803D),
                        const Color(0xFFDCFCE7),
                      )
                    else
                      _pill(
                        'Rejected',
                        const Color(0xFFB91C1C),
                        const Color(0xFFFEE2E2),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  complaint.motif,
                  style: TextStyle(color: _primary, fontSize: 13),
                ),
                if (complaint.reponseProf?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Teacher response: ${complaint.reponseProf}',
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ] else if (_canComplain(row)) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _openComplaint(
                row['presence'] as Presence,
                row['session'] as AttendanceSession,
              ),
              child: Text(
                'Send a complaint',
                style: TextStyle(
                  color: _accentText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
