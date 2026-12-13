import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

import '../config/app_config.dart';
import '../error/app_exception.dart';
import '../storage/token_storage.dart';

typedef StompClientFactory = StompClient Function(StompConfig config);

/// A subscription to one STOMP destination. Kept untyped internally (`T` is
/// erased to `Object?`) so heterogeneous subscriptions (chat, notifications,
/// ...) can share one `Set`; [RealtimeClient.subscribe] restores the type on
/// the returned stream.
class _Subscription {
  _Subscription(this.destination, this.parse, this.onReconnect, this.receipt);

  final String destination;

  /// Sent as the `receipt` header of every SUBSCRIBE for this subscription;
  /// the API echoes it as the `receipt-id` of the ERROR when it refuses the
  /// topic, which is how [RealtimeClient] knows which one to drop.
  final String receipt;

  /// Parses a raw STOMP frame body into the event to emit, or `null` to
  /// ignore a malformed/unrelated payload.
  final Object? Function(String body) parse;

  /// Builds the event to emit to this subscriber right after a reconnection,
  /// so it can resync (e.g. via REST) in case something was missed while
  /// disconnected. `null` means this subscription doesn't care.
  final Object? Function()? onReconnect;

  final StreamController<Object?> controller = StreamController<Object?>();
  StompUnsubscribe? unsubscribe;

  /// Whether the server is known to accept this subscription: it delivered a
  /// frame, or a session stayed up for the probation window after the
  /// SUBSCRIBE without an ERROR. Only unproven subscriptions can be blamed
  /// for an ERROR frame.
  bool proven = false;
  Timer? probation;
}

/// Generic STOMP-over-SockJS client: single connection per instance, lazy
/// connect on first subscription, exponential-backoff reconnection, and
/// destination-scoped subscriptions that resubscribe automatically after a
/// reconnect.
///
/// A SUBSCRIBE the API refuses (a topic that isn't the user's) comes back as
/// a STOMP ERROR frame, and the server then closes the socket. Resubscribing
/// everything would hit the same ERROR on every reconnect, so the client
/// drops the refused subscription (closing its stream) and resubscribes the
/// others. Every SUBSCRIBE carries a `receipt` header, which the API echoes
/// as the ERROR's `receipt-id`, so normally the refused one is known exactly.
/// For an ERROR without a `receipt-id` (an older API) it falls back to
/// working it out:
/// - if only one unproven subscription was live, it is the one;
/// - if several were, the next session subscribes the proven ones at once and
///   the unproven ones one at a time, each after the previous one's probation
///   window, so the next ERROR names exactly one.
/// A session that ended in an ERROR also doesn't reset the reconnect backoff,
/// so an ERROR the client can't pin on a subscription can't spin a 1s loop.
///
/// Extracted from `features/chat/data/chat_realtime_client.dart`, which is
/// now a thin, chat-typed wrapper over this class. Behavior is unchanged.
class RealtimeClient {
  RealtimeClient({
    required AppConfig config,
    required TokenStorage tokenStorage,
    StompClientFactory? clientFactory,
    Duration initialReconnectDelay = const Duration(seconds: 1),
    Duration maxReconnectDelay = const Duration(seconds: 30),
    Duration subscribeProbation = const Duration(seconds: 5),
    void Function(String message)? log,
  })  : _config = config,
        _tokenStorage = tokenStorage,
        _clientFactory = clientFactory ?? ((c) => StompClient(config: c)),
        _initialReconnectDelay = initialReconnectDelay,
        _maxReconnectDelay = maxReconnectDelay,
        _subscribeProbation = subscribeProbation,
        _log = log ?? _defaultLog;

  final AppConfig _config;
  final TokenStorage _tokenStorage;
  final StompClientFactory _clientFactory;
  final Duration _initialReconnectDelay;
  final Duration _maxReconnectDelay;
  final Duration _subscribeProbation;
  final void Function(String message) _log;

  StompClient? _client;
  bool _shouldConnect = false;
  int _generation = 0;
  Future<void>? _connecting;
  Timer? _reconnectTimer;
  int _reconnectAttempt = 0;
  bool _hasConnectedBefore = false;
  bool _sessionConnected = false;
  bool _sessionHadError = false;

  /// Set when an ERROR couldn't be pinned on one subscription: unproven
  /// subscriptions are then attached one at a time from [_probeQueue].
  bool _isolating = false;
  final List<_Subscription> _probeQueue = [];
  _Subscription? _probing;
  int _nextReceipt = 0;
  final Set<_Subscription> _subscriptions = {};
  final _connectionChanges = StreamController<bool>.broadcast(sync: true);

  static void _defaultLog(String message) {
    if (kDebugMode) {
      debugPrint(message);
    }
  }

  bool get isConnected => _client?.connected ?? false;

  /// Emits `true` every time the STOMP session is (re)established and
  /// `false` when it drops or is closed by [disconnect]. Used by
  /// `PresenceAnnouncer` to tell the API this user is online.
  Stream<bool> get connectionChanges => _connectionChanges.stream;

  Future<void> connect() {
    _shouldConnect = true;
    return _connecting ??= _open().whenComplete(() => _connecting = null);
  }

  Future<void> _open() async {
    if (_client != null) {
      return;
    }
    final generation = _generation;

    final token = await _tokenStorage.readAccessToken();
    final expiresAt = await _tokenStorage.readAccessTokenExpiresAt();

    if (generation != _generation || !_shouldConnect) {
      return;
    }

    if (token == null ||
        token.isEmpty ||
        (expiresAt != null && expiresAt.isBefore(DateTime.now()))) {
      _log('[WS] no valid token, skipping connection');
      _shouldConnect = false;
      return;
    }

    late final StompClient client;
    client = _clientFactory(
      StompConfig.sockJS(
        url: _config.websocketBaseUrl,
        reconnectDelay: Duration.zero,
        stompConnectHeaders: {'Authorization': 'Bearer $token'},
        onConnect: (_) => _handleConnected(client),
        onStompError: (frame) => _handleStompError(client, frame),
        onWebSocketError: (error) {
          _log('[WS] socket error type=${error.runtimeType}');
          _handleConnectionLost(client);
        },
        onWebSocketDone: () => _handleConnectionLost(client),
      ),
    );

    _client = client;
    _sessionConnected = false;
    _sessionHadError = false;
    client.activate();
  }

  void _handleConnected(StompClient client) {
    if (!identical(client, _client)) {
      return;
    }
    _log('[WS] connected');
    final isReconnect = _hasConnectedBefore;
    _hasConnectedBefore = true;
    _sessionConnected = true;
    _connectionChanges.add(true);

    _probeQueue.clear();
    _probing = null;
    for (final sub in _subscriptions.toList()) {
      if (_isolating && !sub.proven) {
        _probeQueue.add(sub);
      } else {
        _attach(sub);
      }
      if (isReconnect) {
        final event = sub.onReconnect?.call();
        if (event != null) {
          sub.controller.add(event);
        }
      }
    }
    if (_isolating) {
      _probeNext();
    }
  }

  /// Attaches the next queued unproven subscription, or leaves isolation
  /// mode once every one of them has been proven or dropped.
  void _probeNext() {
    _probing = null;
    while (_probeQueue.isNotEmpty) {
      final next = _probeQueue.removeAt(0);
      if (!_subscriptions.contains(next) || next.proven) {
        if (next.proven) {
          _attach(next);
        }
        continue;
      }
      _probing = next;
      _attach(next);
      return;
    }
    _isolating = false;
  }

  void _markProven(_Subscription sub) {
    if (sub.proven) {
      return;
    }
    sub.proven = true;
    sub.probation?.cancel();
    sub.probation = null;
    if (identical(sub, _probing)) {
      _probeNext();
    }
  }

  void _handleStompError(StompClient client, StompFrame frame) {
    if (!identical(client, _client)) {
      return;
    }
    _log('[WS] STOMP error frame received');
    _sessionHadError = true;

    final receiptId = frame.headers['receipt-id'];
    if (receiptId != null) {
      final refused =
          _subscriptions.where((sub) => sub.receipt == receiptId).firstOrNull;
      if (refused != null) {
        _reject(refused);
      }
      // A receipt that matches nothing (already cancelled, or a frame that
      // isn't a SUBSCRIBE) blames no subscription.
      return;
    }

    final suspects = [
      for (final sub in _subscriptions)
        if (sub.unsubscribe != null && !sub.proven) sub,
    ];
    if (suspects.length == 1) {
      _reject(suspects.single);
    } else if (suspects.length > 1) {
      _isolating = true;
    }
  }

  /// Drops a subscription the server refused: it is not resubscribed after
  /// the reconnect, and its stream closes (listeners get `onDone`).
  void _reject(_Subscription sub) {
    _log('[WS] subscription refused by the server, dropping it');
    _subscriptions.remove(sub);
    _probeQueue.remove(sub);
    sub.probation?.cancel();
    sub.probation = null;
    sub.unsubscribe = null;
    unawaited(sub.controller.close());
  }

  void _attach(_Subscription sub) {
    if (_client?.connected != true) {
      return;
    }
    try {
      sub.unsubscribe?.call();
      sub.unsubscribe = _client!.subscribe(
        destination: sub.destination,
        headers: {'receipt': sub.receipt},
        callback: (frame) {
          _markProven(sub);
          final body = frame.body;
          if (body == null) {
            return;
          }
          final event = sub.parse(body);
          if (event == null) {
            _log('[WS] ignored malformed event');
            return;
          }
          sub.controller.add(event);
        },
      );
      if (!sub.proven) {
        sub.probation?.cancel();
        sub.probation = Timer(_subscribeProbation, () {
          sub.probation = null;
          _markProven(sub);
        });
      }
    } on StompBadStateException {
      // Connection dropped between the connected callback and the
      // subscribe call; the next reconnect will retry.
    }
  }

  void _handleConnectionLost(StompClient client) {
    if (!identical(client, _client)) {
      return;
    }
    _client = null;
    client.deactivate();
    _connectionChanges.add(false);

    for (final sub in _subscriptions) {
      sub.unsubscribe = null;
      sub.probation?.cancel();
      sub.probation = null;
    }
    _probeQueue.clear();
    _probing = null;

    // A session that worked resets the backoff; one the server closed after
    // an ERROR doesn't, so repeated ERRORs back off up to the maximum.
    if (_sessionConnected && !_sessionHadError) {
      _reconnectAttempt = 0;
    }

    if (_shouldConnect) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_reconnectTimer != null) {
      return;
    }
    final delayMs = min(
      _initialReconnectDelay.inMilliseconds * pow(2, _reconnectAttempt).toInt(),
      _maxReconnectDelay.inMilliseconds,
    );
    final delay = Duration(milliseconds: delayMs);
    _reconnectAttempt++;
    _log('[WS] reconnecting in ${delay.inMilliseconds}ms');
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      if (_shouldConnect) {
        unawaited(connect());
      }
    });
  }

  /// Subscribes to [destination]. [parse] converts each frame body into a
  /// `T`, returning `null` to ignore it; [onReconnect] (optional) builds the
  /// event emitted right after a reconnection, so the subscriber can resync.
  ///
  /// Connecting is lazy: the underlying socket only opens once something
  /// listens to the returned stream, and disconnects the STOMP subscription
  /// (without touching the socket) once nothing is listening anymore.
  Stream<T> subscribe<T>(
    String destination,
    T? Function(String body) parse, {
    T Function()? onReconnect,
  }) {
    final sub = _Subscription(
      destination,
      (body) => parse(body),
      onReconnect == null ? null : () => onReconnect(),
      'subscribe-${_nextReceipt++}',
    );
    sub.controller.onListen = () {
      _subscriptions.add(sub);
      if (_isolating) {
        _probeQueue.add(sub);
        if (_probing == null && isConnected) {
          _probeNext();
        }
      } else {
        _attach(sub);
      }
      unawaited(connect());
    };
    sub.controller.onCancel = () {
      _subscriptions.remove(sub);
      _probeQueue.remove(sub);
      sub.probation?.cancel();
      sub.probation = null;
      sub.unsubscribe?.call();
      sub.unsubscribe = null;
      if (identical(sub, _probing)) {
        _probeNext();
      }
    };
    return sub.controller.stream.cast<T>();
  }

  /// Sends [body] to [destination]. Best-effort in the sense that it does
  /// not queue anything while disconnected: it throws
  /// [AppException] immediately (and kicks off a reconnect attempt) instead.
  void send({required String destination, required String body}) {
    final client = _client;
    if (client == null || !client.connected) {
      unawaited(connect());
      throw const AppException(
        'Chat desconectado. Tente novamente em instantes.',
      );
    }
    try {
      client.send(destination: destination, body: body);
    } on StompBadStateException {
      throw const AppException(
        'Chat desconectado. Tente novamente em instantes.',
      );
    }
  }

  Future<void> disconnect() async {
    _shouldConnect = false;
    _generation++;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectAttempt = 0;
    _hasConnectedBefore = false;
    _isolating = false;
    _probeQueue.clear();
    _probing = null;

    final client = _client;
    _client = null;
    client?.deactivate();
    if (client != null) {
      _connectionChanges.add(false);
    }

    final subs = _subscriptions.toList();
    _subscriptions.clear();
    for (final sub in subs) {
      sub.unsubscribe = null;
      sub.probation?.cancel();
      sub.probation = null;
      await sub.controller.close();
    }
    _log('[WS] disconnected');
  }
}
