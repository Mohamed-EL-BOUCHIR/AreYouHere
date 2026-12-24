import 'package:cross_file/cross_file.dart';

Future<XFile> normalizeVideoUpload(XFile video) async {
  final name = video.name.isNotEmpty ? video.name : video.path;
  final lower = name.toLowerCase();
  if (lower.endsWith('.mp4')) return video;
  final rawBase = video.name.isNotEmpty ? video.name : 'recording';
  final dot = rawBase.lastIndexOf('.');
  final base = dot > 0 ? rawBase.substring(0, dot) : rawBase;
  final safeBase = base.startsWith('blob:') || base.contains('/')
      ? 'recording'
      : base;
  final bytes = await video.readAsBytes();
  return XFile.fromData(
    bytes,
    path: video.path,
    name: '$safeBase.mp4',
    mimeType: 'video/mp4',
  );
}
