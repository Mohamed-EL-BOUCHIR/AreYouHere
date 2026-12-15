import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/one_dark_theme.dart';

class CameraSimulationWidget extends StatefulWidget {
  final String title;
  final String subtitle;
  final bool isScanningMode;
  final bool showFaceBoxes;
  final Function(String photoPath)? onPhotoCaptured;
  final VoidCallback? onScanTriggered;

  const CameraSimulationWidget({
    super.key,
    required this.title,
    required this.subtitle,
    this.isScanningMode = false,
    this.showFaceBoxes = false,
    this.onPhotoCaptured,
    this.onScanTriggered,
  });

  @override
  State<CameraSimulationWidget> createState() => _CameraSimulationWidgetState();
}

class _CameraSimulationWidgetState extends State<CameraSimulationWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scanAnimation;

  final List<Rect> _detectedFaceBoxes = [];
  bool _isScanning = false;
  int _capturedIndex = 0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _scanAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(_animController);

    _generateMockFaceBoxes();
  }

  void _generateMockFaceBoxes() {
    _detectedFaceBoxes.clear();

    if (widget.isScanningMode) {
      // Multiple faces in classroom view
      _detectedFaceBoxes.addAll([
        const Rect.fromLTWH(0.18, 0.25, 0.22, 0.25),
        const Rect.fromLTWH(0.55, 0.20, 0.24, 0.26),
        const Rect.fromLTWH(0.35, 0.52, 0.20, 0.22),
      ]);
    } else {
      // Single centered face for enrollment
      _detectedFaceBoxes.add(const Rect.fromLTWH(0.30, 0.25, 0.40, 0.45));
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _capturePhoto() {
    _capturedIndex++;
    final mockPath = 'captured_photo_$_capturedIndex.jpg';

    if (widget.onPhotoCaptured != null) {
      widget.onPhotoCaptured!(mockPath);
    }

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('📸 Photo n°$_capturedIndex capturée avec succès !'),
        backgroundColor: OneDarkColors.green,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _triggerScan() {
    setState(() {
      _isScanning = true;
    });

    _generateMockFaceBoxes();

    if (widget.onScanTriggered != null) {
      widget.onScanTriggered!();
    }

    Timer(const Duration(milliseconds: 1200), () {
      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header info
        Container(
          padding: const EdgeInsets.all(12),
          color: isDark ? OneDarkColors.darkSurface : OneDarkColors.lightCard,
          child: Row(
            children: [
              const Icon(Icons.camera_alt, color: OneDarkColors.blue, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        fontFamily: 'monospace',
                      ),
                    ),
                    Text(
                      widget.subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? OneDarkColors.darkTextMuted : OneDarkColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.isScanningMode)
                ElevatedButton.icon(
                  onPressed: _isScanning ? null : _triggerScan,
                  icon: const Icon(Icons.center_focus_strong, size: 16),
                  label: Text(_isScanning ? 'Analyse...' : 'Scanner'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
            ],
          ),
        ),

        // Camera Viewport
        Container(
          height: 280,
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _isScanning ? OneDarkColors.green : OneDarkColors.blue,
              width: 2,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Dark background with camera grid pattern
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CustomPaint(
                  painter: GridBackgroundPainter(),
                ),
              ),

              // Simulated live face shapes & bounding boxes (only if showFaceBoxes is enabled)
              if (widget.showFaceBoxes)
                LayoutBuilder(
                  builder: (context, constraints) {
                    return Stack(
                      children: _detectedFaceBoxes.map((rectFraction) {
                        final left = rectFraction.left * constraints.maxWidth;
                        final top = rectFraction.top * constraints.maxHeight;
                        final width = rectFraction.width * constraints.maxWidth;
                        final height = rectFraction.height * constraints.maxHeight;

                        return Positioned(
                          left: left,
                          top: top,
                          width: width,
                          height: height,
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _isScanning ? OneDarkColors.green : OneDarkColors.yellow,
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  top: 4,
                                  left: 4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    color: Colors.black.withValues(alpha: 0.7),
                                    child: Text(
                                      _isScanning ? 'TensorFlow FaceNet 94%' : 'Visage détecté',
                                      style: TextStyle(
                                        color: _isScanning ? OneDarkColors.green : OneDarkColors.yellow,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),

              // Animated Scanning Laser Line (only if showFaceBoxes is enabled)
              if (widget.showFaceBoxes)
                AnimatedBuilder(
                animation: _scanAnimation,
                builder: (context, child) {
                  return Positioned(
                    top: _scanAnimation.value * 270,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: _isScanning ? OneDarkColors.green : OneDarkColors.cyan,
                        boxShadow: [
                          BoxShadow(
                            color: (_isScanning ? OneDarkColors.green : OneDarkColors.cyan).withOpacity(0.8),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              // Camera HUD Overlay Details
              Positioned(
                bottom: 8,
                left: 12,
                right: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: const [
                          Icon(Icons.circle, color: OneDarkColors.red, size: 8),
                          SizedBox(width: 6),
                          Text(
                            'LIVE FLUTTER CAM',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        widget.isScanningMode ? '${_detectedFaceBoxes.length} Visages en vue' : 'Prise de vue 1:1',
                        style: const TextStyle(
                          color: OneDarkColors.blue,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Controls bar if Enrollment mode
        if (!widget.isScanningMode)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _capturePhoto,
                    icon: const Icon(Icons.camera_rounded),
                    label: const Text('Prendre une photo'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: OneDarkColors.blue,
                      foregroundColor: Colors.black,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => _capturePhoto(),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Galerie'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class GridBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1E222A)
      ..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);

    final linePaint = Paint()
      ..color = const Color(0xFF2C313A)
      ..strokeWidth = 1.0;

    const step = 30.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
