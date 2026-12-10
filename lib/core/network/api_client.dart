import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../data/models/auth_tokens_model.dart';
import 'api_config.dart';
import 'api_exception.dart';
import 'token_storage.dart';

class ApiResponse {
  final bool success;
  final String message;
  final dynamic data;
  final dynamic meta;

  const ApiResponse({
    required this.success,
    required this.message,
    this.data,
    this.meta,
  });

  factory ApiResponse.fromBody(dynamic body) {
    if (body is Map) {
      return ApiResponse(
        success: body['success'] != false,
        message: (body['message'] ?? '').toString(),
        data: body['data'],
        meta: body['meta'],
      );
    }
    return ApiResponse(success: true, message: '', data: body);
  }

  Map<String, dynamic> get dataMap =>
      data is Map ? Map<String, dynamic>.from(data as Map) : <String, dynamic>{};
}

class _Extra {
  static const skipAuth = 'skipAuth';
  static const retried = 'retried';
}

/// Shared HTTP client with automatic JWT access token attachment and
/// refresh token rotation (`/auth/refresh-token` and `/auth/refresh`).
class ApiClient {
  ApiClient._() {
    _dio = Dio(_baseOptions());
    _refreshDio = Dio(_baseOptions());
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: _onRequest,
      onError: _onError,
    ));
    if (kDebugMode) {
      _dio.interceptors.add(LogInterceptor(
        request: false,
        requestBody: true,
        responseBody: true,
        requestHeader: false,
        logPrint: (o) => debugPrint(o.toString()),
      ));
    }
    _switchToReachableBaseUrl();
  }

  static final ApiClient instance = ApiClient._();

  late final Dio _dio;
  late final Dio _refreshDio;
  final TokenStorage _storage = TokenStorage.instance;

  VoidCallback? onSessionExpired;

  Future<AuthTokensModel?>? _refreshFuture;

  String get activeBaseUrl => _dio.options.baseUrl;

  /// Normalizes backend media URLs (e.g. `http://localhost:3000/uploads/...` or `/uploads/...`)
  /// to match the currently reachable backend host origin.
  String resolveMediaUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty || trimmed.startsWith('data:image/')) return trimmed;

    final baseUri = Uri.tryParse(activeBaseUrl);
    final origin = (baseUri != null && baseUri.hasScheme && baseUri.hasAuthority)
        ? '${baseUri.scheme}://${baseUri.authority}'
        : 'http://localhost:3000';

    if (trimmed.startsWith('/')) {
      return '$origin$trimmed';
    }

    final parsed = Uri.tryParse(trimmed);
    if (parsed != null &&
        (parsed.host == 'localhost' ||
            parsed.host == '127.0.0.1' ||
            parsed.host == '10.0.2.2')) {
      final pathAndQuery = parsed.hasQuery
          ? '${parsed.path}?${parsed.query}'
          : parsed.path;
      return '$origin$pathAndQuery';
    }
    return trimmed;
  }

  static BaseOptions _baseOptions() => BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        contentType: null,
        headers: const {
          'Accept': 'application/json',
        },
      );

  Future<ApiResponse> get(String path,
          {Map<String, dynamic>? query, bool auth = true}) =>
      _send(() => _dio.get(path,
          queryParameters: query, options: _opts(auth: auth)));

  Future<ApiResponse> post(String path,
          {Object? data, bool auth = true, Map<String, String>? headers}) =>
      _send(() => _dio.post(path,
          data: data,
          options: _opts(auth: auth, headers: headers, hasBody: data != null)));

  Future<ApiResponse> patch(String path, {Object? data, bool auth = true}) =>
      _send(() => _dio.patch(path,
          data: data, options: _opts(auth: auth, hasBody: data != null)));

  Future<ApiResponse> put(String path, {Object? data, bool auth = true}) =>
      _send(() => _dio.put(path,
          data: data, options: _opts(auth: auth, hasBody: data != null)));

  Future<ApiResponse> delete(String path, {Object? data, bool auth = true}) =>
      _send(() => _dio.delete(path,
          data: data, options: _opts(auth: auth, hasBody: data != null)));

  Options _opts({
    required bool auth,
    Map<String, String>? headers,
    bool hasBody = false,
  }) =>
      Options(
        extra: {_Extra.skipAuth: !auth},
        headers: headers,
        contentType: hasBody ? Headers.jsonContentType : null,
      );

  Future<ApiResponse> _send(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      return _parseOrThrow(res);
    } on DioException catch (e) {
      if (_isConnectionFailure(e)) {
        final switched = await _switchToReachableBaseUrl();
        if (switched) {
          try {
            final retryRes = await call();
            return _parseOrThrow(retryRes);
          } on DioException catch (retryErr) {
            throw ApiException.fromDio(retryErr);
          }
        }
      }
      throw ApiException.fromDio(e);
    }
  }

  ApiResponse _parseOrThrow(Response<dynamic> res) {
    final parsed = ApiResponse.fromBody(res.data);
    if (!parsed.success) {
      throw ApiException(
        parsed.message.isNotEmpty
            ? parsed.message
            : 'Something went wrong. Please try again.',
        statusCode: res.statusCode,
      );
    }
    return parsed;
  }

  bool _isConnectionFailure(DioException e) =>
      e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.connectionError ||
      e.type == DioExceptionType.sendTimeout;

  /// Probes all candidate backend URLs in parallel and switches [_dio] to the
  /// first reachable host (Wi-Fi LAN, USB tethering, localhost/adb-reverse, or 10.0.2.2).
  Future<bool> _switchToReachableBaseUrl() async {
    final candidates = ApiConfig.candidateBaseUrls;
    if (candidates.length <= 1) return false;

    final completer = Completer<String?>();
    var remaining = candidates.length;

    for (final base in candidates) {
      final probeDio = Dio(
        BaseOptions(
          baseUrl: base,
          connectTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      probeDio.get('/store-settings').then((_) {
        if (!completer.isCompleted) completer.complete(base);
      }).catchError((Object err) {
        // Even a 401/404 response means the server is reachable on this host
        if (err is DioException && err.response != null) {
          if (!completer.isCompleted) completer.complete(base);
          return;
        }
        remaining--;
        if (remaining == 0 && !completer.isCompleted) {
          completer.complete(null);
        }
      });
    }

    final workingBase = await completer.future.timeout(
      const Duration(seconds: 4),
      onTimeout: () => null,
    );

    if (workingBase != null && workingBase != _dio.options.baseUrl) {
      debugPrint('Switched API baseUrl to reachable host: $workingBase');
      _dio.options.baseUrl = workingBase;
      _refreshDio.options.baseUrl = workingBase;
      return true;
    }
    return workingBase != null;
  }

  bool _canRefreshFor(RequestOptions o) =>
      o.extra[_Extra.skipAuth] != true &&
      !AuthEndpoints.noRefresh.contains(o.path);

  Future<void> _onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    if (options.extra[_Extra.skipAuth] == true) {
      return handler.next(options);
    }

    var tokens = await _storage.readTokens();
    if (tokens != null &&
        tokens.isAccessTokenExpired &&
        tokens.refreshToken.isNotEmpty &&
        _canRefreshFor(options)) {
      try {
        tokens = await _refreshTokens();
      } on ApiException catch (e) {
        return handler.reject(DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: e,
        ));
      }
      if (tokens == null) {
        await _expireSession();
        return handler.reject(DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          error: const ApiException(
              'Your session has expired. Please sign in again.',
              statusCode: 401),
        ));
      }
    }

    if (tokens != null && tokens.isValid) {
      options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
    }
    handler.next(options);
  }

  Future<void> _onError(
      DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final is401 = err.response?.statusCode == 401;

    if (!is401 ||
        !_canRefreshFor(options) ||
        options.extra[_Extra.retried] == true) {
      return handler.next(err);
    }

    final current = await _storage.readTokens();
    if (current == null || current.refreshToken.isEmpty) {
      await _expireSession();
      return handler.next(err);
    }

    final AuthTokensModel? refreshed;
    try {
      refreshed = await _refreshTokens();
    } on ApiException {
      return handler.next(err);
    }
    if (refreshed == null) {
      await _expireSession();
      return handler.next(err);
    }

    try {
      options.extra[_Extra.retried] = true;
      options.headers['Authorization'] = 'Bearer ${refreshed.accessToken}';
      final response = await _dio.fetch(options);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  Future<AuthTokensModel?> _refreshTokens() {
    return _refreshFuture ??= _doRefresh().whenComplete(() {
      _refreshFuture = null;
    });
  }

  /// Calls `POST /auth/refresh-token` and falls back to `POST /auth/refresh`.
  Future<AuthTokensModel?> _doRefresh({bool preferShortEndpoint = false}) async {
    final current = await _storage.readTokens();
    if (current == null || current.refreshToken.isEmpty) return null;

    final endpoints = preferShortEndpoint
        ? [AuthEndpoints.refresh, AuthEndpoints.refreshToken]
        : [AuthEndpoints.refreshToken, AuthEndpoints.refresh];

    DioException? lastDioError;
    for (final endpoint in endpoints) {
      try {
        final res = await _refreshDio.post(
          endpoint,
          data: {'refreshToken': current.refreshToken},
          options: Options(contentType: Headers.jsonContentType),
        );
        final body = ApiResponse.fromBody(res.data);
        if (!body.success) continue;

        final data = body.dataMap;
        final tokenJson = data['tokens'] is Map
            ? Map<String, dynamic>.from(data['tokens'] as Map)
            : data;
        var tokens = AuthTokensModel.fromJson(tokenJson);
        if (!tokens.isValid) continue;
        if (tokens.refreshToken.isEmpty) {
          tokens = tokens.copyWith(refreshToken: current.refreshToken);
        }
        await _storage.saveTokens(tokens);
        return tokens;
      } on DioException catch (e) {
        lastDioError = e;
        if (e.response?.statusCode == 401) return null;
      } catch (_) {}
    }

    if (lastDioError != null && lastDioError.response == null) {
      throw ApiException.fromDio(lastDioError);
    }
    return null;
  }

  Future<AuthTokensModel?> manualRefresh({bool useShortEndpoint = false}) =>
      _doRefresh(preferShortEndpoint: useShortEndpoint);

  Future<void> _expireSession() async {
    await _storage.clear();
    onSessionExpired?.call();
  }
}
