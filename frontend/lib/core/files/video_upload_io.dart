import 'dart:io';

import 'package:cross_file/cross_file.dart';

Future<XFile> normalizeVideoUpload(XFile video) async {
  final name = video.name.isNotEmpty ? video.name : video.path;
  final lower = name.toLowerCase();
  if (!lower.endsWith('.mov')) return video;
  final directory = await Directory.systemTemp.createTemp('areyouhere_video_');
  final target = File('${directory.path}/video.mp4');
  await File(video.path).copy(target.path);
  return XFile(target.path, mimeType: 'video/mp4');
}
