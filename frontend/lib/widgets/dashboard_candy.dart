import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

/// Monochrome card featuring an animated circular attendance progress ring
/// and count-up percentage numerals.
class AttendanceRingCard extends StatelessWidget {
  final double rate; // 0..100
  final String title;
  final String subtitle;
  final Color surface;
  final Color border;
  final Color ink;
  final Color track;
  final Color text;
  final Color muted;

  const AttendanceRingCard({
    super.key,
    required this.rate,
    required this.title,
    required this.subtitle,
    required this.surface,
    required this.border,
    required this.ink,
    required this.track,
    required this.text,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = rate.clamp(0.0, 100.0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            height: 88,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: clamped),
              duration: const Duration(milliseconds: 950),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size.square(88),
                      painter: _RingPainter(
                        fraction: value / 100.0,
                        trackColor: track,
                        progressColor: ink,
                      ),
                    ),
                    Text(
                      '${value.round()}%',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: text,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.8,
                    height: 1.4,
                    color: muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color trackColor;
  final Color progressColor;

  const _RingPainter({
    required this.fraction,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 6.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    if (fraction > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * fraction.clamp(0.0, 1.0),
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor;
}

/// Shows a non-blocking, swipe-dismissible monochrome confirmation banner
/// after a session is closed. Auto-dismisses after ~2.4 seconds.
void showSessionDoneBanner(
  BuildContext context, {
  required int present,
  required int absent,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  late final OverlayEntry entry;
  var removed = false;

  void dismiss() {
    if (removed) return;
    removed = true;
    entry.remove();
  }

  entry = OverlayEntry(
    builder: (overlayContext) => _SessionDoneBanner(
      present: present,
      absent: absent,
      onDismiss: dismiss,
    ),
  );
  overlay.insert(entry);
}

class _SessionDoneBanner extends StatefulWidget {
  final int present;
  final int absent;
  final VoidCallback onDismiss;

  const _SessionDoneBanner({
    required this.present,
    required this.absent,
    required this.onDismiss,
  });

  @override
  State<_SessionDoneBanner> createState() => _SessionDoneBannerState();
}

class _SessionDoneBannerState extends State<_SessionDoneBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _autoDismiss;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..forward();
    _autoDismiss = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) _dismissAnimated();
    });
  }

  Future<void> _dismissAnimated() async {
    _autoDismiss?.cancel();
    if (!mounted) return;
    await _controller.reverse();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _autoDismiss?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xE0141418) : const Color(0xE6FFFFFF);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFF0E1525).withValues(alpha: 0.10);
    final text = isDark ? const Color(0xFFFAFAFA) : const Color(0xFF0E1525);
    final muted = isDark ? const Color(0xFFA1A1AA) : const Color(0xFF64748B);
    final okFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    final okBg = isDark ? const Color(0x2822C55E) : const Color(0xFFF0FDF4);

    final total = widget.present + widget.absent;
    final rate = total == 0 ? 0 : ((widget.present / total) * 100).round();

    final slide = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    return Positioned(
      top: MediaQuery.paddingOf(context).top + 12,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: slide,
        child: FadeTransition(
          opacity: _controller,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Dismissible(
                key: const ValueKey('session_done_banner'),
                direction: DismissDirection.horizontal,
                onDismissed: (_) {
                  _autoDismiss?.cancel();
                  widget.onDismiss();
                },
                child: Material(
                  color: Colors.transparent,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black
                                  .withValues(alpha: isDark ? 0.5 : 0.14),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                              spreadRadius: -8,
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: okBg,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                color: okFg,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Séance clôturée',
                                    style: TextStyle(
                                      fontSize: 13.8,
                                      fontWeight: FontWeight.w600,
                                      color: text,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    '${widget.present} présent(s) · ${widget.absent} absent(s) · $rate%',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: muted,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
