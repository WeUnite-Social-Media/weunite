import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/notification_page.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/notification_type.dart';
import 'package:weunite_mobile/features/notifications/domain/repositories/notification_repository.dart';
import 'package:weunite_mobile/features/notifications/presentation/cubit/notifications_cubit.dart';

AppNotification _notification(int id, {bool isRead = false}) => AppNotification(
      id: id,
      userId: 1,
      type: NotificationType.postLike,
      actorId: 2,
      actorName: 'Bob',
      actorUsername: 'bob',
      relatedEntityId: 10,
      message: 'aviso $id',
      isRead: isRead,
      createdAt: DateTime.utc(2026, 9, 26, 10),
    );

/// Marking as read, marking all as read and deleting are optimistic. A
/// failure must only undo that action, not bring back the list and the
/// counter as they were when it started: a notification pushed over STOMP,
/// or another action that succeeded meanwhile, stays.
void main() {
  late _GatedRepository repository;
  late NotificationsCubit cubit;

  setUp(() async {
    repository = _GatedRepository();
    cubit = NotificationsCubit(repository);
    await cubit.load();
  });

  tearDown(() async {
    await cubit.close();
    await repository.realtime.close();
  });

  List<int> ids() => [for (final n in cubit.state.notifications) n.id];
  AppNotification byId(int id) =>
      cubit.state.notifications.firstWhere((n) => n.id == id);

  Future<void> push(AppNotification notification) async {
    repository.realtime.add(notification);
    await pumpEventQueue();
  }

  test('a failed markAsRead keeps a notification pushed meanwhile', () async {
    final mark = cubit.markAsRead(1);
    await push(_notification(3));

    repository.fail();
    await mark;

    expect(ids(), [3, 1, 2]);
    expect(byId(1).isRead, isFalse);
    expect(cubit.state.unreadCount, 3);
  });

  test('a failed markAsRead does not undo another one that succeeded',
      () async {
    final markA = cubit.markAsRead(1);
    final markB = cubit.markAsRead(2);

    repository.succeed(2);
    await markB;
    repository.fail(1);
    await markA;

    expect(byId(1).isRead, isFalse);
    expect(byId(2).isRead, isTrue);
    expect(cubit.state.unreadCount, 1);
  });

  test('a failed markAllAsRead keeps a notification pushed meanwhile',
      () async {
    final markAll = cubit.markAllAsRead();
    await push(_notification(3));

    repository.fail();
    await markAll;

    expect(ids(), [3, 1, 2]);
    final readFlags = [for (final n in cubit.state.notifications) n.isRead];
    expect(readFlags, [false, false, false]);
    expect(cubit.state.unreadCount, 3);
  });

  test('a failed delete puts the notification back and keeps the push',
      () async {
    final delete = cubit.delete(2);
    await push(_notification(3));

    repository.fail();
    await delete;

    expect(ids(), [3, 1, 2]);
    expect(cubit.state.unreadCount, 3);
  });
}

class _GatedRepository implements NotificationRepository {
  final realtime = StreamController<AppNotification>.broadcast();
  final _pending = <Object, Completer<void>>{};

  Future<void> _hold(Object key) => (_pending[key] = Completer<void>()).future;

  /// Completes the request for [key] (a notification id, or the only
  /// pending one when omitted).
  void succeed([Object? key]) =>
      _pending.remove(key ?? _pending.keys.single)!.complete();

  void fail([Object? key]) => _pending
      .remove(key ?? _pending.keys.single)!
      .completeError(const AppException('Falhou'));

  @override
  Future<NotificationPage> getNotificationsPage({required int page}) async =>
      NotificationPage(
        items: [_notification(1), _notification(2)],
        hasNext: false,
      );

  @override
  Future<int> getUnreadCount() async => 2;

  @override
  Future<void> markAsRead(int notificationId) => _hold(notificationId);

  @override
  Future<void> markAllAsRead() => _hold('all');

  @override
  Future<void> delete(int notificationId) => _hold(notificationId);

  @override
  Stream<AppNotification> watchNewNotifications() => realtime.stream;
}
