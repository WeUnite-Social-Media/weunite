import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/feed_constants.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/comments_cubit.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:weunite_mobile/features/profile/presentation/cubit/profile_comments_cubit.dart';
import 'package:weunite_mobile/features/profile/presentation/cubit/profile_posts_cubit.dart';

/// The API pages by offset (newest first). When someone publishes between
/// two scrolls, every page shifts by one, so the next page starts with the
/// last item already on screen. Appending it as-is listed that post or
/// comment twice.
void main() {
  // Page 0 has ids 100..91; something new was published at the top, so
  // page 1 now starts with 91 again.
  List<int> page(int index) => index == 0
      ? [for (var i = 0; i < kFeedPageSize; i++) 100 - i]
      : [91, 90, 89];

  late _ShiftedRepository repository;
  setUp(() => repository = _ShiftedRepository(page));

  test('feed', () async {
    final cubit = FeedCubit(repository);
    addTearDown(cubit.close);
    await cubit.loadTimeline();
    await cubit.loadNextPage();

    final ids = [for (final post in cubit.state.posts) post.id];
    expect(ids.toSet(), hasLength(ids.length), reason: 'no duplicates');
    expect(ids.sublist(ids.length - 3), [91, 90, 89]);
    expect(cubit.state.page, 1);
  });

  test("a profile's posts", () async {
    final cubit = ProfilePostsCubit(repository, userId: 9);
    addTearDown(cubit.close);
    await cubit.loadPosts();
    await cubit.loadNextPage();

    final ids = [for (final post in cubit.state.posts) post.id];
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.last, 89);
  });

  test("a post's comments", () async {
    final cubit = CommentsCubit(postId: 5, repository: repository);
    addTearDown(cubit.close);
    await cubit.loadComments();
    await cubit.loadNextPage();

    final ids = [for (final comment in cubit.state.comments) comment.id];
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.last, 89);
  });

  test("a profile's comments", () async {
    final cubit = ProfileCommentsCubit(repository, userId: 9);
    addTearDown(cubit.close);
    await cubit.load();
    await cubit.loadNextPage();

    final ids = [for (final comment in cubit.state.comments) comment.id];
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.last, 89);
  });
}

class _ShiftedRepository implements FeedRepository {
  _ShiftedRepository(this.page);

  final List<int> Function(int index) page;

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
      [for (final id in this.page(page)) _post(id)];

  @override
  Future<List<Post>> getUserPosts({required int userId, int page = 0}) async =>
      [for (final id in this.page(page)) _post(id)];

  @override
  Future<List<Comment>> getComments({
    required int postId,
    int page = 0,
  }) async =>
      [for (final id in this.page(page)) _comment(id)];

  @override
  Future<List<Comment>> getUserComments({
    required int userId,
    int page = 0,
  }) async =>
      [for (final id in this.page(page)) _comment(id)];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
