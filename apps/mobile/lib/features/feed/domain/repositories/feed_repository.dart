import '../entities/comment.dart';
import '../entities/post.dart';

abstract class FeedRepository {
  Future<List<Post>> getTimeline({int page = 0});

  /// Posts authored by the signed-in user, newest first.
  Future<List<Post>> getMyPosts({int page = 0});

  /// Posts authored by another user ([userId]), newest first.
  Future<List<Post>> getUserPosts({required int userId, int page = 0});

  /// Posts whose text matches [query].
  Future<List<Post>> searchPosts({required String query, int page = 0});

  /// [mediaPath] is a local image or video path (from the gallery picker); when
  /// present the file is uploaded together with the post.
  Future<void> createPost({required String content, String? mediaPath});
  Future<void> toggleLike({required int postId});
  Future<List<Comment>> getComments({required int postId, int page = 0});
  Future<void> createComment({
    required int postId,
    required String content,
  });
}
