import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/chat/domain/entities/chat_realtime_event.dart';
import 'package:weunite_mobile/features/chat/domain/entities/conversation.dart';
import 'package:weunite_mobile/features/chat/domain/entities/user_presence.dart';
import 'package:weunite_mobile/features/chat/domain/repositories/chat_repository.dart';
import 'package:weunite_mobile/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:weunite_mobile/features/chat/presentation/screens/conversation_screen.dart';
import 'package:weunite_mobile/features/chat/presentation/screens/conversations_screen.dart';

import '../helpers/fake_network_images.dart';

const _avatar = 'https://res.cloudinary.com/demo/image/upload/v1/bob.jpg';

/// The conversation list and a conversation for screen-reader users:
/// labelled controls, 48dp tap targets and readable secondary text.
void main() {
  setUpAll(useFakeNetworkImages);

  // The composer's voice recorder creates the `record` plugin; there is no
  // platform side in widget tests.
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (_) async => null,
    );
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
    final repository = _Chat();
    final auth = AuthCubit(_Auth(), SessionEvents());
    addTearDown(auth.close);
    await auth.restoreSession();
    final chat = ChatCubit(repository, currentUserId: 7);
    addTearDown(chat.close);
    await tester.pumpWidget(
      RepositoryProvider<ChatRepository>.value(
        value: repository,
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: auth),
            BlocProvider.value(value: chat),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: home),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> expectGuidelines(WidgetTester tester) async {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  testWidgets('conversation list meets the a11y guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const Scaffold(body: ConversationsScreen()));
    await expectGuidelines(tester);
    handle.dispose();
  });

  testWidgets('conversation meets the a11y guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      ConversationScreen(conversation: _conversation),
    );
    await expectGuidelines(tester);
    handle.dispose();
  });

  testWidgets('the conversation header opens the profile and says so',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, ConversationScreen(conversation: _conversation));

    final header = tester.getSemantics(find.text('Bob Silva'));
    expect(header, isSemantics(hint: 'Abrir perfil'));
    expect(header.rect.height, greaterThanOrEqualTo(48));
    handle.dispose();
  });
}

const _conversation = Conversation(
  id: 30,
  peerUserId: 2,
  peerName: 'Bob Silva',
  peerUsername: 'bob',
  peerAvatar: _avatar,
  lastMessage: 'Bora treinar amanha?',
  unreadCount: 2,
);

class _Chat implements ChatRepository {
  @override
  Future<List<Conversation>> getConversations() async => [
        _conversation,
        const Conversation(
          id: 31,
          peerUserId: 3,
          peerName: 'Ana Lima',
          peerUsername: 'ana',
          lastMessage: 'Valeu!',
        ),
      ];

  @override
  Future<List<ChatMessage>> getMessages({required int conversationId}) async =>
      [
        ChatMessage(
          id: 1,
          conversationId: 30,
          senderId: 2,
          content: 'Bora treinar amanha?',
          createdAt: DateTime.utc(2026, 9, 26, 10),
        ),
        ChatMessage(
          id: 2,
          conversationId: 30,
          senderId: 7,
          content: 'Bora!',
          createdAt: DateTime.utc(2026, 9, 26, 10, 5),
          read: true,
        ),
      ];

  @override
  Stream<ChatRealtimeEvent> watchConversation(int conversationId) =>
      const Stream.empty();

  @override
  Stream<ChatRealtimeEvent> watchConversationRead(int conversationId) =>
      const Stream.empty();

  @override
  Stream<UserPresence> watchUserPresence(int userId) =>
      Stream.value(UserPresence(userId: userId, isOnline: true));

  @override
  Future<void> markConversationAsRead(int conversationId) async {}

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth implements AuthRepository {
  @override
  AppUser? get currentUser => const AppUser(
        id: 7,
        name: 'Alice',
        username: 'alice',
        email: 'a@a.com',
        role: 'ATHLETE',
      );
  @override
  Future<AppUser?> restoreSession() async => currentUser;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
