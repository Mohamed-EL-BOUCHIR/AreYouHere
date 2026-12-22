import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';

import '../network/api_exception.dart';

const int maxJustificationDocumentSize = 5 * 1024 * 1024;
const Set<String> allowedJustificationExtensions = {'pdf', 'jpg', 'jpeg', 'png'};

Future<XFile?> pickJustificationDocument() async {
  const typeGroup = XTypeGroup(
    label: 'Justificatifs',
    extensions: ['pdf', 'jpg', 'jpeg', 'png'],
    mimeTypes: ['application/pdf', 'image/jpeg', 'image/png'],
    uniformTypeIdentifiers: ['com.adobe.pdf', 'public.jpeg', 'public.png'],
  );
  final file = await openFile(acceptedTypeGroups: const [typeGroup]);
  if (file == null) return null;
  final name = file.name.toLowerCase();
  final extension = name.contains('.') ? name.split('.').last : '';
  if (!allowedJustificationExtensions.contains(extension)) {
    throw const ApiException(
      'Seuls les fichiers PDF, JPEG et PNG sont autorisés.',
    );
  }
  final length = await file.length();
  if (length <= 0) {
    throw const ApiException('Le fichier sélectionné est vide.');
  }
  if (length > maxJustificationDocumentSize) {
    throw const ApiException('Le document ne doit pas dépasser 5 Mo.');
  }
  return file;
}

String? mimeTypeForDocument(String? filename) {
  final extension = (filename ?? '').toLowerCase().split('.').last;
  switch (extension) {
    case 'pdf':
      return 'application/pdf';
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    default:
      return null;
  }
}

Future<void> shareEvidenceDocument({
  required Uint8List bytes,
  required String filename,
  String? mimeType,
}) async {
  if (bytes.isEmpty) {
    throw const ApiException('Le document téléchargé est vide.');
  }
  final file = XFile.fromData(
    bytes,
    name: filename,
    mimeType: mimeType ?? mimeTypeForDocument(filename),
  );
  await SharePlus.instance.share(
    ShareParams(
      files: [file],
      fileNameOverrides: [filename],
      downloadFallbackEnabled: true,
    ),
  );
}
