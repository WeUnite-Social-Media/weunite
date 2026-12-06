import 'dart:async';

import '../../../core/contracts/user_dto.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/network/image_media_type.dart';
import '../../../core/session/current_user_provider.dart';
import '../domain/entities/chat_realtime_event.dart';
import '../domain/entities/conversation.dart';
import '../domain/entities/user_presence.dart';
import '../domain/repositories/chat_repository.dart';
import 'chat_models.dart';
import 'chat_realtime_client.dart';
import 'chat_remote_data_source.dart';

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({
    required ChatRemoteDataSource remoteDataSource,
    required ChatRealtimeClient realtimeClient,
    required CurrentUserProvider currentUserProvider,
  })  : _remoteDataSource = remoteDataSource,
        _currentUserProvider = currentUserProvider,
        _realtimeClient = realtimeClient;

  final ChatRemoteDataSource _remoteDataSource;
  final CurrentUserProvider _currentUserProvider;
  final ChatRealtimeClient _realtimeClient;

  @override
  Future<List<Conversation>> getConversations() async {
    final userId = _currentUserProvider.requireUserId();
    final dtos = await _remoteDataSource.getConversations(userId);
    final peerIds =
        dtos.map((dto) => dto.peerUserIdFor(userId)).whereType<int>().toSet();
    final peers = await _loadPeers(peerIds);
    return dtos.map((dto) {
      final peerId = dto.peerUserIdFor(userId);
      return dto.toEntity(
        peerUserId: peerId,
        peer: peerId == null ? null : peers[peerId],
      );
    }).toList();
  }

  @override
  Future<Conversation> getConversation(int conversationId) async {
    final userId = _currentUserProvider.requireUserId();
    final dto = await _remoteDataSource.getConversation(
      conversationId: conversationId,
      userId: userId,
    );
    final peerId = dto.peerUserIdFor(userId);
    final peer = peerId == null ? null : (await _loadPeers({peerId}))[peerId];
    return dto.toEntity(peerUserId: peerId, peer: peer);
  }

  @override
  Future<List<ChatMessage>> getMessages({required int conversationId}) async {
    final messages = await _remoteDataSource.getMessages(
      conversationId: conversationId,
      userId: _currentUserProvider.requireUserId(),
    );
    return messages.map((item) => item.toEntity()).toList();
  }

  @override
  Stream<ChatRealtimeEvent> watchConversation(int conversationId) {
    return _realtimeClient.subscribeConversation(conversationId);
  }

  @override
  Future<void> sendMessage({
    required int conversationId,
    required String content,
  }) async {
    _realtimeClient.sendMessage(
      conversationId: conversationId,
      senderId: _currentUserProvider.requireUserId(),
      content: content,
    );
  }

  @override
  Future<void> sendImage({
    required int conversationId,
    required String imagePath,
  }) async {
    final senderId = _currentUserProvider.requireUserId();
    // The upload endpoint only stores the file and returns its URL; the
    // message itself still goes through STOMP, typed as an image.
    final url = await _remoteDataSource.uploadAttachment(
      conversationId: conversationId,
      senderId: senderId,
      filePath: imagePath,
      contentType: imageMediaTypeFor(imagePath),
    );
    _realtimeClient.sendMessage(
      conversationId: conversationId,
      senderId: senderId,
      content: url,
      type: MessageTypeDto.image,
    );
  }

  @override
  Future<void> sendAudio({
    required int conversationId,
    required String audioPath,
  }) async {
    final senderId = _currentUserProvider.requireUserId();
    final url = await _remoteDataSource.uploadAttachment(
      conversationId: conversationId,
      senderId: senderId,
      filePath: audioPath,
      contentType: audioMediaTypeFor(audioPath),
    );
    _realtimeClient.sendMessage(
      conversationId: conversationId,
      senderId: senderId,
      content: url,
      // The backend's MessageType enum (Message.java) only has
      // TEXT/IMAGE/FILE — there is no AUDIO value to send, so this reuses
      // FILE (a generic attachment), same as `apps/web`'s actual wire
      // behavior for every attachment type it sends over STOMP. The chat UI
      // never reads this back to tell audio apart from a plain file: it
      // detects audio from the content URL's extension (message_media.dart).
      type: MessageTypeDto.file,
    );
  }

  @override
  Future<void> sendFile({
    required int conversationId,
    required String filePath,
  }) async {
    final senderId = _currentUserProvider.requireUserId();
    final url = await _remoteDataSource.uploadAttachment(
      conversationId: conversationId,
      senderId: senderId,
      filePath: filePath,
      contentType: documentMediaTypeFor(filePath),
    );
    // Same as `apps/web`'s `MessageInput.tsx`: the uploaded URL goes over
    // STOMP as the content of a FILE message.
    _realtimeClient.sendMessage(
      conversationId: conversationId,
      senderId: senderId,
      content: url,
      type: MessageTypeDto.file,
    );
  }

  @override
  Future<List<ChatMessage>> searchMessages(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const [];
    }
    final messages = await _remoteDataSource.searchMessages(
      userId: _currentUserProvider.requireUserId(),
      query: trimmed,
    );
    return messages.map((item) => item.toEntity()).toList();
  }

  @override
  Future<UserPresence> getUserPresence(int userId) async {
    final dto = await _remoteDataSource.getUserStatus(userId);
    return dto.toEntity();
  }

  @override
  Stream<UserPresence> watchUserPresence(int userId) {
    late final StreamController<UserPresence> controller;
    StreamSubscription<UserStatusEvent>? subscription;
    // Bumped by every pushed update, so a REST answer that was requested
    // before it (and arrives after it) doesn't overwrite fresher data.
    var version = 0;

    Future<void> refresh() async {
      final requestedAt = version;
      try {
        final presence = await getUserPresence(userId);
        if (!controller.isClosed && requestedAt == version) {
          controller.add(presence);
        }
      } on AppException {
        // Best-effort: keep whatever the caller already shows.
      }
    }

    controller = StreamController<UserPresence>(
      onListen: () {
        subscription = _realtimeClient.subscribeUserStatus(userId).listen(
          (event) {
            switch (event) {
              case UserStatusChanged(:final presence):
                if (presence.userId != userId) {
                  return;
                }
                version++;
                controller.add(presence);
              case UserStatusResync():
                unawaited(refresh());
            }
          },
          onError: (Object _) {},
        );
        unawaited(refresh());
      },
      onCancel: () async {
        await subscription?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  @override
  Future<Conversation> startConversationWith(int userId) async {
    final currentUserId = _currentUserProvider.requireUserId();
    final dto = await _remoteDataSource.createConversation(
      initiatorUserId: currentUserId,
      participantId: userId,
    );
    final peerId = dto.peerUserIdFor(currentUserId) ?? userId;
    final peer = (await _loadPeers({peerId}))[peerId];
    return dto.toEntity(peerUserId: peerId, peer: peer);
  }

  @override
  Stream<ChatRealtimeEvent> watchConversationRead(int conversationId) {
    return _realtimeClient.subscribeConversationRead(conversationId);
  }

  @override
  Future<void> markConversationAsRead(int conversationId) async {
    final userId = _currentUserProvider.requireUserId();
    await _remoteDataSource.markAsRead(
      conversationId: conversationId,
      userId: userId,
    );
    // The REST call persists it but broadcasts nothing; this is what lets the
    // sender see the ticks turn green without refetching.
    _realtimeClient.sendReadReceipt(
      conversationId: conversationId,
      userId: userId,
    );
  }

  @override
  Future<void> disconnectRealtime() {
    return _realtimeClient.disconnect();
  }

  /// Fetches [ids] concurrently. A 404 (peer no longer accessible) resolves
  /// to `null` for that id instead of failing the whole lookup; any other
  /// error is rethrown.
  Future<Map<int, UserDto?>> _loadPeers(Set<int> ids) async {
    final entries = await Future.wait(
      ids.map((id) async {
        try {
          return MapEntry(id, await _remoteDataSource.getUser(id));
        } on AppException catch (error) {
          if (error.statusCode == 404) {
            return MapEntry<int, UserDto?>(id, null);
          }
          rethrow;
        }
      }),
    );
    return Map.fromEntries(entries);
  }
}
