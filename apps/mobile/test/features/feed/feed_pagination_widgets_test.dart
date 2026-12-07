import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/post_events.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/feed_constants.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:weunite_mobile/features/feed/presentation/screens/feed_screen.dart';
import 'package:weunite_mobile/features/feed/presentation/widgets/comments_sheet.dart';

void main() {
  testWidgets(
      'FeedScreen loads the next page when the first one does not fill the '
      'screen', (tester) async {
    // A very tall viewport: a full page of short text posts can't scroll.
    tester.view
      ..physicalSize = const Size(800, 6000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = _PagedFeedRepository(
      posts: {0: _posts(0, kFeedPageSize), 1: _posts(100, 3)},
    );
    final authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents());
    final feedCubit = FeedCubit(repository);
    addTearDown(authCubit.close);
    addTearDown(feedCubit.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: feedCubit),
        ],
        child: const MaterialApp(home: FeedScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.requestedTimelinePages, [0, 1]);
    expect(feedCubit.state.posts, hasLength(kFeedPageSize + 3));
    expect(feedCubit.state.hasMore, isFalse);
  });

  testWidgets('CommentsSheet loads the next page when scrolled to the end',
      (tester) async {
    final repository = _PagedFeedRepository(
      comments: {0: _comments(0, kFeedPageSize), 1: _comments(100, 2)},
    );

    final authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents());
    addTearDown(authCubit.close);

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<FeedRepository>.value(value: repository),
          RepositoryProvider.value(value: PostEvents()),
        ],
        child: BlocProvider.value(
          value: authCubit,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showCommentsSheet(context, postId: 1),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(repository.requestedCommentPages, [0]);
    expect(find.text('Comentario 0'), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Comentario 101'),
      find.byType(ListView),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();

    expect(repository.requestedCommentPages, [0, 1]);
    expect(find.text('Comentario 101'), findsOneWidget);
  });
}

List<Post> _posts(int firstId, int count) => [
      for (var i = 0; i < count; i++)
        Post(
          id: firstId + i,
          content: 'Post ${firstId + i}',
          authorName: 'Autor',
          authorUsername: 'autor',
          createdAt: DateTime(2026),
        ),
    ];

List<Comment> _comments(int firstId, int count) => [
      for (var i = 0; i < count; i++)
        Comment(
          id: firstId + i,
          content: 'Comentario ${firstId + i}',
          authorName: 'Autor',
          authorUsername: 'autor',
          createdAt: DateTime(2026),
        ),
    ];

class _PagedFeedRepository extends Fake implements FeedRepository {
  _PagedFeedRepository({
    this.posts = const {},
    this.comments = const {},
  });

  final Map<int, List<Post>> posts;
  final Map<int, List<Comment>> comments;
  final requestedTimelinePages = <int>[];
  final requestedCommentPages = <int>[];

  @override
  Future<List<Post>> getTimeline({int page = 0}) async {
    requestedTimelinePages.add(page);
    return posts[page] ?? const [];
  }

  @override
  Future<List<Comment>> getComments({required int postId, int page = 0}) async {
    requestedCommentPages.add(page);
    return comments[page] ?? const [];
  }
}

class _FakeAuthRepository extends Fake implements AuthRepository {}
