import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/data/feed_remote_data_source.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/post_events.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/post_detail_cubit.dart';
import 'package:weunite_mobile/features/feed/presentation/navigation/open_post_detail.dart';
import 'package:weunite_mobile/features/feed/presentation/screens/post_detail_screen.dart';

import '../../helpers/large_text.dart';

final _date = DateTime.utc(2026, 9, 26);

final _post = Post(
  id: 5,
  content: 'Gol de placa',
  authorName: 'Bob',
  authorUsername: 'bob',
  authorId: 2,
  createdAt: _date,
  likesCount: 3,
  commentsCount: 1,
);

class _FakeFeedRepository extends Fake implements FeedRepository {
  Object? getPostError;
  Post post = _post;
  int getPostCalls = 0;
  bool toggleLikeThrows = false;
  List<Comment> comments = [
    Comment(
      id: 1,
      content: 'Primeiro',
      authorName: 'Ana',
      authorUsername: 'ana',
      createdAt: DateTime.utc(2026, 9, 27),
    ),
    Comment(
      id: 2,
      content: 'Segundo',
      authorName: 'Caio',
      authorUsername: 'caio',
      createdAt: DateTime.utc(2026, 9, 27),
    ),
  ];

  @override
  Future<Post> getPost({required int postId}) async {
    getPostCalls++;
    final error = getPostError;
    if (error != null) {
      throw error;
    }
    return post;
  }

  @override
  Future<void> toggleLike({required int postId}) async {
    if (toggleLikeThrows) {
      throw const AppException('Falhou');
    }
  }

  @override
  Future<List<Comment>> getComments({
    required int postId,
    int page = 0,
  }) async {
    return page == 0 ? comments : const [];
  }
}

class _FakeAuthRepository extends Fake implements AuthRepository {
  @override
  AppUser? currentUser = const AppUser(
    id: 1,
    name: 'Alice',
    username: 'alice',
    email: 'alice@weunite.com',
    role: 'ATHLETE',
  );

  @override
  Future<AppUser?> restoreSession() async => currentUser;
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.status, this.body);

  final int status;
  final Object body;
  String? path;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    path = options.uri.path;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('FeedRemoteDataSource.getPost', () {
    FeedRemoteDataSource sourceFor(_StubAdapter adapter) =>
        FeedRemoteDataSource(
          Dio(BaseOptions(baseUrl: 'http://localhost/api'))
            ..httpClientAdapter = adapter,
        );

    test('parses the ResponseDTO and derives counters and the viewer like',
        () async {
      final adapter = _StubAdapter(200, {
        'message': 'ok',
        'data': {
          'id': '5',
          'text': 'Gol',
          'likes': [
            {
              'id': '1',
              'user': {'id': '1', 'name': 'Alice', 'username': 'alice'},
            },
            {
              'id': '2',
              'user': {'id': '9', 'name': 'Zed', 'username': 'zed'},
            },
          ],
          'comments': [
            {'id': '1'},
          ],
          'createdAt': '2026-09-26T10:00:00Z',
          'user': {'id': '2', 'name': 'Bob', 'username': 'bob'},
        },
      });

      final dto = await sourceFor(adapter).getPost(postId: 5);

      expect(adapter.path, '/api/posts/get/5');
      final liked = dto.toEntity(viewerId: 1);
      expect(liked.likesCount, 2);
      expect(liked.commentsCount, 1);
      expect(liked.likedByViewer, isTrue);
      expect(dto.toEntity(viewerId: 3).likedByViewer, isFalse);
      expect(liked.authorName, 'Bob');
    });

    test('maps a 404 to an AppException with statusCode 404', () async {
      final adapter =
          _StubAdapter(404, {'message': 'Publicacao nao encontrada'});

      await expectLater(
        sourceFor(adapter).getPost(postId: 5),
        throwsA(isA<AppException>().having((e) => e.statusCode, 'status', 404)),
      );
    });
  });

  group('PostDetailCubit', () {
    late _FakeFeedRepository repository;
    late PostEvents events;

    setUp(() {
      repository = _FakeFeedRepository();
      events = PostEvents();
    });
    tearDown(() => events.dispose());

    PostDetailCubit build() =>
        PostDetailCubit(postId: 5, repository: repository, events: events);

    blocTest<PostDetailCubit, PostDetailState>(
      'loads the post',
      build: build,
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.post, _post);
        expect(cubit.state.isLoading, isFalse);
      },
    );

    blocTest<PostDetailCubit, PostDetailState>(
      'flags a 404 as notFound, not as an error',
      build: () {
        repository.getPostError = const AppException('x', statusCode: 404);
        return build();
      },
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.notFound, isTrue);
        expect(cubit.state.loadErrorMessage, isNull);
      },
    );

    blocTest<PostDetailCubit, PostDetailState>(
      'keeps other failures as a retryable load error',
      build: () {
        repository.getPostError = const AppException('Sem rede');
        return build();
      },
      act: (cubit) async {
        await cubit.load();
        repository.getPostError = null;
        await cubit.load();
      },
      verify: (cubit) {
        expect(cubit.state.loadErrorMessage, isNull);
        expect(cubit.state.post, _post);
      },
    );

    test('like is optimistic and published on PostEvents', () async {
      final cubit = build();
      addTearDown(cubit.close);
      await cubit.load();
      final published = <PostEvent>[];
      events.stream.listen(published.add);

      await cubit.toggleLike();
      await pumpEventQueue();

      expect(cubit.state.post!.likedByViewer, isTrue);
      expect(cubit.state.post!.likesCount, 4);
      expect(published.single, isA<PostUpdated>());
    });

    test('a failed like reverts and publishes the original post', () async {
      repository.toggleLikeThrows = true;
      final cubit = build();
      addTearDown(cubit.close);
      await cubit.load();
      final published = <PostEvent>[];
      events.stream.listen(published.add);

      await cubit.toggleLike();
      await pumpEventQueue();

      expect(cubit.state.post, _post);
      expect(cubit.state.actionErrorMessage, 'Falhou');
      expect(published, hasLength(2));
      expect((published.last as PostUpdated).post, _post);
    });

    test('follows likes and comments announced elsewhere', () async {
      final cubit = build();
      addTearDown(cubit.close);
      await cubit.load();

      events.postUpdated(_post.copyWith(likesCount: 9));
      events.commentAdded(5);
      events.commentAdded(99);
      await pumpEventQueue();

      expect(cubit.state.post!.likesCount, 9);
      expect(cubit.state.post!.commentsCount, 2);
    });
  });

  test('postDetailLocation carries the highlighted comment', () {
    expect(postDetailLocation(5), '/posts/5');
    expect(postDetailLocation(5, commentId: 7), '/posts/5?commentId=7');
  });

  group('PostDetailScreen', () {
    late _FakeFeedRepository repository;

    setUp(() => repository = _FakeFeedRepository());

    Future<void> pump(WidgetTester tester, {int? highlight}) async {
      final authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents())
        ..restoreSession();
      addTearDown(authCubit.close);
      final events = PostEvents();
      addTearDown(events.dispose);
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<FeedRepository>.value(value: repository),
            RepositoryProvider<PostEvents>.value(value: events),
          ],
          child: BlocProvider.value(
            value: authCubit,
            child: MaterialApp(
              home: PostDetailScreen(postId: 5, highlightCommentId: highlight),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final width in kNarrowPhoneWidths) {
      testWidgets(
          'post, long comments and composer fit at ${width.toInt()}dp with '
          'text scale $kLargeTextScale', (tester) async {
        useLargeTextPhone(tester, width: width);
        const name = 'Maria Fernanda dos Santos Oliveira Albuquerque';
        const username = 'mariafernanda_santos_oliveira_oficial';
        repository
          ..post = _post.copyWith(likesCount: 1234567, commentsCount: 98765)
          ..comments = [
            for (var i = 1; i <= 3; i++)
              Comment(
                id: i,
                content: 'Que golaco! Merecia o premio da rodada. ' * 4,
                authorName: name,
                authorUsername: username,
                authorId: 10 + i,
                createdAt: DateTime.utc(2026, 9, 27),
                likesCount: 123456,
                likedByViewer: i.isOdd,
              ),
          ];
        await pump(tester, highlight: 2);

        expect(find.textContaining('Que golaco'), findsWidgets);
        expectNoLayoutErrors(tester);
      });
    }

    testWidgets('shows the post, its comments and the composer',
        (tester) async {
      await pump(tester);

      expect(find.text('Gol de placa'), findsOneWidget);
      expect(find.text('Primeiro'), findsOneWidget);
      expect(find.text('Segundo'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byKey(const ValueKey('highlighted-comment')), findsNothing);
    });

    testWidgets('highlights the requested comment', (tester) async {
      await pump(tester, highlight: 2);

      expect(find.byKey(const ValueKey('highlighted-comment')), findsOneWidget);
    });

    testWidgets('shows a friendly message when the post is gone',
        (tester) async {
      repository.getPostError = const AppException('x', statusCode: 404);
      await pump(tester);

      expect(
        find.text('Esta publicacao nao existe mais ou foi removida.'),
        findsOneWidget,
      );
      expect(find.text('Tentar novamente'), findsNothing);
    });

    testWidgets('shows the error with a working retry', (tester) async {
      repository.getPostError = const AppException('Sem rede');
      await pump(tester);
      expect(find.text('Sem rede'), findsOneWidget);

      repository.getPostError = null;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();

      expect(find.text('Gol de placa'), findsOneWidget);
      expect(repository.getPostCalls, 2);
    });

    testWidgets('liking updates the card', (tester) async {
      await pump(tester);

      // The first heart is the post's; the comments have their own below.
      await tester.tap(find.byIcon(Icons.favorite_border).first);
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
    });
  });
}
