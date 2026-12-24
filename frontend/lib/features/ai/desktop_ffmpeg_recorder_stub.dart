import 'package:cross_file/cross_file.dart';

abstract class DesktopCameraSession {
  Future<XFile> stop();
  Future<void> cancel();
}

bool get supportsDesktopFfmpegCamera => false;

Future<DesktopCameraSession> startDesktopFfmpegRecording() {
  throw UnsupportedError('Desktop ffmpeg recording is not supported on web.');
}
