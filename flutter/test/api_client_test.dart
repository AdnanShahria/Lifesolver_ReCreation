import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/_core/api_client.dart';

void main() {
  group('ApiClient.unwrapMap', () {
    test('returns parsed value when ok is true', () {
      final result = ApiClient.unwrapMap<String>(
        {
          'ok': true,
          'data': {'greeting': 'hello'},
        },
        (data) => (data as Map<String, dynamic>)['greeting'] as String,
      );

      expect(result, 'hello');
    });

    test('throws ApiException when ok is false', () {
      expect(
        () => ApiClient.unwrapMap<void>(
          {
            'ok': false,
            'error': 'SUBSCRIPTION_LIMIT_REACHED',
            'message': 'Free plan supports up to 50 active tasks.',
          },
          (_) {},
          statusCode: 402,
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'SUBSCRIPTION_LIMIT_REACHED')
              .having(
                (e) => e.message,
                'message',
                'Free plan supports up to 50 active tasks.',
              )
              .having((e) => e.statusCode, 'statusCode', 402)
              .having(
                (e) => e.toString(),
                'toString',
                'Free plan supports up to 50 active tasks.',
              ),
        ),
      );
    });

    test('throws INVALID_RESPONSE when body is not a map', () {
      expect(
        () => ApiClient.unwrapMap<void>('not-json', (_) {}, statusCode: 500),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'INVALID_RESPONSE')
              .having((e) => e.statusCode, 'statusCode', 500),
        ),
      );
    });
  });

  group('ApiException.fromDioError', () {
    test('extracts Hono error envelope from DioException response', () {
      final requestOptions = RequestOptions(path: '/api/auth/login');
      final dioError = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: requestOptions,
          statusCode: 401,
          data: {
            'ok': false,
            'error': 'INVALID_CREDENTIALS',
            'message': 'Invalid email or password',
          },
        ),
      );

      final apiError = ApiException.fromDioError(dioError);
      expect(apiError.code, 'INVALID_CREDENTIALS');
      expect(apiError.message, 'Invalid email or password');
      expect(apiError.statusCode, 401);
    });

    test('normalizes connection timeout into TIMEOUT code', () {
      final dioError = DioException(
        requestOptions: RequestOptions(path: '/api/planner/tasks'),
        type: DioExceptionType.connectionTimeout,
      );

      final apiError = ApiException.fromDioError(dioError);
      expect(apiError.code, 'TIMEOUT');
    });
  });
}
