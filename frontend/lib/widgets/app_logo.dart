import 'package:flutter/material.dart';

/// Monochrome vector mark based on `web/scan-face.svg`.
/// Adapts its container and stroke polarity to the active light/dark theme.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFFF4F4F5) : const Color(0xFF0E1525);
    final fgColor = isDark ? const Color(0xFF09090B) : const Color(0xFFFAFAFA);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFF0E1525).withValues(alpha: 0.08);
    final radius = size * 0.25;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.18),
            blurRadius: size * 0.42,
            offset: Offset(0, size * 0.16),
            spreadRadius: -size * 0.14,
          ),
        ],
      ),
      child: CustomPaint(
        size: Size.square(size),
        painter: _ScanFacePainter(color: fgColor),
      ),
    );
  }
}

class _ScanFacePainter extends CustomPainter {
  final Color color;

  const _ScanFacePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    // Matches the 24x24 Lucide scan-face path centered inside the squircle.
    final iconSize = size.width * 0.54;
    final offset = (size.width - iconSize) / 2;
    final scale = iconSize / 24.0;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.translate(offset, offset);
    canvas.scale(scale);

    // Top-left corner: M3 7V5a2 2 0 0 1 2-2h2
    final tl = Path()
      ..moveTo(3, 7)
      ..lineTo(3, 5)
      ..arcToPoint(const Offset(5, 3), radius: const Radius.circular(2))
      ..lineTo(7, 3);
    canvas.drawPath(tl, paint);

    // Top-right corner: M17 3h2a2 2 0 0 1 2 2v2
    final tr = Path()
      ..moveTo(17, 3)
      ..lineTo(19, 3)
      ..arcToPoint(const Offset(21, 5), radius: const Radius.circular(2))
      ..lineTo(21, 7);
    canvas.drawPath(tr, paint);

    // Bottom-right corner: M21 17v2a2 2 0 0 1-2 2h-2
    final br = Path()
      ..moveTo(21, 17)
      ..lineTo(21, 19)
      ..arcToPoint(const Offset(19, 21), radius: const Radius.circular(2))
      ..lineTo(17, 21);
    canvas.drawPath(br, paint);

    // Bottom-left corner: M7 21H5a2 2 0 0 1-2-2v-2
    final bl = Path()
      ..moveTo(7, 21)
      ..lineTo(5, 21)
      ..arcToPoint(const Offset(3, 19), radius: const Radius.circular(2))
      ..lineTo(3, 17);
    canvas.drawPath(bl, paint);

    // Smile: M8 14s1.5 2 4 2 4-2 4-2
    final smile = Path()
      ..moveTo(8, 14)
      ..cubicTo(8, 14, 9.5, 16, 12, 16)
      ..cubicTo(14.5, 16, 16, 14, 16, 14);
    canvas.drawPath(smile, paint);

    // Eyes: M9 9h.01 and M15 9h.01
    canvas.drawLine(const Offset(9, 9), const Offset(9.01, 9), paint);
    canvas.drawLine(const Offset(15, 9), const Offset(15.01, 9), paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScanFacePainter oldDelegate) =>
      oldDelegate.color != color;
}
