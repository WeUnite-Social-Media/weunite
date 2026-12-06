import 'package:equatable/equatable.dart';

/// A user who liked a comment, as listed by the likes sheet.
class CommentLiker extends Equatable {
  const CommentLiker({
    required this.id,
    required this.name,
    required this.username,
    this.avatar,
  });

  final int id;
  final String name;
  final String username;
  final String? avatar;

  @override
  List<Object?> get props => [id, name, username, avatar];
}
