import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/app_logo.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final _pageController = PageController();
  late final AnimationController _gridController;
  late final AnimationController _orbitController;
  int _page = 0;
  int _matchedCount = 0;
  Timer? _scanTimer;

  static const _matchedOrder = [0, 2, 4, 1, 5];

  @override
  void initState() {
    super.initState();
    _gridController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 32),
    )..repeat();
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _pageController.dispose();
    _gridController.dispose();
    _orbitController.dispose();
    super.dispose();
  }

  void _startFaceScan() {
    _scanTimer?.cancel();
    setState(() => _matchedCount = 0);
    _scanTimer = Timer.periodic(const Duration(milliseconds: 420), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_matchedCount < _matchedOrder.length) {
        setState(() => _matchedCount++);
      } else {
        timer.cancel();
      }
    });
  }

  void _finish() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/login');
    }
  }

  void _next() {
    if (_page < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF09090B) : const Color(0xFFFAFAFA);
    final surface = isDark ? const Color(0xFF111114) : const Color(0xFFFFFFFF);
    final soft = isDark ? const Color(0xFF18181B) : const Color(0xFFF4F4F5);
    final ink = isDark ? const Color(0xFFF4F4F5) : const Color(0xFF0E1525);
    final inkContrast =
        isDark ? const Color(0xFF09090B) : const Color(0xFFFFFFFF);
    final text = isDark ? const Color(0xFFFAFAFA) : const Color(0xFF0E1525);
    final muted = isDark ? const Color(0xFFA1A1AA) : const Color(0xFF64748B);
    final subtle = isDark ? const Color(0xFF71717A) : const Color(0xFF94A3B8);
    final border = isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7);
    final okFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    final okBg = isDark ? const Color(0x2822C55E) : const Color(0xFFF0FDF4);

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          // Subtle drifting dot grid
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _gridController,
                  builder: (context, _) => CustomPaint(
                    painter: _OnboardingGridPainter(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.11)
                          : const Color(0xFF0E1525).withValues(alpha: 0.11),
                      progress: _gridController.value,
                    ),
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top bar: Skip button
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      AnimatedOpacity(
                        opacity: _page == 2 ? 0.0 : 1.0,
                        duration: const Duration(milliseconds: 220),
                        child: IgnorePointer(
                          ignoring: _page == 2,
                          child: TextButton(
                            onPressed: _finish,
                            style: TextButton.styleFrom(
                              foregroundColor: muted,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                            ),
                            child: const Text(
                              'Passer',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Swipeable slides
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (index) {
                      setState(() => _page = index);
                      if (index == 1) _startFaceScan();
                    },
                    children: [
                      // Slide 1: Brand Hero
                      _SlideLayout(
                        kicker: 'AREYOUHERE',
                        title: 'Les présences,\nsans effort.',
                        subtitle:
                            'Une plateforme universitaire calme et rapide pour suivre chaque séance en temps réel.',
                        textColor: text,
                        mutedColor: muted,
                        subtleColor: subtle,
                        visual: SizedBox(
                          width: 210,
                          height: 210,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 152,
                                height: 152,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: border.withValues(alpha: 0.7),
                                  ),
                                ),
                              ),
                              AnimatedBuilder(
                                animation: _orbitController,
                                builder: (context, _) => Transform.rotate(
                                  angle:
                                      _orbitController.value * 2 * math.pi,
                                  child: SizedBox(
                                    width: 204,
                                    height: 204,
                                    child: Stack(
                                      children: [
                                        CustomPaint(
                                          size: const Size.square(204),
                                          painter: _DashedCirclePainter(
                                            color: isDark
                                                ? Colors.white
                                                    .withValues(alpha: 0.14)
                                                : const Color(0xFF0E1525)
                                                    .withValues(alpha: 0.14),
                                          ),
                                        ),
                                        Align(
                                          alignment: Alignment.topCenter,
                                          child: Transform.translate(
                                            offset: const Offset(0, -3.5),
                                            child: Container(
                                              width: 7,
                                              height: 7,
                                              decoration: BoxDecoration(
                                                color: ink,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const AppLogo(size: 88),
                            ],
                          ),
                        ),
                      ),

                      // Slide 2: AI Video + Voice Attendance
                      _SlideLayout(
                        kicker: 'RECONNAISSANCE',
                        title: 'Vidéo IA, voix\nou manuel.',
                        subtitle:
                            'Filmez la salle, utilisez la reconnaissance vocale ou cochez manuellement en un geste.',
                        textColor: text,
                        mutedColor: muted,
                        subtleColor: subtle,
                        visual: _DetectionShowcaseCard(
                          surface: surface,
                          soft: soft,
                          ink: ink,
                          inkContrast: inkContrast,
                          text: text,
                          muted: muted,
                          subtle: subtle,
                          border: border,
                          okFg: okFg,
                          okBg: okBg,
                          matchedOrder: _matchedOrder,
                          matchedCount: _matchedCount,
                          waveAnimation: _gridController,
                        ),
                      ),

                      // Slide 3: Unified Management
                      _SlideLayout(
                        kicker: 'SUIVI COMPLET',
                        title: 'Tout est au\nmême endroit.',
                        subtitle:
                            'Admin, professeur ou étudiant : consultez les statistiques et gérez les réclamations sans papier.',
                        textColor: text,
                        mutedColor: muted,
                        subtleColor: subtle,
                        visual: _CardStackVisual(
                          isDark: isDark,
                          text: text,
                          muted: muted,
                          ink: ink,
                          border: border,
                          okFg: okFg,
                          okBg: okBg,
                        ),
                      ),
                    ],
                  ),
                ),

                // Bottom controls: morphing dots + CTA
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < 3; i++)
                            GestureDetector(
                              onTap: () => _pageController.animateToPage(
                                i,
                                duration: const Duration(milliseconds: 380),
                                curve: Curves.easeOutCubic,
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 320),
                                curve: Curves.easeOutCubic,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                width: _page == i ? 26 : 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: _page == i
                                      ? ink
                                      : border,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          onPressed: _next,
                          style: FilledButton.styleFrom(
                            backgroundColor: ink,
                            foregroundColor: inkContrast,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _page == 2 ? 'Commencer' : 'Continuer',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ],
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

class _SlideLayout extends StatelessWidget {
  final String kicker;
  final String title;
  final String subtitle;
  final Color textColor;
  final Color mutedColor;
  final Color subtleColor;
  final Widget visual;

  const _SlideLayout({
    required this.kicker,
    required this.title,
    required this.subtitle,
    required this.textColor,
    required this.mutedColor,
    required this.subtleColor,
    required this.visual,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(height: 260, child: Center(child: visual)),
          const SizedBox(height: 24),
          Text(
            kicker,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.w500,
              letterSpacing: 1.1,
              color: subtleColor,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.1,
              height: 1.1,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 290),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.48,
                color: mutedColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetectionShowcaseCard extends StatelessWidget {
  final Color surface;
  final Color soft;
  final Color ink;
  final Color inkContrast;
  final Color text;
  final Color muted;
  final Color subtle;
  final Color border;
  final Color okFg;
  final Color okBg;
  final List<int> matchedOrder;
  final int matchedCount;
  final Animation<double> waveAnimation;

  const _DetectionShowcaseCard({
    required this.surface,
    required this.soft,
    required this.ink,
    required this.inkContrast,
    required this.text,
    required this.muted,
    required this.subtle,
    required this.border,
    required this.okFg,
    required this.okBg,
    required this.matchedOrder,
    required this.matchedCount,
    required this.waveAnimation,
  });

  @override
  Widget build(BuildContext context) {
    final activeSet = matchedOrder.take(matchedCount).toSet();
    return Container(
      width: 256,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEF4444),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'VIDÉO IA · VOIX',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: text,
                    ),
                  ),
                ],
              ),
              AnimatedBuilder(
                animation: waveAnimation,
                builder: (context, _) {
                  final phase = waveAnimation.value * math.pi * 24;
                  return Row(
                    children: List.generate(4, (i) {
                      final h = 5.0 +
                          (math.sin(phase + i * 1.1).abs() * 8.0);
                      return Container(
                        width: 2.4,
                        height: h,
                        margin: const EdgeInsets.only(left: 2.5),
                        decoration: BoxDecoration(
                          color: muted,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: List.generate(6, (idx) {
              final matched = activeSet.contains(idx);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: matched ? surface : soft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: matched ? ink : border,
                        width: matched ? 1.3 : 1,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.person_outline_rounded,
                        size: 20,
                        color: matched ? text : subtle,
                      ),
                    ),
                  ),
                  Positioned(
                    top: -4,
                    right: -4,
                    child: AnimatedScale(
                      scale: matched ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: ink,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 10,
                          color: inkContrast,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$matchedCount/6 détectés',
                style: TextStyle(
                  fontSize: 11.5,
                  color: muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: okBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'En direct',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: okFg,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardStackVisual extends StatelessWidget {
  final bool isDark;
  final Color text;
  final Color muted;
  final Color ink;
  final Color border;
  final Color okFg;
  final Color okBg;

  const _CardStackVisual({
    required this.isDark,
    required this.text,
    required this.muted,
    required this.ink,
    required this.border,
    required this.okFg,
    required this.okBg,
  });

  @override
  Widget build(BuildContext context) {
    final glassBg = isDark
        ? const Color(0xB8141418)
        : const Color(0xB8FFFFFF);
    final glassBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFF0E1525).withValues(alpha: 0.09);

    return SizedBox(
      width: 266,
      height: 214,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Transform.rotate(
              angle: -0.05,
              child: _GlassMiniCard(
                bg: glassBg,
                border: glassBorder,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Réclamation',
                          style: TextStyle(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w600,
                            color: text,
                          ),
                        ),
                        Text(
                          'Certificat joint · MOB302',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: okBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Approuvée',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: okFg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 66,
            left: 4,
            right: 4,
            child: Transform.rotate(
              angle: 0.03,
              child: _GlassMiniCard(
                bg: glassBg,
                border: glassBorder,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Séance clôturée',
                          style: TextStyle(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w600,
                            color: text,
                          ),
                        ),
                        Text(
                          'Vidéo archivée · 28/30',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                    Text(
                      '93%',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 124,
            left: 0,
            right: 0,
            child: Transform.rotate(
              angle: -0.015,
              child: _GlassMiniCard(
                bg: glassBg,
                border: glassBorder,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Taux de présence',
                              style: TextStyle(
                                fontSize: 12.8,
                                fontWeight: FontWeight.w600,
                                color: text,
                              ),
                            ),
                            Text(
                              'Algorithmique & C',
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        ),
                        Text(
                          '91%',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.6,
                            color: text,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        height: 4,
                        color: border,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: 0.91,
                          child: Container(color: ink),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassMiniCard extends StatelessWidget {
  final Color bg;
  final Color border;
  final Widget child;

  const _GlassMiniCard({
    required this.bg,
    required this.border,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  final Color color;

  const _DashedCirclePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final radius = size.width / 2;
    final center = Offset(radius, radius);
    const dashCount = 36;
    const sweep = (2 * math.pi) / dashCount;
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweep,
        sweep * 0.48,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _OnboardingGridPainter extends CustomPainter {
  final Color color;
  final double progress;

  const _OnboardingGridPainter({
    required this.color,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 28.0;
    final shift = progress * spacing;
    final center = Offset(size.width * 0.5, size.height * 0.40);
    final maxRx = size.width * 0.72;
    final maxRy = size.height * 0.58;
    final paint = Paint()..style = PaintingStyle.fill;

    for (double y = -spacing + shift;
        y <= size.height + spacing;
        y += spacing) {
      for (double x = -spacing + shift;
          x <= size.width + spacing;
          x += spacing) {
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
  bool shouldRepaint(covariant _OnboardingGridPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
