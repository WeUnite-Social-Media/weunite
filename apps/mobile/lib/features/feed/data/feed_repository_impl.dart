import '../../../core/error/app_exception.dart';
import '../../../core/session/current_user_provider.dart';
import '../domain/entities/comment.dart';
import '../domain/entities/comment_liker.dart';
import '../domain/entities/post.dart';
import '../domain/repositories/feed_repository.dart';
import 'feed_remote_data_source.dart';

class FeedRepositoryImpl implements FeedRepository {
  const FeedRepositoryImpl({
    required FeedRemoteDataSource remoteDataSource,
    required CurrentUserProvider currentUserProvider,
  })  : _remoteDataSource = remoteDataSource,
        _currentUserProvider = currentUserProvider;

  final FeedRemoteDataSource _remoteDataSource;
  final CurrentUserProvider _currentUserProvider;

  @override
  Future<List<Post>> getTimeline({int page = 0}) async {
    final posts = await _remoteDataSource.getTimeline(page: page);
    return posts.map((post) => post.toEntity()).toList();
  }

  @override
  Future<Post> getPost({required int postId}) async {
    final post = await _remoteDataSource.getPost(postId: postId);
    return post.toEntity(viewerId: _currentUserProvider.currentUserId);
  }

  @override
  Future<List<Post>> getMyPosts({int page = 0}) async {
    final posts = await _remoteDataSource.getUserPosts(
      userId: _currentUserProvider.requireUserId(),
      page: page,
    );
    return posts.map((post) => post.toEntity()).toList();
  }

  @override
  Future<List<Post>> getUserPosts({required int userId, int page = 0}) async {
    final posts = await _remoteDataSource.getUserPosts(
      userId: userId,
      page: page,
    );
    return posts.map((post) => post.toEntity()).toList();
  }

  @override
  Future<List<Post>> searchPosts({required String query, int page = 0}) async {
    final posts = await _remoteDataSource.searchPosts(query: query, page: page);
    return posts.map((post) => post.toEntity()).toList();
  }

  @override
  Future<void> createPost({required String content, String? mediaPath}) {
    return _remoteDataSource.createPost(
      userId: _currentUserProvider.requireUserId(),
      content: content,
      mediaPath: mediaPath,
    );
  }

  @override
  Future<Post> updatePost({
    required int postId,
    required String content,
    String? mediaPath,
  }) async {
    final post = await _remoteDataSource.updatePost(
      userId: _currentUserProvider.requireUserId(),
      postId: postId,
      content: content,
      mediaPath: mediaPath,
    );
    return post.toEntity(viewerId: _currentUserProvider.currentUserId);
  }

  @override
  Future<void> deletePost({required int postId}) {
    return _remoteDataSource.deletePost(
      userId: _currentUserProvider.requireUserId(),
      postId: postId,
    );
  }

  @override
  Future<void> toggleLike({required int postId}) {
    return _remoteDataSource.toggleLike(
      userId: _currentUserProvider.requireUserId(),
      postId: postId,
    );
  }

  @override
  Future<List<Comment>> getComments({required int postId, int page = 0}) async {
    final comments = await _remoteDataSource.getComments(
      postId: postId,
      page: page,
    );
    return comments.map((comment) => comment.toEntity()).toList();
  }

  @override
  Future<int> getCommentPostId({required int commentId}) async {
    final detail = await _remoteDataSource.getCommentDetail(
      commentId: commentId,
    );
    final postId = detail.post?.id;
    if (postId == null) {
      throw const AppException(
        'Esta publicacao nao esta mais disponivel.',
        statusCode: 404,
      );
    }
    return postId;
  }

  @override
  Future<List<Comment>> getMyComments({int page = 0}) {
    return getUserComments(
      userId: _currentUserProvider.requireUserId(),
      page: page,
    );
  }

  @override
  Future<List<Comment>> getUserComments({
    required int userId,
    int page = 0,
  }) async {
    final comments = await _remoteDataSource.getUserComments(
      userId: userId,
      page: page,
    );
    return comments.map((comment) => comment.toEntity()).toList();
  }

  @override
  Future<void> toggleCommentLike({required int commentId}) {
    return _remoteDataSource.toggleCommentLike(
      userId: _currentUserProvider.requireUserId(),
      commentId: commentId,
    );
  }

  @override
  Future<List<CommentLiker>> getCommentLikes({required int commentId}) async {
    final likes = await _remoteDataSource.getCommentLikes(commentId: commentId);
    return [
      for (final like in likes)
        CommentLiker(
          id: like.user.id,
          name: like.user.name,
          username: like.user.username,
          avatar: like.user.profileImg,
        ),
    ];
  }

  @override
  Future<void> updateComment({
    required int commentId,
    required String content,
  }) {
    return _remoteDataSource.updateComment(
      userId: _currentUserProvider.requireUserId(),
      commentId: commentId,
      content: content,
    );
  }

  @override
  Future<void> deleteComment({required int commentId}) {
    return _remoteDataSource.deleteComment(
      userId: _currentUserProvider.requireUserId(),
      commentId: commentId,
    );
  }

  @override
  Future<void> createComment({
    required int postId,
    required String content,
  }) {
    return _remoteDataSource.createComment(
      userId: _currentUserProvider.requireUserId(),
      postId: postId,
      content: content,
    );
  }
}
