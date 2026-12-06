import 'package:equatable/equatable.dart';

class Comment extends Equatable {
  const Comment({
    required this.id,
    required this.content,
    required this.authorName,
    required this.authorUsername,
    required this.createdAt,
    this.authorId,
    this.authorAvatar,
    this.postId,
    this.likesCount = 0,
    this.likedByViewer = false,
  });

  final int id;
  final String? content;
  final String authorName;
  final String authorUsername;

  /// Author's user id, used to open their profile. Null when unknown.
  final int? authorId;
  final String? authorAvatar;
  final DateTime createdAt;

  /// Post the comment belongs to; only the user-comments listing carries it.
  final int? postId;
  final int likesCount;
  final bool likedByViewer;

  Comment copyWith({
    String? content,
    int? likesCount,
    bool? likedByViewer,
  }) {
    return Comment(
      id: id,
      content: content ?? this.content,
      authorName: authorName,
      authorUsername: authorUsername,
      createdAt: createdAt,
      authorId: authorId,
      authorAvatar: authorAvatar,
      postId: postId,
      likesCount: likesCount ?? this.likesCount,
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
        createdAt,
        postId,
        likesCount,
        likedByViewer,
      ];
}
