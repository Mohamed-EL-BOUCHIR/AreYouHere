import 'package:cross_file/cross_file.dart';

import '../network/api_exception.dart';

const int maxAiVideoBytes = 50 * 1024 * 1024;
const String maxAiVideoLabel = '50 Mo';

Future<void> validateAiVideo(XFile video) async {
  final name = video.name.isNotEmpty ? video.name : video.path;
  if (!name.toLowerCase().endsWith('.mp4')) {
    throw const ApiException('Seules les vidéos au format MP4 sont acceptées.');
  }
  final length = await video.length();
  if (length <= 0) {
    throw const ApiException('La vidéo sélectionnée est vide.');
  }
  if (length > maxAiVideoBytes) {
    throw const ApiException(
      'La vidéo dépasse la taille maximale autorisée de $maxAiVideoLabel.',
    );
  }
}

String formatFileSize(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
  }
  if (bytes >= 1024) {
    return '${(bytes / 1024).toStringAsFixed(0)} Ko';
  }
  return '$bytes octets';
}
