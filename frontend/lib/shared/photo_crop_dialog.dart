import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';

import '../core/files/photo_compressor.dart';
import '../core/network/api_exception.dart';

const int maxRawPhotoInputBytes = 25 * 1024 * 1024;
const int maxFinalPhotoBytes = 5 * 1024 * 1024;

class CroppedPhotoResult {
  final XFile file;
  final Uint8List bytes;

  const CroppedPhotoResult({required this.file, required this.bytes});
}

Future<CroppedPhotoResult?> showPhotoCropDialog(
  BuildContext context,
  Uint8List rawBytes,
) async {
  if (rawBytes.isEmpty) {
    throw const ApiException('Le fichier image sélectionné est vide.');
  }
  if (rawBytes.length > maxRawPhotoInputBytes) {
    throw const ApiException(
      'L’image source dépasse 25 Mo. Veuillez choisir une photo plus légère.',
    );
  }

  final ui.Image decoded;
  try {
    final codec = await ui.instantiateImageCodec(rawBytes);
    final frame = await codec.getNextFrame();
    decoded = frame.image;
  } catch (_) {
    throw const ApiException(
      'Format d’image non reconnu. Utilisez une image JPEG ou PNG valide.',
    );
  }

  if (!context.mounted) {
    decoded.dispose();
    return null;
  }

  return showDialog<CroppedPhotoResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PhotoCropDialog(sourceImage: decoded),
  );
}

class _PhotoCropDialog extends StatefulWidget {
  final ui.Image sourceImage;

  const _PhotoCropDialog({required this.sourceImage});

  @override
  State<_PhotoCropDialog> createState() => _PhotoCropDialogState();
}

class _PhotoCropDialogState extends State<_PhotoCropDialog> {
  double _zoom = 1.0;
  Offset _pan = Offset.zero;
  double _gestureStartZoom = 1.0;
  Offset _gestureStartPan = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;
  bool _processing = false;
  String? _error;

  static const double _viewportSize = 280;
  static const int _outputSize = 600;

  double get _imgW => widget.sourceImage.width.toDouble();
  double get _imgH => widget.sourceImage.height.toDouble();

  /// Base scale so the shorter image side fills the square viewport (cover fit).
  double get _baseScale => _viewportSize / math.min(_imgW, _imgH);

  Offset _clampPan(Offset candidate, double zoom) {
    final scale = _baseScale * zoom;
    final drawnW = _imgW * scale;
    final drawnH = _imgH * scale;
    final maxDx = math.max(0.0, (drawnW - _viewportSize) / 2);
    final maxDy = math.max(0.0, (drawnH - _viewportSize) / 2);
    return Offset(
      candidate.dx.clamp(-maxDx, maxDx),
      candidate.dy.clamp(-maxDy, maxDy),
    );
  }

  void _setZoom(double newZoom) {
    final clampedZoom = newZoom.clamp(1.0, 4.0);
    setState(() {
      _zoom = clampedZoom;
      _pan = _clampPan(_pan, clampedZoom);
    });
  }

  Future<void> _confirmCrop() async {
    if (_processing) return;
    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      final scale = _baseScale * _zoom;
      final drawnW = _imgW * scale;
      final drawnH = _imgH * scale;

      // Top-left of drawn image relative to viewport top-left:
      final leftInViewport = (_viewportSize - drawnW) / 2 + _pan.dx;
      final topInViewport = (_viewportSize - drawnH) / 2 + _pan.dy;

      final srcLeft = (-leftInViewport / scale).clamp(0.0, _imgW).toDouble();
      final srcTop = (-topInViewport / scale).clamp(0.0, _imgH).toDouble();
      final srcSide = (_viewportSize / scale)
          .clamp(1.0, math.min(_imgW - srcLeft, _imgH - srcTop))
          .toDouble();

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        widget.sourceImage,
        Rect.fromLTWH(srcLeft, srcTop, srcSide, srcSide),
        Rect.fromLTWH(0, 0, _outputSize.toDouble(), _outputSize.toDouble()),
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final croppedImage = await picture.toImage(_outputSize, _outputSize);

      final compressedFile = await encodeCompressedPhoto(croppedImage);
      final compressedBytes = await compressedFile.readAsBytes();
      if (compressedBytes.length > maxFinalPhotoBytes) {
        throw const ApiException(
          'L’image reste trop volumineuse après compression (> 5 Mo).',
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(
        CroppedPhotoResult(file: compressedFile, bytes: compressedBytes),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = e is ApiException ? e.message : 'Échec du recadrage.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scale = _baseScale * _zoom;
    final drawnW = _imgW * scale;
    final drawnH = _imgH * scale;

    return AlertDialog(
      title: const Text('Recadrer la photo'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Glissez et zoomez pour centrer le visage dans le cadre.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: (details) {
                  _gestureStartZoom = _zoom;
                  _gestureStartPan = _pan;
                  _gestureStartFocal = details.localFocalPoint;
                },
                onScaleUpdate: (details) {
                  final nextZoom =
                      (_gestureStartZoom * details.scale).clamp(1.0, 4.0);
                  final delta = details.localFocalPoint - _gestureStartFocal;
                  setState(() {
                    _zoom = nextZoom;
                    _pan = _clampPan(_gestureStartPan + delta, nextZoom);
                  });
                },
                child: Container(
                  width: _viewportSize,
                  height: _viewportSize,
                  color: const Color(0xFF0F172A),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned(
                        left: (_viewportSize - drawnW) / 2 + _pan.dx,
                        top: (_viewportSize - drawnH) / 2 + _pan.dy,
                        width: drawnW,
                        height: drawnH,
                        child: RawImage(
                          image: widget.sourceImage,
                          fit: BoxFit.fill,
                        ),
                      ),
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _CropGuidePainter(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: _viewportSize,
              child: Row(
                children: [
                  const Icon(Icons.zoom_out, size: 18),
                  Expanded(
                    child: Slider(
                      value: _zoom,
                      min: 1.0,
                      max: 4.0,
                      onChanged: _processing ? null : _setZoom,
                    ),
                  ),
                  const Icon(Icons.zoom_in, size: 18),
                  IconButton(
                    tooltip: 'Réinitialiser',
                    onPressed: _processing
                        ? null
                        : () => setState(() {
                              _zoom = 1.0;
                              _pan = Offset.zero;
                            }),
                    icon: const Icon(Icons.restart_alt, size: 18),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: scheme.error, fontSize: 12.5),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _processing ? null : () => Navigator.of(context).pop(null),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _processing ? null : _confirmCrop,
          icon: _processing
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.crop_rounded, size: 18),
          label: Text(_processing ? 'Compression…' : 'Valider'),
        ),
      ],
    );
  }
}

class _CropGuidePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final overlayPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.38)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..addRect(Offset.zero & size)
      ..addOval(
        Rect.fromCenter(
          center: size.center(Offset.zero),
          width: size.width * 0.82,
          height: size.height * 0.82,
        ),
      )
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, overlayPaint);

    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawOval(
      Rect.fromCenter(
        center: size.center(Offset.zero),
        width: size.width * 0.82,
        height: size.height * 0.82,
      ),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
