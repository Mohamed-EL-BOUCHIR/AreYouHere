import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/storage/token_storage.dart';
import '../models/user.dart';

class AuthService {
  final ApiClient apiClient;
  final TokenStorage tokenStorage;

  AuthService({required this.apiClient, required this.tokenStorage});

  Future<AuthTokens> login(String email, String password) async {
    final data = await apiClient.post(
      ApiEndpoints.login,
      data: {'email': email.trim(), 'password': password},
    ) as Map<String, dynamic>;
    final tokens = AuthTokens.fromJson(data);
    await tokenStorage.writeTokens(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
    return tokens;
  }

  Future<UserModel> me() async {
    final data = await apiClient.get(ApiEndpoints.me) as Map<String, dynamic>;
    return UserModel.fromJson(data);
  }

  Future<void> logout() async {
    final refreshToken = await tokenStorage.readRefreshToken();
    try {
      await apiClient.post(
        ApiEndpoints.logout,
        data: refreshToken == null ? null : {'refresh_token': refreshToken},
      );
    } finally {
      await tokenStorage.clearTokens();
    }
  }

  Future<void> clearLocalSession() => tokenStorage.clearTokens();

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await apiClient.post(
      ApiEndpoints.changePassword,
      data: {
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
  }
}
