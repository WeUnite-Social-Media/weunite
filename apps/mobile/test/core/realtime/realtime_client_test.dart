import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';
import 'package:weunite_mobile/core/config/app_config.dart';
import 'package:weunite_mobile/core/realtime/realtime_client.dart';
import 'package:weunite_mobile/core/storage/token_storage.dart';

/// The API answers a SUBSCRIBE to a topic the user may not follow with a
/// STOMP ERROR frame and then closes the socket. The ERROR echoes the
/// SUBSCRIBE's `receipt` as `receipt-id`; an older API sent it without one.
/// These tests pin how the client copes either way: the refused subscription
/// is dropped, the others come back, and it does not keep reconnecting into
/// the same ERROR.
void main() {
  // Real timers: long enough that a loaded CI machine does not prove a
  // subscription by accident between two steps of a test.
  const probation = Duration(milliseconds: 300);

  late _StompFactory factory;
  late List<String> logs;
  late RealtimeClient client;

  setUp(() {
    factory = _StompFactory();
    logs = [];
    client = RealtimeClient(
      config: const AppConfig(
        apiBaseUrl: 'http://localhost/api',
        websocketBaseUrl: 'http://localhost/ws',
      ),
      tokenStorage: _TokenStorage(),
      clientFactory: factory.call,
      initialReconnectDelay: const Duration(milliseconds: 5),
      maxReconnectDelay: const Duration(milliseconds: 200),
      subscribeProbation: probation,
      log: logs.add,
    );
  });

  tearDown(() => client.disconnect());

  Future<_Watch> watch(String destination) async {
    final watch = _Watch(destination);
    watch.subscription = client
        .subscribe<String>(destination, (body) => body)
        .listen(watch.events.add, onDone: () => watch.done = true);
    await pumpEventQueue();
    return watch;
  }

  Future<void> waitForClient(int count) async {
    for (var i = 0; i < 100 && factory.clients.length < count; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(factory.clients, hasLength(count));
  }

  group('ERROR with the receipt-id of the refused SUBSCRIBE', () {
    test('every SUBSCRIBE carries its own receipt, kept across reconnects',
        () async {
      await watch('/topic/user/7/notifications');
      await watch('/topic/conversation/1');
      final first = factory.clients.single..simulateConnected();
      final receipts = first.receipts.values.toList();
      expect(receipts.toSet(), hasLength(2));

      first.config.onWebSocketDone();
      await waitForClient(2);
      final second = factory.clients.last..simulateConnected();
      expect(second.receipts, first.receipts);
    });

    test(
        'drops exactly that subscription, even among several unproven ones, '
        'and resubscribes the others at once', () async {
      final a = await watch('/topic/conversation/1');
      final b = await watch('/topic/conversation/99');
      final c = await watch('/topic/conversation/3');
      final first = factory.clients.single..simulateConnected();

      first.simulateServerError(refused: '/topic/conversation/99');
      await pumpEventQueue();

      expect([a.done, b.done, c.done], [false, true, false]);

      await waitForClient(2);
      final second = factory.clients.last..simulateConnected();
      // No one-at-a-time probing: the refused one is already known.
      expect(second.destinations, [
        '/topic/conversation/1',
        '/topic/conversation/3',
      ]);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(factory.clients, hasLength(2));
    });

    test('a receipt-id that matches no subscription drops nothing', () async {
      final a = await watch('/topic/conversation/1');
      final b = await watch('/topic/conversation/3');
      final first = factory.clients.single..simulateConnected();

      first.simulateServerError(receiptId: 'disconnect-0');
      await pumpEventQueue();
      expect([a.done, b.done], [false, false]);

      await waitForClient(2);
      final second = factory.clients.last..simulateConnected();
      expect(second.destinations, hasLength(2));
    });
  });

  group('ERROR without receipt-id (fallback)', () {
    test(
        'a refused subscription is dropped; the others are resubscribed and '
        'the client stops reconnecting', () async {
      final notifications = await watch('/topic/user/7/notifications');
      final status = await watch('/topic/user/9/status');
      final first = factory.clients.single..simulateConnected();
      // Both survive their probation window, so they are trusted.
      await Future<void>.delayed(probation * 2);

      final forbidden = await watch('/topic/conversation/99');
      expect(first.destinations, [
        '/topic/user/7/notifications',
        '/topic/user/9/status',
        '/topic/conversation/99',
      ]);
      first.simulateServerError();
      await pumpEventQueue();

      expect(forbidden.done, isTrue, reason: 'refused stream is closed');
      expect(notifications.done, isFalse);
      expect(status.done, isFalse);

      await waitForClient(2);
      final second = factory.clients.last..simulateConnected();
      expect(
        second.destinations,
        ['/topic/user/7/notifications', '/topic/user/9/status'],
      );
      second.deliver('/topic/user/7/notifications', 'n1');
      second.deliver('/topic/user/9/status', 's1');
      await pumpEventQueue();
      expect(notifications.events, ['n1']);
      expect(status.events, ['s1']);

      // Nothing else drops the session, so no further client is built.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(factory.clients, hasLength(2));
    });

    test(
        'with several unproven subscriptions, the next sessions subscribe them '
        'one at a time until the refused one is found', () async {
      final a = await watch('/topic/conversation/1');
      final b = await watch('/topic/conversation/99');
      final c = await watch('/topic/conversation/3');
      final first = factory.clients.single..simulateConnected();
      expect(first.destinations, hasLength(3));
      first.simulateServerError();
      await pumpEventQueue();

      // Can't tell which one was refused yet: nobody is dropped.
      expect([a.done, b.done, c.done], [false, false, false]);

      await waitForClient(2);
      final second = factory.clients.last..simulateConnected();
      expect(second.destinations, ['/topic/conversation/1']);
      await Future<void>.delayed(probation * 2);
      expect(second.destinations, [
        '/topic/conversation/1',
        '/topic/conversation/99',
      ]);
      second.simulateServerError();
      await pumpEventQueue();

      expect(b.done, isTrue);
      expect(a.done, isFalse);
      expect(c.done, isFalse);

      await waitForClient(3);
      final third = factory.clients.last..simulateConnected();
      // /1 was proven on the second session and /3 is the only unproven one
      // left, so both come back at once.
      expect(third.destinations, [
        '/topic/conversation/1',
        '/topic/conversation/3',
      ]);

      third.deliver('/topic/conversation/3', 'oi');
      await pumpEventQueue();
      expect(c.events, ['oi']);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(factory.clients, hasLength(3));
    });

    test('a message on a subscription proves it right away', () async {
      final a = await watch('/topic/conversation/1');
      final first = factory.clients.single..simulateConnected();
      first.deliver('/topic/conversation/1', 'm1');
      await pumpEventQueue();

      final forbidden = await watch('/topic/conversation/99');
      first.simulateServerError();
      await pumpEventQueue();

      expect(forbidden.done, isTrue);
      expect(a.done, isFalse);
      expect(a.events, ['m1']);
    });

    test('sessions that end in ERROR keep growing the reconnect delay',
        () async {
      await watch('/topic/user/7/notifications');
      for (var session = 1; session <= 3; session++) {
        await waitForClient(session);
        final stomp = factory.clients.last..simulateConnected();
        await Future<void>.delayed(probation * 2);
        // An ERROR the client can't pin on a subscription (all are proven).
        stomp.simulateServerError();
      }

      expect(
        logs.where((l) => l.startsWith('[WS] reconnecting')).toList(),
        [
          '[WS] reconnecting in 5ms',
          '[WS] reconnecting in 10ms',
          '[WS] reconnecting in 20ms',
        ],
      );
    });

    test('a session that ends cleanly resets the reconnect delay', () async {
      await watch('/topic/user/7/notifications');
      factory.clients.single
        ..simulateConnected()
        ..simulateServerError();
      await waitForClient(2);
      factory.clients.last
        ..simulateConnected()
        ..config.onWebSocketDone();
      await waitForClient(3);

      expect(
        logs.where((l) => l.startsWith('[WS] reconnecting')).toList(),
        ['[WS] reconnecting in 5ms', '[WS] reconnecting in 5ms'],
      );
    });
  });
}

class _Watch {
  _Watch(this.destination);

  final String destination;
  final events = <String>[];
  bool done = false;
  late StreamSubscription<String> subscription;
}

class _StompFactory {
  final clients = <_FakeStomp>[];

  StompClient call(StompConfig config) {
    final client = _FakeStomp(config);
    clients.add(client);
    return client;
  }
}

class _FakeStomp implements StompClient {
  _FakeStomp(this.config);

  @override
  final StompConfig config;

  @override
  bool connected = false;

  @override
  bool get isActive => connected;

  final _callbacks = <String, StompFrameCallback>{};
  final destinations = <String>[];

  /// destination -> the `receipt` header its SUBSCRIBE carried.
  final receipts = <String, String?>{};

  void simulateConnected() {
    connected = true;
    config.onConnect(StompFrame(command: 'CONNECTED'));
  }

  /// What Spring does on a refused SUBSCRIBE: ERROR frame, then close. With
  /// [refused], the ERROR echoes that SUBSCRIBE's receipt (current API);
  /// without it, there is no `receipt-id` (older API).
  void simulateServerError({String? refused, String? receiptId}) {
    final id = receiptId ?? (refused == null ? null : receipts[refused]);
    config.onStompError(
      StompFrame(
        command: 'ERROR',
        headers: {
          'message': 'Inscricao nao permitida neste topico',
          if (id != null) 'receipt-id': id,
        },
      ),
    );
    connected = false;
    config.onWebSocketDone();
  }

  void deliver(String destination, String body) {
    _callbacks[destination]!(StompFrame(command: 'MESSAGE', body: body));
  }

  @override
  void activate() {}

  @override
  void deactivate() {
    connected = false;
  }

  @override
  StompUnsubscribe subscribe({
    required String destination,
    required StompFrameCallback callback,
    Map<String, String>? headers,
  }) {
    destinations.add(destination);
    receipts[destination] = headers?['receipt'];
    _callbacks[destination] = callback;
    return ({Map<String, String>? unsubscribeHeaders}) {
      _callbacks.remove(destination);
    };
  }

  @override
  void send({
    required String destination,
    Map<String, String>? headers,
    String? body,
    Uint8List? binaryBody,
  }) {}

  @override
  void ack({required String id, Map<String, String>? headers}) =>
      throw UnimplementedError();

  @override
  void nack({required String id, Map<String, String>? headers}) =>
      throw UnimplementedError();
}

class _TokenStorage implements TokenStorage {
  @override
  Future<String?> readAccessToken() async => 't1';

  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<String?> readUserJson() async => null;

  @override
  Future<DateTime?> readAccessTokenExpiresAt() async => null;

  @override
  Future<void> saveTokens({
    required String accessToken,
    String? refreshToken,
    DateTime? expiresAt,
  }) async {}

  @override
  Future<void> saveUserJson(String userJson) async {}

  @override
  Future<void> clear() async {}
}
