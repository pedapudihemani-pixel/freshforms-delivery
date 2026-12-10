import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/token_storage.dart';
import '../models/auth_tokens_model.dart';
import '../models/user_model.dart';

class AuthSession {
  final UserModel? user;
  final AuthTokensModel? tokens;
  final String message;

  const AuthSession({this.user, this.tokens, this.message = ''});

  bool get isLoggedIn => user != null && tokens != null && tokens!.isValid;
}

class AuthRepository {
  AuthRepository({ApiClient? client, TokenStorage? storage})
      : _client = client ?? ApiClient.instance,
        _storage = storage ?? TokenStorage.instance;

  final ApiClient _client;
  final TokenStorage _storage;

  Future<bool> hasSession() async {
    final tokens = await _storage.readTokens();
    return tokens != null && tokens.isValid;
  }

  Future<UserModel?> cachedUser() async {
    final json = await _storage.readUserJson();
    return json == null ? null : UserModel.fromJson(json);
  }

  Future<void> clearSession() => _storage.clear();

  Future<void> _persist(UserModel? user, AuthTokensModel? tokens) async {
    if (tokens != null && tokens.isValid) await _storage.saveTokens(tokens);
    if (user != null) await _storage.saveUserJson(user.toJson());
  }

  AuthSession _parseSession(ApiResponse res) {
    final data = res.dataMap;
    final userJson = data['user'];
    final tokenJson = data['tokens'];
    return AuthSession(
      user: userJson is Map
          ? UserModel.fromJson(Map<String, dynamic>.from(userJson))
          : null,
      tokens: tokenJson is Map
          ? AuthTokensModel.fromJson(Map<String, dynamic>.from(tokenJson))
          : null,
      message: res.message,
    );
  }

  /// POST /api/v1/auth/login
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    final raw = identifier.trim();
    final normalized = normalizePhone(raw);
    final candidates = <Map<String, dynamic>>[
      {
        'identifier': raw,
        'password': password,
        'accountType': ApiConfig.accountType,
      },
      if (normalized != raw)
        {
          'identifier': normalized,
          'password': password,
          'accountType': ApiConfig.accountType,
        },
      {
        'identifier': raw,
        'password': password,
      },
      if (normalized != raw)
        {
          'identifier': normalized,
          'password': password,
        },
    ];

    ApiException? lastError;
    for (final payload in candidates) {
      try {
        final res = await _client.post(
          AuthEndpoints.login,
          auth: false,
          data: payload,
        );
        final session = _parseSession(res);
        if (!session.isLoggedIn) {
          throw const ApiException(
              'Unexpected response from server. Please try again.');
        }
        await _persist(session.user, session.tokens);
        return session;
      } on ApiException catch (e) {
        lastError = e;
        if (e.statusCode != 401 && e.statusCode != 400) {
          rethrow;
        }
      }
    }
    throw lastError ??
        const ApiException('Invalid credentials.', statusCode: 401);
  }

  /// POST /api/v1/auth/register
  Future<AuthSession> register({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final res = await _client.post(
      AuthEndpoints.register,
      auth: false,
      data: {
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        if (email.trim().isNotEmpty) 'email': email.trim(),
        if (phone.trim().isNotEmpty) 'phone': normalizePhone(phone),
        'password': password,
        'accountType': ApiConfig.accountType,
      },
    );
    final session = _parseSession(res);
    if (session.isLoggedIn) await _persist(session.user, session.tokens);
    return session;
  }

  /// POST /api/v1/auth/refresh-token & POST /api/v1/auth/refresh
  Future<AuthTokensModel?> refreshAccessToken({
    bool useShortEndpoint = false,
  }) async {
    return _client.manualRefresh(useShortEndpoint: useShortEndpoint);
  }

  /// POST /api/v1/auth/logout
  Future<void> logout() async {
    final tokens = await _storage.readTokens();
    await _storage.clear();
    if (tokens == null) return;
    try {
      await _client.post(
        AuthEndpoints.logout,
        auth: false,
        headers: {'Authorization': 'Bearer ${tokens.accessToken}'},
        data: {'refreshToken': tokens.refreshToken},
      );
    } catch (_) {}
  }

  /// POST /api/v1/auth/forgot-password
  Future<({String message, String? resetToken})> forgotPassword({
    required String identifier,
  }) async {
    final res = await _client.post(
      AuthEndpoints.forgotPassword,
      auth: false,
      data: {'identifier': identifier.trim()},
    );
    final data = res.dataMap;
    final token = (data['resetToken'] ?? data['token'])?.toString();
    final msg = res.message.isNotEmpty
        ? res.message
        : (data['message']?.toString() ??
            'Password reset instructions have been sent.');
    return (
      message: msg,
      resetToken: (token != null && token.isNotEmpty) ? token : null,
    );
  }

  /// POST /api/v1/auth/reset-password
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final res = await _client.post(
      AuthEndpoints.resetPassword,
      auth: false,
      data: {
        'token': token.trim(),
        'newPassword': newPassword,
      },
    );
    final data = res.dataMap;
    return res.message.isNotEmpty
        ? res.message
        : (data['message']?.toString() ??
            'Your password has been reset. Please sign in.');
  }

  /// PATCH /api/v1/auth/change-password
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final res = await _client.patch(
      AuthEndpoints.changePassword,
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
    final data = res.dataMap;
    return res.message.isNotEmpty
        ? res.message
        : (data['message']?.toString() ?? 'Password changed successfully.');
  }

  /// GET /api/v1/auth/profile
  Future<UserModel> getProfile() async {
    final prev = await cachedUser();
    final res = await _client.get(AuthEndpoints.profile);
    final data = res.dataMap;
    final userJson = data['user'] is Map
        ? Map<String, dynamic>.from(data['user'] as Map)
        : data;
    if (userJson.isEmpty) {
      throw const ApiException('Unable to load your profile.');
    }
    var user = UserModel.fromJson(userJson);
    if (user.deliveryPersonnelId.isEmpty &&
        prev != null &&
        prev.deliveryPersonnelId.isNotEmpty) {
      user = user.copyWith(deliveryPersonnelId: prev.deliveryPersonnelId);
    }
    await _storage.saveUserJson(user.toJson());
    return user;
  }

  Future<void> saveLocalUser(UserModel user) =>
      _storage.saveUserJson(user.toJson());

  static String normalizePhone(String phone) {
    final p = phone.replaceAll(RegExp(r'[\s\-()]'), '');
    if (RegExp(r'^\d{10}$').hasMatch(p)) return '+91$p';
    if (RegExp(r'^91\d{10}$').hasMatch(p)) return '+$p';
    return p;
  }
}
