import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/image_media_type.dart';
import '../../../core/network/json_body.dart';
import '../feed_constants.dart';
import 'comment_models.dart';
import 'feed_models.dart';

class FeedRemoteDataSource {
  const FeedRemoteDataSource(this._dio);

  final Dio _dio;

  Future<List<FeedPostSummaryDto>> getTimeline({int page = 0}) async {
    try {
      final response = await _dio.get<Object?>(
        '/posts/get',
        queryParameters: {'page': page, 'size': kFeedPageSize},
      );
      return decodeJsonList(response.data, FeedPostSummaryDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `GET /posts/get/{postId}` — a single post, wrapped in a `ResponseDTO`.
  /// A missing or removed post answers 404 (surfaced as an `AppException`
  /// with `statusCode: 404`).
  Future<PostDetailDto> getPost({required int postId}) async {
    try {
      final response = await _dio.get<Object?>('/posts/get/$postId');
      return decodeResponseData<PostDetailDto>(
        response.data,
        (data) => PostDetailDto.fromJson(asJsonObject(data)),
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `GET /posts/search?query=` — posts whose text matches the query.
  Future<List<FeedPostSummaryDto>> searchPosts({
    required String query,
    int page = 0,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/posts/search',
        queryParameters: {
          'query': query,
          'page': page,
          'size': kSearchPageSize,
        },
      );
      return decodeJsonList(response.data, FeedPostSummaryDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  Future<List<FeedPostSummaryDto>> getUserPosts({
    required int userId,
    int page = 0,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/posts/get/user/$userId',
        queryParameters: {'page': page, 'size': kFeedPageSize},
      );
      return decodeJsonList(response.data, FeedPostSummaryDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `POST /posts/create/{userId}` is multipart: a JSON `post` part and an
  /// optional `image` file part (an image or a video, despite the name), which
  /// the API uploads to Cloudinary.
  Future<void> createPost({
    required int userId,
    required String content,
    String? mediaPath,
  }) async {
    try {
      await _dio.post<void>(
        '/posts/create/$userId',
        data: await _postFormData(content: content, mediaPath: mediaPath),
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `PUT /posts/update/{userId}/{postId}` — same multipart shape as
  /// [createPost]. Without [mediaPath] the API keeps the current image or
  /// video (it has no way to remove it); with one, it replaces it.
  Future<PostDetailDto> updatePost({
    required int userId,
    required int postId,
    required String content,
    String? mediaPath,
  }) async {
    try {
      final response = await _dio.put<Object?>(
        '/posts/update/$userId/$postId',
        data: await _postFormData(content: content, mediaPath: mediaPath),
      );
      return decodeResponseData<PostDetailDto>(
        response.data,
        (data) => PostDetailDto.fromJson(asJsonObject(data)),
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `DELETE /posts/delete/{userId}/{postId}` — soft-deletes the post.
  Future<void> deletePost({required int userId, required int postId}) async {
    try {
      await _dio.delete<void>('/posts/delete/$userId/$postId');
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// Multipart body of create/update: the `post` JSON part plus, optionally,
  /// the picked file as the `image` part (images and videos alike).
  Future<FormData> _postFormData({
    required String content,
    String? mediaPath,
  }) async {
    final parts = <String, Object>{
      'post': MultipartFile.fromString(
        jsonEncode(PostRequestDto(text: content).toJson()),
        contentType: DioMediaType('application', 'json'),
      ),
    };
    if (mediaPath != null) {
      final filename = mediaPath.split(RegExp(r'[\\/]')).last;
      parts['image'] = await MultipartFile.fromFile(
        mediaPath,
        filename: filename,
        contentType: postMediaTypeFor(filename),
      );
    }
    return FormData.fromMap(parts);
  }

  Future<void> toggleLike({required int userId, required int postId}) async {
    try {
      await _dio.post<void>('/likes/toggleLike/$userId/$postId');
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  Future<List<CommentDto>> getComments({
    required int postId,
    int page = 0,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/comment/get/$postId',
        queryParameters: {'page': page, 'size': kFeedPageSize},
      );
      return decodeJsonList(response.data, CommentDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `GET /comment/get/detail/{commentId}` — a single comment wrapped in a
  /// `ResponseDTO`, including its parent `post.id`. Returns 404 when the
  /// comment no longer exists.
  Future<CommentDetailDto> getCommentDetail({required int commentId}) async {
    try {
      final response =
          await _dio.get<Object?>('/comment/get/detail/$commentId');
      return decodeResponseData<CommentDetailDto>(
        response.data,
        (data) => CommentDetailDto.fromJson(asJsonObject(data)),
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `GET /comment/get/user/{userId}` — comments written by a user, newest
  /// first, each carrying the `post` it belongs to.
  Future<List<CommentDto>> getUserComments({
    required int userId,
    int page = 0,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/comment/get/user/$userId',
        queryParameters: {'page': page, 'size': kFeedPageSize},
      );
      return decodeJsonList(response.data, CommentDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  Future<void> toggleCommentLike({
    required int userId,
    required int commentId,
  }) async {
    try {
      await _dio.post<void>('/likes/toggleLikeComment/$userId/$commentId');
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `GET /likes/comments/{commentId}` — `ResponseDTO<List<LikeDTO>>`.
  Future<List<PostLikeDto>> getCommentLikes({required int commentId}) async {
    try {
      final response = await _dio.get<Object?>('/likes/comments/$commentId');
      return decodeResponseData<List<PostLikeDto>>(
        response.data,
        (data) => decodeJsonList(data, PostLikeDto.fromJson),
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `PUT /comment/update/{userId}/{commentId}` is multipart: a JSON
  /// `comment` part (and an optional `image`, not sent by the app).
  Future<void> updateComment({
    required int userId,
    required int commentId,
    required String content,
  }) async {
    try {
      await _dio.put<void>(
        '/comment/update/$userId/$commentId',
        data: FormData.fromMap({
          'comment': MultipartFile.fromString(
            jsonEncode(CommentRequestDto(text: content).toJson()),
            contentType: DioMediaType('application', 'json'),
          ),
        }),
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  Future<void> deleteComment({
    required int userId,
    required int commentId,
  }) async {
    try {
      await _dio.delete<void>('/comment/delete/$userId/$commentId');
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  Future<void> createComment({
    required int userId,
    required int postId,
    required String content,
  }) async {
    try {
      await _dio.post<void>(
        '/comment/create',
        queryParameters: {'userId': userId, 'postId': postId},
        data: CommentRequestDto(text: content).toJson(),
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }
}
