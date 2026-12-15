import 'package:flutter/material.dart';

import '../../models/presence.dart';
import '../../models/session.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';

class StudentCreateComplaintScreen extends StatefulWidget {
  final Presence presence;
  final AttendanceSession session;

  const StudentCreateComplaintScreen({
    super.key,
    required this.presence,
    required this.session,
  });

  @override
  State<StudentCreateComplaintScreen> createState() =>
      _StudentCreateComplaintScreenState();
}

class _StudentCreateComplaintScreenState
    extends State<StudentCreateComplaintScreen> {
  final _formKey = GlobalKey<FormState>();
  final _motifController = TextEditingController();
  bool _isSubmitting = false;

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

  @override
  void dispose() {
    _motifController.dispose();
    super.dispose();
  }

  String _date(DateTime value) {
    final date = value.toLocal();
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Future<void> _submitComplaint() async {
    if (_isSubmitting || !(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);
    try {
      await AppRepository().submitComplaint(
        idPresence: widget.presence.idPresence,
        motif: _motifController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your complaint has been sent to your teacher.'),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFB91C1C),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  OutlineInputBorder _inputBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color),
  );

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final title = session.title?.trim();
    final teacher = AppRepository().getUserById(session.uidProf);
    final teacherName = teacher?.fullName ?? session.profNom ?? 'your teacher';
    final lastName = teacher?.nom.trim();
    final recipient = lastName != null && lastName.isNotEmpty
        ? 'Prof. $lastName'
        : teacherName;
    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          foregroundColor: _primary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back),
          ),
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
              constraints: const BoxConstraints(maxWidth: 560),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 44)
                            .clamp(0.0, double.infinity)
                            .toDouble(),
                      ),
                      child: IntrinsicHeight(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Send a complaint',
                                style: TextStyle(
                                  color: _primary,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${title == null || title.isEmpty ? 'Attendance session' : title}, ${_date(session.dateHeureClient)}',
                                style: TextStyle(color: _muted, fontSize: 14),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Teacher: $teacherName',
                                style: TextStyle(color: _muted, fontSize: 13),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                'What happened?',
                                style: TextStyle(
                                  color: _muted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _motifController,
                                enabled: !_isSubmitting,
                                minLines: 7,
                                maxLines: 7,
                                maxLength: 300,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                style: TextStyle(color: _primary, fontSize: 15),
                                decoration: InputDecoration(
                                  hintText: 'Explain why you believe this absence is incorrect…',
                                  hintStyle: TextStyle(
                                    color: _muted,
                                    fontSize: 14,
                                  ),
                                  counterStyle: TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                  ),
                                  filled: true,
                                  fillColor: _surface,
                                  contentPadding: const EdgeInsets.all(14),
                                  border: _inputBorder(_border),
                                  enabledBorder: _inputBorder(_border),
                                  focusedBorder: _inputBorder(_accent),
                                  errorBorder: _inputBorder(
                                    const Color(0xFFE5484D),
                                  ),
                                  focusedErrorBorder: _inputBorder(
                                    const Color(0xFFE5484D),
                                  ),
                                  disabledBorder: _inputBorder(_border),
                                ),
                                validator: (value) {
                                  final text = value?.trim() ?? '';
                                  if (text.isEmpty) {
                                    return 'Please explain what happened.';
                                  }
                                  if (text.length < 10) {
                                    return 'Please enter at least 10 characters.';
                                  }
                                  if (text.length > 300) {
                                    return 'Use no more than 300 characters.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Your teacher will review your complaint and update your attendance if appropriate.',
                                style: TextStyle(
                                  color: _muted,
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                              ),
                              const Spacer(),
                              const SizedBox(height: 24),
                              SizedBox(
                                height: 50,
                                child: ElevatedButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : _submitComplaint,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _primary,
                                    foregroundColor: _background,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: _isSubmitting
                                      ? SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: _muted,
                                          ),
                                        )
                                      : Text(
                                          'Send to $recipient',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 50,
                                child: OutlinedButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => Navigator.of(context).pop(),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: _surface,
                                    foregroundColor: _primary,
                                    side: BorderSide(color: _border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: const Text(
                                    'Cancel',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
