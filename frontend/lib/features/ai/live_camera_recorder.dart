import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/network/api_exception.dart';
import 'desktop_ffmpeg_recorder.dart';

class LiveCameraRecorder extends StatefulWidget {
  final ValueChanged<XFile> onVideoRecorded;
  final bool autoStart;
  final bool enabled;

  const LiveCameraRecorder({
    super.key,
    required this.onVideoRecorded,
    this.autoStart = true,
    this.enabled = true,
  });

  @override
  State<LiveCameraRecorder> createState() => _LiveCameraRecorderState();
}

class _LiveCameraRecorderState extends State<LiveCameraRecorder> {
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  CameraController? _controller;
  DesktopCameraSession? _desktopSession;
  bool _usingDesktopFallback = false;

  bool _initializing = true;
  bool _recording = false;
  bool _stopping = false;
  bool _permissionBlocked = false;
  String? _error;

  Timer? _timer;
  int _elapsedSeconds = 0;

  bool get _usesMobilePermissionHandler {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  void initState() {
    super.initState();
    _initAndMaybeRecord();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    _desktopSession?.cancel();
    super.dispose();
  }

  void _startElapsedTimer() {
    _timer?.cancel();
    _elapsedSeconds = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsedSeconds++);
    });
  }

  void _stopElapsedTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<bool> _requestMobileCameraPermission() async {
    if (!_usesMobilePermissionHandler) return true;
    try {
      var status = await Permission.camera.status;
      if (!status.isGranted) {
        status = await Permission.camera.request();
      }
      if (!status.isGranted) {
        if (mounted) {
          setState(() {
            _permissionBlocked =
                status.isPermanentlyDenied || status.isRestricted;
            _error = _permissionBlocked
                ? 'Accès caméra bloqué. Activez la caméra dans les paramètres.'
                : 'Autorisez l’accès à la caméra pour filmer la classe.';
            _initializing = false;
          });
        }
        return false;
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _initAndMaybeRecord({int? preferredIndex}) async {
    if (!mounted) return;
    setState(() {
      _initializing = true;
      _error = null;
      _permissionBlocked = false;
    });

    final allowed = await _requestMobileCameraPermission();
    if (!allowed || !mounted) return;

    // On Linux desktop, camera plugin has no native implementation; use ffmpeg v4l2 directly.
    if (!kIsWeb && supportsDesktopFfmpegCamera) {
      await _startDesktopFallback();
      return;
    }

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _error = 'Aucune caméra détectée sur cet appareil.';
            _initializing = false;
          });
        }
        return;
      }

      if (preferredIndex != null) {
        _cameraIndex = preferredIndex % _cameras.length;
      } else {
        final backIdx = _cameras.indexWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
        );
        _cameraIndex = backIdx >= 0 ? backIdx : 0;
      }

      await _controller?.dispose();
      final controller = CameraController(
        _cameras[_cameraIndex],
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _controller = controller;
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _usingDesktopFallback = false;
        _initializing = false;
      });

      if (widget.autoStart && widget.enabled) {
        await _startRecording();
      }
    } on CameraException catch (e) {
      if (!mounted) return;
      final code = e.code.toLowerCase();
      final denied = code.contains('access') ||
          code.contains('permission') ||
          code.contains('denied') ||
          code.contains('notallowed');
      setState(() {
        _initializing = false;
        _error = denied
            ? 'Accès caméra refusé. Autorisez la caméra dans le navigateur ou l’appareil.'
            : (e.description ?? 'Impossible d’initialiser la caméra.');
      });
    } on MissingPluginException {
      if (!kIsWeb && supportsDesktopFfmpegCamera) {
        await _startDesktopFallback();
      } else if (mounted) {
        setState(() {
          _initializing = false;
          _error = 'Caméra non prise en charge sur cette plateforme.';
        });
      }
    } on UnimplementedError {
      if (!kIsWeb && supportsDesktopFfmpegCamera) {
        await _startDesktopFallback();
      } else if (mounted) {
        setState(() {
          _initializing = false;
          _error = 'Caméra non prise en charge sur cette plateforme.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = e is ApiException ? e.message : 'Impossible d’ouvrir la caméra.';
      });
    }
  }

  Future<void> _startDesktopFallback() async {
    try {
      await _desktopSession?.cancel();
      _desktopSession = null;
      if (widget.autoStart && widget.enabled) {
        final session = await startDesktopFfmpegRecording();
        if (!mounted) {
          await session.cancel();
          return;
        }
        _desktopSession = session;
        _startElapsedTimer();
        setState(() {
          _usingDesktopFallback = true;
          _initializing = false;
          _recording = true;
        });
      } else {
        setState(() {
          _usingDesktopFallback = true;
          _initializing = false;
          _recording = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _usingDesktopFallback = true;
        _initializing = false;
        _recording = false;
        _error = e is ApiException ? e.message : e.toString();
      });
    }
  }

  Future<void> _startRecording() async {
    if (_recording || _stopping || !widget.enabled) return;
    if (_usingDesktopFallback) {
      setState(() => _error = null);
      try {
        final session = await startDesktopFfmpegRecording();
        if (!mounted) {
          await session.cancel();
          return;
        }
        _desktopSession = session;
        _startElapsedTimer();
        setState(() => _recording = true);
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _error = e is ApiException ? e.message : e.toString();
        });
      }
      return;
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      await controller.startVideoRecording();
      if (!mounted) return;
      _startElapsedTimer();
      setState(() {
        _recording = true;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de démarrer l’enregistrement vidéo.';
      });
    }
  }

  Future<void> _stopAndSubmit() async {
    if (!_recording || _stopping) return;
    setState(() => _stopping = true);
    _stopElapsedTimer();

    try {
      final XFile recorded;
      if (_usingDesktopFallback) {
        final session = _desktopSession;
        _desktopSession = null;
        if (session == null) {
          throw const ApiException('Aucune session caméra active.');
        }
        recorded = await session.stop();
      } else {
        final controller = _controller;
        if (controller == null || !controller.value.isRecordingVideo) {
          throw const ApiException('Aucun enregistrement en cours.');
        }
        recorded = await controller.stopVideoRecording();
      }
      if (!mounted) return;
      setState(() {
        _recording = false;
        _stopping = false;
      });
      widget.onVideoRecorded(recorded);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _recording = false;
        _stopping = false;
        _error = e is ApiException
            ? e.message
            : 'Erreur lors de la finalisation de la vidéo.';
      });
    }
  }

  Future<void> _restartRecording() async {
    if (_stopping) return;
    _stopElapsedTimer();
    try {
      if (_usingDesktopFallback) {
        await _desktopSession?.cancel();
        _desktopSession = null;
      } else if (_controller != null && _controller!.value.isRecordingVideo) {
        await _controller!.stopVideoRecording();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _recording = false);
    await _startRecording();
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _stopping || _initializing) return;
    _stopElapsedTimer();
    try {
      if (_controller != null && _controller!.value.isRecordingVideo) {
        await _controller!.stopVideoRecording();
      }
    } catch (_) {}
    setState(() => _recording = false);
    await _initAndMaybeRecord(preferredIndex: _cameraIndex + 1);
  }

  String _formatElapsed(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (_initializing) {
      return Container(
        height: 360,
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(24),
        ),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 14),
            Text(
              'Ouverture de la caméra…',
              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    if (_error != null && !_recording && _controller == null && !_usingDesktopFallback) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.videocam_off_outlined, size: 42, color: scheme.error),
            const SizedBox(height: 12),
            Text(
              'Accès caméra requis',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => _initAndMaybeRecord(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Autoriser / Réessayer'),
                ),
                if (_permissionBlocked)
                  OutlinedButton.icon(
                    onPressed: openAppSettings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Paramètres'),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Container(
            color: const Color(0xFF0F172A),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_usingDesktopFallback)
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _recording
                                ? Icons.videocam_rounded
                                : Icons.videocam_outlined,
                            color: _recording
                                ? const Color(0xFFEF4444)
                                : Colors.white54,
                            size: 54,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _recording
                                ? 'Webcam en cours d’enregistrement…'
                                : 'Webcam prête',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_controller != null &&
                      _controller!.value.isInitialized)
                    Builder(
                      builder: (context) {
                        final previewSize = _controller!.value.previewSize;
                        final isMobilePortrait = !kIsWeb &&
                            MediaQuery.of(context).orientation ==
                                Orientation.portrait;
                        final previewW = previewSize == null
                            ? 640.0
                            : (isMobilePortrait
                                ? previewSize.height
                                : previewSize.width);
                        final previewH = previewSize == null
                            ? 480.0
                            : (isMobilePortrait
                                ? previewSize.width
                                : previewSize.height);
                        return FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: previewW,
                            height: previewH,
                            child: CameraPreview(_controller!),
                          ),
                        );
                      },
                    ),

                  // Top status overlay
                  Positioned(
                    top: 14,
                    left: 14,
                    right: 14,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _recording
                                ? const Color(0xFFDC2626)
                                : Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _recording
                                      ? Colors.white
                                      : Colors.white54,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _recording
                                    ? 'REC  ${_formatElapsed(_elapsedSeconds)}'
                                    : 'Caméra prête',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (!_usingDesktopFallback && _cameras.length > 1)
                          IconButton.filledTonal(
                            tooltip: 'Changer de caméra',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _stopping ? null : _switchCamera,
                            icon: const Icon(Icons.cameraswitch_outlined),
                          ),
                      ],
                    ),
                  ),

                  // Bottom instructions
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Text(
                      _recording
                          ? 'Balayez lentement la salle pour capturer les étudiants.'
                          : 'Appuyez sur Démarrer pour filmer la classe.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        shadows: [
                          Shadow(blurRadius: 6, color: Colors.black87),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _error!,
              style: TextStyle(color: scheme.onErrorContainer, fontSize: 13),
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (_recording)
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _stopping ? null : _restartRecording,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.replay_rounded, size: 20),
                label: const Text('Refaire'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _stopping ? null : _stopAndSubmit,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: _stopping
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.stop_circle_outlined),
                  label: Text(
                    _stopping
                        ? 'Finalisation…'
                        : 'Terminer et analyser',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          )
        else
          FilledButton.icon(
            onPressed: (!widget.enabled || _stopping) ? null : _startRecording,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.fiber_manual_record_rounded),
            label: const Text(
              'Démarrer l’enregistrement',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}
