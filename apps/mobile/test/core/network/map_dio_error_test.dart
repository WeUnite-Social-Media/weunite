import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/network/api_client.dart';

void main() {
  group('mapDioError', () {
    test('TypeError becomes a server-format AppException', () {
      final error = mapDioError(TypeError());

      expect(error, isA<AppException>());
      expect(error.message, contains('formato inesperado'));
    });

    test('FormatException becomes a server-format AppException', () {
      final error = mapDioError(const FormatException('bad shape'));

      expect(error.message, contains('formato inesperado'));
    });

    test(
        'ArgumentError (e.g. from \$enumDecode) becomes a server-format '
        'AppException', () {
      final error = mapDioError(ArgumentError('unknown enum value'));

      expect(error.message, contains('formato inesperado'));
    });

    test(
        'a DioException wrapping a FormatException becomes a server-format '
        'AppException', () {
      final dioError = DioException(
        requestOptions: RequestOptions(path: '/posts/get'),
        error: const FormatException('bad shape'),
      );

      final error = mapDioError(dioError);

      expect(error.message, contains('formato inesperado'));
    });

    test('a plain 404 DioException keeps the existing status message', () {
      final dioError = DioException(
        requestOptions: RequestOptions(path: '/posts/get'),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/posts/get'),
          statusCode: 404,
        ),
        type: DioExceptionType.badResponse,
      );

      final error = mapDioError(dioError);

      expect(error.statusCode, 404);
      expect(error.message, isNot(contains('formato inesperado')));
    });

    DioException tooMany({String? retryAfter}) => DioException(
          requestOptions: RequestOptions(path: '/auth/reset-password'),
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: '/auth/reset-password'),
            statusCode: 429,
            data: {
              'message':
                  'Muitas tentativas. Tente novamente em alguns minutos.',
              'error': 'TOO_MANY_REQUESTS_EXCEPTION',
            },
            headers: Headers.fromMap({
              if (retryAfter != null) 'retry-after': [retryAfter],
            }),
          ),
          type: DioExceptionType.badResponse,
        );

    test('a 429 says how long to wait, from Retry-After', () {
      expect(
        mapDioError(tooMany(retryAfter: '600')).message,
        'Muitas tentativas. Tente novamente em 10 minutos.',
      );
      expect(
        mapDioError(tooMany(retryAfter: '61')).message,
        'Muitas tentativas. Tente novamente em 2 minutos.',
      );
      expect(
        mapDioError(tooMany(retryAfter: '60')).message,
        'Muitas tentativas. Tente novamente em 1 minuto.',
      );
      expect(
        mapDioError(tooMany(retryAfter: '45')).message,
        'Muitas tentativas. Tente novamente em 45 segundos.',
      );
      expect(mapDioError(tooMany(retryAfter: '600')).statusCode, 429);
    });

    test('a 429 without a usable Retry-After falls back to "alguns minutos"',
        () {
      for (final header in [null, '', 'Wed, 21 Oct 2026 07:28:00 GMT']) {
        expect(
          mapDioError(tooMany(retryAfter: header)).message,
          'Muitas tentativas. Tente novamente em alguns minutos.',
          reason: 'Retry-After: $header',
        );
      }
    });
  });
}
