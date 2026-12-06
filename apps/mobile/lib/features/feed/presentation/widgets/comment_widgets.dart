import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/images/optimized_image.dart';
import '../../../profile/presentation/navigation/open_user_profile.dart';
import '../../domain/entities/comment.dart';
import '../../domain/post_events.dart';
import '../cubit/comments_cubit.dart';

/// How close to the end of a comments list (in logical pixels) the next page
/// is requested, same threshold as the feed.
const kCommentsLoadMoreExtent = 320.0;

const _kCommentAvatarRadius = 18.0;

final _commentDateFormat = DateFormat('dd/MM HH:mm');

/// Reacts to [CommentsCubit] side effects shared by every comments UI (the
/// bottom sheet and the post detail screen): announces each created comment
/// on [PostEvents] so every list holding the post bumps its counter, and
/// shows action errors in a `SnackBar`.
class CommentsEffects extends StatefulWidget {
  const CommentsEffects({
    required this.postId,
    required this.child,
    super.key,
  });

  final int postId;
  final Widget child;

  @override
  State<CommentsEffects> createState() => _CommentsEffectsState();
}

class _CommentsEffectsState extends State<CommentsEffects> {
  late int _lastHandledCommentCreatedTick;

  @override
  void initState() {
    super.initState();
    _lastHandledCommentCreatedTick =
        context.read<CommentsCubit>().state.commentCreatedTick;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CommentsCubit, CommentsState>(
      listener: (context, state) {
        if (state.commentCreatedTick != _lastHandledCommentCreatedTick) {
          _lastHandledCommentCreatedTick = state.commentCreatedTick;
          context.read<PostEvents>().commentAdded(widget.postId);
        }
        if (state.actionErrorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.actionErrorMessage!)),
          );
          context.read<CommentsCubit>().dismissActionError();
        }
      },
      child: widget.child,
    );
  }
}

/// Text field + send button that creates a comment through [CommentsCubit].
class CommentComposer extends StatefulWidget {
  const CommentComposer({super.key});

  @override
  State<CommentComposer> createState() => _CommentComposerState();
}

class _CommentComposerState extends State<CommentComposer> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(BuildContext context) {
    final content = _controller.text.trim();
    if (content.isEmpty) {
      return;
    }

    context.read<CommentsCubit>().createComment(content: content);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting =
        context.select((CommentsCubit c) => c.state.isSubmitting);
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Escreva um comentario...',
            ),
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _submit(context),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          onPressed: isSubmitting ? null : () => _submit(context),
          icon: isSubmitting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send),
        ),
      ],
    );
  }
}

/// One comment row. [highlighted] tints it (the comment a notification
/// pointed at); [closeCurrentRoute] dismisses the hosting bottom sheet before
/// opening the author's profile.
class CommentTile extends StatelessWidget {
  const CommentTile({
    required this.comment,
    this.highlighted = false,
    this.closeCurrentRoute = false,
    super.key,
  });

  final Comment comment;
  final bool highlighted;
  final bool closeCurrentRoute;

  void _openAuthor(BuildContext context) {
    openUserProfile(
      context,
      comment.authorId,
      closeCurrentRoute: closeCurrentRoute,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canOpenAuthor = comment.authorId != null;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: canOpenAuthor ? () => _openAuthor(context) : null,
          child: CircleAvatar(
            radius: _kCommentAvatarRadius,
            backgroundImage: comment.authorAvatar == null
                ? null
                : resizedNetworkImage(
                    context,
                    comment.authorAvatar!,
                    logicalWidth: _kCommentAvatarRadius * 2,
                  ),
            child: comment.authorAvatar == null
                ? Text(_initials(comment.authorName))
                : null,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: canOpenAuthor ? () => _openAuthor(context) : null,
                      child: Text(
                        comment.authorName,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
                  Text(
                    _commentDateFormat.format(comment.createdAt),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
              if (comment.authorUsername.isNotEmpty)
                Text(
                  '@${comment.authorUsername}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              const SizedBox(height: 4),
              if (comment.content != null) Text(comment.content!),
            ],
          ),
        ),
      ],
    );
    if (!highlighted) {
      return row;
    }
    return DecoratedBox(
      key: const ValueKey('highlighted-comment'),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(padding: const EdgeInsets.all(8), child: row),
    );
  }

  String _initials(String value) {
    final words = value.trim().split(RegExp(r'\s+'));
    return words.take(2).map((word) => word[0].toUpperCase()).join();
  }
}
