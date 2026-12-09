import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.websocketBaseUrl,
  });

  factory AppConfig.fromEnvironment() {
    const apiBaseUrl = String.fromEnvironment(
      'WEUNITE_API_URL',
    );
    const websocketBaseUrl = String.fromEnvironment(
      'WEUNITE_WS_URL',
    );

    if (!kDebugMode) {
      return AppConfig.production(
        apiBaseUrl: apiBaseUrl,
        websocketBaseUrl: websocketBaseUrl,
      );
    }

    return AppConfig(
      apiBaseUrl: apiBaseUrl.isNotEmpty ? apiBaseUrl : _defaultApiBaseUrl,
      websocketBaseUrl: websocketBaseUrl.isNotEmpty
          ? websocketBaseUrl
          : _defaultWebsocketBaseUrl,
    );
  }

  factory AppConfig.production({
    required String apiBaseUrl,
    required String websocketBaseUrl,
  }) {
    _requireSecureEndpoint(apiBaseUrl, 'WEUNITE_API_URL', 'https');
    _requireSecureEndpoint(websocketBaseUrl, 'WEUNITE_WS_URL', 'wss');

    return AppConfig(
      apiBaseUrl: apiBaseUrl,
      websocketBaseUrl: websocketBaseUrl,
    );
  }

  final String apiBaseUrl;
  final String websocketBaseUrl;

  static void _requireSecureEndpoint(
    String value,
    String name,
    String scheme,
  ) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != scheme ||
        uri.host.isEmpty ||
        uri.host == 'localhost' ||
        uri.host.endsWith('.localhost') ||
        uri.host.startsWith('127.') ||
        uri.host == '::1' ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError(
        '$name must be an absolute $scheme URL on a non-loopback host, '
        'without credentials, query, or fragment',
      );
    }
  }

  static String get _hostBaseUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  static String get _defaultApiBaseUrl => '$_hostBaseUrl/api';

  static String get _defaultWebsocketBaseUrl => '$_hostBaseUrl/ws';
}
