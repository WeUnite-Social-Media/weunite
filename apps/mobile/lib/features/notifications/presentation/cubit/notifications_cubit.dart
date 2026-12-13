import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/entities/notification_filter.dart';
import '../../domain/entities/notification_page.dart';
import '../../domain/repositories/notification_repository.dart';

part 'notifications_state.dart';

/// Notification list + unread badge, shared by the bell (`AppShell`'s
/// `AppBar`) and the `/notifications` screen — one cubit, one source of
/// truth for the counter, following the same pattern as `ChatCubit`'s
/// `totalUnreadCount`.
///
/// The list comes in pages of [kNotificationPageSize] (newest first):
/// [load] fetches the first one, [loadMore] appends the next. A notification
/// pushed over STOMP goes on top, which shifts every later page by one, so
/// appended pages are deduplicated by id. Filtering, searching and grouping
/// by period happen client-side over what has been loaded so far.
class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit(this._repository) : super(const NotificationsState());

  final NotificationRepository _repository;
  StreamSubscription<AppNotification>? _realtimeSubscription;

  /// Bumped by [load], so a [loadMore] answer that arrives after a refresh
  /// is dropped instead of being appended to the new first page.
  int _generation = 0;

  Future<void> load() async {
    final generation = ++_generation;
    final hadNotifications = state.notifications.isNotEmpty;
    emit(
      state.copyWith(
        isLoading: !hadNotifications,
        isLoadingMore: false,
        loadErrorMessage: () => null,
        actionErrorMessage: () => null,
      ),
    );
    try {
      late NotificationPage firstPage;
      late int unreadCount;
      await Future.wait([
        _repository
            .getNotificationsPage(page: 0)
            .then((value) => firstPage = value),
        _repository.getUnreadCount().then((value) => unreadCount = value),
      ]);
      if (isClosed || generation != _generation) {
        return;
      }
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          notifications: _dedupe(firstPage.items),
          unreadCount: unreadCount,
          nextPage: 1,
          hasMore: firstPage.hasNext,
        ),
      );
      _ensureRealtimeSubscription();
    } on AppException catch (error) {
      if (isClosed || generation != _generation) {
        return;
      }
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          loadErrorMessage: hadNotifications ? null : () => error.message,
          actionErrorMessage: hadNotifications ? () => error.message : null,
        ),
      );
    }
  }

  /// Appends the next (older) page. A no-op while loading, or when the API
  /// said there is nothing after the last page.
  Future<void> loadMore() async {
    if (!state.hasLoaded ||
        !state.hasMore ||
        state.isLoading ||
        state.isLoadingMore) {
      return;
    }
    final generation = _generation;
    final page = state.nextPage;
    emit(state.copyWith(isLoadingMore: true, actionErrorMessage: () => null));
    try {
      final result = await _repository.getNotificationsPage(page: page);
      if (isClosed || generation != _generation) {
        return;
      }
      emit(
        state.copyWith(
          isLoadingMore: false,
          notifications: _dedupe([...state.notifications, ...result.items]),
          nextPage: page + 1,
          hasMore: result.hasNext,
        ),
      );
    } on AppException catch (error) {
      if (isClosed || generation != _generation) {
        return;
      }
      emit(
        state.copyWith(
          isLoadingMore: false,
          actionErrorMessage: () => error.message,
        ),
      );
    }
  }

  /// Keeps the first occurrence of each id: a notification already on
  /// screen (e.g. pushed over STOMP) that shows up again in a later page,
  /// because the push shifted the pages, is not listed twice.
  static List<AppNotification> _dedupe(List<AppNotification> items) {
    final seen = <int>{};
    return [
      for (final item in items)
        if (seen.add(item.id)) item,
    ];
  }

  void _ensureRealtimeSubscription() {
    _realtimeSubscription ??=
        _repository.watchNewNotifications().listen(_onNotificationReceived);
  }

  void _onNotificationReceived(AppNotification notification) {
    if (state.notifications.any((item) => item.id == notification.id)) {
      return;
    }
    emit(
      state.copyWith(
        notifications: [notification, ...state.notifications],
        unreadCount:
            notification.isRead ? state.unreadCount : state.unreadCount + 1,
      ),
    );
  }

  /// Marks one notification as read: optimistic, reverted on failure.
  ///
  /// Reverting only undoes this one: a notification pushed or another one
  /// marked while the request was in flight stays as it is.
  Future<void> markAsRead(int notificationId) async {
    final target = state.notifications
        .where((notification) => notification.id == notificationId)
        .firstOrNull;
    if (target == null || target.isRead) {
      return;
    }

    emit(
      state.copyWith(
        notifications: _replace(
          state.notifications,
          notificationId,
          (notification) => notification.copyWith(isRead: true),
        ),
        unreadCount: _decrement(state.unreadCount),
        actionErrorMessage: () => null,
      ),
    );
    try {
      await _repository.markAsRead(notificationId);
    } on AppException catch (error) {
      final stillMarked = state.notifications.any(
        (notification) =>
            notification.id == notificationId && notification.isRead,
      );
      emit(
        state.copyWith(
          notifications: _replace(
            state.notifications,
            notificationId,
            (notification) => notification.copyWith(isRead: false),
          ),
          unreadCount: stillMarked ? state.unreadCount + 1 : state.unreadCount,
          actionErrorMessage: () => error.message,
        ),
      );
    }
  }

  /// Marks every notification as read: optimistic, reverted on failure.
  ///
  /// Reverting only undoes what this call changed: the ones that were unread
  /// go back to unread, and a notification pushed meanwhile stays.
  Future<void> markAllAsRead() async {
    if (!state.hasUnread) {
      return;
    }
    final wereUnread = {
      for (final notification in state.notifications)
        if (!notification.isRead) notification.id,
    };
    final previousUnreadCount = state.unreadCount;

    emit(
      state.copyWith(
        notifications: [
          for (final notification in state.notifications)
            notification.copyWith(isRead: true),
        ],
        unreadCount: 0,
        actionErrorMessage: () => null,
      ),
    );
    try {
      await _repository.markAllAsRead();
    } on AppException catch (error) {
      emit(
        state.copyWith(
          notifications: [
            for (final notification in state.notifications)
              if (wereUnread.contains(notification.id))
                notification.copyWith(isRead: false)
              else
                notification,
          ],
          // Pushes counted since then stay on top of what was unread before.
          unreadCount: state.unreadCount + previousUnreadCount,
          actionErrorMessage: () => error.message,
        ),
      );
    }
  }

  /// Removes a notification: optimistic, reverted on failure.
  ///
  /// Reverting puts it back where it was (before the item that followed it)
  /// and keeps anything pushed while the request was in flight.
  Future<void> delete(int notificationId) async {
    final before = state.notifications;
    final index = before.indexWhere(
      (notification) => notification.id == notificationId,
    );
    if (index < 0) {
      return;
    }
    final target = before[index];
    final followingIds = [
      for (final notification in before.skip(index + 1)) notification.id,
    ];

    emit(
      state.copyWith(
        notifications: [
          for (final notification in before)
            if (notification.id != notificationId) notification,
        ],
        unreadCount:
            target.isRead ? state.unreadCount : _decrement(state.unreadCount),
        actionErrorMessage: () => null,
      ),
    );
    try {
      await _repository.delete(notificationId);
    } on AppException catch (error) {
      final current = state.notifications;
      if (current.any((notification) => notification.id == notificationId)) {
        emit(state.copyWith(actionErrorMessage: () => error.message));
        return;
      }
      final nextId = followingIds
          .where((id) => current.any((notification) => notification.id == id))
          .firstOrNull;
      final insertAt = nextId == null
          ? current.length
          : current.indexWhere((notification) => notification.id == nextId);
      emit(
        state.copyWith(
          notifications: [...current]..insert(insertAt, target),
          unreadCount:
              target.isRead ? state.unreadCount : state.unreadCount + 1,
          actionErrorMessage: () => error.message,
        ),
      );
    }
  }

  void filterChanged(NotificationFilter filter) {
    emit(state.copyWith(filter: filter));
  }

  void queryChanged(String query) {
    emit(state.copyWith(query: query));
  }

  void clearFilters() {
    emit(state.copyWith(filter: NotificationFilter.all, query: ''));
  }

  List<AppNotification> _replace(
    List<AppNotification> notifications,
    int notificationId,
    AppNotification Function(AppNotification notification) update,
  ) {
    return [
      for (final notification in notifications)
        if (notification.id == notificationId)
          update(notification)
        else
          notification,
    ];
  }

  int _decrement(int unreadCount) => unreadCount > 0 ? unreadCount - 1 : 0;

  void dismissActionError() {
    if (state.actionErrorMessage == null) {
      return;
    }
    emit(state.copyWith(actionErrorMessage: () => null));
  }

  @override
  Future<void> close() async {
    await _realtimeSubscription?.cancel();
    return super.close();
  }
}
