import 'dart:js_interop';
import 'dart:typed_data';

import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

VideoPlayerController createLocalVideoController(String path) {
  return VideoPlayerController.networkUrl(Uri.parse(path));
}

Future<String> prepareVideoSourceFromBytes(
  Uint8List bytes, {
  required String cacheKey,
}) async {
  final parts = <JSAny>[bytes.toJS].toJS;
  final blob = web.Blob(parts, web.BlobPropertyBag(type: 'video/mp4'));
  return web.URL.createObjectURL(blob);
}

void releaseVideoSource(String? source) {
  if (source != null && source.startsWith('blob:')) {
    web.URL.revokeObjectURL(source);
  }
}
