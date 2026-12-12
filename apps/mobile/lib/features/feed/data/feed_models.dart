import 'package:json_annotation/json_annotation.dart';

import '../../../core/contracts/json_converters.dart';
import '../../../core/contracts/user_summary_dto.dart';
import '../domain/entities/post.dart';

part 'feed_models.g.dart';

/// Subset of `FeedPostSummaryDTO` (openapi:
/// components.schemas.FeedPostSummaryDTO), returned by `GET /posts/get`.
/// `mediaType` of `FeedPostSummaryDTO` and `PostDTO` (API enum
/// `PostMediaType`). Omitted for text-only posts; an unknown value fails the
/// parse like any other malformed field.
enum PostMediaTypeDto {
  @JsonValue('IMAGE')
  image,
  @JsonValue('VIDEO')
  video;

  PostMediaType toDomain() => switch (this) {
        PostMediaTypeDto.image => PostMediaType.image,
        PostMediaTypeDto.video => PostMediaType.video,
      };
}

@JsonSerializable()
class FeedPostSummaryDto {
  const FeedPostSummaryDto({
    required this.id,
    this.text,
    this.imageUrl,
    this.mediaType,
    required this.likesCount,
    required this.commentsCount,
    required this.likedByViewer,
    required this.createdAt,
    required this.user,
  });

  factory FeedPostSummaryDto.fromJson(Map<String, dynamic> json) =>
      _$FeedPostSummaryDtoFromJson(json);

  @StringIdConverter()
  final int id;
  final String? text;
  final String? imageUrl;
  final PostMediaTypeDto? mediaType;
  final int likesCount;
  final int commentsCount;
  final bool likedByViewer;
  final DateTime createdAt;
  final UserSummaryDto user;

  Post toEntity() {
    return Post(
      id: id,
      content: text,
      authorId: user.id,
      authorName: user.name,
      authorUsername: user.username,
      authorAvatar: user.profileImg,
      mediaUrl: imageUrl,
      mediaType: mediaType?.toDomain(),
      createdAt: createdAt,
      likesCount: likesCount,
      commentsCount: commentsCount,
      likedByViewer: likedByViewer,
    );
  }
}

/// One entry of `PostDTO.likes` (openapi: components.schemas.LikeDTO); only
/// the liker is needed, to tell whether the viewer already liked the post.
@JsonSerializable()
class PostLikeDto {
  const PostLikeDto({required this.user});

  factory PostLikeDto.fromJson(Map<String, dynamic> json) =>
      _$PostLikeDtoFromJson(json);

  final UserSummaryDto user;
}

/// Subset of `PostDTO` (openapi: components.schemas.PostDTO), returned by
/// `GET /posts/get/{postId}` inside a `ResponseDTO`. Unlike
/// [FeedPostSummaryDto] it has no counters or viewer flag: they come from the
/// `likes` and `comments` lists.
@JsonSerializable()
class PostDetailDto {
  const PostDetailDto({
    required this.id,
    this.text,
    this.imageUrl,
    this.mediaType,
    required this.likes,
    required this.comments,
    required this.createdAt,
    required this.user,
  });

  factory PostDetailDto.fromJson(Map<String, dynamic> json) =>
      _$PostDetailDtoFromJson(json);

  @StringIdConverter()
  final int id;
  final String? text;
  final String? imageUrl;
  final PostMediaTypeDto? mediaType;
  final List<PostLikeDto> likes;
  final List<Object?> comments;
  final DateTime createdAt;
  final UserSummaryDto user;

  Post toEntity({required int? viewerId}) {
    return Post(
      id: id,
      content: text,
      authorId: user.id,
      authorName: user.name,
      authorUsername: user.username,
      authorAvatar: user.profileImg,
      mediaUrl: imageUrl,
      mediaType: mediaType?.toDomain(),
      createdAt: createdAt,
      likesCount: likes.length,
      commentsCount: comments.length,
      likedByViewer:
          viewerId != null && likes.any((l) => l.user.id == viewerId),
    );
  }
}

/// Request body for `POST /posts/create/{userId}` (openapi:
/// components.schemas.PostRequestDTO).
@JsonSerializable(createFactory: false, createToJson: true)
class PostRequestDto {
  const PostRequestDto({required this.text});

  final String text;

  Map<String, dynamic> toJson() => _$PostRequestDtoToJson(this);
}
