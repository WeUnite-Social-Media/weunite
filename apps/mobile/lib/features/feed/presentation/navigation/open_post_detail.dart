import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Opens `/posts/:postId` from any post list. [commentId] highlights that
/// comment when it is on the first page (used by notifications).
void openPostDetail(BuildContext context, int postId, {int? commentId}) {
  context.push(postDetailLocation(postId, commentId: commentId));
}

String postDetailLocation(int postId, {int? commentId}) {
  return commentId == null
      ? '/posts/$postId'
      : '/posts/$postId?commentId=$commentId';
}
