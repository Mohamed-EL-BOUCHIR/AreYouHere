import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:are_you_here/core/network/api_client.dart';
import 'package:are_you_here/core/storage/token_storage.dart';
import 'package:are_you_here/services/ai_service.dart';

class _FakeTokenStorage extends TokenStorage {
  _FakeTokenStorage() : super(storage: const FlutterSecureStorage());

  @override
  Future<String?> readAccessToken() async => 'access-token';

  @override
  Future<String?> readRefreshToken() async => 'refresh-token';
}

class _RecordingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode({
        'status': 'success',
        'analysis': {
          'video': 'lesson.mp4',
          'video_fps': 10.0,
          'target_fps': 2,
          'frames_read': 1,
          'frames_processed': 1,
          'total_face_detections': 0,
          'valid_embeddings': 0,
          'failed_embeddings': 0,
          'detection_time_seconds': 0.0,
          'recognition_time_seconds': 0.0,
          'total_processing_time_seconds': 0.1,
          'frames': [],
        },
        'attendance': null,
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('AI video upload sends file, session_id and bearer token', () async {
    final storage = _FakeTokenStorage();
    final adapter = _RecordingAdapter();
    final client = ApiClient(
      tokenStorage: storage,
      baseUrl: 'http://localhost:8000',
      dio: Dio()..httpClientAdapter = adapter,
      refreshDio: Dio()..httpClientAdapter = adapter,
    );
    final service = AiService(client);
    final video = XFile.fromData(
      Uint8List.fromList([1, 2, 3]),
      path: 'lesson.mp4',
      name: 'lesson.mp4',
      mimeType: 'video/mp4',
    );

    final result = await service.analyzeVideo(video: video, sessionId: 7);
    expect(result.status, 'success');

    expect(adapter.requests, hasLength(1));
    final request = adapter.requests.single;
    expect(request.headers['Authorization'], 'Bearer access-token');
    expect(request.uri.path, '/api/v1/ai/analyze-video');
    final form = request.data as FormData;
    expect(
      form.fields.any((entry) => entry.key == 'session_id' && entry.value == '7'),
      isTrue,
    );
    expect(form.files.single.key, 'file');
    expect(form.files.single.value.filename, 'lesson.mp4');
  });
}
