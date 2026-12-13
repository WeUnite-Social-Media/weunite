import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/chat/domain/entities/chat_realtime_event.dart';
import 'package:weunite_mobile/features/chat/domain/entities/conversation.dart';
import 'package:weunite_mobile/features/chat/domain/entities/user_presence.dart';
import 'package:weunite_mobile/features/chat/domain/repositories/chat_repository.dart';
import 'package:weunite_mobile/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:weunite_mobile/features/chat/presentation/screens/conversations_screen.dart';

import '../../helpers/large_text.dart';

const _longName = 'Maria Fernanda dos Santos Oliveira Albuquerque';

/// The conversation list and the message search results with large text on
/// narrow phones: long names, long previews, big unread counts.
void main() {
  Future<void> pump(WidgetTester tester, double width) async {
    useLargeTextPhone(tester, width: width);
    final repository = _FakeChatRepository();
    final cubit = ChatCubit(repository, currentUserId: 7);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: RepositoryProvider<ChatRepository>.value(
          value: repository,
          child: BlocProvider.value(
            value: cubit,
            child: const Scaffold(body: ConversationsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final width in kNarrowPhoneWidths) {
    group('at ${width.toInt()}dp with text scale $kLargeTextScale', () {
      testWidgets('conversation list', (tester) async {
        await pump(tester, width);

        expect(find.text(_longName), findsWidgets);
        expectNoLayoutErrors(tester);
      });

      testWidgets('message search results', (tester) async {
        await pump(tester, width);

        await tester.enterText(find.byType(TextField).first, 'treino');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        expectNoLayoutErrors(tester);
      });
    });
  }
}

class _FakeChatRepository implements ChatRepository {
  @override
  Future<List<Conversation>> getConversations() async => [
        for (var i = 1; i <= 3; i++)
          Conversation(
            id: i,
            peerUserId: 10 + i,
            peerName: _longName,
            peerUsername: 'mariafernanda_santos_oliveira_oficial',
            lastMessage: 'Combinado, nos vemos no treino de amanha cedo ' * 3,
            lastMessageAt: DateTime(2025, 3, 1, 8),
            unreadCount: 1234,
          ),
      ];

  @override
  Future<List<ChatMessage>> searchMessages(String query) async => [
        ChatMessage(
          id: 1,
          conversationId: 1,
          senderId: 11,
          content: 'Bora para o treino amanha? ' * 6,
          createdAt: DateTime(2025, 3, 1, 8),
        ),
      ];

  @override
  Stream<UserPresence> watchUserPresence(int userId) =>
      Stream.value(UserPresence(userId: userId, isOnline: true));

  @override
  Stream<ChatRealtimeEvent> watchConversation(int conversationId) =>
      const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
