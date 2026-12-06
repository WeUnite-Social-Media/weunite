import 'package:equatable/equatable.dart';

/// Online status of a user, from `GET /users/{id}/status` and the
/// `/topic/user/{id}/status` STOMP topic.
class UserPresence extends Equatable {
  const UserPresence({
    required this.userId,
    required this.isOnline,
    this.lastSeenAt,
  });

  final int userId;
  final bool isOnline;

  /// When the user was last seen online; only set while offline. The API
  /// answers with "now" for a user that never connected, so a very recent
  /// value is not trustworthy on its own (see `presenceLabel`).
  final DateTime? lastSeenAt;

  @override
  List<Object?> get props => [userId, isOnline, lastSeenAt];
}
