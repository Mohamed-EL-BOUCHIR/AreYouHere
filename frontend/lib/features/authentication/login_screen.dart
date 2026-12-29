import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../shared/qr_scanner_dialog.dart';
import '../../widgets/app_logo.dart';

class _LoginPalette {
  final Color bg;
  final Color surface;
  final Color ink;
  final Color inkContrast;
  final Color text;
  final Color textMuted;
  final Color textSubtle;
  final Color border;
  final Color danger;
  final Color dangerBg;
  final Color dangerBorder;

  const _LoginPalette({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.inkContrast,
    required this.text,
    required this.textMuted,
    required this.textSubtle,
    required this.border,
    required this.danger,
    required this.dangerBg,
    required this.dangerBorder,
  });

  factory _LoginPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return _LoginPalette(
        bg: const Color(0xFF09090B),
        surface: const Color(0xFF111114),
        ink: const Color(0xFFF4F4F5),
        inkContrast: const Color(0xFF09090B),
        text: const Color(0xFFFAFAFA),
        textMuted: const Color(0xFFA1A1AA),
        textSubtle: const Color(0xFF71717A),
        border: const Color(0xFF27272A),
        danger: const Color(0xFFFCA5A5),
        dangerBg: const Color(0x24B91C1C),
        dangerBorder: const Color(0x47F87171),
      );
    }
    return const _LoginPalette(
      bg: Color(0xFFFAFAFA),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF0E1525),
      inkContrast: Color(0xFFFFFFFF),
      text: Color(0xFF0E1525),
      textMuted: Color(0xFF64748B),
      textSubtle: Color(0xFF94A3B8),
      border: Color(0xFFE4E4E7),
      danger: Color(0xFFB91C1C),
      dangerBg: Color(0xFFFEF2F2),
      dangerBorder: Color(0xFFFECACA),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _loading = false;
  String? _error;
  int _logoTapCount = 0;
  DateTime? _lastLogoTap;

  void _onLogoTap() {
    final now = DateTime.now();
    if (_lastLogoTap == null ||
        now.difference(_lastLogoTap!) > const Duration(milliseconds: 1500)) {
      _logoTapCount = 1;
    } else {
      _logoTapCount++;
    }
    _lastLogoTap = now;
    if (_logoTapCount >= 3) {
      _logoTapCount = 0;
      context.push('/onboarding');
    }
  }

  @override
  void initState() {
    super.initState();
    _loadRememberedData();
  }

  Future<void> _loadRememberedData() async {
    final auth = context.read<AuthProvider>();
    final remember = await auth.readRememberMe();
    final email = await auth.readRememberedEmail();
    if (mounted && remember) {
      setState(() {
        _rememberMe = true;
        if (email != null && email.isNotEmpty) {
          _emailController.text = email;
        }
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _formatHost(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return url;
    return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();
    auth.clearSessionMessage();
    try {
      await auth.saveRememberMe(
        remember: _rememberMe,
        email: _emailController.text.trim(),
      );
      await auth.login(
        _emailController.text.trim(),
        _passwordController.text,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Connexion impossible. Vérifiez vos identifiants.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _scanQrCode() async {
    final scannedUrl = await QrScannerDialog.scan(context);
    if (scannedUrl == null || !mounted) return;
    try {
      await context.read<AuthProvider>().updateBaseUrl(scannedUrl);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backend configuré : $scannedUrl')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message
                  : 'Adresse du backend invalide.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _configureServer() async {
    final auth = context.read<AuthProvider>();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _ServerConfigDialog(
        initialUrl: auth.baseUrl,
      ),
    );
    if (result == null || !mounted) return;
    if (result == _ServerConfigDialog.scanQrSentinel) {
      await _scanQrCode();
      return;
    }
    try {
      await auth.updateBaseUrl(result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backend configuré : ${auth.baseUrl}')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message
                  : 'Adresse du backend invalide.',
            ),
          ),
        );
      }
    }
  }

  InputDecoration _inputDecoration(
    _LoginPalette p, {
    String? hintText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(color: p.textSubtle, fontSize: 14.5),
      filled: true,
      fillColor: p.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.ink, width: 1.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.danger, width: 1.2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = _LoginPalette.of(context);
    final displayMessage = _error ?? auth.sessionMessage;

    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: _AnimatedDotGrid(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.11)
                    : const Color(0xFF0E1525).withValues(alpha: 0.12),
              ),
            ),
          ),
          SafeArea(
            child: Column(
          children: [
            // Quiet top-right theme toggle
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Changer le thème',
                    style: IconButton.styleFrom(
                      foregroundColor: p.textMuted,
                      minimumSize: const Size(34, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      isDark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      size: 18,
                    ),
                    onPressed: () =>
                        context.read<ThemeProvider>().toggleTheme(context),
                  ),
                ],
              ),
            ),

            // Centered minimal form
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 348),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: GestureDetector(
                              onTap: _onLogoTap,
                              child: const AppLogo(size: 56),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            AppConfig.appName,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.7,
                              height: 1.2,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Connectez-vous à votre espace',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: p.textMuted,
                            ),
                          ),
                          const SizedBox(height: 32),

                          if (displayMessage != null) ...[
                            _MessageBox(
                              message: displayMessage,
                              textColor: p.danger,
                              backgroundColor: p.dangerBg,
                              borderColor: p.dangerBorder,
                              icon: _error != null
                                  ? Icons.error_outline_rounded
                                  : Icons.info_outline_rounded,
                            ),
                            const SizedBox(height: 18),
                          ],

                          Text(
                            'Email',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            style: TextStyle(fontSize: 14.5, color: p.text),
                            onChanged: (_) {
                              if (_error != null) {
                                setState(() => _error = null);
                              }
                            },
                            decoration: _inputDecoration(
                              p,
                              hintText: 'prenom.nom@uca.ac.ma',
                            ),
                            validator: Validators.email,
                          ),
                          const SizedBox(height: 16),

                          Text(
                            'Mot de passe',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            style: TextStyle(fontSize: 14.5, color: p.text),
                            onChanged: (_) {
                              if (_error != null) {
                                setState(() => _error = null);
                              }
                            },
                            onFieldSubmitted: (_) =>
                                _loading ? null : _submit(),
                            decoration: _inputDecoration(
                              p,
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Afficher le mot de passe'
                                    : 'Masquer le mot de passe',
                                iconSize: 17,
                                color: p.textSubtle,
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) => Validators.required(
                              value,
                              field: 'Le mot de passe',
                            ),
                          ),
                          const SizedBox(height: 14),

                          GestureDetector(
                            onTap: _loading
                                ? null
                                : () => setState(
                                      () => _rememberMe = !_rememberMe,
                                    ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: Checkbox(
                                    value: _rememberMe,
                                    activeColor: p.ink,
                                    checkColor: p.inkContrast,
                                    side: BorderSide(color: p.border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    onChanged: _loading
                                        ? null
                                        : (val) => setState(
                                              () => _rememberMe = val ?? false,
                                            ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Se souvenir de moi',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: p.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),

                          SizedBox(
                            height: 44,
                            child: FilledButton(
                              onPressed: _loading ? null : _submit,
                              style: FilledButton.styleFrom(
                                backgroundColor: p.ink,
                                foregroundColor: p.inkContrast,
                                disabledBackgroundColor:
                                    p.ink.withValues(alpha: 0.72),
                                disabledForegroundColor: p.inkContrast,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: -0.1,
                                ),
                              ),
                              child: _loading
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          height: 15,
                                          width: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: p.inkContrast,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Text('Connexion...'),
                                      ],
                                    )
                                  : const Text('Se connecter'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Quiet footer server configuration link
            Padding(
              padding: const EdgeInsets.only(bottom: 18, top: 6),
              child: TextButton.icon(
                onPressed: _loading ? null : _configureServer,
                style: TextButton.styleFrom(
                  foregroundColor: p.textSubtle,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.dns_outlined, size: 13),
                label: Text(
                  _formatHost(auth.baseUrl),
                  style: const TextStyle(
                    fontSize: 12,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
        ],
      ),
    );
  }
}

class _AnimatedDotGrid extends StatefulWidget {
  final Color color;

  const _AnimatedDotGrid({required this.color});

  @override
  State<_AnimatedDotGrid> createState() => _AnimatedDotGridState();
}

class _AnimatedDotGridState extends State<_AnimatedDotGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _DotGridPainter(
            color: widget.color,
            progress: _controller.value,
          ),
        ),
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  final Color color;
  final double progress;

  const _DotGridPainter({
    required this.color,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 28.0;
    final shift = progress * spacing;
    final center = Offset(size.width * 0.5, size.height * 0.42);
    final maxRx = size.width * 0.68;
    final maxRy = size.height * 0.62;
    final paint = Paint()..style = PaintingStyle.fill;

    for (double y = -spacing + shift; y <= size.height + spacing; y += spacing) {
      for (double x = -spacing + shift; x <= size.width + spacing; x += spacing) {
        final dx = (x - center.dx) / maxRx;
        final dy = (y - center.dy) / maxRy;
        final dist = dx * dx + dy * dy;
        if (dist >= 1.0) continue;
        final fade = (1.0 - dist).clamp(0.0, 1.0);
        paint.color = color.withValues(alpha: color.a * fade * fade);
        canvas.drawCircle(Offset(x, y), 1.15, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class _ServerConfigDialog extends StatefulWidget {
  static const scanQrSentinel = '__SCAN_QR__';

  final String initialUrl;

  const _ServerConfigDialog({required this.initialUrl});

  @override
  State<_ServerConfigDialog> createState() => _ServerConfigDialogState();
}

class _ServerConfigDialogState extends State<_ServerConfigDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _LoginPalette.of(context);

    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Adresse du backend',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Émulateur : 10.0.2.2:8000 · Téléphone : IP_DU_PC:8000',
                style: TextStyle(fontSize: 12.5, color: p.textMuted),
              ),
              const SizedBox(height: 16),
              Text(
                'URL de base',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _controller,
                keyboardType: TextInputType.url,
                style: TextStyle(
                  fontSize: 13.5,
                  fontFamily: 'monospace',
                  color: p.text,
                ),
                decoration: InputDecoration(
                  hintText: 'http://10.0.2.2:8000',
                  filled: true,
                  fillColor: p.bg,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: p.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: p.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: p.ink, width: 1.2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.text,
                      side: BorderSide(color: p.border),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 15),
                    label: const Text(
                      'Scanner QR',
                      style: TextStyle(fontSize: 13),
                    ),
                    onPressed: () => Navigator.of(context)
                        .pop(_ServerConfigDialog.scanQrSentinel),
                  ),
                  Row(
                    children: [
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: p.textMuted,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, 36),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          'Annuler',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 6),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: p.ink,
                          foregroundColor: p.inkContrast,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        onPressed: () =>
                            Navigator.of(context).pop(_controller.text),
                        child: const Text(
                          'Enregistrer',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  final String message;
  final Color textColor;
  final Color backgroundColor;
  final Color borderColor;
  final IconData icon;

  const _MessageBox({
    required this.message,
    required this.textColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: textColor, size: 16),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: textColor,
                fontSize: 13.2,
                height: 1.38,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
