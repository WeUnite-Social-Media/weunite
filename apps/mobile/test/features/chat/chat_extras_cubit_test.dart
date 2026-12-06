import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/chat/domain/entities/chat_realtime_event.dart';
import 'package:weunite_mobile/features/chat/domain/entities/conversation.dart';
import 'package:weunite_mobile/features/chat/domain/entities/user_presence.dart';
import 'package:weunite_mobile/features/chat/domain/repositories/chat_repository.dart';
import 'package:weunite_mobile/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:weunite_mobile/features/chat/presentation/cubit/conversation_cubit.dart';
import 'package:weunite_mobile/features/chat/presentation/cubit/message_search_cubit.dart';
import 'package:weunite_mobile/features/chat/presentation/cubit/user_presence_cubit.dart';

ChatMessage _message(int id, String content) => ChatMessage(
      id: id,
      conversationId: 30,
      senderId: 9,
      content: content,
      createdAt: DateTime.utc(2026, 9, 15, 12),
    );

void main() {
  group('MessageSearchCubit', () {
    test('debounces typing and searches only the last query', () async {
      final repository = _FakeChatRepository()
        ..searchResults = [_message(1, 'treino amanha')];
      final cubit = MessageSearchCubit(
        repository,
        debounce: const Duration(milliseconds: 20),
      );

      cubit
        ..queryChanged('t')
        ..queryChanged('tr')
        ..queryChanged('treino');
      expect(cubit.state.isActive, isTrue);
      expect(cubit.state.isLoading, isTrue);
      expect(repository.searchQueries, isEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(repository.searchQueries, ['treino']);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.hasSearched, isTrue);
      expect(cubit.state.results.single.id, 1);
      await cubit.close();
    });

    test('clearing the query resets the state and drops a pending answer',
        () async {
      final gate = Completer<void>();
      final repository = _FakeChatRepository()
        ..searchGate = gate
        ..searchResults = [_message(1, 'oi')];
      final cubit = MessageSearchCubit(repository, debounce: Duration.zero);

      cubit.queryChanged('oi');
      await Future<void>.delayed(Duration.zero);
      cubit.clear();
      gate.complete();
      await pumpEventQueue();

      expect(cubit.state, const MessageSearchState());
      await cubit.close();
    });

    test('an error is exposed and retry searches again', () async {
      final repository = _FakeChatRepository()
        ..searchError = const AppException('Falha na busca');
      final cubit = MessageSearchCubit(repository, debounce: Duration.zero);

      cubit.queryChanged('oi');
      await pumpEventQueue();
      expect(cubit.state.errorMessage, 'Falha na busca');

      repository
        ..searchError = null
        ..searchResults = [_message(2, 'oi')];
      await cubit.retry();

      expect(cubit.state.errorMessage, isNull);
      expect(cubit.state.results.single.id, 2);
      expect(repository.searchQueries, ['oi', 'oi']);
      await cubit.close();
    });
  });

  group('UserPresenceCubit', () {
    test('follows the repository presence stream', () async {
      final repository = _FakeChatRepository();
      final cubit = UserPresenceCubit(userId: 9, repository: repository)
        ..start();
      expect(cubit.state, isNull);

      repository.presence(9).add(const UserPresence(userId: 9, isOnline: true));
      await pumpEventQueue();
      expect(cubit.state?.isOnline, isTrue);

      await cubit.close();
      expect(repository.presence(9).hasListener, isFalse);
    });
  });

  group('ChatCubit presence', () {
    test('watches each peer once and exposes who is online', () async {
      final repository = _FakeChatRepository()
        ..conversations = const [
          Conversation(id: 1, peerUserId: 9),
          Conversation(id: 2, peerUserId: 9),
          Conversation(id: 3, peerUserId: 4),
        ];
      final cubit = ChatCubit(repository, currentUserId: 7);

      await cubit.loadConversations();
      expect(repository.watchedPresence, [9, 4]);

      repository.presence(9).add(const UserPresence(userId: 9, isOnline: true));
      await pumpEventQueue();

      final conversations = cubit.state.conversations;
      expect(
        cubit.state.isPeerOnline(conversations.firstWhere((c) => c.id == 1)),
        isTrue,
      );
      expect(
        cubit.state.isPeerOnline(conversations.firstWhere((c) => c.id == 3)),
        isFalse,
      );

      // A peer that leaves the list stops being watched.
      repository.conversations = const [Conversation(id: 3, peerUserId: 4)];
      await cubit.loadConversations();
      expect(repository.presence(9).hasListener, isFalse);
      expect(cubit.state.presences.containsKey(9), isFalse);

      await cubit.close();
    });
  });

  group('ConversationCubit.sendFile', () {
    test('sends through the repository and bumps messageSentTick', () async {
      final repository = _FakeChatRepository();
      final cubit =
          ConversationCubit(conversationId: 30, repository: repository);

      await cubit.sendFile('/tmp/a.pdf');

      expect(repository.sentFiles, ['/tmp/a.pdf']);
      expect(cubit.state.isSending, isFalse);
      expect(cubit.state.messageSentTick, 1);
      await cubit.close();
    });

    test('an upload failure becomes an action error', () async {
      final repository = _FakeChatRepository()
        ..sendFileError = const AppException('Arquivo muito grande');
      final cubit =
          ConversationCubit(conversationId: 30, repository: repository);

      await cubit.sendFile('/tmp/a.pdf');

      expect(cubit.state.isSending, isFalse);
      expect(cubit.state.actionErrorMessage, 'Arquivo muito grande');
      expect(cubit.state.messageSentTick, 0);
      await cubit.close();
    });
  });
}

class _FakeChatRepository implements ChatRepository {
  List<Conversation> conversations = const [];
  List<ChatMessage> searchResults = const [];
  AppException? searchError;
  Completer<void>? searchGate;
  final searchQueries = <String>[];
  final sentFiles = <String>[];
  AppException? sendFileError;
  final watchedPresence = <int>[];
  final _presence = <int, StreamController<UserPresence>>{};

  StreamController<UserPresence> presence(int userId) =>
      _presence.putIfAbsent(userId, StreamController<UserPresence>.broadcast);

  @override
  Future<List<ChatMessage>> searchMessages(String query) async {
    searchQueries.add(query);
    await searchGate?.future;
    final error = searchError;
    if (error != null) {
      throw error;
    }
    return searchResults;
  }

  @override
  Stream<UserPresence> watchUserPresence(int userId) {
    watchedPresence.add(userId);
    return presence(userId).stream;
  }

  @override
  Future<UserPresence> getUserPresence(int userId) async =>
      UserPresence(userId: userId, isOnline: false);

  @override
  Future<void> sendFile({
    required int conversationId,
    required String filePath,
  }) async {
    final error = sendFileError;
    if (error != null) {
      throw error;
    }
    sentFiles.add(filePath);
  }

  @override
  Future<List<Conversation>> getConversations() async => conversations;

  @override
  Stream<ChatRealtimeEvent> watchConversation(int conversationId) =>
      const Stream.empty();

  @override
  Stream<ChatRealtimeEvent> watchConversationRead(int conversationId) =>
      const Stream.empty();

  @override
  Future<Conversation> getConversation(int conversationId) =>
      throw UnimplementedError();

  @override
  Future<List<ChatMessage>> getMessages({required int conversationId}) async =>
      const [];

  @override
  Future<void> sendMessage({
    required int conversationId,
    required String content,
  }) async {}

  @override
  Future<void> sendImage({
    required int conversationId,
    required String imagePath,
  }) async {}

  @override
  Future<void> sendAudio({
    required int conversationId,
    required String audioPath,
  }) async {}

  @override
  Future<Conversation> startConversationWith(int userId) =>
      throw UnimplementedError();

  @override
  Future<void> markConversationAsRead(int conversationId) async {}

  @override
  Future<void> disconnectRealtime() async {}
}
