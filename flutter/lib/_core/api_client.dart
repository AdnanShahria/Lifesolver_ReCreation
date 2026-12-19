import 'package:dio/dio.dart';
import 'env.dart';
import 'offline/offline_store.dart';
import 'offline/sync_engine.dart';
import 'token_storage.dart';

typedef UnauthorizedCallback = void Function();

/// Typed API exception extracted from Hono `{ok: false, error, message}` envelopes
/// or underlying Dio network/HTTP failures.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  final String code;
  final String message;
  final int? statusCode;

  @override
  String toString() => message;

  static ApiException fromDioError(Object error) {
    if (error is ApiException) {
      return error;
    }

    if (error is DioException) {
      final statusCode = error.response?.statusCode;
      final data = error.response?.data;

      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        final code = (map['error'] as String?)?.trim();
        final message = (map['message'] as String?)?.trim();
        if (message != null && message.isNotEmpty) {
          return ApiException(
            code: (code != null && code.isNotEmpty)
                ? code
                : 'HTTP_${statusCode ?? 0}',
            message: message,
            statusCode: statusCode,
          );
        }
      }

      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return ApiException(
            code: 'TIMEOUT',
            message: 'Connection timed out. Please try again.',
            statusCode: statusCode,
          );
        case DioExceptionType.connectionError:
          return ApiException(
            code: 'NETWORK_ERROR',
            message: 'Unable to reach server. Check your internet connection.',
            statusCode: statusCode,
          );
        case DioExceptionType.cancel:
          return ApiException(
            code: 'CANCELLED',
            message: 'Request was cancelled.',
            statusCode: statusCode,
          );
        default:
          return ApiException(
            code: 'HTTP_${statusCode ?? 'ERROR'}',
            message: statusCode != null
                ? 'Request failed (HTTP $statusCode). Please try again.'
                : 'Unexpected network error. Please try again.',
            statusCode: statusCode,
          );
      }
    }

    return const ApiException(
      code: 'UNKNOWN_ERROR',
      message: 'Something went wrong. Please try again.',
    );
  }
}

/// Centralized Dio HTTP client with automatic Bearer JWT injection,
/// disk read-through cache + ETag (304), offline/batched mutation outbox,
/// 401 auto-logout hook, and `{ok: true, data}` envelope unwrapping.
class ApiClient {
  ApiClient._();

  static final TokenStorage _storage = TokenStorage();

  /// Exposed for backward compatibility. Prefer [Env.apiBaseUrl].
  static String get baseUrl => Env.apiBaseUrl;

  /// Invoked when an authenticated endpoint responds with HTTP 401.
  static UnauthorizedCallback? onUnauthorized;

  static const Set<String> _publicAuthPaths = {
    '/api/auth/login',
    '/api/auth/register',
    '/api/auth/verify-otp',
    '/api/auth/resend-otp',
    '/api/auth/forgot-password',
    '/api/auth/reset-password',
    '/api/auth/google/token',
    '/api/auth/google/exchange',
    '/api/system/client-config',
  };

  static bool _isPublicAuthPath(String path) {
    final normalized = path.split('?').first;
    return _publicAuthPaths.contains(normalized);
  }

  static Dio? _dioInstance;

  /// Clears the cached [Dio] instance so a debug server switch rebuilds with the new [Env.apiBaseUrl].
  static void resetClient() {
    _dioInstance = null;
  }

  static Dio get client {
    if (_dioInstance != null) return _dioInstance!;

    final dio = Dio(
      BaseOptions(
        baseUrl: Env.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        validateStatus: (status) =>
            status != null && ((status >= 200 && status < 300) || status == 304),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (!_isPublicAuthPath(options.path)) {
            final token = await _storage.readToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }

          if (options.extra['bypassOfflineQueue'] == true ||
              options.extra['bypassOfflineCache'] == true) {
            return handler.next(options);
          }

          final method = options.method.toUpperCase();
          final cacheKey = OfflineStore.buildCacheKey(
            options.path,
            options.queryParameters,
          );

          // 1. Offline-first / ETag conditional GET handling
          if (method == 'GET' && !_isPublicAuthPath(options.path)) {
            final domain = SyncEngine.resolveDomain(options.path);
            final forceNetwork = options.extra['forceNetwork'] == true;
            final cached = await OfflineStore.loadReadCache(cacheKey);

            // Short-circuit immediately when already offline and we have a disk snapshot
            if (!forceNetwork &&
                SyncEngine.instance.isOffline &&
                cached != null) {
              return handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: cached.envelope,
                ),
              );
            }

            // Protect unsynced local edits from being overwritten by stale server GETs
            if (domain != null &&
                !forceNetwork &&
                SyncEngine.instance.hasPendingForDomain(domain) &&
                cached != null) {
              return handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: cached.envelope,
                ),
              );
            }

            if (cached?.etag != null &&
                !options.headers.containsKey('If-None-Match')) {
              options.headers['If-None-Match'] = cached!.etag;
            }
            return handler.next(options);
          }

          // 2. Local-first batched outbox for syncable mutations
          if (SyncEngine.isSyncableMutation(
            method,
            options.path,
            options.data,
          )) {
            if (options.extra['preferDirectSync'] == true &&
                !SyncEngine.instance.isOffline) {
              final domain = SyncEngine.resolveDomain(options.path);
              if (domain != null &&
                  SyncEngine.instance.hasPendingForDomain(domain)) {
                await SyncEngine.instance.flushBatch();
              }
              if (!SyncEngine.instance.isOffline &&
                  (domain == null ||
                      !SyncEngine.instance.hasPendingForDomain(domain))) {
                options.path =
                    SyncEngine.instance.replaceKnownTempIdsInString(options.path);
                if (options.data != null) {
                  options.data =
                      SyncEngine.instance.replaceKnownTempIdsInValue(options.data);
                }
                return handler.next(options);
              }
            }

            final fullPath = OfflineStore.buildFullPath(
              options.path,
              options.queryParameters,
            );
            final optimisticEnvelope =
                await SyncEngine.instance.enqueueMutation(
              method: method,
              path: fullPath,
              body: options.data,
            );
            return handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: optimisticEnvelope,
              ),
            );
          }

          return handler.next(options);
        },
        onResponse: (response, handler) async {
          final options = response.requestOptions;
          if (options.extra['bypassOfflineQueue'] != true &&
              options.extra['bypassOfflineCache'] != true &&
              options.method.toUpperCase() == 'GET' &&
              !_isPublicAuthPath(options.path)) {
            final cacheKey = OfflineStore.buildCacheKey(
              options.path,
              options.queryParameters,
            );
            if (response.statusCode == 304) {
              final cached = await OfflineStore.loadReadCache(cacheKey);
              if (cached != null) {
                response.data = cached.envelope;
                response.statusCode = 200;
              }
            } else if (response.statusCode == 200 &&
                response.data is Map &&
                (response.data as Map)['ok'] == true) {
              final etag = response.headers.value('etag');
              await OfflineStore.saveReadCache(
                cacheKey,
                Map<String, dynamic>.from(response.data as Map),
                etag: etag,
              );
            }
            SyncEngine.instance.markOnline();
          } else if (options.extra['preferDirectSync'] == true &&
              options.method.toUpperCase() != 'GET' &&
              response.statusCode != null &&
              response.statusCode! >= 200 &&
              response.statusCode! < 300) {
            final domain = SyncEngine.resolveDomain(options.path);
            if (domain != null) {
              await OfflineStore.invalidateDomainReadCache(domain);
            }
            SyncEngine.instance.markOnline();
          }
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          final options = error.requestOptions;
          if (error.response?.statusCode == 401 &&
              !_isPublicAuthPath(options.path)) {
            onUnauthorized?.call();
            return handler.next(error);
          }

          final isNetworkOrOffline = error.response == null ||
              error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout ||
              error.type == DioExceptionType.sendTimeout;

          if (isNetworkOrOffline) {
            SyncEngine.instance.markOffline();

            if (options.extra['preferDirectSync'] == true &&
                SyncEngine.isSyncableMutation(
                  options.method,
                  options.path,
                  options.data,
                )) {
              final fullPath = OfflineStore.buildFullPath(
                options.path,
                options.queryParameters,
              );
              final optimisticEnvelope =
                  await SyncEngine.instance.enqueueMutation(
                method: options.method.toUpperCase(),
                path: fullPath,
                body: options.data,
              );
              return handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: optimisticEnvelope,
                ),
              );
            }

            if (options.extra['bypassOfflineQueue'] != true &&
                options.extra['bypassOfflineCache'] != true &&
                options.method.toUpperCase() == 'GET' &&
                !_isPublicAuthPath(options.path)) {
              final cacheKey = OfflineStore.buildCacheKey(
                options.path,
                options.queryParameters,
              );
              final cached = await OfflineStore.loadReadCache(cacheKey);
              if (cached != null) {
                return handler.resolve(
                  Response<dynamic>(
                    requestOptions: options,
                    statusCode: 200,
                    data: cached.envelope,
                  ),
                );
              }
            }
          }

          return handler.next(error);
        },
      ),
    );

    _dioInstance = dio;
    return _dioInstance!;
  }

  /// Executes a Dio call, normalizing [DioException] into [ApiException] and
  /// unwrapping the `{ok: true, data: ...}` response envelope.
  static Future<T> request<T>(
    Future<Response<dynamic>> Function() call,
    T Function(dynamic data) parser,
  ) async {
    try {
      final response = await call();
      return unwrap<T>(response, parser);
    } on ApiException {
      rethrow;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// Unwraps a Dio [Response] formatted as `{ok: true, data: ...}` or
  /// throws [ApiException] for `{ok: false, error, message}`.
  static T unwrap<T>(
    Response<dynamic> response,
    T Function(dynamic data) parser,
  ) {
    return unwrapMap<T>(
      response.data,
      parser,
      statusCode: response.statusCode,
    );
  }

  /// Pure helper for unwrapping decoded JSON envelopes without requiring a Dio [Response].
  static T unwrapMap<T>(
    dynamic rawBody,
    T Function(dynamic data) parser, {
    int? statusCode,
  }) {
    if (rawBody is Map) {
      final map = Map<String, dynamic>.from(rawBody);
      if (map['ok'] == true) {
        return parser(map['data']);
      }
      final code = (map['error'] as String?)?.trim();
      final message = (map['message'] as String?)?.trim();
      throw ApiException(
        code: (code != null && code.isNotEmpty) ? code : 'API_ERROR',
        message: (message != null && message.isNotEmpty)
            ? message
            : 'Request failed',
        statusCode: statusCode,
      );
    }

    throw ApiException(
      code: 'INVALID_RESPONSE',
      message: 'Unexpected response format from server.',
      statusCode: statusCode,
    );
  }
}
