import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:are_you_here/core/network/api_client.dart';
import 'package:are_you_here/core/network/api_endpoints.dart';
import 'package:are_you_here/core/storage/token_storage.dart';

class _FakeTokenStorage extends TokenStorage {
  _FakeTokenStorage() : super(storage: const FlutterSecureStorage());

  String? accessToken;
  String? refreshToken;
  String? baseUrl;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> writeTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> clearTokens() async {
    accessToken = null;
    refreshToken = null;
  }

  @override
  Future<String?> readBaseUrl() async => baseUrl;

  @override
  Future<void> writeBaseUrl(String baseUrl) async {
    this.baseUrl = baseUrl;
  }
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
      jsonEncode({'ok': true}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _client(
  _FakeTokenStorage storage,
  _RecordingAdapter adapter, {
  _RecordingAdapter? refreshAdapter,
}) {
  final dio = Dio()..httpClientAdapter = adapter;
  final refreshDio = Dio()..httpClientAdapter = refreshAdapter ?? adapter;
  return ApiClient(
    tokenStorage: storage,
    baseUrl: 'http://localhost:8000',
    dio: dio,
    refreshDio: refreshDio,
  );
}

void main() {
  test('logout request includes the Authorization header', () async {
    final storage = _FakeTokenStorage()..accessToken = 'access-token';
    final adapter = _RecordingAdapter();
    final client = _client(storage, adapter);

    await client.post(ApiEndpoints.logout);

    expect(adapter.requests, hasLength(1));
    expect(
      adapter.requests.single.headers['Authorization'],
      'Bearer access-token',
    );
  });

  test('login request stays anonymous', () async {
    final storage = _FakeTokenStorage()..accessToken = 'access-token';
    final adapter = _RecordingAdapter();
    final client = _client(storage, adapter);

    await client.post(
      ApiEndpoints.login,
      data: {'email': 'student@example.com', 'password': 'Password123!'},
    );

    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.single.headers.containsKey('Authorization'), isFalse);
  });
}
