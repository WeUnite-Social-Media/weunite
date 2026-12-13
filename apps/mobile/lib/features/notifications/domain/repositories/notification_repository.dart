import '../entities/app_notification.dart';
import '../entities/notification_page.dart';

abstract class NotificationRepository {
  /// `GET /notifications/user/{userId}/page` — [page] is 0-based,
  /// [kNotificationPageSize] per page, newest first.
  Future<NotificationPage> getNotificationsPage({required int page});

  /// `GET /notifications/user/{userId}/unread-count`.
  Future<int> getUnreadCount();

  /// `PUT /notifications/{notificationId}/read`.
  Future<void> markAsRead(int notificationId);

  /// `PUT /notifications/user/{userId}/read-all`.
  Future<void> markAllAsRead();

  /// `DELETE /notifications/{notificationId}`.
  Future<void> delete(int notificationId);

  /// New notifications pushed to `/topic/user/{userId}/notifications`.
  Stream<AppNotification> watchNewNotifications();
}
