import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Simple video player used to display the demo video and the video recorded
/// with the phone camera. It creates and disposes its own controller, so a new
/// video simply needs a new [key].
class AppVideoPlayer extends StatefulWidget {
  final VideoPlayerController Function() createController;
  final bool autoPlay;
  final bool looping;
  final Color accentColor;
  final Color backgroundColor;

  const AppVideoPlayer({
    super.key,
    required this.createController,
    this.autoPlay = false,
    this.looping = false,
    this.accentColor = Colors.white,
    this.backgroundColor = const Color(0xFF14161C),
  });

  @override
  State<AppVideoPlayer> createState() => _AppVideoPlayerState();
}

class _AppVideoPlayerState extends State<AppVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isReady = false;
  bool _hasError = false;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _initialise();
  }

  Future<void> _initialise() async {
    final controller = widget.createController();
    _controller = controller;
    controller.addListener(_onControllerUpdate);

    try {
      await controller.initialize();
      await controller.setLooping(widget.looping);

      if (!mounted) {
        controller.removeListener(_onControllerUpdate);
        await controller.dispose();
        return;
      }

      setState(() => _isReady = true);

      if (widget.autoPlay) {
        try {
          await controller.play();
        } catch (_) {
          // Autoplay can be blocked by the browser; the user can tap to play.
        }
      }
    } catch (_) {
      if (mounted) setState(() => _hasError = true);
    }
  }

  void _onControllerUpdate() {
    if (!mounted || _controller == null) return;
    final playing = _controller!.value.isPlaying;
    if (playing != _isPlaying) {
      setState(() => _isPlaying = playing);
    }
  }

  Future<void> _togglePlay() async {
    final controller = _controller;
    if (controller == null || !_isReady) return;

    try {
      if (controller.value.isPlaying) {
        await controller.pause();
      } else {
        if (controller.value.position >= controller.value.duration) {
          await controller.seekTo(Duration.zero);
        }
        await controller.play();
      }
    } catch (_) {
      // Ignore playback errors, the video stays on screen.
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerUpdate);
    _controller?.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        color: widget.backgroundColor,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.videocam_off_outlined, color: widget.accentColor.withValues(alpha: 0.7), size: 34),
            const SizedBox(height: 8),
            Text(
              'Could not load this video.',
              style: TextStyle(color: widget.accentColor.withValues(alpha: 0.7), fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (!_isReady) {
      return Container(
        color: widget.backgroundColor,
        alignment: Alignment.center,
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(strokeWidth: 2, color: widget.accentColor),
        ),
      );
    }

    final controller = _controller!;
    final size = controller.value.size;
    final videoWidth = size.width == 0 ? 16.0 : size.width;
    final videoHeight = size.height == 0 ? 9.0 : size.height;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _togglePlay,
      child: ColoredBox(
        color: widget.backgroundColor,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: videoWidth,
                height: videoHeight,
                child: VideoPlayer(controller),
              ),
            ),

            // Play icon shown while the video is paused.
            AnimatedOpacity(
              opacity: _isPlaying ? 0 : 1,
              duration: const Duration(milliseconds: 180),
              child: Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.play_arrow_rounded, color: widget.accentColor, size: 34),
                ),
              ),
            ),

            // Progress bar and time.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.only(top: 22),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black54],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VideoProgressIndicator(
                      controller,
                      allowScrubbing: true,
                      padding: EdgeInsets.zero,
                      colors: VideoProgressColors(
                        playedColor: widget.accentColor,
                        bufferedColor: Colors.white24,
                        backgroundColor: Colors.white12,
                      ),
                    ),
                    ValueListenableBuilder<VideoPlayerValue>(
                      valueListenable: controller,
                      builder: (context, value, child) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _formatDuration(value.position),
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                              Text(
                                _formatDuration(value.duration),
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
