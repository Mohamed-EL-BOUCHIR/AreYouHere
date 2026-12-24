import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  static const _accessTokenKey = 'are_you_here_access_token';
  static const _refreshTokenKey = 'are_you_here_refresh_token';
  static const _baseUrlKey = 'are_you_here_base_url';

  final FlutterSecureStorage _storage;

  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Future<String?> readAccessToken() => _storage.read(key: _accessTokenKey);
  Future<String?> readRefreshToken() => _storage.read(key: _refreshTokenKey);

  Future<void> writeTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<void> clearTokens() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }

  static const _rememberedEmailKey = 'are_you_here_remembered_email';
  static const _rememberMeKey = 'are_you_here_remember_me';

  Future<String?> readRememberedEmail() => _storage.read(key: _rememberedEmailKey);

  Future<void> writeRememberedEmail(String email) =>
      _storage.write(key: _rememberedEmailKey, value: email);

  Future<void> clearRememberedEmail() => _storage.delete(key: _rememberedEmailKey);

  Future<bool> readRememberMe() async {
    final val = await _storage.read(key: _rememberMeKey);
    return val == 'true';
  }

  Future<void> writeRememberMe(bool remember) =>
      _storage.write(key: _rememberMeKey, value: remember ? 'true' : 'false');

  Future<String?> readBaseUrl() => _storage.read(key: _baseUrlKey);

  Future<void> writeBaseUrl(String baseUrl) =>
      _storage.write(key: _baseUrlKey, value: baseUrl);

  Future<void> clearAll() => _storage.deleteAll();
}
