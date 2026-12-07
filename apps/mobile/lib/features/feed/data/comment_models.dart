import 'package:json_annotation/json_annotation.dart';

import '../../../core/contracts/json_converters.dart';
import '../../../core/contracts/user_dto.dart';
import '../domain/entities/comment.dart';

part 'comment_models.g.dart';

/// The post a comment belongs to: the only field of the nested `PostDTO`
/// the user-comments listing needs, to open `/posts/:postId`.
@JsonSerializable()
class CommentPostRefDto {
  const CommentPostRefDto({required this.id});

  factory CommentPostRefDto.fromJson(Map<String, dynamic> json) =>
      _$CommentPostRefDtoFromJson(json);

  @StringIdConverter()
  final int id;
}

/// Subset of `CommentDTO` (openapi: components.schemas.CommentDTO),
/// returned by `GET /comment/get/{postId}` and `/comment/get/user/{userId}`.
/// `likesCount`/`likedByViewer` are filled by those listings (in batch, so
/// there is no request per comment); other endpoints, and APIs older than
/// that change, omit them, hence the 0/false defaults. `post` is only used
/// by the user listing.
@JsonSerializable()
class CommentDto {
  const CommentDto({
    required this.id,
    required this.user,
    this.post,
    this.text,
    required this.createdAt,
    this.likesCount = 0,
    this.likedByViewer = false,
  });

  factory CommentDto.fromJson(Map<String, dynamic> json) =>
      _$CommentDtoFromJson(json);

  @StringIdConverter()
  final int id;
  final UserDto user;
  final CommentPostRefDto? post;
  final String? text;
  final DateTime createdAt;
  final int likesCount;
  final bool likedByViewer;

  Comment toEntity() {
    return Comment(
      id: id,
      content: text,
      authorId: user.id,
      authorName: user.name,
      authorUsername: user.username,
      authorAvatar: user.profileImg,
      createdAt: createdAt,
      postId: post?.id,
      likesCount: likesCount,
      likedByViewer: likedByViewer,
    );
  }
}

/// Request body for `POST /comment/create` (openapi:
/// components.schemas.CommentRequestDTO). `image` is accepted by the API
/// but not sent by the mobile app yet.
@JsonSerializable(createFactory: false, createToJson: true)
class CommentRequestDto {
  const CommentRequestDto({required this.text, this.image});

  final String text;
  final String? image;

  Map<String, dynamic> toJson() => _$CommentRequestDtoToJson(this);
}

/// Subset of `CommentDTO` returned by `GET /comment/get/detail/{commentId}`,
/// used to resolve a comment notification's `relatedEntityId` to its parent
/// post.
@JsonSerializable()
class CommentDetailDto {
  const CommentDetailDto({
    required this.id,
    this.post,
  });

  factory CommentDetailDto.fromJson(Map<String, dynamic> json) =>
      _$CommentDetailDtoFromJson(json);

  @StringIdConverter()
  final int id;
  final CommentPostRefDto? post;
}
