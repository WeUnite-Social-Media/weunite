import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/post_events.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/feed_constants.dart';
import 'package:weunite_mobile/features/profile/presentation/cubit/profile_posts_cubit.dart';

Post _post(int id) => Post(
      id: id,
      content: 'Post $id',
      authorName: 'Autor',
      authorUsername: 'autor',
      createdAt: DateTime.utc(2026, 9, 26),
      likesCount: 5,
    );

/// On a profile's Posts tab, a like whose request fails must only undo
/// itself: other likes in flight, pages loaded and comment counts updated
/// meanwhile stay.
void main() {
  late _GatedPostsRepository repository;
  late PostEvents events;
  late ProfilePostsCubit cubit;

  setUp(() async {
    repository = _GatedPostsRepository();
    events = PostEvents();
    cubit = ProfilePostsCubit(repository, events: events, userId: 9);
    await cubit.loadPosts();
  });

  tearDown(() async {
    await cubit.close();
    events.dispose();
  });

  Post post(int id) => cubit.state.posts.firstWhere((item) => item.id == id);

  test('a failed like on one post does not undo the like on another', () async {
    final likeA = cubit.toggleLike(postId: 1);
    final likeB = cubit.toggleLike(postId: 2);

    repository.fail(1);
    await likeA;
    expect(post(1).likedByViewer, isFalse);
    expect(post(1).likesCount, 5);
    expect(post(2).likedByViewer, isTrue, reason: 'B still in flight');

    repository.succeed(2);
    await likeB;
    expect(post(2).likedByViewer, isTrue);
    expect(post(2).likesCount, 6);
    expect(cubit.state.pendingLikes, isEmpty);
  });

  test('a failed like does not drop the page loaded while it was in flight',
      () async {
    final like = cubit.toggleLike(postId: 1);
    await cubit.loadNextPage();
    expect(cubit.state.posts, hasLength(kFeedPageSize + 1));

    repository.fail(1);
    await like;

    expect(cubit.state.posts, hasLength(kFeedPageSize + 1));
    expect(post(1).likedByViewer, isFalse);
  });

  test('a failed like keeps a comment count announced while it was in flight',
      () async {
    final like = cubit.toggleLike(postId: 1);
    events.commentAdded(3);
    await pumpEventQueue();

    repository.fail(1);
    await like;

    expect(post(3).commentsCount, 1);
  });
}

class _GatedPostsRepository implements FeedRepository {
  final _pending = <int, Completer<void>>{};

  void succeed(int postId) => _pending.remove(postId)!.complete();

  void fail(int postId) => _pending
      .remove(postId)!
      .completeError(const AppException('Nao foi possivel curtir.'));

  @override
  Future<List<Post>> getUserPosts({required int userId, int page = 0}) async =>
      page == 0
          ? [for (var id = 1; id <= kFeedPageSize; id++) _post(id)]
          : [_post(100 + page)];

  @override
  Future<void> toggleLike({required int postId}) =>
      (_pending[postId] = Completer<void>()).future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
