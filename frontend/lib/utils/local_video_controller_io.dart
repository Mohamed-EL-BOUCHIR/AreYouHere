import 'dart:io';

import 'package:video_player/video_player.dart';

/// Builds a controller for a video stored on the device (phone camera output).
VideoPlayerController createLocalVideoController(String path) {
  return VideoPlayerController.file(File(path));
}
