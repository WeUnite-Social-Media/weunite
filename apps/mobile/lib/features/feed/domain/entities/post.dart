import 'package:equatable/equatable.dart';

import '../post_media.dart';

/// What a post's [Post.mediaUrl] holds, as the API stored it at upload time.
enum PostMediaType { image, video }

class Post extends Equatable {
  const Post({
    required this.id,
    required this.content,
    required this.authorName,
    required this.authorUsername,
    required this.createdAt,
    this.authorId,
    this.authorAvatar,
    this.mediaUrl,
    this.mediaType,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.likedByViewer = false,
  });

  final int id;
  final String? content;
  final String authorName;
  final String authorUsername;

  /// Author's user id, used to open their profile. Null when unknown.
  final int? authorId;
  final String? authorAvatar;
  final String? mediaUrl;

  /// The API's `mediaType`; null for text-only posts and for answers from an
  /// API that doesn't send it yet.
  final PostMediaType? mediaType;
  final DateTime createdAt;
  final int likesCount;
  final int commentsCount;
  final bool likedByViewer;

  /// Whether [mediaUrl] is a video rather than an image. The API's
  /// [mediaType] decides; without it, the URL does (see [isVideoUrl]).
  bool get hasVideo {
    if (mediaUrl == null) {
      return false;
    }
    return switch (mediaType) {
      PostMediaType.video => true,
      PostMediaType.image => false,
      null => isVideoUrl(mediaUrl!),
    };
  }

  Post copyWith({
    String? content,
    String? mediaUrl,
    PostMediaType? mediaType,
    int? likesCount,
    int? commentsCount,
    bool? likedByViewer,
  }) {
    return Post(
      id: id,
      content: content ?? this.content,
      authorName: authorName,
      authorUsername: authorUsername,
      createdAt: createdAt,
      authorId: authorId,
      authorAvatar: authorAvatar,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      likedByViewer: likedByViewer ?? this.likedByViewer,
    );
  }

  @override
  List<Object?> get props => [
        id,
        content,
        authorName,
        authorUsername,
        authorId,
        authorAvatar,
        mediaUrl,
        mediaType,
        createdAt,
        likesCount,
        commentsCount,
        likedByViewer,
      ];
}
