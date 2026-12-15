import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';
import 'package:weunite_mobile/core/config/app_config.dart';
import 'package:weunite_mobile/core/realtime/presence_announcer.dart';
import 'package:weunite_mobile/core/realtime/realtime_client.dart';
import 'package:weunite_mobile/core/storage/token_storage.dart';
import 'package:weunite_mobile/features/chat/domain/entities/user_presence.dart';
import 'package:weunite_mobile/features/chat/presentation/screens/conversations_screen.dart';
import 'package:weunite_mobile/features/chat/presentation/widgets/file_message_card.dart';
import 'package:weunite_mobile/features/chat/presentation/widgets/presence_indicator.dart';

void main() {
  group('presenceLabel', () {
    final now = DateTime(2026, 12, 6, 15, 30);

    test('loading, online and offline labels', () {
      expect(presenceLabel(null, now: now), '');
      expect(
        presenceLabel(const UserPresence(userId: 1, isOnline: true), now: now),
        'Online',
      );
      expect(
        presenceLabel(const UserPresence(userId: 1, isOnline: false), now: now),
        'Offline',
      );
    });

    String label(DateTime lastSeen) => presenceLabel(
          UserPresence(userId: 1, isOnline: false, lastSeenAt: lastSeen),
          now: now,
        );

    test('a last-seen time under a minute old or in the future is "Offline"',
        () {
      expect(label(now.subtract(const Duration(seconds: 10))), 'Offline');
      expect(label(now.add(const Duration(hours: 3))), 'Offline');
    });

    test('today, yesterday, this year and older', () {
      expect(
        label(DateTime(2026, 12, 6, 9, 5)),
        'Visto por ultimo hoje as 09:05',
      );
      expect(
        label(DateTime(2026, 12, 5, 22, 0)),
        'Visto por ultimo ontem as 22:00',
      );
      expect(
        label(DateTime(2026, 3, 1, 8, 0)),
        'Visto por ultimo em 01/03 as 08:00',
      );
      expect(
        label(DateTime(2025, 3, 1, 8, 0)),
        'Visto por ultimo em 01/03/2025 as 08:00',
      );
    });
  });

  group('messageSearchExcerpt', () {
    test('short text is returned whole', () {
      expect(messageSearchExcerpt('Treino amanha', 'treino'), 'Treino amanha');
    });

    test('long text is cut around the match', () {
      final text = '${'a' * 60} treino ${'b' * 60}';
      final excerpt = messageSearchExcerpt(text, 'treino', radius: 10);
      expect(excerpt, startsWith('...'));
      expect(excerpt, endsWith('...'));
      expect(excerpt, contains('treino'));
      expect(excerpt.length, lessThan(40));
    });

    test('attachments are described by kind', () {
      expect(messageSearchExcerpt('https://x.com/a.jpg', 'a'), 'Imagem');
      expect(messageSearchExcerpt('https://x.com/a.m4a', 'a'), 'Audio');
      expect(
        messageSearchExcerpt('https://x.com/cv.pdf', 'cv'),
        'Arquivo: cv.pdf',
      );
    });
  });

  test('formatFileSize', () {
    expect(formatFileSize(512), '512 B');
    expect(formatFileSize(1536), '1,5 KB');
    expect(formatFileSize(3 * 1024 * 1024), '3,0 MB');
  });

  group('FileMessageCard', () {
    testWidgets('tapping opens the URL with the external launcher',
        (tester) async {
      final opened = <Uri>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FileMessageCard(
              url: 'https://cdn.weunite.com/chat/cv.docx',
              sizeBytes: 2048,
              launcher: (uri) async {
                opened.add(uri);
                return true;
              },
            ),
          ),
        ),
      );

      expect(find.text('cv.docx'), findsOneWidget);
      expect(find.text('2,0 KB · Toque para abrir'), findsOneWidget);

      await tester.tap(find.byType(FileMessageCard));
      await tester.pump();

      expect(opened, [Uri.parse('https://cdn.weunite.com/chat/cv.docx')]);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a launch failure shows a friendly message', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FileMessageCard(
              url: 'https://cdn.weunite.com/chat/cv.pdf',
              launcher: (_) async => false,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(FileMessageCard));
      await tester.pump();

      expect(find.text('Nao foi possivel abrir o arquivo.'), findsOneWidget);
    });
  });

  group('PresenceAnnouncer', () {
    // testWidgets runs on a fake clock: `tester.pump(duration)` fires the
    // heartbeat timer deterministically, with the production 45s interval,
    // instead of racing real 30ms timers on a loaded machine.
    testWidgets(
        'announces ONLINE on connect and on every heartbeat, OFFLINE when '
        'backgrounded, and ONLINE again when back', (tester) async {
      final factory = _StompFactory();
      final client = RealtimeClient(
        config: const AppConfig(
          apiBaseUrl: 'http://localhost/api',
          websocketBaseUrl: 'http://localhost/ws',
        ),
        tokenStorage: _TokenStorage(),
        clientFactory: factory.call,
        log: (_) {},
      );
      final announcer = PresenceAnnouncer(client);
      const heartbeat = Duration(seconds: 45);

      // The socket only opens for a subscription; the announcer never opens
      // it by itself.
      final sub = client.subscribe<String>('/topic/x', (body) => body).listen(
            (_) {},
          );
      await tester.pump();
      final stomp = factory.clients.single;
      stomp.connected = true;
      stomp.config.onConnect(StompFrame(command: 'CONNECTED'));

      List<String?> statuses() => [
            for (final frame in stomp.sent)
              if (frame.key == '/app/user.status')
                (jsonDecode(frame.value!) as Map)['status'] as String?,
          ];

      expect(statuses(), ['ONLINE']);

      await tester.pump(heartbeat - const Duration(seconds: 1));
      expect(statuses(), ['ONLINE'], reason: 'not before the interval');
      await tester.pump(const Duration(seconds: 1));
      expect(statuses(), ['ONLINE', 'ONLINE']);
      await tester.pump(heartbeat);
      expect(statuses(), ['ONLINE', 'ONLINE', 'ONLINE']);

      announcer.setForeground(false);
      final afterBackground = statuses().length;
      expect(statuses().last, 'OFFLINE');
      await tester.pump(heartbeat * 3);
      expect(statuses().length, afterBackground, reason: 'no heartbeat');

      announcer.setForeground(true);
      expect(statuses().last, 'ONLINE');
      await tester.pump(heartbeat);
      expect(statuses().length, afterBackground + 2, reason: 'heartbeat back');

      // disconnect() never completes inside the fake-async zone (it awaits
      // stream closes), so the teardown runs with real async.
      await tester.runAsync(() async {
        await announcer.dispose();
        await sub.cancel();
        await client.disconnect();
      });
    });
  });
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

  final sent = <MapEntry<String, String?>>[];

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
    return ({Map<String, String>? unsubscribeHeaders}) {};
  }

  @override
  void send({
    required String destination,
    Map<String, String>? headers,
    String? body,
    Uint8List? binaryBody,
  }) {
    sent.add(MapEntry(destination, body));
  }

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
