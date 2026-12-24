import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cross_file/cross_file.dart';
import 'package:web/web.dart' as web;

import '../network/api_exception.dart';

const int _maxPhotoBytes = 5 * 1024 * 1024;

Future<XFile> encodeCompressedPhoto(ui.Image image) async {
  final width = image.width;
  final height = image.height;
  final rawRgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (rawRgba == null) {
    throw const ApiException('Impossible de traiter cette image.');
  }

  final canvas = web.HTMLCanvasElement()
    ..width = width
    ..height = height;
  final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
  if (ctx == null) {
    throw const ApiException('Impossible d’initialiser la compression image.');
  }

  final clamped = Uint8ClampedList.fromList(rawRgba.buffer.asUint8List());
  final imageData = web.ImageData(clamped.toJS, width, height.toJS);
  ctx.putImageData(imageData, 0, 0);

  for (final quality in const [0.82, 0.68, 0.52]) {
    final dataUrl = canvas.toDataURL('image/jpeg', quality.toJS);
    final comma = dataUrl.indexOf(',');
    if (comma <= 0) continue;
    final bytes = base64Decode(dataUrl.substring(comma + 1));
    if (bytes.isNotEmpty && bytes.length <= _maxPhotoBytes) {
      return XFile.fromData(
        bytes,
        name: 'photo.jpg',
        mimeType: 'image/jpeg',
      );
    }
  }

  throw const ApiException(
    'L’image reste trop volumineuse après compression (> 5 Mo). Choisissez une autre photo.',
  );
}
