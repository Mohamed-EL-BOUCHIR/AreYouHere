import 'package:cross_file/cross_file.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import '../../providers/data_sync_provider.dart';
import '../storage/token_storage.dart';
import 'api_endpoints.dart';
import 'api_exception.dart';

typedef SessionExpiredCallback = void Function();

class ApiClient {
  final TokenStorage tokenStorage;
  final Dio _dio;
  final Dio _refreshDio;
  String _rootBaseUrl;
  SessionExpiredCallback? onSessionExpired;
  VoidCallback? onDataMutated;
  Future<bool>? _refreshFuture;

  ApiClient({
    required this.tokenStorage,
    String? baseUrl,
    Dio? dio,
    Dio? refreshDio,
  })  : _rootBaseUrl = normalizeBaseUrl(baseUrl ?? AppConfig.defaultBaseUrl),
        _dio = dio ?? Dio(),
        _refreshDio = refreshDio ?? Dio() {
    final options = BaseOptions(
      baseUrl: '$_rootBaseUrl${AppConfig.apiPrefix}',
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
    );
    _dio.options = options;
    _refreshDio.options = BaseOptions(
      baseUrl: '$_rootBaseUrl${AppConfig.apiPrefix}',
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      responseType: ResponseType.json,
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (!_isAuthEndpoint(options.path)) {
            final token = await tokenStorage.readAccessToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final response = error.response;
          final request = error.requestOptions;
          if (response?.statusCode == 401 &&
              !_isAuthEndpoint(request.path) &&
              request.extra['retried'] != true) {
            final refreshed = await _refreshAccessToken();
            if (refreshed) {
              final token = await tokenStorage.readAccessToken();
              if (token != null) {
                request.headers['Authorization'] = 'Bearer $token';
              }
              request.extra['retried'] = true;
              try {
                final retried = await _dio.fetch<dynamic>(request);
                return handler.resolve(retried);
              } on DioException catch (retryError) {
                return handler.next(retryError);
              }
            }
            await tokenStorage.clearTokens();
            onSessionExpired?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  String get rootBaseUrl => _rootBaseUrl;

  static String normalizeBaseUrl(String input) {
    var value = input.trim();
    if (value.isEmpty) value = AppConfig.defaultBaseUrl;
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      value = 'http://$value';
    }
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException('Adresse du backend invalide.');
    }
    if (kReleaseMode && uri.scheme != 'https') {
      throw const FormatException(
        'Une adresse HTTPS est requise en production.',
      );
    }
    var normalized = uri.replace(query: null, fragment: null).toString();
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    if (normalized.endsWith(AppConfig.apiPrefix)) {
      normalized =
          normalized.substring(0, normalized.length - AppConfig.apiPrefix.length);
    }
    return normalized;
  }

  Future<void> loadBaseUrl() async {
    try {
      final saved = await tokenStorage.readBaseUrl();
      if (saved != null && saved.trim().isNotEmpty) {
        setBaseUrl(saved);
      }
    } on FormatException {
      await tokenStorage.writeBaseUrl(_rootBaseUrl);
    }
  }

  void setBaseUrl(String url) {
    _rootBaseUrl = normalizeBaseUrl(url);
    _dio.options.baseUrl = '$_rootBaseUrl${AppConfig.apiPrefix}';
    _refreshDio.options.baseUrl = '$_rootBaseUrl${AppConfig.apiPrefix}';
  }

  Future<void> updateBaseUrl(String url) async {
    if (!AppConfig.isServerConfigurable) {
      throw const FormatException(
        'La configuration du serveur est désactivée en production.',
      );
    }
    setBaseUrl(url);
    await tokenStorage.writeBaseUrl(_rootBaseUrl);
  }

  bool _isAuthEndpoint(String path) {
    final normalized = path.startsWith('/') ? path.substring(1) : path;
    return normalized == ApiEndpoints.login ||
        normalized == ApiEndpoints.refresh;
  }

  Future<bool> _refreshAccessToken() {
    final existing = _refreshFuture;
    if (existing != null) return existing;
    final future = _performRefresh();
    _refreshFuture = future;
    future.whenComplete(() {
      if (identical(_refreshFuture, future)) _refreshFuture = null;
    });
    return future;
  }

  Future<bool> _performRefresh() async {
    final refreshToken = await tokenStorage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return false;
    try {
      final response = await _refreshDio.post<dynamic>(
        ApiEndpoints.refresh,
        data: {'refresh_token': refreshToken},
      );
      final data = response.data;
      if (data is Map && data['access_token'] is String && data['refresh_token'] is String) {
        await tokenStorage.writeTokens(
          accessToken: data['access_token'] as String,
          refreshToken: data['refresh_token'] as String,
        );
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Map<String, dynamic> _cleanQuery(Map<String, dynamic>? query) {
    final cleaned = <String, dynamic>{};
    if (query == null) return cleaned;
    query.forEach((key, value) {
      if (value != null) cleaned[key] = value;
    });
    return cleaned;
  }

  bool _isMutationNotifyPath(String path) {
    final normalized = path.startsWith('/') ? path.substring(1) : path;
    return !normalized.startsWith('auth/');
  }

  void _notifyMutation(String path) {
    if (!_isMutationNotifyPath(path)) return;
    DataSyncProvider.instance.notifyDataChanged();
    if (!identical(
      onDataMutated,
      DataSyncProvider.instance.notifyDataChanged,
    )) {
      onDataMutated?.call();
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? queryParameters}) =>
      _execute(() => _dio.get<dynamic>(path, queryParameters: _cleanQuery(queryParameters)));

  Future<dynamic> post(String path, {Object? data, Map<String, dynamic>? queryParameters}) async {
    final res = await _execute(
      () => _dio.post<dynamic>(
        path,
        data: data,
        queryParameters: _cleanQuery(queryParameters),
      ),
    );
    if (_isMutationNotifyPath(path)) _notifyMutation(path);
    return res;
  }

  Future<dynamic> patch(String path, {Object? data, Map<String, dynamic>? queryParameters}) async {
    final res = await _execute(
      () => _dio.patch<dynamic>(
        path,
        data: data,
        queryParameters: _cleanQuery(queryParameters),
      ),
    );
    if (_isMutationNotifyPath(path)) _notifyMutation(path);
    return res;
  }

  Future<dynamic> delete(String path, {Object? data}) async {
    final res = await _execute(() => _dio.delete<dynamic>(path, data: data));
    if (_isMutationNotifyPath(path)) _notifyMutation(path);
    return res;
  }

  Future<dynamic> multipart(
    String method,
    String path, {
    Map<String, dynamic>? fields,
    XFile? file,
    String fileField = 'file',
    String? fileName,
    Duration? receiveTimeout,
    ProgressCallback? onSendProgress,
  }) async {
    final map = <String, dynamic>{};
    fields?.forEach((key, value) {
      if (value != null) map[key] = value.toString();
    });
    if (file != null) {
      final length = await file.length();
      if (length <= 0) {
        throw const FormatException('Le fichier sélectionné est vide.');
      }
      map[fileField] = MultipartFile.fromStream(
        () => file.openRead(),
        length,
        filename: fileName ?? file.name,
      );
    }
    final formData = FormData.fromMap(map);
    final options = Options(
      receiveTimeout: receiveTimeout,
      sendTimeout: receiveTimeout,
    );
    final res = await _execute(() {
      switch (method.toUpperCase()) {
        case 'POST':
          return _dio.post<dynamic>(
            path,
            data: formData,
            options: options,
            onSendProgress: onSendProgress,
          );
        case 'PATCH':
          return _dio.patch<dynamic>(
            path,
            data: formData,
            options: options,
            onSendProgress: onSendProgress,
          );
        case 'PUT':
          return _dio.put<dynamic>(
            path,
            data: formData,
            options: options,
            onSendProgress: onSendProgress,
          );
        default:
          throw UnsupportedError('Unsupported multipart method: $method');
      }
    });
    if (_isMutationNotifyPath(path)) _notifyMutation(path);
    return res;
  }

  Future<Uint8List> getBytes(String path) async {
    final response = await _execute(
      () => _dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      ),
    );
    final data = response as List<int>? ?? const [];
    return Uint8List.fromList(data);
  }

  Future<dynamic> _execute(Future<Response<dynamic>> Function() request) async {
    try {
      final response = await request();
      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
