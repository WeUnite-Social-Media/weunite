import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/notification_page.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/notification_type.dart';
import 'package:weunite_mobile/features/notifications/domain/repositories/notification_repository.dart';
import 'package:weunite_mobile/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:weunite_mobile/features/notifications/presentation/screens/notifications_screen.dart';

import '../helpers/fake_network_images.dart';

/// The notifications screen (search, filters, "Marcar todas como lidas",
/// read and unread items) for screen-reader users.
void main() {
  setUpAll(useFakeNetworkImages);

  testWidgets('meets the tap target, label and text contrast guidelines',
      (tester) async {
    final handle = tester.ensureSemantics();
    final cubit = NotificationsCubit(_Notifications());
    addTearDown(cubit.close);
    await tester.pumpWidget(
      RepositoryProvider<FeedRepository>.value(
        value: _Feed(),
        child: BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const NotificationsScreen(),
          ),
        ),
      ),
    );
    await cubit.load();
    await tester.pumpAndSettle();

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));

    // The unread state is only a tint and a dot on screen; it is read out.
    expect(find.text('Bob Silva curtiu seu post'), findsNWidgets(2));
    final unread = tester.getSemantics(
      find.text('Bob Silva curtiu seu post').first,
    );
    final read = tester.getSemantics(
      find.text('Bob Silva curtiu seu post').last,
    );
    expect(unread.label, contains('Nao lida'));
    expect(read.label, isNot(contains('Nao lida')));
    handle.dispose();
  });
}

AppNotification _notification(int id, {required bool isRead}) =>
    AppNotification(
      id: id,
      userId: 1,
      type: NotificationType.postLike,
      actorId: 2,
      actorName: 'Bob Silva',
      actorUsername: 'bob',
      actorProfileImg:
          'https://res.cloudinary.com/demo/image/upload/v1/bob.jpg',
      relatedEntityId: 10,
      message: 'Bob Silva curtiu seu post',
      isRead: isRead,
      createdAt: DateTime.now().subtract(Duration(hours: id)),
    );

class _Notifications implements NotificationRepository {
  @override
  Future<NotificationPage> getNotificationsPage({required int page}) async =>
      NotificationPage(
        items: [
          _notification(1, isRead: false),
          _notification(2, isRead: true),
        ],
        hasNext: false,
      );

  @override
  Future<int> getUnreadCount() async => 1;

  @override
  Stream<AppNotification> watchNewNotifications() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Feed implements FeedRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
