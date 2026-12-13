import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/notification_page.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/notification_type.dart';
import 'package:weunite_mobile/features/notifications/domain/repositories/notification_repository.dart';
import 'package:weunite_mobile/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:weunite_mobile/features/notifications/presentation/screens/notifications_screen.dart';

import '../../helpers/large_text.dart';

const _viewer = AppUser(
  id: 1,
  name: 'Alice',
  username: 'alice',
  email: 'alice@weunite.com',
  role: 'COMPANY',
);

class _FakeAuthRepository extends Fake implements AuthRepository {
  @override
  AppUser? currentUser = _viewer;

  @override
  Future<AppUser?> restoreSession() async => currentUser;
}

class _FakeNotificationRepository implements NotificationRepository {
  _FakeNotificationRepository(this.notifications);

  /// What the server holds, newest first; pages are cut from it when asked.
  List<AppNotification> notifications;

  /// Holds page > 0 answers until completed, to interleave a realtime push.
  Completer<void>? laterPagesGate;
  final realtime = StreamController<AppNotification>.broadcast();
  final markedAsReadIds = <int>[];

  int pageSize = kNotificationPageSize;
  final pageCalls = <int>[];

  @override
  Future<NotificationPage> getNotificationsPage({required int page}) async {
    pageCalls.add(page);
    if (page > 0) {
      await laterPagesGate?.future;
    }
    final start = page * pageSize;
    final end = (start + pageSize).clamp(0, notifications.length);
    return NotificationPage(
      items: start >= notifications.length
          ? const []
          : notifications.sublist(start, end),
      hasNext: end < notifications.length,
    );
  }

  @override
  Future<int> getUnreadCount() async =>
      notifications.where((n) => !n.isRead).length;

  @override
  Future<void> markAsRead(int notificationId) async {
    markedAsReadIds.add(notificationId);
  }

  @override
  Future<void> markAllAsRead() async {}

  @override
  Future<void> delete(int notificationId) async {}

  @override
  Stream<AppNotification> watchNewNotifications() => realtime.stream;
}

class _FakeFeedRepository extends Fake implements FeedRepository {
  Future<int> Function(int commentId)? onGetCommentPostId;

  @override
  Future<int> getCommentPostId({required int commentId}) {
    final handler = onGetCommentPostId;
    if (handler == null) {
      throw UnimplementedError();
    }
    return handler(commentId);
  }
}

AppNotification _notification({
  required int id,
  required NotificationType type,
  required int relatedEntityId,
  int actorId = 20,
  String message = 'Nova interacao',
  bool isRead = false,
  String actorName = 'Bob',
  DateTime? createdAt,
}) {
  return AppNotification(
    id: id,
    userId: _viewer.id,
    type: type,
    actorId: actorId,
    actorName: actorName,
    actorUsername: 'bob',
    message: message,
    relatedEntityId: relatedEntityId,
    isRead: isRead,
    createdAt: createdAt ?? DateTime.now(),
  );
}

Future<({List<String> pushed, _FakeNotificationRepository repo})> _pump(
  WidgetTester tester, {
  required List<AppNotification> notifications,
  _FakeFeedRepository? feedRepository,
  int pageSize = kNotificationPageSize,
  Completer<void>? laterPagesGate,
  bool settle = true,
}) async {
  final pushed = <String>[];
  final notificationRepo = _FakeNotificationRepository(notifications)
    ..pageSize = pageSize
    ..laterPagesGate = laterPagesGate;
  addTearDown(notificationRepo.realtime.close);
  final cubit = NotificationsCubit(notificationRepo);
  addTearDown(cubit.close);

  final authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents())
    ..restoreSession();
  addTearDown(authCubit.close);

  Widget recordRoute(String label, GoRouterState state) {
    pushed.add(state.uri.toString());
    return Scaffold(
      appBar: AppBar(title: Text(label)),
      body: Text('route:${state.uri}'),
    );
  }

  final router = GoRouter(
    initialLocation: '/notifications',
    routes: [
      GoRoute(
        path: '/notifications',
        builder: (_, __) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/posts/:postId',
        builder: (_, state) => recordRoute('Post', state),
      ),
      GoRoute(
        path: '/chat/:conversationId',
        builder: (_, state) => recordRoute('Chat', state),
      ),
      GoRoute(
        path: '/opportunities/:opportunityId/candidates',
        builder: (_, state) => recordRoute('Candidatos', state),
      ),
      GoRoute(
        path: '/profile/:userId',
        builder: (_, state) => recordRoute('Perfil', state),
      ),
      GoRoute(
        path: '/feed',
        builder: (_, state) => recordRoute('Feed', state),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<FeedRepository>.value(
          value: feedRepository ?? _FakeFeedRepository(),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: cubit),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // A spinner that keeps animating (a held page) never lets it settle.
    await tester.pump();
    await tester.pump();
  }

  return (pushed: pushed, repo: notificationRepo);
}

void main() {
  group('pagination', () {
    List<AppNotification> numbered(int count, {int newest = 100}) => [
          for (var i = 0; i < count; i++)
            _notification(
              id: newest - i,
              type: NotificationType.postLike,
              relatedEntityId: 5,
              message: 'aviso ${newest - i}',
            ),
        ];

    testWidgets('scrolling to the end loads the next page', (tester) async {
      final env = await _pump(tester, notifications: numbered(25));

      expect(env.repo.pageCalls, [0]);
      expect(find.text('aviso 76'), findsNothing);

      await tester.dragUntilVisible(
        find.text('aviso 76'),
        find.byType(ListView).last,
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();

      expect(env.repo.pageCalls, [0, 1]);
      expect(find.text('aviso 76'), findsOneWidget);
      // Past the last page there is no footer and no further request.
      expect(find.text('Carregar mais'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets(
        'a realtime notification goes on top and the shifted next page is '
        'not listed twice', (tester) async {
      final gate = Completer<void>();
      final env = await _pump(
        tester,
        notifications: numbered(4),
        pageSize: 2,
        laterPagesGate: gate,
        settle: false,
      );
      // The first page is short, so the footer asks for page 1 at once; the
      // gate holds it while a new notification arrives.
      expect(env.repo.pageCalls, [0, 1]);

      final pushed = _notification(
        id: 101,
        type: NotificationType.postLike,
        relatedEntityId: 5,
        message: 'aviso 101',
      );
      env.repo
        ..notifications = [pushed, ...env.repo.notifications]
        ..realtime.add(pushed);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();

      for (final id in [101, 100, 99, 98]) {
        expect(find.text('aviso $id'), findsOneWidget, reason: 'id $id');
      }
      final top = tester.getTopLeft(find.text('aviso 101')).dy;
      expect(top, lessThan(tester.getTopLeft(find.text('aviso 100')).dy));
    });
  });
  for (final width in kNarrowPhoneWidths) {
    testWidgets(
        'filters, groups and long notifications fit at ${width.toInt()}dp '
        'with text scale $kLargeTextScale', (tester) async {
      useLargeTextPhone(tester, width: width);
      const name = 'Maria Fernanda dos Santos Oliveira Albuquerque';
      final types = [
        NotificationType.postLike,
        NotificationType.newFollower,
        NotificationType.newMessage,
        NotificationType.opportunitySubscription,
      ];
      await _pump(
        tester,
        notifications: [
          for (var i = 0; i < types.length; i++)
            _notification(
              id: i + 1,
              type: types[i],
              relatedEntityId: 5,
              actorName: name,
              message: '$name se inscreveu na sua oportunidade Seletiva '
                  'Feminina Sub-17 do Santos FC',
              isRead: i.isEven,
              createdAt: DateTime.now().subtract(Duration(days: i * 4)),
            ),
        ],
      );

      expectNoLayoutErrors(tester);
    });
  }

  testWidgets('POST_LIKE pushes /posts/:postId and marks as read',
      (tester) async {
    final env = await _pump(
      tester,
      notifications: [
        _notification(
          id: 1,
          type: NotificationType.postLike,
          relatedEntityId: 55,
          message: 'curtiu seu post',
        ),
      ],
    );

    await tester.tap(find.text('curtiu seu post'));
    await tester.pumpAndSettle();

    expect(env.repo.markedAsReadIds, [1]);
    expect(env.pushed, ['/posts/55']);
    expect(find.text('route:/posts/55'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Notificacoes'), findsOneWidget);
  });

  testWidgets('POST_REPOST pushes /posts/:postId', (tester) async {
    final env = await _pump(
      tester,
      notifications: [
        _notification(
          id: 2,
          type: NotificationType.postRepost,
          relatedEntityId: 77,
          message: 'republicou seu post',
        ),
      ],
    );

    await tester.tap(find.text('republicou seu post'));
    await tester.pumpAndSettle();

    expect(env.pushed, ['/posts/77']);
  });

  for (final type in [
    NotificationType.postComment,
    NotificationType.commentLike,
    NotificationType.commentReply,
  ]) {
    testWidgets(
        '${type.name} resolves comment to post, shows loading and pushes '
        '/posts/:postId?commentId=:commentId', (tester) async {
      final completer = Completer<int>();
      final requestedCommentIds = <int>[];
      final feedRepo = _FakeFeedRepository()
        ..onGetCommentPostId = (commentId) {
          requestedCommentIds.add(commentId);
          return completer.future;
        };

      final env = await _pump(
        tester,
        feedRepository: feedRepo,
        notifications: [
          _notification(
            id: 3,
            type: type,
            relatedEntityId: 88,
            message: 'interagiu no comentario',
          ),
        ],
      );

      await tester.tap(find.text('interagiu no comentario'));
      await tester.pump();

      expect(requestedCommentIds, [88]);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(env.pushed, isEmpty);

      completer.complete(12);
      await tester.pumpAndSettle();

      expect(env.repo.markedAsReadIds, [3]);
      expect(env.pushed, ['/posts/12?commentId=88']);
      expect(find.text('route:/posts/12?commentId=88'), findsOneWidget);
    });
  }

  testWidgets(
      'missing comment (404) shows friendly snackbar and does not navigate',
      (tester) async {
    final feedRepo = _FakeFeedRepository()
      ..onGetCommentPostId = (_) async => throw const AppException(
            'Comentario nao encontrado.',
            statusCode: 404,
          );

    final env = await _pump(
      tester,
      feedRepository: feedRepo,
      notifications: [
        _notification(
          id: 4,
          type: NotificationType.postComment,
          relatedEntityId: 999,
          message: 'comentou no seu post',
        ),
      ],
    );

    await tester.tap(find.text('comentou no seu post'));
    await tester.pumpAndSettle();

    expect(env.pushed, isEmpty);
    expect(find.text('Notificacoes'), findsOneWidget);
    expect(
      find.text('Esta publicacao nao esta mais disponivel.'),
      findsOneWidget,
    );
  });

  testWidgets('NEW_MESSAGE pushes /chat/:conversationId', (tester) async {
    final env = await _pump(
      tester,
      notifications: [
        _notification(
          id: 5,
          type: NotificationType.newMessage,
          relatedEntityId: 33,
          message: 'enviou uma mensagem',
        ),
      ],
    );

    await tester.tap(find.text('enviou uma mensagem'));
    await tester.pumpAndSettle();

    expect(env.pushed, ['/chat/33']);
  });

  testWidgets(
      'OPPORTUNITY_SUBSCRIPTION pushes /opportunities/:opportunityId/candidates',
      (tester) async {
    final env = await _pump(
      tester,
      notifications: [
        _notification(
          id: 6,
          type: NotificationType.opportunitySubscription,
          relatedEntityId: 41,
          message: 'se inscreveu na vaga',
        ),
      ],
    );

    await tester.tap(find.text('se inscreveu na vaga'));
    await tester.pumpAndSettle();

    expect(env.pushed, ['/opportunities/41/candidates']);
  });

  testWidgets('NEW_FOLLOWER pushes /profile/:actorId', (tester) async {
    final env = await _pump(
      tester,
      notifications: [
        _notification(
          id: 7,
          type: NotificationType.newFollower,
          actorId: 91,
          relatedEntityId: 1,
          message: 'comecou a seguir voce',
        ),
      ],
    );

    await tester.tap(find.text('comecou a seguir voce'));
    await tester.pumpAndSettle();

    expect(env.pushed, ['/profile/91']);
  });
}
