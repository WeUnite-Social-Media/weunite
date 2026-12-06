import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/data/feed_remote_data_source.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment_liker.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/post_events.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/comments_cubit.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:weunite_mobile/features/feed/presentation/widgets/comment_widgets.dart';
import 'package:weunite_mobile/features/profile/presentation/widgets/profile_comments_list.dart';
import 'package:weunite_mobile/features/reporting/domain/entities/report_entity_type.dart';
import 'package:weunite_mobile/features/reporting/domain/repositories/report_repository.dart';

import '../../fixtures/api_payloads.dart';

Comment _comment(
  int id, {
  int authorId = 2,
  int likes = 0,
  bool liked = false,
  int? postId,
}) {
  return Comment(
    id: id,
    content: 'Comentario $id',
    authorName: 'Autor $id',
    authorUsername: 'autor$id',
    authorId: authorId,
    createdAt: DateTime.utc(2026, 9, 27),
    likesCount: likes,
    likedByViewer: liked,
    postId: postId,
  );
}

class _FakeFeedRepository extends Fake implements FeedRepository {
  List<Comment> comments = [_comment(1, authorId: 1), _comment(2, likes: 3)];
  List<Comment> userComments = [];
  bool failActions = false;
  final calls = <String>[];

  @override
  Future<List<Comment>> getComments({
    required int postId,
    int page = 0,
  }) async =>
      page == 0 ? comments : const [];

  @override
  Future<List<Comment>> getMyComments({int page = 0}) async =>
      page == 0 ? userComments : const [];

  @override
  Future<List<Comment>> getUserComments({
    required int userId,
    int page = 0,
  }) async =>
      page == 0 ? userComments : const [];

  @override
  Future<void> toggleCommentLike({required int commentId}) async {
    calls.add('like:$commentId');
    if (failActions) {
      throw const AppException('Falhou');
    }
  }

  @override
  Future<List<CommentLiker>> getCommentLikes({required int commentId}) async =>
      const [CommentLiker(id: 9, name: 'Zed', username: 'zed')];

  @override
  Future<void> updateComment({
    required int commentId,
    required String content,
  }) async {
    calls.add('edit:$commentId:$content');
    if (failActions) {
      throw const AppException('Falhou');
    }
  }

  @override
  Future<void> deleteComment({required int commentId}) async {
    calls.add('delete:$commentId');
    if (failActions) {
      throw const AppException('Falhou');
    }
  }

  List<Post> timeline = const [];

  @override
  Future<List<Post>> getTimeline({int page = 0}) async => timeline;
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

class _FakeReportRepository extends Fake implements ReportRepository {
  @override
  Future<String?> submitReport({
    required ReportEntityType type,
    required int entityId,
    required String reason,
  }) async =>
      null;
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.body);

  final Object body;
  String? method;
  String? path;
  String requestBody = '';

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    method = options.method;
    path = options.uri.path;
    final bytes = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
    }
    requestBody = latin1.decode(bytes);
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

FeedRemoteDataSource _source(_StubAdapter adapter) => FeedRemoteDataSource(
      Dio(BaseOptions(baseUrl: 'http://localhost/api'))
        ..httpClientAdapter = adapter,
    );

void main() {
  group('FeedRemoteDataSource comment endpoints', () {
    test('getUserComments parses like summary and the post reference',
        () async {
      final adapter = _StubAdapter([
        {
          ...commentJson,
          'post': {'id': '33'},
        },
      ]);

      final comments = await _source(adapter).getUserComments(userId: 7);

      expect(adapter.path, '/api/comment/get/user/7');
      final comment = comments.single.toEntity();
      expect(comment.postId, 33);
      expect(comment.likesCount, 2);
      expect(comment.likedByViewer, isTrue);
    });

    test('getCommentLikes unwraps the ResponseDTO', () async {
      final adapter = _StubAdapter({
        'message': 'ok',
        'data': [
          {'id': '1', 'user': userSummaryJson},
        ],
      });

      final likes = await _source(adapter).getCommentLikes(commentId: 4);

      expect(adapter.path, '/api/likes/comments/4');
      expect('${likes.single.user.id}', '${userSummaryJson['id']}');
    });

    test('toggle, update and delete hit the documented routes', () async {
      var adapter = _StubAdapter({'message': 'ok'});
      await _source(adapter).toggleCommentLike(userId: 1, commentId: 4);
      expect(
        [adapter.method, adapter.path],
        ['POST', '/api/likes/toggleLikeComment/1/4'],
      );

      adapter = _StubAdapter({'message': 'ok'});
      await _source(adapter).updateComment(
        userId: 1,
        commentId: 4,
        content: 'Novo texto',
      );
      expect(
        [adapter.method, adapter.path],
        ['PUT', '/api/comment/update/1/4'],
      );
      expect(adapter.requestBody, contains('name="comment"'));
      expect(adapter.requestBody, contains('"text":"Novo texto"'));

      adapter = _StubAdapter({'message': 'ok'});
      await _source(adapter).deleteComment(userId: 1, commentId: 4);
      expect(
        [adapter.method, adapter.path],
        ['DELETE', '/api/comment/delete/1/4'],
      );
    });
  });

  group('CommentsCubit actions', () {
    late _FakeFeedRepository repository;
    late CommentsCubit cubit;

    setUp(() async {
      repository = _FakeFeedRepository();
      cubit = CommentsCubit(postId: 5, repository: repository);
      await cubit.loadComments();
    });
    tearDown(() => cubit.close());

    test('like is optimistic and unlike decrements', () async {
      final future = cubit.toggleLike(2);
      expect(cubit.state.comments[1].likedByViewer, isTrue);
      expect(cubit.state.comments[1].likesCount, 4);
      await future;
      await cubit.toggleLike(2);

      expect(cubit.state.comments[1].likedByViewer, isFalse);
      expect(cubit.state.comments[1].likesCount, 3);
      expect(repository.calls, ['like:2', 'like:2']);
    });

    test('a failed like reverts and reports the error', () async {
      repository.failActions = true;

      await cubit.toggleLike(2);

      expect(cubit.state.comments[1], _comment(2, likes: 3));
      expect(cubit.state.actionErrorMessage, 'Falhou');
      expect(cubit.state.pendingLikes, isEmpty);
    });

    test('a second tap while the like is pending is ignored', () async {
      final first = cubit.toggleLike(2);
      await cubit.toggleLike(2);
      await first;

      expect(repository.calls, ['like:2']);
    });

    test('edit updates the text and reports success', () async {
      final ok = await cubit.editComment(1, 'Editado');

      expect(ok, isTrue);
      expect(cubit.state.comments.first.content, 'Editado');
      expect(repository.calls, ['edit:1:Editado']);
    });

    test('a failed edit keeps the text and returns false', () async {
      repository.failActions = true;

      final ok = await cubit.editComment(1, 'Editado');

      expect(ok, isFalse);
      expect(cubit.state.comments.first.content, 'Comentario 1');
      expect(cubit.state.isSubmitting, isFalse);
    });

    test('delete removes the comment and bumps the deleted tick', () async {
      await cubit.deleteComment(1);

      expect(cubit.state.comments.map((c) => c.id), [2]);
      expect(cubit.state.commentDeletedTick, 1);
    });

    test('a failed delete keeps the list', () async {
      repository.failActions = true;

      await cubit.deleteComment(1);

      expect(cubit.state.comments, hasLength(2));
      expect(cubit.state.commentDeletedTick, 0);
      expect(cubit.state.actionErrorMessage, 'Falhou');
    });
  });

  test('FeedCubit lowers the comment counter on PostCommentRemoved', () async {
    final repository = _FakeFeedRepository();
    final events = PostEvents();
    addTearDown(events.dispose);
    final feed = FeedCubit(repository, events: events);
    addTearDown(feed.close);
    final timeline = <Post>[
      Post(
        id: 5,
        content: 'x',
        authorName: 'a',
        authorUsername: 'a',
        createdAt: DateTime.utc(2026),
        commentsCount: 2,
      ),
    ];
    repository.timeline = timeline;
    await feed.loadTimeline();

    events.commentRemoved(5);
    await pumpEventQueue();

    expect(feed.state.posts.single.commentsCount, 1);
  });

  group('comment actions UI', () {
    late _FakeFeedRepository repository;
    late PostEvents events;

    setUp(() {
      repository = _FakeFeedRepository();
      events = PostEvents();
    });
    tearDown(() => events.dispose());

    Future<void> pump(WidgetTester tester) async {
      final authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents())
        ..restoreSession();
      addTearDown(authCubit.close);
      final commentsCubit = CommentsCubit(postId: 5, repository: repository)
        ..loadComments();
      addTearDown(commentsCubit.close);
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<FeedRepository>.value(value: repository),
            RepositoryProvider<PostEvents>.value(value: events),
            RepositoryProvider<ReportRepository>.value(
              value: _FakeReportRepository(),
            ),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: authCubit),
              BlocProvider.value(value: commentsCubit),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: CommentsEffects(
                  postId: 5,
                  child: BlocBuilder<CommentsCubit, CommentsState>(
                    builder: (context, state) => ListView(
                      children: [
                        for (final comment in state.comments)
                          CommentTile(comment: comment),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the author gets edit/delete, others get report',
        (tester) async {
      await pump(tester);

      await tester.tap(find.byKey(const ValueKey('comment-menu-1')));
      await tester.pumpAndSettle();
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Excluir'), findsOneWidget);
      expect(find.text('Denunciar'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('comment-menu-2')));
      await tester.pumpAndSettle();
      expect(find.text('Denunciar'), findsOneWidget);
      expect(find.text('Editar'), findsNothing);
    });

    testWidgets('the heart toggles the like and updates the counter',
        (tester) async {
      await pump(tester);

      await tester.tap(find.byKey(const ValueKey('comment-like-2')));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(repository.calls, ['like:2']);
    });

    testWidgets(
        'the counter opens the list of who liked, tapping needs a count',
        (tester) async {
      await pump(tester);

      // No likes on comment 1: the counter is inert.
      await tester.tap(find.byKey(const ValueKey('comment-likes-count-1')));
      await tester.pumpAndSettle();
      expect(find.text('Curtidas'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('comment-likes-count-2')));
      await tester.pumpAndSettle();
      expect(find.text('Curtidas'), findsOneWidget);
      expect(find.text('Zed'), findsOneWidget);
    });

    testWidgets('edit saves through the dialog', (tester) async {
      await pump(tester);

      await tester.tap(find.byKey(const ValueKey('comment-menu-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Texto novo');
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();

      expect(repository.calls, ['edit:1:Texto novo']);
      expect(find.text('Texto novo'), findsOneWidget);
      expect(find.text('Editar comentario'), findsNothing);
    });

    testWidgets('delete asks for confirmation, then removes and announces',
        (tester) async {
      final published = <PostEvent>[];
      events.stream.listen(published.add);
      await pump(tester);

      await tester.tap(find.byKey(const ValueKey('comment-menu-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir'));
      await tester.pumpAndSettle();
      expect(find.text('Excluir comentario?'), findsOneWidget);

      // Cancelling keeps the comment.
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(repository.calls, isEmpty);
      expect(find.text('Comentario 1'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('comment-menu-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
      await tester.pumpAndSettle();

      expect(repository.calls, ['delete:1']);
      expect(find.text('Comentario 1'), findsNothing);
      expect(published.single, isA<PostCommentRemoved>());
    });

    testWidgets('report opens the report sheet for a comment', (tester) async {
      await pump(tester);

      await tester.tap(find.byKey(const ValueKey('comment-menu-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Denunciar'));
      await tester.pumpAndSettle();

      expect(find.text('Denunciar Comentario'), findsOneWidget);
    });
  });

  group('ProfileCommentsList', () {
    testWidgets('lists comments and opens the post with the comment',
        (tester) async {
      final repository = _FakeFeedRepository()
        ..userComments = [_comment(8, likes: 1, postId: 33)];
      String? opened;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                RepositoryProvider<FeedRepository>.value(
              value: repository,
              child: const Scaffold(
                body: SingleChildScrollView(
                  child: ProfileCommentsList(emptyMessage: 'Nada'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/posts/:id',
            builder: (context, state) {
              opened = state.uri.toString();
              return const Scaffold(body: Text('detalhe'));
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      expect(find.text('Comentario 8'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('profile-comment-8')));
      await tester.pumpAndSettle();

      expect(opened, '/posts/33?commentId=8');
    });

    testWidgets('shows the empty message', (tester) async {
      final repository = _FakeFeedRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: RepositoryProvider<FeedRepository>.value(
            value: repository,
            child: const Scaffold(
              body: ProfileCommentsList(emptyMessage: 'Nada por aqui'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nada por aqui'), findsOneWidget);
    });
  });
}
