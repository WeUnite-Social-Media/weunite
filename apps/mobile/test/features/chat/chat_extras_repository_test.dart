import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/session/current_user_provider.dart';
import 'package:weunite_mobile/features/chat/data/chat_models.dart';
import 'package:weunite_mobile/features/chat/data/chat_realtime_client.dart';
import 'package:weunite_mobile/features/chat/data/chat_remote_data_source.dart';
import 'package:weunite_mobile/features/chat/data/chat_repository_impl.dart';
import 'package:weunite_mobile/features/chat/domain/entities/chat_realtime_event.dart';
import 'package:weunite_mobile/features/chat/domain/entities/user_presence.dart';

import '../../fixtures/api_payloads.dart';

void main() {
  group('searchMessages', () {
    test('calls GET /conversations/messages/search/{userId}?query=', () async {
      final adapter = _RecordingAdapter({
        '/api/conversations/messages/search/7': (_) => _json([messageJson]),
      });
      final repository = _repository(adapter);

      final results = await repository.searchMessages('  oi  ');

      expect(results.single.id, 55);
      expect(results.single.content, 'Oi!');
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.uri.queryParameters['query'], 'oi');
    });

    test('a blank query makes no request', () async {
      final adapter = _RecordingAdapter({});
      final repository = _repository(adapter);

      expect(await repository.searchMessages('   '), isEmpty);
      expect(adapter.requests, isEmpty);
    });
  });

  group('getUserPresence', () {
    test('parses UserStatusDTO from GET /users/{id}/status', () async {
      final repository = _repository(
        _RecordingAdapter({
          '/api/users/9/status': (_) => _json(userStatusJson),
        }),
      );

      final presence = await repository.getUserPresence(9);

      expect(presence.userId, 9);
      expect(presence.isOnline, isFalse);
      expect(presence.lastSeenAt, DateTime(2026, 9, 15, 12, 10));
    });

    test('an ONLINE status has no last-seen time', () async {
      final repository = _repository(
        _RecordingAdapter({
          '/api/users/9/status': (_) =>
              _json({...userStatusJson, 'status': 'ONLINE'}),
        }),
      );

      final presence = await repository.getUserPresence(9);

      expect(presence.isOnline, isTrue);
      expect(presence.lastSeenAt, isNull);
    });

    test('an unknown status value is a format error', () async {
      final repository = _repository(
        _RecordingAdapter({
          '/api/users/9/status': (_) =>
              _json({...userStatusJson, 'status': 'AWAY'}),
        }),
      );

      await expectLater(
        repository.getUserPresence(9),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('watchUserPresence', () {
    test('emits the REST status, then pushed updates, and refetches on resync',
        () async {
      var restCalls = 0;
      final realtime = _FakeRealtimeClient();
      final repository = _repository(
        _RecordingAdapter({
          '/api/users/9/status': (_) {
            restCalls++;
            return _json({
              ...userStatusJson,
              'status': restCalls == 1 ? 'OFFLINE' : 'ONLINE',
            });
          },
        }),
        realtime: realtime,
      );

      final events = <UserPresence>[];
      final subscription = repository.watchUserPresence(9).listen(events.add);
      await pumpEventQueue();

      expect(events.single.isOnline, isFalse);
      expect(realtime.statusTopics, [9]);

      realtime.status.add(
        const UserStatusChanged(UserPresence(userId: 9, isOnline: true)),
      );
      // Another user's frame on the same stream is ignored.
      realtime.status.add(
        const UserStatusChanged(UserPresence(userId: 3, isOnline: true)),
      );
      await pumpEventQueue();
      expect(events, hasLength(2));
      expect(events.last.isOnline, isTrue);

      realtime.status.add(const UserStatusResync());
      await pumpEventQueue();
      expect(restCalls, 2);
      expect(events, hasLength(3));

      await subscription.cancel();
      expect(realtime.status.hasListener, isFalse);
    });

    test('a REST answer older than a pushed update is dropped', () async {
      final gate = Completer<void>();
      final realtime = _FakeRealtimeClient();
      final repository = _repository(
        _RecordingAdapter({
          '/api/users/9/status': (_) async {
            await gate.future;
            return _json(userStatusJson);
          },
        }),
        realtime: realtime,
      );

      final events = <UserPresence>[];
      final subscription = repository.watchUserPresence(9).listen(events.add);
      await pumpEventQueue();
      realtime.status.add(
        const UserStatusChanged(UserPresence(userId: 9, isOnline: true)),
      );
      gate.complete();
      await pumpEventQueue();

      expect(events.single.isOnline, isTrue);
      await subscription.cancel();
    });

    test('a failed REST fetch emits nothing', () async {
      final repository = _repository(
        _RecordingAdapter({
          '/api/users/9/status': (_) => _json(null, statusCode: 500),
        }),
        realtime: _FakeRealtimeClient(),
      );

      final events = <UserPresence>[];
      final subscription = repository.watchUserPresence(9).listen(events.add);
      await pumpEventQueue();

      expect(events, isEmpty);
      await subscription.cancel();
    });
  });

  group('sendFile', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('chat_file_test');
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    test(
        'uploads the document as multipart (file, conversationId, senderId) '
        'and sends the URL over STOMP as a FILE message', () async {
      final file = File('${tempDir.path}/contrato.pdf')
        ..writeAsBytesSync([1, 2, 3]);
      final adapter = _RecordingAdapter({
        '/api/messages/upload': (_) => _json({
              'fileUrl': 'https://res.cloudinary.com/x/image/upload/a.pdf',
              'fileType': 'FILE',
            }),
      });
      final realtime = _FakeRealtimeClient();
      final repository = _repository(adapter, realtime: realtime);

      await repository.sendFile(conversationId: 30, filePath: file.path);

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      final form = request.data as FormData;
      expect(
        {for (final field in form.fields) field.key: field.value},
        {'conversationId': '30', 'senderId': '7'},
      );
      final part = form.files.single;
      expect(part.key, 'file');
      expect(part.value.filename, 'contrato.pdf');
      expect(part.value.contentType.toString(), 'application/pdf');

      expect(realtime.sent.single.conversationId, 30);
      expect(realtime.sent.single.senderId, 7);
      expect(
        realtime.sent.single.content,
        'https://res.cloudinary.com/x/image/upload/a.pdf',
      );
      expect(realtime.sent.single.type, MessageTypeDto.file);
    });

    test('an upload error (400 with "error") surfaces as AppException',
        () async {
      final file = File('${tempDir.path}/notas.txt')..writeAsStringSync('oi');
      final realtime = _FakeRealtimeClient();
      final repository = _repository(
        _RecordingAdapter({
          '/api/messages/upload': (_) => _json(
                {'error': 'Arquivo muito grande. Maximo 10MB'},
                statusCode: 400,
              ),
        }),
        realtime: realtime,
      );

      await expectLater(
        repository.sendFile(conversationId: 30, filePath: file.path),
        throwsA(
          isA<AppException>().having(
            (e) => e.message,
            'message',
            'Arquivo muito grande. Maximo 10MB',
          ),
        ),
      );
      expect(realtime.sent, isEmpty);
    });
  });
}

ChatRepositoryImpl _repository(
  _RecordingAdapter adapter, {
  _FakeRealtimeClient? realtime,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'http://localhost/api',
      headers: const {Headers.acceptHeader: Headers.jsonContentType},
    ),
  )..httpClientAdapter = adapter;
  return ChatRepositoryImpl(
    remoteDataSource: ChatRemoteDataSource(dio),
    realtimeClient: realtime ?? _FakeRealtimeClient(),
    currentUserProvider: _CurrentUser(),
  );
}

class _CurrentUser implements CurrentUserProvider {
  @override
  int? get currentUserId => 7;

  @override
  bool get isAthlete => true;

  @override
  int requireUserId() => 7;
}

class _SentMessage {
  const _SentMessage(
    this.conversationId,
    this.senderId,
    this.content,
    this.type,
  );

  final int conversationId;
  final int senderId;
  final String content;
  final MessageTypeDto type;
}

class _FakeRealtimeClient implements ChatRealtimeClient {
  final status = StreamController<UserStatusEvent>.broadcast();
  final statusTopics = <int>[];
  final sent = <_SentMessage>[];

  @override
  Stream<UserStatusEvent> subscribeUserStatus(int userId) {
    statusTopics.add(userId);
    return status.stream;
  }

  @override
  void sendMessage({
    required int conversationId,
    required int senderId,
    required String content,
    MessageTypeDto type = MessageTypeDto.text,
  }) {
    sent.add(_SentMessage(conversationId, senderId, content, type));
  }

  @override
  bool get isConnected => true;

  @override
  Future<void> connect() async {}

  @override
  Future<void> disconnect() async {}

  @override
  Stream<ChatRealtimeEvent> subscribeConversation(int conversationId) =>
      const Stream.empty();

  @override
  Stream<ChatRealtimeEvent> subscribeConversationRead(int conversationId) =>
      const Stream.empty();

  @override
  void sendReadReceipt({required int conversationId, required int userId}) {}
}

class _Reply {
  const _Reply(this.body, this.statusCode);

  final Object? body;
  final int statusCode;
}

_Reply _json(Object? body, {int statusCode = 200}) => _Reply(body, statusCode);

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.routes);

  final Map<String, FutureOr<_Reply> Function(RequestOptions)> routes;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    // Consume the body like a real adapter would, so a multipart file part
    // is read to the end and its handle closed (Windows can't delete the
    // temp dir in tearDown otherwise).
    await requestStream?.drain<void>();
    final route = routes[options.uri.path];
    final reply = route == null
        ? const _Reply({'message': 'not found'}, 404)
        : await route(options);
    return ResponseBody.fromString(
      jsonEncode(reply.body),
      reply.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
