import 'package:cross_file/cross_file.dart';

Future<XFile> normalizeVideoUpload(XFile video) async {
  final name = video.name.isNotEmpty ? video.name : video.path;
  final lower = name.toLowerCase();
  if (!lower.endsWith('.mov')) return video;
  final dot = name.lastIndexOf('.');
  final base = dot > 0 ? name.substring(0, dot) : name;
  final bytes = await video.readAsBytes();
  return XFile.fromData(
    bytes,
    name: '$base.mp4',
    mimeType: 'video/mp4',
  );
}
