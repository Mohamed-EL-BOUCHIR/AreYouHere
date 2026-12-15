import 'package:flutter/material.dart';

/// App logo icon matching the Lucide `scan-face` SVG.
class ScanFaceIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final double strokeWidth;

  const ScanFaceIcon({
    super.key,
    this.size = 24.0,
    this.color,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = color ?? IconTheme.of(context).color ?? Colors.black;

    return CustomPaint(
      size: Size(size, size),
      painter: _ScanFacePainter(color: iconColor, strokeWidth: strokeWidth),
    );
  }
}

class _ScanFacePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _ScanFacePainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * (size.width / 24.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final scaleX = size.width / 24.0;
    final scaleY = size.height / 24.0;

    // Corner 1: M3 7V5a2 2 0 0 1 2-2h2
    final path1 = Path()
      ..moveTo(3 * scaleX, 7 * scaleY)
      ..lineTo(3 * scaleX, 5 * scaleY)
      ..arcToPoint(Offset(5 * scaleX, 3 * scaleY), radius: Radius.circular(2 * scaleX), clockwise: true)
      ..lineTo(7 * scaleX, 3 * scaleY);

    // Corner 2: M17 3h2a2 2 0 0 1 2 2v2
    final path2 = Path()
      ..moveTo(17 * scaleX, 3 * scaleY)
      ..lineTo(19 * scaleX, 3 * scaleY)
      ..arcToPoint(Offset(21 * scaleX, 5 * scaleY), radius: Radius.circular(2 * scaleX), clockwise: true)
      ..lineTo(21 * scaleX, 7 * scaleY);

    // Corner 3: M21 17v2a2 2 0 0 1-2 2h-2
    final path3 = Path()
      ..moveTo(21 * scaleX, 17 * scaleY)
      ..lineTo(21 * scaleX, 19 * scaleY)
      ..arcToPoint(Offset(19 * scaleX, 21 * scaleY), radius: Radius.circular(2 * scaleX), clockwise: true)
      ..lineTo(17 * scaleX, 21 * scaleY);

    // Corner 4: M7 21H5a2 2 0 0 1-2-2v-2
    final path4 = Path()
      ..moveTo(7 * scaleX, 21 * scaleY)
      ..lineTo(5 * scaleX, 21 * scaleY)
      ..arcToPoint(Offset(3 * scaleX, 19 * scaleY), radius: Radius.circular(2 * scaleX), clockwise: true)
      ..lineTo(3 * scaleX, 17 * scaleY);

    // Mouth: M8 14s1.5 2 4 2 4-2 4-2
    final mouthPath = Path()
      ..moveTo(8 * scaleX, 14 * scaleY)
      ..cubicTo(
        9.5 * scaleX, 16 * scaleY,
        10.5 * scaleX, 16 * scaleY,
        12 * scaleX, 16 * scaleY,
      )
      ..cubicTo(
        13.5 * scaleX, 16 * scaleY,
        14.5 * scaleX, 14 * scaleY,
        16 * scaleX, 14 * scaleY,
      );

    canvas.drawPath(path1, paint);
    canvas.drawPath(path2, paint);
    canvas.drawPath(path3, paint);
    canvas.drawPath(path4, paint);
    canvas.drawPath(mouthPath, paint);

    // Eyes: dots at M9 9, M15 9
    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final dotRadius = (strokeWidth * 0.7) * scaleX;
    canvas.drawCircle(Offset(9 * scaleX, 9 * scaleY), dotRadius, dotPaint);
    canvas.drawCircle(Offset(15 * scaleX, 9 * scaleY), dotRadius, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _ScanFacePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}
