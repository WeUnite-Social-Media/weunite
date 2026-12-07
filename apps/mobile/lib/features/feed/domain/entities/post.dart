import 'package:equatable/equatable.dart';

import '../post_media.dart';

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
  final DateTime createdAt;
  final int likesCount;
  final int commentsCount;
  final bool likedByViewer;

  /// Whether [mediaUrl] is a video rather than an image (see [isVideoUrl]).
  bool get hasVideo => mediaUrl != null && isVideoUrl(mediaUrl!);

  Post copyWith({
    String? content,
    String? mediaUrl,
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
        createdAt,
        likesCount,
        commentsCount,
        likedByViewer,
      ];
}
