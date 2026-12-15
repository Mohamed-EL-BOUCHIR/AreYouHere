import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';

class AssignmentScreen extends StatefulWidget {
  const AssignmentScreen({super.key, this.embedded = false, this.onLogout});

  final bool embedded;
  final VoidCallback? onLogout;

  @override
  State<AssignmentScreen> createState() => _AssignmentScreenState();
}

class _AssignmentScreenState extends State<AssignmentScreen> {
  final _repo = AppRepository();
  final _search = TextEditingController();
  final Set<String> _selected = {};
  final Set<String> _saved = {};
  String? _teacherId;
  bool _saving = false;
  static const _accent = Color(0xFF4F46E5);

  @override
  void initState() {
    super.initState();
    final teachers = _repo.getUsers(roleFilter: UserRole.PROF);
    if (teachers.isNotEmpty) _loadTeacher(teachers.first.uid);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _loadTeacher(String uid) {
    _teacherId = uid;
    final ids = _repo.getAssignedStudentsForProf(uid).map((s) => s.uid);
    _selected
      ..clear()
      ..addAll(ids);
    _saved
      ..clear()
      ..addAll(_selected);
  }

  bool get _dirty =>
      _selected.length != _saved.length || !_selected.containsAll(_saved);

  Future<void> _chooseTeacher(String? uid) async {
    if (uid == null || uid == _teacherId || _saving) return;
    if (_dirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Discard unsaved changes?'),
          content: const Text(
            'Save your assignments before switching teachers, or discard the changes.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    setState(() => _loadTeacher(uid));
  }

  Future<void> _save() async {
    final teacher = _teacherId;
    if (teacher == null || _saving || !_dirty) return;
    final selected = _selected.toList();
    if (selected.isEmpty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove all assignments?'),
          content: const Text(
            'No students will remain assigned to this teacher.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove all'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted || _saving || _teacherId != teacher) {
        return;
      }
    }
    setState(() => _saving = true);
    try {
      await _repo.updateProfAssignments(teacher, selected);
      if (!mounted) return;
      setState(() {
        _saved
          ..clear()
          ..addAll(selected);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Assignments saved successfully.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save assignments: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _initials(AppUser user) {
    final s = [user.prenom, user.nom]
        .where((n) => n.trim().isNotEmpty)
        .map((n) => n.trim()[0].toUpperCase())
        .join();
    return s.isEmpty ? '?' : s;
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
    final teachers = _repo.getUsers(roleFilter: UserRole.PROF);
    final students = _repo.getUsers(roleFilter: UserRole.ETUDIANT);
    final teacherExists = teachers.any((t) => t.uid == _teacherId);
    final query = _search.text.trim().toLowerCase();
    final visible = students
        .where((s) => '${s.fullName} ${s.email}'.toLowerCase().contains(query))
        .toList();
    final admin = _repo.currentUser;

    OutlineInputBorder inputBorder(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c),
    );
    InputDecoration decoration({String? hint, IconData? icon}) =>
        InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: muted, fontSize: 13),
          filled: true,
          fillColor: surface,
          prefixIcon: icon == null ? null : Icon(icon, color: muted, size: 20),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: inputBorder(border),
          enabledBorder: inputBorder(border),
          focusedBorder: inputBorder(_accent),
        );

    final content = ColoredBox(
      color: bg,
      child: SafeArea(
        bottom: !widget.embedded,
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
                      if (!widget.embedded)
                        IconButton(
                          tooltip: 'Back to accounts',
                          onPressed: _saving
                              ? null
                              : () => Navigator.of(context).pop(),
                          icon: Icon(Icons.arrow_back, color: primary),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Assign students',
                              style: TextStyle(
                                color: primary,
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Manage teacher–student assignments',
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
                      if (widget.onLogout != null)
                        IconButton(
                          tooltip: 'Sign out',
                          onPressed: _saving ? null : widget.onLogout,
                          icon: const Icon(
                            Icons.logout,
                            color: Color(0xFFE5484D),
                            size: 20,
                          ),
                        ),
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: primary,
                        foregroundColor: bg,
                        child: Text(
                          admin == null ? 'AD' : _initials(admin),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (teachers.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          'Create a teacher account first.',
                          style: TextStyle(color: muted),
                        ),
                      ),
                    )
                  else ...[
                    Text(
                      'Teacher',
                      style: TextStyle(
                        color: muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InputDecorator(
                      decoration: decoration(icon: Icons.school_outlined),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: teacherExists ? _teacherId : null,
                          isExpanded: true,
                          isDense: true,
                          dropdownColor: surface,
                          style: TextStyle(color: primary, fontSize: 14),
                          items: teachers
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t.uid,
                                  child: Text(
                                    t.fullName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: _saving ? null : _chooseTeacher,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _search,
                      enabled: !_saving,
                      style: TextStyle(color: primary),
                      decoration: decoration(
                        hint: 'Search students',
                        icon: Icons.search,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_selected.length} of ${students.length} selected',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed:
                              _saving || !teacherExists || students.isEmpty
                              ? null
                              : () => setState(
                                  () => _selected.addAll(
                                    students.map((s) => s.uid),
                                  ),
                                ),
                          style: TextButton.styleFrom(
                            foregroundColor: actionColor,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: const Text('Select all'),
                        ),
                        TextButton(
                          onPressed: _saving || _selected.isEmpty
                              ? null
                              : () => setState(() => _selected.clear()),
                          style: TextButton.styleFrom(
                            foregroundColor: actionColor,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                    Expanded(
                      child: visible.isEmpty
                          ? Center(
                              child: Text(
                                students.isEmpty
                                    ? 'No students registered.'
                                    : 'No matching students.',
                                style: TextStyle(color: muted),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.only(bottom: 12),
                              itemCount: visible.length,
                              separatorBuilder: (_, index) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, i) {
                                final student = visible[i];
                                final checked = _selected.contains(student.uid);
                                return Material(
                                  color: checked
                                      ? (dark
                                            ? const Color(0xFF252B55)
                                            : const Color(0xFFEEF2FF))
                                      : surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(
                                      color: checked ? _accent : border,
                                      width: checked ? 2 : 1,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: CheckboxListTile(
                                    value: checked,
                                    activeColor: _accent,
                                    checkColor: Colors.white,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    secondary: CircleAvatar(
                                      radius: 20,
                                      backgroundColor: const Color(0xFFEEF2FF),
                                      foregroundColor: _accent,
                                      child: Text(
                                        _initials(student),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      student.fullName,
                                      style: TextStyle(
                                        color: primary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                    subtitle: Text(
                                      student.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                    onChanged: _saving || !teacherExists
                                        ? null
                                        : (v) => setState(() {
                                            if (v == true) {
                                              _selected.add(student.uid);
                                            } else {
                                              _selected.remove(student.uid);
                                            }
                                          }),
                                  ),
                                );
                              },
                            ),
                    ),
                    if (_dirty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Unsaved changes',
                          style: TextStyle(
                            color: dark
                                ? const Color(0xFFFBBF24)
                                : const Color(0xFFB45309),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _saving || !teacherExists || !_dirty
                            ? null
                            : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: bg,
                          disabledBackgroundColor: border,
                          disabledForegroundColor: muted,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _saving
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: bg,
                                ),
                              )
                            : Text(
                                _dirty
                                    ? 'Save ${_selected.length} ${_selected.length == 1 ? 'student' : 'students'}'
                                    : 'Assignments up to date',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return widget.embedded
        ? content
        : Scaffold(backgroundColor: bg, body: content);
  }
}
