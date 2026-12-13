import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/core/widgets/app_bottom_nav.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/chat/domain/entities/chat_realtime_event.dart';
import 'package:weunite_mobile/features/chat/domain/entities/conversation.dart';
import 'package:weunite_mobile/features/chat/domain/entities/user_presence.dart';
import 'package:weunite_mobile/features/chat/domain/repositories/chat_repository.dart';
import 'package:weunite_mobile/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:weunite_mobile/features/home/presentation/app_shell.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/notification_page.dart';
import 'package:weunite_mobile/features/notifications/domain/repositories/notification_repository.dart';
import 'package:weunite_mobile/features/notifications/presentation/cubit/notifications_cubit.dart';

import '../../helpers/large_text.dart';

/// `AppShell` (brand, bell with badge, logout, bottom nav with the chat
/// badge) with large text on narrow phones, inside a minimal
/// `StatefulShellRoute` like the app's router.
void main() {
  for (final width in kNarrowPhoneWidths) {
    testWidgets(
        'app bar and bottom nav fit at ${width.toInt()}dp with text scale '
        '$kLargeTextScale', (tester) async {
      useLargeTextPhone(tester, width: width);

      final authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents());
      addTearDown(authCubit.close);
      await authCubit.restoreSession();
      final notificationsCubit = NotificationsCubit(_FakeNotificationRepo());
      addTearDown(notificationsCubit.close);
      final chatCubit = ChatCubit(_FakeChatRepository(), currentUserId: 1);
      addTearDown(chatCubit.close);

      final router = GoRouter(
        initialLocation: '/tab/0',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, __, shell) => AppShell(navigationShell: shell),
            branches: [
              for (var i = 0; i < AppTab.values.length; i++)
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: '/tab/$i',
                      builder: (_, __) => Center(child: Text('aba $i')),
                    ),
                  ],
                ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: authCubit),
            BlocProvider.value(value: notificationsCubit),
            BlocProvider.value(value: chatCubit),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await notificationsCubit.load();
      await chatCubit.loadConversations();
      await tester.pumpAndSettle();

      expect(find.text('9+'), findsWidgets);
      expect(find.byTooltip('Sair'), findsOneWidget);
      expectNoLayoutErrors(tester);

      for (var i = 1; i < AppTab.values.length; i++) {
        await tester.tap(find.byType(NavigationDestination).at(i));
        await tester.pumpAndSettle();
        expectNoLayoutErrors(tester);
      }
    });
  }
}

class _FakeAuthRepository implements AuthRepository {
  @override
  AppUser? get currentUser => const AppUser(
        id: 1,
        name: 'Maria Fernanda dos Santos Oliveira Albuquerque',
        username: 'mariafernanda_santos_oliveira_oficial',
        email: 'maria@weunite.com',
        role: 'ATHLETE',
      );

  @override
  Future<AppUser?> restoreSession() async => currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotificationRepo implements NotificationRepository {
  @override
  Future<NotificationPage> getNotificationsPage({required int page}) async =>
      const NotificationPage(items: [], hasNext: false);

  @override
  Future<int> getUnreadCount() async => 120;

  @override
  Stream<AppNotification> watchNewNotifications() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeChatRepository implements ChatRepository {
  @override
  Future<List<Conversation>> getConversations() async => const [
        Conversation(id: 1, peerUserId: 2, unreadCount: 120),
      ];

  @override
  Stream<ChatRealtimeEvent> watchConversation(int conversationId) =>
      const Stream.empty();

  @override
  Stream<UserPresence> watchUserPresence(int userId) => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
