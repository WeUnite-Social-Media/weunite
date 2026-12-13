import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/images/optimized_image.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../profile/presentation/navigation/open_user_profile.dart';
import '../../../reporting/domain/entities/report_entity_type.dart';
import '../../../reporting/presentation/widgets/report_sheet.dart';
import '../../domain/entities/comment.dart';
import '../../domain/post_events.dart';
import '../cubit/comments_cubit.dart';
import 'comment_edit_dialog.dart';
import 'comment_likes_sheet.dart';

/// How close to the end of a comments list (in logical pixels) the next page
/// is requested, same threshold as the feed.
const kCommentsLoadMoreExtent = 320.0;

const _kCommentAvatarRadius = 18.0;

final _commentDateFormat = DateFormat('dd/MM HH:mm');

/// Reacts to [CommentsCubit] side effects shared by every comments UI (the
/// bottom sheet and the post detail screen): announces each created or
/// deleted comment on [PostEvents] so every list holding the post updates its
/// counter, and shows action errors in a `SnackBar`.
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
  late int _lastHandledCommentDeletedTick;

  @override
  void initState() {
    super.initState();
    final state = context.read<CommentsCubit>().state;
    _lastHandledCommentCreatedTick = state.commentCreatedTick;
    _lastHandledCommentDeletedTick = state.commentDeletedTick;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CommentsCubit, CommentsState>(
      listener: (context, state) {
        if (state.commentCreatedTick != _lastHandledCommentCreatedTick) {
          _lastHandledCommentCreatedTick = state.commentCreatedTick;
          context.read<PostEvents>().commentAdded(widget.postId);
        }
        if (state.commentDeletedTick != _lastHandledCommentDeletedTick) {
          _lastHandledCommentDeletedTick = state.commentDeletedTick;
          context.read<PostEvents>().commentRemoved(widget.postId);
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
          tooltip: 'Enviar comentario',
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
///
/// The like button, likes list and the author/non-author menu (edit, delete /
/// report) talk to the [CommentsCubit] in scope, so both the bottom sheet and
/// the post detail screen get them.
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

  Future<void> _onMenuAction(
    BuildContext context,
    _CommentMenuAction action,
  ) async {
    final cubit = context.read<CommentsCubit>();
    switch (action) {
      case _CommentMenuAction.edit:
        await showCommentEditDialog(
          context,
          initialText: comment.content ?? '',
          onSave: (text) => cubit.editComment(comment.id, text),
        );
      case _CommentMenuAction.delete:
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Excluir comentario?'),
            content: const Text('Esta acao nao pode ser desfeita.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Excluir'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await cubit.deleteComment(comment.id);
        }
      case _CommentMenuAction.report:
        if (!context.mounted) {
          return;
        }
        await showReportSheet(
          context,
          type: ReportEntityType.comment,
          entityId: comment.id,
          entityTitle: _reportTitle(comment.content),
        );
    }
  }

  String? _reportTitle(String? content) {
    if (content == null || content.isEmpty) {
      return null;
    }
    return content.length <= 50 ? content : '${content.substring(0, 50)}...';
  }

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
    // Display-only (which menu entries to show); the API re-checks ownership.
    final viewerId = context.select((AuthCubit c) => c.state.user?.id);
    final isAuthor = comment.authorId != null && comment.authorId == viewerId;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Same destination as the name next to it, which is what screen
        // readers get (as a link), so the photo is left out of semantics.
        ExcludeSemantics(
          child: GestureDetector(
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
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      link: canOpenAuthor,
                      child: GestureDetector(
                        onTap:
                            canOpenAuthor ? () => _openAuthor(context) : null,
                        child: Text(
                          comment.authorName,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    _commentDateFormat.format(comment.createdAt),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  PopupMenuButton<_CommentMenuAction>(
                    key: ValueKey('comment-menu-${comment.id}'),
                    tooltip: 'Mais opcoes',
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    icon: const Icon(Icons.more_vert),
                    onSelected: (action) => _onMenuAction(context, action),
                    itemBuilder: (context) => [
                      if (isAuthor) ...const [
                        PopupMenuItem(
                          value: _CommentMenuAction.edit,
                          child: Text('Editar'),
                        ),
                        PopupMenuItem(
                          value: _CommentMenuAction.delete,
                          child: Text('Excluir'),
                        ),
                      ] else
                        const PopupMenuItem(
                          value: _CommentMenuAction.report,
                          child: Text('Denunciar'),
                        ),
                    ],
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
              _CommentLikeRow(comment: comment),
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

enum _CommentMenuAction { edit, delete, report }

/// Heart (toggles the like) and counter (opens who liked it).
class _CommentLikeRow extends StatelessWidget {
  const _CommentLikeRow({required this.comment});

  final Comment comment;

  @override
  Widget build(BuildContext context) {
    final liked = comment.likedByViewer;
    return Row(
      children: [
        // 48dp targets (Material's minimum) around the same 18dp icon, and
        // one semantics node that says what it is and whether it is on.
        MergeSemantics(
          child: Semantics(
            button: true,
            toggled: liked,
            label: 'Curtir comentario',
            child: InkResponse(
              key: ValueKey('comment-like-${comment.id}'),
              onTap: () => context.read<CommentsCubit>().toggleLike(comment.id),
              radius: 18,
              child: ConstrainedBox(
                constraints: _kMinTapTarget,
                child: Center(
                  child: Icon(
                    liked ? Icons.favorite : Icons.favorite_border,
                    size: 18,
                    color: liked ? Theme.of(context).colorScheme.error : null,
                  ),
                ),
              ),
            ),
          ),
        ),
        MergeSemantics(
          child: Semantics(
            button: comment.likesCount > 0,
            label: comment.likesCount == 1
                ? '1 curtida'
                : '${comment.likesCount} curtidas',
            excludeSemantics: true,
            hint: comment.likesCount > 0 ? 'Ver quem curtiu' : null,
            child: InkWell(
              key: ValueKey('comment-likes-count-${comment.id}'),
              onTap: comment.likesCount > 0
                  ? () => showCommentLikesSheet(context, commentId: comment.id)
                  : null,
              child: ConstrainedBox(
                constraints: _kMinTapTarget,
                child: Center(
                  child: Text(
                    '${comment.likesCount}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

const _kMinTapTarget = BoxConstraints(minWidth: 48, minHeight: 48);
