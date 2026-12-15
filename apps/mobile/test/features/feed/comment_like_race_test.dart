import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/comments_cubit.dart';

Comment _comment(int id, {String? content, int likes = 5}) => Comment(
      id: id,
      content: content ?? 'Comentario $id',
      authorName: 'Autor',
      authorUsername: 'autor',
      createdAt: DateTime.utc(2026, 9, 27),
      likesCount: likes,
    );

/// A comment like whose request fails must only undo the like: whatever else
/// happened to that comment while the request was in flight (an edit, or the
/// server's data after a reload) stays.
void main() {
  late _GatedCommentsRepository repository;
  late CommentsCubit cubit;

  setUp(() async {
    repository = _GatedCommentsRepository();
    cubit = CommentsCubit(postId: 5, repository: repository);
    await cubit.loadComments();
  });

  tearDown(() => cubit.close());

  Comment comment(int id) =>
      cubit.state.comments.firstWhere((item) => item.id == id);

  test('a failed like keeps an edit saved while it was in flight', () async {
    final like = cubit.toggleLike(1);
    expect(await cubit.editComment(1, 'Texto corrigido'), isTrue);

    repository.failLike(1);
    await like;

    expect(comment(1).content, 'Texto corrigido');
    expect(comment(1).likedByViewer, isFalse);
    expect(comment(1).likesCount, 5);
  });

  test(
      'a failed like keeps what a reload brought meanwhile (likes by other '
      'people)', () async {
    final like = cubit.toggleLike(1);
    repository.comments = [_comment(1, likes: 9), _comment(2), _comment(3)];
    await cubit.createComment(content: 'Novo');

    repository.failLike(1);
    await like;

    expect(cubit.state.comments.map((item) => item.id), [1, 2, 3]);
    expect(comment(1).likesCount, 9);
    expect(comment(1).likedByViewer, isFalse);
  });

  test('a failed like on one comment does not touch another one', () async {
    final likeA = cubit.toggleLike(1);
    final likeB = cubit.toggleLike(2);

    repository.failLike(1);
    await likeA;
    repository.succeedLike(2);
    await likeB;

    expect(comment(1).likedByViewer, isFalse);
    expect(comment(2).likedByViewer, isTrue);
    expect(comment(2).likesCount, 6);
  });
}

class _GatedCommentsRepository implements FeedRepository {
  List<Comment> comments = [_comment(1), _comment(2)];
  final _likes = <int, Completer<void>>{};

  void succeedLike(int commentId) => _likes.remove(commentId)!.complete();

  void failLike(int commentId) => _likes
      .remove(commentId)!
      .completeError(const AppException('Nao foi possivel curtir.'));

  @override
  Future<List<Comment>> getComments({
    required int postId,
    int page = 0,
  }) async =>
      page == 0 ? comments : const [];

  @override
  Future<void> toggleCommentLike({required int commentId}) =>
      (_likes[commentId] = Completer<void>()).future;

  @override
  Future<void> updateComment({
    required int commentId,
    required String content,
  }) async {}

  @override
  Future<void> createComment({
    required int postId,
    required String content,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
