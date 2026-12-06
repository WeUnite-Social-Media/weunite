import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/network/image_media_type.dart';
import 'package:weunite_mobile/features/feed/data/feed_remote_data_source.dart';
import 'package:weunite_mobile/features/feed/feed_constants.dart';

import '../../fixtures/api_payloads.dart';

void main() {
  group('FeedRemoteDataSource.createPost', () {
    late Directory tempDir;

    setUp(() => tempDir = Directory.systemTemp.createTempSync('weunite_post'));
    tearDown(() => tempDir.deleteSync(recursive: true));

    test('sends the image as a typed "image" part next to the post JSON',
        () async {
      final image = File('${tempDir.path}/foto.png')
        ..writeAsBytesSync([137, 80, 78, 71]);
      final adapter = _CapturingAdapter();
      final dataSource = FeedRemoteDataSource(_dio(adapter));

      await dataSource.createPost(
        userId: 7,
        content: 'Com foto',
        mediaPath: image.path,
      );

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/posts/create/7');
      expect(request.body, contains('name="post"'));
      expect(request.body, contains('{"text":"Com foto"}'));
      expect(request.body, contains('name="image"; filename="foto.png"'));
      expect(request.body, contains('content-type: image/png'));
    });

    test('sends a picked video as a video/* part so the API stores a VIDEO',
        () async {
      final video = File('${tempDir.path}/clipe.mp4')
        ..writeAsBytesSync([0, 0, 0, 24]);
      final adapter = _CapturingAdapter();
      final dataSource = FeedRemoteDataSource(_dio(adapter));

      await dataSource.createPost(
        userId: 7,
        content: 'Com video',
        mediaPath: video.path,
      );

      final body = adapter.requests.single.body;
      expect(body, contains('name="image"; filename="clipe.mp4"'));
      expect(body, contains('content-type: video/mp4'));
    });

    test('omits the image part when no image was picked', () async {
      final adapter = _CapturingAdapter();
      final dataSource = FeedRemoteDataSource(_dio(adapter));

      await dataSource.createPost(userId: 7, content: 'So texto');

      final body = adapter.requests.single.body;
      expect(body, contains('name="post"'));
      expect(body, isNot(contains('name="image"')));
    });
  });

  group('FeedRemoteDataSource update/delete', () {
    test('updatePost PUTs the same multipart body and reads the post back',
        () async {
      final adapter = _CapturingAdapter(
        response: {
          'message': 'ok',
          'data': {
            'id': '5',
            'text': 'Novo texto',
            'imageUrl': null,
            'likes': [
              {
                'user': {'id': '3', 'name': 'Ana', 'username': 'ana'},
              },
            ],
            'comments': [],
            'createdAt': '2026-09-26T10:00:00Z',
            'user': {'id': '7', 'name': 'Autor', 'username': 'autor'},
          },
        },
      );
      final dataSource = FeedRemoteDataSource(_dio(adapter));

      final post = await dataSource.updatePost(
        userId: 7,
        postId: 5,
        content: 'Novo texto',
      );

      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/posts/update/7/5');
      expect(request.body, contains('{"text":"Novo texto"}'));
      expect(request.body, isNot(contains('name="image"')));
      expect(post.toEntity(viewerId: 3).likedByViewer, isTrue);
      expect(post.text, 'Novo texto');
    });

    test('deletePost sends DELETE to the owner route', () async {
      final adapter = _CapturingAdapter();
      final dataSource = FeedRemoteDataSource(_dio(adapter));

      await dataSource.deletePost(userId: 7, postId: 5);

      final request = adapter.requests.single;
      expect(request.method, 'DELETE');
      expect(request.path, '/api/posts/delete/7/5');
    });
  });

  test('getUserPosts reads the author posts list', () async {
    final adapter = _CapturingAdapter(response: [feedPostSummaryJson]);
    final dataSource = FeedRemoteDataSource(_dio(adapter));

    final posts = await dataSource.getUserPosts(userId: 7, page: 1);

    expect(posts, hasLength(1));
    final request = adapter.requests.single;
    expect(request.path, '/api/posts/get/user/7');
    expect(request.query, containsPair('page', '1'));
  });

  test('pages the timeline and user posts by kFeedPageSize', () async {
    final adapter = _CapturingAdapter(response: [feedPostSummaryJson]);
    final dataSource = FeedRemoteDataSource(_dio(adapter));

    await dataSource.getTimeline(page: 0);
    await dataSource.getUserPosts(userId: 7, page: 0);

    for (final request in adapter.requests) {
      expect(request.query, containsPair('size', '$kFeedPageSize'));
    }
  });

  test('searchPosts asks for a full kSearchPageSize page', () async {
    final adapter = _CapturingAdapter(response: [feedPostSummaryJson]);
    final dataSource = FeedRemoteDataSource(_dio(adapter));

    await dataSource.searchPosts(query: 'gol', page: 0);

    final request = adapter.requests.single;
    expect(request.path, '/api/posts/search');
    expect(request.query, containsPair('size', '$kSearchPageSize'));
  });

  test('postMediaTypeFor types videos as video/* and images as image/*', () {
    expect(postMediaTypeFor('a.MP4').toString(), 'video/mp4');
    expect(postMediaTypeFor('a.mov').toString(), 'video/quicktime');
    expect(postMediaTypeFor('a.webm').toString(), 'video/webm');
    expect(postMediaTypeFor('a.3gp').toString(), 'video/3gpp');
    expect(postMediaTypeFor('a.png').toString(), 'image/png');
    expect(postMediaTypeFor('a.jpg').toString(), 'image/jpeg');
  });

  test('imageMediaTypeFor maps common extensions and defaults to jpeg', () {
    expect(imageMediaTypeFor('a.PNG').toString(), 'image/png');
    expect(imageMediaTypeFor('a.webp').toString(), 'image/webp');
    expect(imageMediaTypeFor('a.jpg').toString(), 'image/jpeg');
    expect(imageMediaTypeFor('sem_extensao').toString(), 'image/jpeg');
  });

  group('FeedRemoteDataSource.getCommentDetail', () {
    test('GETs /comment/get/detail/{commentId} and parses post.id', () async {
      final adapter = _CapturingAdapter(
        response: responseDto({
          ...commentJson,
          'id': '44',
          'post': {'id': '99'},
        }),
      );
      final dataSource = FeedRemoteDataSource(_dio(adapter));

      final detail = await dataSource.getCommentDetail(commentId: 44);

      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/api/comment/get/detail/44');
      expect(detail.id, 44);
      expect(detail.post?.id, 99);
    });

    test('surfaces 404 as AppException with statusCode 404', () async {
      final adapter = _CapturingAdapter(statusCode: 404);
      final dataSource = FeedRemoteDataSource(_dio(adapter));

      await expectLater(
        dataSource.getCommentDetail(commentId: 44),
        throwsA(
          isA<AppException>().having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });
  });
}

Dio _dio(HttpClientAdapter adapter) {
  return Dio(BaseOptions(baseUrl: 'http://localhost/api'))
    ..httpClientAdapter = adapter;
}

class _CapturedRequest {
  const _CapturedRequest(this.method, this.path, this.query, this.body);

  final String method;
  final String path;
  final Map<String, String> query;
  final String body;
}

class _CapturingAdapter implements HttpClientAdapter {
  _CapturingAdapter({this.response, this.statusCode = 200});

  final Object? response;
  final int statusCode;
  final requests = <_CapturedRequest>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
    }
    requests.add(
      _CapturedRequest(
        options.method,
        options.uri.path,
        options.uri.queryParameters,
        _normalizeHeaders(latin1.decode(bytes)),
      ),
    );
    return ResponseBody.fromString(
      jsonEncode(response ?? {'message': 'ok'}),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  /// Multipart header names are case-insensitive; compare them lower-cased
  /// without touching the JSON payload.
  String _normalizeHeaders(String body) {
    return body.replaceAllMapped(
      RegExp(r'^content-type:', caseSensitive: false, multiLine: true),
      (_) => 'content-type:',
    );
  }

  @override
  void close({bool force = false}) {}
}
