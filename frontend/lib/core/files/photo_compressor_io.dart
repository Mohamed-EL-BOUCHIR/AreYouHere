import 'dart:io';
import 'dart:ui' as ui;

import 'package:cross_file/cross_file.dart';

import '../network/api_exception.dart';

const int _maxPhotoBytes = 5 * 1024 * 1024;

Future<XFile> encodeCompressedPhoto(ui.Image image) async {
  var current = image;
  for (final targetSide in const [600, 440, 320]) {
    if (current.width > targetSide || current.height > targetSide) {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImageRect(
        current,
        ui.Rect.fromLTWH(
          0,
          0,
          current.width.toDouble(),
          current.height.toDouble(),
        ),
        ui.Rect.fromLTWH(0, 0, targetSide.toDouble(), targetSide.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      final picture = recorder.endRecording();
      current = await picture.toImage(targetSide, targetSide);
    }

    final byteData = await current.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw const ApiException('Impossible de compresser cette image.');
    }
    final bytes = byteData.buffer.asUint8List();
    if (bytes.length <= _maxPhotoBytes) {
      final dir = await Directory.systemTemp.createTemp('areyouhere_photo_');
      final file = File('${dir.path}/photo.png');
      await file.writeAsBytes(bytes, flush: true);
      return XFile(file.path, name: 'photo.png', mimeType: 'image/png');
    }
  }

  throw const ApiException(
    'L’image reste trop volumineuse après compression (> 5 Mo). Choisissez une autre photo.',
  );
}
