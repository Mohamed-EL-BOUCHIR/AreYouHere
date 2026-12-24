import 'dart:io';
import 'dart:typed_data';

import 'package:video_player/video_player.dart';

VideoPlayerController createLocalVideoController(String path) {
  return VideoPlayerController.file(File(path));
}

Future<String> prepareVideoSourceFromBytes(
  Uint8List bytes, {
  required String cacheKey,
}) async {
  final file = File('${Directory.systemTemp.path}/areyouhere_$cacheKey.mp4');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

void releaseVideoSource(String? source) {}
