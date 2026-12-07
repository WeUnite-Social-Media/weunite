import '../entities/chat_realtime_event.dart';
import '../entities/conversation.dart';
import '../entities/user_presence.dart';

abstract class ChatRepository {
  Future<List<Conversation>> getConversations();
  Future<Conversation> getConversation(int conversationId);
  Future<List<ChatMessage>> getMessages({required int conversationId});
  Stream<ChatRealtimeEvent> watchConversation(int conversationId);
  Future<void> sendMessage({
    required int conversationId,
    required String content,
  });

  /// Uploads [imagePath] and sends it as an image message.
  Future<void> sendImage({
    required int conversationId,
    required String imagePath,
  });

  /// Uploads [audioPath] (a recorded voice message) and sends it as a
  /// message whose content is the uploaded file's URL. The backend's
  /// `MessageType` enum has no `AUDIO` value, so the chat UI never relies on
  /// `message.type` to recognize it — it detects audio from the URL's file
  /// extension instead, exactly like `apps/web` (see
  /// `domain/message_media.dart`).
  Future<void> sendAudio({
    required int conversationId,
    required String audioPath,
  });

  /// Uploads [filePath] (a PDF, DOC/DOCX or TXT document) and sends it as a
  /// `FILE` message whose content is the uploaded file's URL.
  Future<void> sendFile({
    required int conversationId,
    required String filePath,
  });

  /// Messages of the signed-in user's conversations whose text contains
  /// [query] (`GET /conversations/messages/search/{userId}`, at most 10).
  Future<List<ChatMessage>> searchMessages(String query);

  /// Current status of [userId] (`GET /users/{userId}/status`).
  Future<UserPresence> getUserPresence(int userId);

  /// Status of [userId]: emits the REST status first, then every update
  /// pushed on `/topic/user/{id}/status`, refetching after a reconnection.
  /// A failed fetch emits nothing (the caller keeps its last value).
  Stream<UserPresence> watchUserPresence(int userId);

  /// Opens (or creates) the 1:1 conversation with [userId]. The API returns
  /// the existing conversation when there already is one.
  Future<Conversation> startConversationWith(int userId);

  /// Read receipts for the conversation: emits when the other participant
  /// reads it, so my own messages can show as seen without a refetch.
  Stream<ChatRealtimeEvent> watchConversationRead(int conversationId);

  /// Marks the peer's messages in the conversation as read.
  Future<void> markConversationAsRead(int conversationId);
  Future<void> disconnectRealtime();
}
