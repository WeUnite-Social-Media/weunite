import 'package:dio/dio.dart';

/// Media type for an image part, from the file extension. Cloudinary rejects
/// uploads sent as `application/octet-stream`, so every image part must be
/// typed (posts and chat attachments both use this).
DioMediaType imageMediaTypeFor(String filename) {
  final extension =
      filename.contains('.') ? filename.split('.').last.toLowerCase() : '';
  return switch (extension) {
    'png' => DioMediaType('image', 'png'),
    'gif' => DioMediaType('image', 'gif'),
    'webp' => DioMediaType('image', 'webp'),
    'heic' || 'heif' => DioMediaType('image', 'heic'),
    _ => DioMediaType('image', 'jpeg'),
  };
}

/// Media type for a chat audio attachment, from its file extension. The
/// `record` package defaults to `.m4a` (AAC in an MP4 container) on both
/// Android and iOS, which this maps to `audio/mp4`; other extensions are
/// mapped for completeness in case a future recorder configuration changes
/// the output format. Same reasoning as [imageMediaTypeFor]: the multipart
/// part must carry a real media type for Cloudinary's `auto` upload to
/// recognize it, not `application/octet-stream`.
DioMediaType audioMediaTypeFor(String filename) {
  final extension =
      filename.contains('.') ? filename.split('.').last.toLowerCase() : '';
  return switch (extension) {
    'mp3' => DioMediaType('audio', 'mpeg'),
    'wav' => DioMediaType('audio', 'wav'),
    'ogg' => DioMediaType('audio', 'ogg'),
    'webm' => DioMediaType('audio', 'webm'),
    _ => DioMediaType('audio', 'mp4'),
  };
}

/// Media type for a post's media part: a video type for video extensions
/// (the API stores the post as `VIDEO` and uploads it to Cloudinary as a
/// video only when the part says `video/*`), [imageMediaTypeFor] otherwise.
DioMediaType postMediaTypeFor(String filename) {
  final extension =
      filename.contains('.') ? filename.split('.').last.toLowerCase() : '';
  return switch (extension) {
    'mp4' || 'm4v' => DioMediaType('video', 'mp4'),
    'mov' => DioMediaType('video', 'quicktime'),
    'webm' => DioMediaType('video', 'webm'),
    '3gp' => DioMediaType('video', '3gpp'),
    'mkv' => DioMediaType('video', 'x-matroska'),
    _ => imageMediaTypeFor(filename),
  };
}

/// Media type for a chat document attachment (PDF, DOC/DOCX, TXT — the same
/// extensions `apps/web`'s `MessageInput.tsx` accepts besides images), from
/// its file extension. Unknown extensions fall back to
/// `application/octet-stream`.
DioMediaType documentMediaTypeFor(String filename) {
  final extension =
      filename.contains('.') ? filename.split('.').last.toLowerCase() : '';
  return switch (extension) {
    'pdf' => DioMediaType('application', 'pdf'),
    'doc' => DioMediaType('application', 'msword'),
    'docx' => DioMediaType(
        'application',
        'vnd.openxmlformats-officedocument.wordprocessingml.document',
      ),
    'txt' => DioMediaType('text', 'plain'),
    _ => DioMediaType('application', 'octet-stream'),
  };
}
