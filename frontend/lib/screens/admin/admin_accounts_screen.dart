import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';
import 'assignment_screen.dart';
import 'facial_enrollment_screen.dart';
import 'user_form_screen.dart';

class AdminAccountsScreen extends StatefulWidget {
  const AdminAccountsScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<AdminAccountsScreen> createState() => _AdminAccountsScreenState();
}

enum _AccountAction { enroll, assign, delete }

class _AdminAccountsScreenState extends State<AdminAccountsScreen> {
  final AppRepository _repo = AppRepository();
  final TextEditingController _searchController = TextEditingController();
  UserRole _role = UserRole.ETUDIANT;
  String _query = '';
  bool _deleting = false;

  static const _accent = Color(0xFF4F46E5);
  static const _danger = Color(0xFFE5484D);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openForm([AppUser? user]) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => UserFormScreen(userToEdit: user)));
    if (mounted) setState(() {});
  }

  Future<void> _openEnrollment(AppUser user) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FacialEnrollmentScreen(student: user)),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openAssignments() async {
    if (_repo.getUsers(roleFilter: UserRole.PROF).isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a teacher account first.')),
      );
      return;
    }
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AssignmentScreen()));
    if (mounted) setState(() {});
  }

  Future<void> _confirmDelete(AppUser user) async {
    if (_deleting || user.uid == _repo.currentUser?.uid) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account?'),
        content: Text(
          'Delete ${user.fullName}? Their assignments and enrollment will also be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: _danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _deleting) return;
    setState(() => _deleting = true);
    try {
      await _repo.deleteUser(user.uid);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${user.fullName} deleted.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete account: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  String _initials(AppUser user) {
    String first(String value) =>
        value.trim().isEmpty ? '' : value.trim().characters.first;
    final initials = '${first(user.prenom)}${first(user.nom)}'.toUpperCase();
    return initials.isEmpty ? '?' : initials;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8);
    final surface = dark ? const Color(0xFF1E293B) : Colors.white;
    final primary = dark ? Colors.white : const Color(0xFF0F172A);
    final muted = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final border = dark ? const Color(0xFF334155) : const Color(0xFFE6E8EC);
    final actionColor = dark ? const Color(0xFFA5B4FC) : _accent;
    final students = _repo.getUsers(roleFilter: UserRole.ETUDIANT);
    final teachers = _repo.getUsers(roleFilter: UserRole.PROF);
    final assignments = _repo.getAssignments();
    final query = _query.trim().toLowerCase();
    final users = _repo.getUsers(roleFilter: _role).where((user) {
      return '${user.fullName} ${user.nom} ${user.prenom} ${user.email}'
          .toLowerCase()
          .contains(query);
    }).toList();
    final admin = _repo.currentUser;

    // The parent AdminDashboardScreen owns the bottom navigation bar.
    return ColoredBox(
      color: bg,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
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
                              'Accounts',
                              style: TextStyle(
                                color: primary,
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${teachers.length} teachers, ${students.length} students',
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
                          color: _danger,
                          size: 20,
                        ),
                      ),
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: primary,
                        foregroundColor: dark
                            ? const Color(0xFF0F172A)
                            : Colors.white,
                        child: Text(
                          admin == null ? 'AD' : _initials(admin),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF172033)
                          : const Color(0xFFE9EBEF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        _roleTab(
                          UserRole.ETUDIANT,
                          'Students',
                          surface,
                          primary,
                          muted,
                        ),
                        _roleTab(
                          UserRole.PROF,
                          'Teachers',
                          surface,
                          primary,
                          muted,
                        ),
                        _roleTab(
                          UserRole.ADMIN,
                          'Admins',
                          surface,
                          primary,
                          muted,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    style: TextStyle(color: primary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search by name or email',
                      hintStyle: TextStyle(color: muted, fontSize: 13),
                      prefixIcon: Icon(Icons.search, color: muted, size: 20),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: Icon(Icons.close, color: muted, size: 18),
                            ),
                      filled: true,
                      fillColor: surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: _accent),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: users.isEmpty
                        ? Center(
                            child: Text(
                              query.isEmpty
                                  ? 'No accounts in this category.'
                                  : 'No matching accounts.',
                              style: TextStyle(color: muted),
                            ),
                          )
                        : ListView(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: border),
                                ),
                                child: Column(
                                  children: [
                                    for (var i = 0; i < users.length; i++) ...[
                                      if (i > 0)
                                        Divider(height: 1, color: border),
                                      _accountRow(
                                        users[i],
                                        dark: dark,
                                        primary: primary,
                                        muted: muted,
                                        actionColor: actionColor,
                                        assignedCount: assignments
                                            .where(
                                              (a) =>
                                                  users[i].role ==
                                                      UserRole.ETUDIANT
                                                  ? a.uidEtudiant ==
                                                        users[i].uid
                                                  : a.uidProf == users[i].uid,
                                            )
                                            .length,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () => _openForm(),
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text(
                        'Add account',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: dark
                            ? const Color(0xFF0F172A)
                            : Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleTab(
    UserRole role,
    String label,
    Color surface,
    Color primary,
    Color muted,
  ) {
    final selected = role == _role;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? surface : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () => setState(() => _role = role),
            child: SizedBox(
              height: 36,
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? primary : muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _accountRow(
    AppUser user, {
    required bool dark,
    required Color primary,
    required Color muted,
    required Color actionColor,
    required int assignedCount,
  }) {
    final isStudent = user.role == UserRole.ETUDIANT;
    final isTeacher = user.role == UserRole.PROF;
    final photos = isStudent ? _repo.getStudentPhotos(user.uid).length : 0;
    final isEnrolled = photos >= 5 && photos <= 10;
    final isCurrent = user.uid == _repo.currentUser?.uid;
    final assignmentLabel = isStudent
        ? (assignedCount == 0
              ? 'No teacher yet'
              : '$assignedCount ${assignedCount == 1 ? 'teacher' : 'teachers'} assigned')
        : isTeacher
        ? '$assignedCount ${assignedCount == 1 ? 'student' : 'students'} assigned'
        : 'Administrator';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFEEF2FF),
            foregroundColor: _accent,
            child: Text(
              _initials(user),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: TextStyle(
                    color: primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                Text(
                  assignmentLabel,
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                if (isStudent) ...[
                  const SizedBox(height: 3),
                  Text(
                    isEnrolled
                        ? 'Enrolled · $photos photos'
                        : 'Enrollment required · $photos photos',
                    style: TextStyle(
                      color: isEnrolled
                          ? (dark
                                ? const Color(0xFF86EFAC)
                                : const Color(0xFF15803D))
                          : (dark
                                ? const Color(0xFFFBBF24)
                                : const Color(0xFFB45309)),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          TextButton(
            onPressed: () => _openForm(user),
            style: TextButton.styleFrom(
              foregroundColor: actionColor,
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            child: const Text(
              'Edit',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          if (!isCurrent || isStudent || isTeacher)
            PopupMenuButton<_AccountAction>(
              tooltip: 'Account actions',
              icon: Icon(Icons.more_vert, color: muted, size: 20),
              color: dark ? const Color(0xFF1E293B) : Colors.white,
              onSelected: (action) async {
                switch (action) {
                  case _AccountAction.enroll:
                    await _openEnrollment(user);
                    break;
                  case _AccountAction.assign:
                    await _openAssignments();
                    break;
                  case _AccountAction.delete:
                    await _confirmDelete(user);
                    break;
                }
              },
              itemBuilder: (_) => [
                if (isStudent)
                  PopupMenuItem(
                    value: _AccountAction.enroll,
                    child: Text(
                      isEnrolled ? 'Manage enrollment' : 'Enroll face',
                    ),
                  ),
                if (isStudent || isTeacher)
                  const PopupMenuItem(
                    value: _AccountAction.assign,
                    child: Text('Manage assignments'),
                  ),
                if (!isCurrent)
                  PopupMenuItem(
                    value: _AccountAction.delete,
                    enabled: !_deleting,
                    child: const Text(
                      'Delete account',
                      style: TextStyle(color: _danger),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
