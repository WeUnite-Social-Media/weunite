import 'package:equatable/equatable.dart';

import 'app_notification.dart';

/// How many notifications the app asks for per page (the API default).
const kNotificationPageSize = 20;

/// One page of `GET /notifications/user/{userId}/page`.
class NotificationPage extends Equatable {
  const NotificationPage({required this.items, required this.hasNext});

  final List<AppNotification> items;

  /// Whether the API has an older page after this one.
  final bool hasNext;

  @override
  List<Object?> get props => [items, hasNext];
}
