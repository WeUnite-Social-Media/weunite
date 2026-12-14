import '../config/app_config.dart';

/// Makes a media URL returned by the API loadable from this device.
///
/// Two cases need help, both only when the API keeps uploads on its own disk
/// (no Cloudinary configured, `MEDIA_STORAGE=local`/`auto`):
///
/// * Chat attachments come back as a relative path (`/uploads/chat/...`).
///   `apps/web` completes it with the API origin (`resolveMediaBaseUrl`); an
///   `Image.network` here cannot load a path with no host.
/// * Posts, avatars and banners come back absolute, but with the host of
///   whoever uploaded them (for example `http://127.0.0.1:18080/uploads/...`
///   from the desktop app). On a phone or emulator that loopback address is
///   the device itself, so the file is never found.
///
/// Both are rewritten onto the origin of the configured API URL. Anything
/// else (Cloudinary and other `https` URLs, non-local hosts) is returned
/// unchanged, so production behaviour does not change.
String resolveMediaUrl(String url, {Uri? apiBase}) {
  final base = apiBase ?? _configuredApiBase();
  if (base == null || base.host.isEmpty) {
    return url;
  }
  final value = url.trim();
  final origin = '${base.scheme}://${base.authority}';

  if (value.startsWith('/') && !value.startsWith('//')) {
    return '$origin$value';
  }

  final uri = Uri.tryParse(value);
  if (uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      _isLoopbackHost(uri.host) &&
      uri.path.startsWith('/uploads/')) {
    final query = uri.hasQuery ? '?${uri.query}' : '';
    return '$origin${uri.path}$query';
  }
  return url;
}

/// Whether a post's media is a video file, which this client has no player
/// for (it only draws images).
bool isVideoMediaUrl(String url) {
  final path = (Uri.tryParse(url.trim())?.path ?? url).toLowerCase();
  return path.endsWith('.mp4') ||
      path.endsWith('.webm') ||
      path.endsWith('.mov');
}

Uri? _cachedApiBase;
bool _apiBaseRead = false;

Uri? _configuredApiBase() {
  if (!_apiBaseRead) {
    _apiBaseRead = true;
    try {
      _cachedApiBase = Uri.parse(AppConfig.fromEnvironment().apiBaseUrl);
    } on Object {
      _cachedApiBase = null;
    }
  }
  return _cachedApiBase;
}

bool _isLoopbackHost(String host) {
  return host == 'localhost' ||
      host.endsWith('.localhost') ||
      host.startsWith('127.') ||
      host == '::1' ||
      host == '0.0.0.0';
}
