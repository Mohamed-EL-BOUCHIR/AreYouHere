import 'package:video_player/video_player.dart';

/// On the web the picked video is exposed as a blob URL, which the web player
/// can load as a network source.
VideoPlayerController createLocalVideoController(String path) {
  return VideoPlayerController.networkUrl(Uri.parse(path));
}
