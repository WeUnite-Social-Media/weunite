import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/feed_constants.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/comments_cubit.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:weunite_mobile/features/profile/presentation/cubit/profile_comments_cubit.dart';
import 'package:weunite_mobile/features/profile/presentation/cubit/profile_posts_cubit.dart';

/// Pull-to-refresh while the next page is still loading: when that old page
/// answers after the refresh, it must be dropped, not appended to the fresh
/// first page (which also moved the page counter ahead and made the next
/// scroll skip pages).
void main() {
  late _GatedRepository repository;
  setUp(() => repository = _GatedRepository());

  final firstPage = [for (var i = 0; i < kFeedPageSize; i++) 100 - i];

  test('feed', () async {
    final cubit = FeedCubit(repository);
    addTearDown(cubit.close);
    await cubit.loadTimeline();

    final more = cubit.loadNextPage();
    await cubit.loadTimeline();
    repository.releasePageOne();
    await more;

    expect([for (final p in cubit.state.posts) p.id], firstPage);
    expect(cubit.state.page, 0);
    expect(cubit.state.isLoadingMore, isFalse);
  });

  test("a profile's posts", () async {
    final cubit = ProfilePostsCubit(repository, userId: 9);
    addTearDown(cubit.close);
    await cubit.loadPosts();

    final more = cubit.loadNextPage();
    await cubit.loadPosts();
    repository.releasePageOne();
    await more;

    expect([for (final p in cubit.state.posts) p.id], firstPage);
    expect(cubit.state.page, 0);
    expect(cubit.state.isLoadingMore, isFalse);
  });

  test("a post's comments", () async {
    final cubit = CommentsCubit(postId: 5, repository: repository);
    addTearDown(cubit.close);
    await cubit.loadComments();

    final more = cubit.loadNextPage();
    await cubit.loadComments();
    repository.releasePageOne();
    await more;

    expect([for (final c in cubit.state.comments) c.id], firstPage);
    expect(cubit.state.page, 0);
    expect(cubit.state.isLoadingMore, isFalse);
  });

  test("a profile's comments", () async {
    final cubit = ProfileCommentsCubit(repository, userId: 9);
    addTearDown(cubit.close);
    await cubit.load();

    final more = cubit.loadNextPage();
    await cubit.load();
    repository.releasePageOne();
    await more;

    expect([for (final c in cubit.state.comments) c.id], firstPage);
    expect(cubit.state.page, 0);
    expect(cubit.state.isLoadingMore, isFalse);
  });
}

/// Page 0 answers at once; page 1 waits for [releasePageOne].
class _GatedRepository implements FeedRepository {
  final _pageOne = Completer<void>();

  void releasePageOne() => _pageOne.complete();

  Future<List<int>> _ids(int page) async {
    if (page == 0) {
      return [for (var i = 0; i < kFeedPageSize; i++) 100 - i];
    }
    await _pageOne.future;
    return [90, 89, 88];
  }

  Post _post(int id) => Post(
        id: id,
        content: 'Post $id',
        authorName: 'Autor',
        authorUsername: 'autor',
        createdAt: DateTime.utc(2026, 9, 26),
      );

  Comment _comment(int id) => Comment(
        id: id,
        content: 'Comentario $id',
        authorName: 'Autor',
        authorUsername: 'autor',
        createdAt: DateTime.utc(2026, 9, 27),
      );

  @override
  Future<List<Post>> getTimeline({int page = 0}) async =>
      [for (final id in await _ids(page)) _post(id)];

  @override
  Future<List<Post>> getUserPosts({required int userId, int page = 0}) async =>
      [for (final id in await _ids(page)) _post(id)];

  @override
  Future<List<Comment>> getComments({
    required int postId,
    int page = 0,
  }) async =>
      [for (final id in await _ids(page)) _comment(id)];

  @override
  Future<List<Comment>> getUserComments({
    required int userId,
    int page = 0,
  }) async =>
      [for (final id in await _ids(page)) _comment(id)];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
