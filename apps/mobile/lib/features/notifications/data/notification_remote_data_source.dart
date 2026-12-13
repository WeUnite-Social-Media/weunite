import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/json_body.dart';
import '../domain/entities/notification_page.dart';
import 'notification_models.dart';

class NotificationRemoteDataSource {
  const NotificationRemoteDataSource(this._dio);

  final Dio _dio;

  /// `GET /notifications/user/{userId}/page?page=&size=` — a raw
  /// `NotificationPageDTO`, no envelope. [page] is 0-based; the API caps
  /// [size] at 50.
  Future<NotificationPageDto> getNotificationsPage(
    int userId, {
    required int page,
    int size = kNotificationPageSize,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/notifications/user/$userId/page',
        queryParameters: {'page': page, 'size': size},
      );
      return NotificationPageDto.fromJson(asJsonObject(response.data));
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `GET /notifications/user/{userId}/unread-count` — a raw
  /// `{"unreadCount": <number>}` object, no envelope.
  Future<int> getUnreadCount(int userId) async {
    try {
      final response =
          await _dio.get<Object?>('/notifications/user/$userId/unread-count');
      return UnreadCountDto.fromJson(asJsonObject(response.data)).unreadCount;
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `PUT /notifications/{notificationId}/read` — 200, no body.
  Future<void> markAsRead(int notificationId) async {
    try {
      await _dio.put<void>('/notifications/$notificationId/read');
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `PUT /notifications/user/{userId}/read-all` — 200, no body.
  Future<void> markAllAsRead(int userId) async {
    try {
      await _dio.put<void>('/notifications/user/$userId/read-all');
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `DELETE /notifications/{notificationId}` — 200, no body.
  Future<void> delete(int notificationId) async {
    try {
      await _dio.delete<void>('/notifications/$notificationId');
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }
}
