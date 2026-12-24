import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../core/storage/token_storage.dart';
import '../models/user.dart';
import '../services/auth_service.dart';

enum AuthStatus { initial, loading, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  final ApiClient _apiClient;
  final AuthService _authService;
  final TokenStorage _tokenStorage;

  AuthStatus _status = AuthStatus.initial;
  UserModel? _user;
  String? _sessionMessage;

  AuthProvider({
    required ApiClient apiClient,
    required AuthService authService,
    required TokenStorage tokenStorage,
  })  : _apiClient = apiClient,
        _authService = authService,
        _tokenStorage = tokenStorage {
    _apiClient.onSessionExpired = _handleSessionExpired;
  }

  AuthStatus get status => _status;
  UserModel? get user => _user;
  String? get sessionMessage => _sessionMessage;
  String get baseUrl => _apiClient.rootBaseUrl;
  bool get isAuthenticated => _status == AuthStatus.authenticated && _user != null;

  Future<String?> readRememberedEmail() => _tokenStorage.readRememberedEmail();
  Future<bool> readRememberMe() => _tokenStorage.readRememberMe();

  Future<void> saveRememberMe({required bool remember, required String email}) async {
    await _tokenStorage.writeRememberMe(remember);
    if (remember) {
      await _tokenStorage.writeRememberedEmail(email);
    } else {
      await _tokenStorage.clearRememberedEmail();
    }
  }

  Future<void> initialize() async {
    _status = AuthStatus.loading;
    notifyListeners();
    try {
      await _apiClient.loadBaseUrl();
      final accessToken = await _tokenStorage.readAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        _status = AuthStatus.unauthenticated;
        return;
      }
      try {
        _user = await _authService.me();
        _status = AuthStatus.authenticated;
      } catch (error) {
        if (error is ApiException && error.isUnauthorized) {
          await _clearLocalSessionQuietly();
          _sessionMessage = 'Votre session a expiré. Veuillez vous reconnecter.';
        } else {
          _sessionMessage = error is ApiException
              ? error.message
              : 'Impossible de vérifier la session.';
        }
        _user = null;
        _status = AuthStatus.unauthenticated;
      }
    } catch (error) {
      _sessionMessage = error is ApiException
          ? error.message
          : 'Impossible de vérifier la session.';
      _user = null;
      _status = AuthStatus.unauthenticated;
    } finally {
      notifyListeners();
    }
  }

  Future<void> login(String email, String password) async {
    _sessionMessage = null;
    try {
      await _authService.login(email, password);
      _user = await _authService.me();
      _status = AuthStatus.authenticated;
    } catch (error) {
      await _clearLocalSessionQuietly();
      _user = null;
      _status = AuthStatus.unauthenticated;
      _sessionMessage = error is ApiException
          ? error.message
          : 'Connexion impossible. Vérifiez vos identifiants.';
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> logout() async {
    try {
      await _authService.logout();
    } catch (_) {
      await _clearLocalSessionQuietly();
    } finally {
      _user = null;
      _sessionMessage = null;
      _status = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _authService.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    await _authService.clearLocalSession();
    _user = null;
    _sessionMessage = 'Mot de passe modifié. Veuillez vous reconnecter.';
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> updateBaseUrl(String url) async {
    await _apiClient.updateBaseUrl(url);
    await _clearLocalSessionQuietly();
    _user = null;
    _sessionMessage = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> _clearLocalSessionQuietly() async {
    try {
      await _authService.clearLocalSession();
    } catch (_) {
      // A storage failure must not leave the UI in a stale authenticated state.
    }
  }

  void clearSessionMessage() {
    if (_sessionMessage != null) {
      _sessionMessage = null;
      notifyListeners();
    }
  }

  void _handleSessionExpired() {
    _sessionMessage = 'Votre session a expiré. Veuillez vous reconnecter.';
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
