import 'dart:async';
import 'dart:convert';

import '../error/app_exception.dart';
import 'realtime_client.dart';

/// Tells the API that the signed-in user is online, the way `apps/web`'s
/// `WebSocketProvider` does: the API never marks a user online on its own
/// (only a STOMP disconnect marks them offline), and `GET /users/{id}/status`
/// treats an `ONLINE` row older than two minutes as offline. So, while the
/// socket is connected and the app is in the foreground, this publishes
/// `{"status":"ONLINE"}` to `/app/user.status` on connect and every
/// [heartbeat] (45s, same as the web). Moving to the background publishes
/// `OFFLINE`; coming back publishes `ONLINE` again.
///
/// It never opens the socket itself: the connection is still lazy and owned
/// by the subscriptions (chat list, notifications) of the session.
class PresenceAnnouncer {
  PresenceAnnouncer(
    this._client, {
    Duration heartbeat = const Duration(seconds: 45),
  }) : _heartbeat = heartbeat {
    _subscription = _client.connectionChanges.listen(_onConnectionChanged);
  }

  final RealtimeClient _client;
  final Duration _heartbeat;
  late final StreamSubscription<bool> _subscription;
  Timer? _timer;
  bool _foreground = true;

  bool get isForeground => _foreground;

  void _onConnectionChanged(bool connected) {
    if (connected && _foreground) {
      _goOnline();
    } else {
      _stopHeartbeat();
    }
  }

  /// Called from the app lifecycle: `true` when the app is visible again,
  /// `false` when it is hidden.
  void setForeground(bool foreground) {
    if (foreground == _foreground) {
      return;
    }
    _foreground = foreground;
    if (foreground) {
      _goOnline();
    } else {
      _stopHeartbeat();
      _publish('OFFLINE');
    }
  }

  void _goOnline() {
    _stopHeartbeat();
    if (!_client.isConnected) {
      return;
    }
    _publish('ONLINE');
    _timer = Timer.periodic(_heartbeat, (_) => _publish('ONLINE'));
  }

  void _stopHeartbeat() {
    _timer?.cancel();
    _timer = null;
  }

  /// Best-effort: a dropped socket is not an error, the next connect
  /// announces again.
  void _publish(String status) {
    if (!_client.isConnected) {
      return;
    }
    try {
      _client.send(
        destination: '/app/user.status',
        body: jsonEncode({'status': status}),
      );
    } on AppException {
      // Disconnected in between.
    }
  }

  Future<void> dispose() async {
    _stopHeartbeat();
    await _subscription.cancel();
  }
}
