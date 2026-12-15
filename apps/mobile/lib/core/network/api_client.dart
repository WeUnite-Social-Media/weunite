import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../error/app_exception.dart';
import '../session/session_events.dart';
import '../storage/token_storage.dart';
import 'api_diagnostics.dart';

const _loginPath = '/auth/login';

class ApiClient {
  ApiClient({
    required AppConfig config,
    required TokenStorage tokenStorage,
    required SessionEvents sessionEvents,
  })  : dio = Dio(
          BaseOptions(
            baseUrl: config.apiBaseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 20),
            sendTimeout: const Duration(seconds: 20),
            headers: const {
              Headers.acceptHeader: Headers.jsonContentType,
            },
          ),
        ),
        _tokenStorage = tokenStorage,
        _sessionEvents = sessionEvents {
    if (kDebugMode) dio.interceptors.add(ApiDiagnostics());
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenStorage.readAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final statusCode = error.response?.statusCode;
          final isLoginRequest = error.requestOptions.path == _loginPath;
          if (statusCode == 401 &&
              !isLoginRequest &&
              !isBusinessUnauthorized(error.response?.data)) {
            // TODO(api): implementar refresh quando /auth/refresh existir.
            // Quando existir, usar `options.extra['retried']` para evitar
            // loop de retry e compartilhar um unico Future de refresh entre
            // 401 simultaneos, em vez de expirar a sessao imediatamente.
            await _tokenStorage.clear();
            _sessionEvents.notifyExpired();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;
  final TokenStorage _tokenStorage;
  final SessionEvents _sessionEvents;
}

/// `errorCode` the API's `GlobalExceptionHandler` puts in the body of a 401
/// raised by an `UnauthorizedException`.
const _businessUnauthorizedError = 'UNAUTHORIZED_EXCEPTION';

/// Whether a 401 body is the API's `ErrorResponse` for a business refusal,
/// such as "User is not a participant of this conversation" or "no
/// permission to edit this message", sent with a perfectly valid token.
/// Those are shown as errors and must not end the session.
///
/// A missing, expired or invalid token is rejected earlier by Spring
/// Security's `BearerTokenAuthenticationEntryPoint` with an empty body (and
/// `WWW-Authenticate`), so anything that isn't this exact shape still
/// counts as an expired session.
@visibleForTesting
bool isBusinessUnauthorized(Object? body) {
  return body is Map && body['error'] == _businessUnauthorizedError;
}

AppException mapDioError(Object error, [StackTrace? stackTrace]) {
  if (error is AppException) {
    return error;
  }
  final cause = error is DioException ? error.error : error;
  if (kDebugMode) {
    debugPrint('[API] Mapping failure: ${error.runtimeType}; '
        'cause=${cause.runtimeType}');
    if (stackTrace != null) {
      debugPrintStack(stackTrace: stackTrace, maxFrames: 8);
    }
  }
  if (cause is TypeError ||
      cause is FormatException ||
      cause is ArgumentError) {
    return const AppException('Resposta do servidor em formato inesperado.');
  }
  if (error is DioException) {
    final message = _extractApiErrorMessage(error.response?.data);

    final status = error.response?.statusCode;
    final fallback = switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'O servidor demorou para responder.',
      DioExceptionType.connectionError =>
        'Nao foi possivel conectar ao servidor.',
      DioExceptionType.badCertificate =>
        'Nao foi possivel validar a conexao segura.',
      DioExceptionType.cancel => 'Requisicao cancelada.',
      _ => switch (status) {
          401 => 'Sessao expirada. Entre novamente.',
          403 => 'Voce nao tem permissao para acessar este recurso.',
          404 => 'Recurso nao encontrado no servidor.',
          null => 'Nao foi possivel processar a resposta do servidor.',
          _ => 'O servidor retornou um erro (HTTP $status).',
        },
    };
    return AppException(message ?? fallback, statusCode: status);
  }

  return const AppException('Nao foi possivel processar os dados recebidos.');
}

String? _extractApiErrorMessage(Object? data) {
  if (data is! Map) {
    return null;
  }

  final message = data['message']?.toString();
  if (message != null && message.trim().isNotEmpty) {
    return message;
  }

  final error = data['error']?.toString();
  if (error != null && error.trim().isNotEmpty) {
    return error;
  }

  for (final value in data.values) {
    final fieldMessage = value?.toString();
    if (fieldMessage != null && fieldMessage.trim().isNotEmpty) {
      return fieldMessage;
    }
  }

  return null;
}
