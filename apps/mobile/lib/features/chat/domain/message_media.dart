/// Kind of media a chat message's content represents, detected from the
/// message content itself rather than from `ChatMessageType`/`message.type`.
///
/// The backend's `MessageType` enum (`Message.java`) only declares
/// `TEXT`, `IMAGE`, `FILE` — there is no `AUDIO` value. `apps/web` sends an
/// audio attachment as a plain message whose content is the uploaded file's
/// URL, and its `Message.tsx` decides it is audio purely by matching the URL
/// against a regex on the file extension (never by reading a message type
/// field, since the backend has nothing to read there). This mirrors that
/// same regex so the mobile bubble and the web bubble agree on what counts
/// as playable audio vs. a displayable image vs. plain text, independent of
/// whatever `MessageTypeDto` the message happens to carry.
enum MessageMediaKind { text, image, audio, file }

/// Mirrors `Message.tsx`'s `isImageUrl`: `/\.(jpg|jpeg|png|gif|webp)$/i`.
final RegExp _imageUrlPattern = RegExp(
  r'\.(jpg|jpeg|png|gif|webp)$',
  caseSensitive: false,
);

/// Based on `Message.tsx`'s `isAudioUrl` (`/\.(mp3|wav|ogg|m4a|webm)$/i`), plus
/// the extensions Cloudinary actually hands back to this app.
///
/// The web only ever produces `.webm`, because MediaRecorder records to it.
/// Recording on a phone produces AAC/m4a, and Cloudinary — which the API
/// uploads to with `resource_type: auto` — stores audio as a *video* resource
/// and returns it as **`.mp4`**. Without `mp4` here an audio message we sent
/// ourselves fell through to the plain-text branch and showed the raw
/// Cloudinary link instead of a player.
///
/// `mp4` is safe to treat as audio in chat: the API's `MessageType` has no
/// video value and the app never sends video, so a `/video/upload/` URL in a
/// conversation is always a voice message.
final RegExp _audioUrlPattern = RegExp(
  r'\.(mp3|wav|ogg|m4a|aac|mp4|webm)$',
  caseSensitive: false,
);

/// Document attachments the chat accepts (`apps/web`'s `MessageInput.tsx`
/// `accept`: `.pdf,.doc,.docx,.txt`).
const kChatDocumentExtensions = ['pdf', 'doc', 'docx', 'txt'];

final RegExp _documentUrlPattern = RegExp(
  '\\.(${kChatDocumentExtensions.join('|')})\$',
  caseSensitive: false,
);

/// A single http(s) URL with nothing else around it — what an uploaded
/// attachment's message content is (the API stores the Cloudinary URL).
final RegExp _attachmentUrlPattern = RegExp(r'^https?://\S+$');

/// Whether [content] is an uploaded attachment's URL.
bool isAttachmentUrl(String content) =>
    _attachmentUrlPattern.hasMatch(content.trim());

/// Detects the media kind of a message's [content] by its file extension,
/// case-insensitively. A lone http(s) URL to a PDF/DOC/DOCX/TXT is
/// [MessageMediaKind.file]; plain text (including a URL with no recognized
/// extension) is [MessageMediaKind.text]. A `FILE`-typed message whose URL
/// has another extension is also shown as a file — see the chat bubble.
MessageMediaKind detectMessageMediaKind(String content) {
  if (_imageUrlPattern.hasMatch(content)) {
    return MessageMediaKind.image;
  }
  if (_audioUrlPattern.hasMatch(content)) {
    return MessageMediaKind.audio;
  }
  if (isAttachmentUrl(content) && _documentUrlPattern.hasMatch(content)) {
    return MessageMediaKind.file;
  }
  return MessageMediaKind.text;
}

/// File name shown on an attachment card: the URL's last path segment,
/// percent-decoded (same as `Message.tsx`'s `getFileName`, which falls back
/// to "arquivo").
String attachmentFileName(String url) {
  final uri = Uri.tryParse(url.trim());
  final segments = uri?.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments == null || segments.isEmpty) {
    return 'arquivo';
  }
  return segments.last;
}
