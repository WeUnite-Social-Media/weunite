/// Video file extensions a post can carry. Mirrors apps/web's
/// `PostMedia.tsx` (`resolveMediaType`) plus the formats Android/iOS
/// galleries hand back (`.3gp`, `.m4v`, `.mkv`).
const _videoExtensions = {'mp4', 'mov', 'webm', 'm4v', '3gp', 'mkv'};

/// Whether a post's media URL points to a video, for posts whose API answer
/// has no `mediaType` (see `Post.hasVideo`). Like apps/web, it looks at the
/// URL: Cloudinary serves videos from `/video/upload/`, and the extension
/// covers the rest.
bool isVideoUrl(String url) {
  final normalized = url.toLowerCase();
  if (normalized.contains('/video/upload/')) {
    return true;
  }
  return _videoExtensions
      .contains(_extensionOf(Uri.tryParse(normalized)?.path ?? normalized));
}

/// Whether a local file picked for a new post is a video, by extension.
bool isVideoFile(String path) => _videoExtensions.contains(_extensionOf(path));

String _extensionOf(String path) {
  final name = path.split(RegExp(r'[\/]')).last;
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}
