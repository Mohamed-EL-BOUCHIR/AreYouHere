import 'dart:convert';
import 'dart:io';

import 'package:cross_file/cross_file.dart';

import '../../core/network/api_exception.dart';

abstract class DesktopCameraSession {
  Future<XFile> stop();
  Future<void> cancel();
}

bool get supportsDesktopFfmpegCamera => Platform.isLinux;

class _LinuxFfmpegSession implements DesktopCameraSession {
  final Process _process;
  final File _outputFile;
  final Directory _tempDir;
  final StringBuffer _stderr = StringBuffer();
  bool _closed = false;

  _LinuxFfmpegSession(this._process, this._outputFile, this._tempDir) {
    _process.stderr.transform(utf8.decoder).listen(_stderr.write);
  }

  @override
  Future<XFile> stop() async {
    if (_closed) {
      throw const ApiException('Enregistrement déjà arrêté.');
    }
    _closed = true;
    try {
      _process.stdin.writeln('q');
      await _process.stdin.flush();
    } catch (_) {}

    final exitCode = await _process.exitCode.timeout(
      const Duration(seconds: 6),
      onTimeout: () {
        _process.kill(ProcessSignal.sigint);
        return _process.exitCode.timeout(
          const Duration(seconds: 3),
          onTimeout: () {
            _process.kill(ProcessSignal.sigkill);
            return -1;
          },
        );
      },
    );

    if (!await _outputFile.exists() || await _outputFile.length() == 0) {
      final details = _stderr.toString();
      if (details.contains('Permission denied') ||
          details.contains('No such file or directory')) {
        throw const ApiException(
          'Aucune webcam détectée (/dev/video0) ou accès refusé.',
        );
      }
      throw ApiException(
        'Échec de l’enregistrement webcam (code $exitCode).',
      );
    }

    return XFile(
      _outputFile.path,
      name: 'recording.mp4',
      mimeType: 'video/mp4',
    );
  }

  @override
  Future<void> cancel() async {
    if (_closed) return;
    _closed = true;
    try {
      _process.kill(ProcessSignal.sigint);
      await _process.exitCode.timeout(const Duration(seconds: 2));
    } catch (_) {
      _process.kill(ProcessSignal.sigkill);
    }
    try {
      if (await _tempDir.exists()) {
        await _tempDir.delete(recursive: true);
      }
    } catch (_) {}
  }
}

Future<DesktopCameraSession> startDesktopFfmpegRecording() async {
  String device = '/dev/video0';
  final devDir = Directory('/dev');
  if (await devDir.exists()) {
    final devices = await devDir
        .list()
        .where((e) => e.path.startsWith('/dev/video'))
        .map((e) => e.path)
        .toList();
    devices.sort();
    if (devices.isNotEmpty) {
      device = devices.first;
    }
  }
  if (!await File(device).exists()) {
    throw const ApiException('Aucune webcam détectée sur cet ordinateur.');
  }

  final tempDir = await Directory.systemTemp.createTemp('areyouhere_cam_');
  final outputFile = File('${tempDir.path}/recording.mp4');

  try {
    final process = await Process.start('ffmpeg', [
      '-y',
      '-f',
      'v4l2',
      '-framerate',
      '24',
      '-i',
      device,
      '-c:v',
      'libx264',
      '-preset',
      'ultrafast',
      '-crf',
      '28',
      '-pix_fmt',
      'yuv420p',
      '-movflags',
      '+faststart',
      outputFile.path,
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    return _LinuxFfmpegSession(process, outputFile, tempDir);
  } on ProcessException {
    throw const ApiException(
      'ffmpeg est requis pour enregistrer depuis la webcam sous Linux.',
    );
  }
}
