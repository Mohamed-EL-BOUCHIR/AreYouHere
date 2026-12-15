import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/app_repository.dart';

class UserFormScreen extends StatefulWidget {
  const UserFormScreen({super.key, this.userToEdit});

  final AppUser? userToEdit;

  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _repo = AppRepository();
  late final TextEditingController _nomController;
  late final TextEditingController _prenomController;
  late final TextEditingController _emailController;
  late UserRole _selectedRole;
  bool _isLoading = false;
  static const _accent = Color(0xFF4F46E5);
  static const _danger = Color(0xFFE5484D);

  bool get _isEdit => widget.userToEdit != null;
  bool get _isOwnAccount =>
      _isEdit && widget.userToEdit!.uid == _repo.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    final user = widget.userToEdit;
    _nomController = TextEditingController(text: user?.nom ?? '');
    _prenomController = TextEditingController(text: user?.prenom ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    _selectedRole = user?.role ?? UserRole.ETUDIANT;
  }

  @override
  void dispose() {
    _nomController.dispose();
    _prenomController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  String _roleName(UserRole role) {
    switch (role) {
      case UserRole.ETUDIANT:
        return 'Student';
      case UserRole.PROF:
        return 'Teacher';
      case UserRole.ADMIN:
        return 'Administrator';
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  String? _validateEmail(String? value) {
    final requiredError = _required(value);
    if (requiredError != null) return requiredError;
    final email = value!.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    final alreadyExists = _repo.getUsers().any(
      (user) =>
          user.uid != widget.userToEdit?.uid &&
          user.email.trim().toLowerCase() == email.toLowerCase(),
    );
    return alreadyExists ? 'An account already uses this email.' : null;
  }

  Future<void> _saveUser() async {
    if (_isLoading || !(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      final nom = _nomController.text.trim();
      final prenom = _prenomController.text.trim();
      final email = _emailController.text.trim().toLowerCase();
      if (_isEdit) {
        await _repo.updateUser(
          widget.userToEdit!.copyWith(
            nom: nom.toUpperCase(),
            prenom: prenom,
            email: email,
            role: _isOwnAccount ? widget.userToEdit!.role : _selectedRole,
          ),
        );
      } else {
        await _repo.createUser(
          nom: nom,
          prenom: prenom,
          email: email,
          role: _selectedRole,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isEdit ? 'Account updated.' : 'Account created.'),
        ),
      );
      setState(() => _isLoading = false);
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save account: $error')));
    } finally {
      if (mounted && _isLoading) setState(() => _isLoading = false);
    }
  }

  InputDecoration _decoration({
    required String hint,
    required IconData icon,
    required Color surface,
    required Color muted,
    required Color border,
  }) {
    OutlineInputBorder outline(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: muted, fontSize: 14),
      prefixIcon: Icon(icon, color: muted, size: 20),
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: outline(border),
      enabledBorder: outline(border),
      disabledBorder: outline(border),
      focusedBorder: outline(_accent, 1.5),
      errorBorder: outline(_danger),
      focusedErrorBorder: outline(_danger, 1.5),
      errorMaxLines: 2,
    );
  }

  Widget _label(String label, Color color) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8);
    final surface = dark ? const Color(0xFF1E293B) : Colors.white;
    final primary = dark ? Colors.white : const Color(0xFF0F172A);
    final muted = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final border = dark ? const Color(0xFF334155) : const Color(0xFFE6E8EC);
    final buttonText = dark ? const Color(0xFF0F172A) : Colors.white;
    final fieldStyle = TextStyle(color: primary, fontSize: 15);

    InputDecoration decoration(String hint, IconData icon) => _decoration(
      hint: hint,
      icon: icon,
      surface: surface,
      muted: muted,
      border: border,
    );

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: primary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          'Accounts',
          style: TextStyle(
            color: primary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF312E81)
                              : const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          _isEdit
                              ? Icons.edit_outlined
                              : Icons.person_add_alt_1_outlined,
                          color: dark ? const Color(0xFFA5B4FC) : _accent,
                          size: 26,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _isEdit ? 'Edit account' : 'Add account',
                      style: TextStyle(
                        color: primary,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isEdit ? 'Update the account information below.' : 'Create a student, teacher or administrator account.',
                      style: TextStyle(color: muted, fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: surface,
                        border: Border.all(color: border),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Account information',
                            style: TextStyle(
                              color: primary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 20),
                          _label('First name', muted),
                          TextFormField(
                            controller: _prenomController,
                            enabled: !_isLoading,
                            style: fieldStyle,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: decoration(
                              'e.g. Ahmed',
                              Icons.person_outline,
                            ),
                            validator: _required,
                          ),
                          const SizedBox(height: 16),
                          _label('Last name', muted),
                          TextFormField(
                            controller: _nomController,
                            enabled: !_isLoading,
                            style: fieldStyle,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: decoration(
                              'e.g. Alami',
                              Icons.person_outline,
                            ),
                            validator: _required,
                          ),
                          const SizedBox(height: 16),
                          _label('Academic email', muted),
                          TextFormField(
                            controller: _emailController,
                            enabled: !_isLoading,
                            style: fieldStyle,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.done,
                            autocorrect: false,
                            decoration: decoration(
                              'name@uca.ac.ma',
                              Icons.mail_outline,
                            ),
                            validator: _validateEmail,
                          ),
                          const SizedBox(height: 16),
                          _label('Account role', muted),
                          DropdownButtonFormField<UserRole>(
                            value: _selectedRole,
                            isExpanded: true,
                            dropdownColor: surface,
                            style: fieldStyle,
                            iconEnabledColor: muted,
                            decoration: decoration(
                              'Choose a role',
                              Icons.shield_outlined,
                            ),
                            items: UserRole.values
                                .map(
                                  (role) => DropdownMenuItem<UserRole>(
                                    value: role,
                                    child: Text(_roleName(role)),
                                  ),
                                )
                                .toList(),
                            onChanged: _isLoading || _isOwnAccount
                                ? null
                                : (role) {
                                    if (role != null) {
                                      setState(() => _selectedRole = role);
                                    }
                                  },
                          ),
                          if (_isOwnAccount) ...[
                            const SizedBox(height: 8),
                            Text(
                              'You cannot change the role of your active account.',
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: buttonText,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _isLoading ? null : _saveUser,
                        child: _isLoading
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: muted,
                                ),
                              )
                            : Text(
                                _isEdit ? 'Save changes' : 'Create account',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primary,
                          side: BorderSide(color: border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _isLoading
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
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
      ),
    );
  }
}
