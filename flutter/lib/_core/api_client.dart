import 'package:dio/dio.dart';
import 'env.dart';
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
          return handler.next(options);
        },
        onError: (DioException error, handler) {
          if (error.response?.statusCode == 401 &&
              !_isPublicAuthPath(error.requestOptions.path)) {
            onUnauthorized?.call();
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
