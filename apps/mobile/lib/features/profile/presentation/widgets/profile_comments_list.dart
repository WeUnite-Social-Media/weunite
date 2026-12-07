import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../feed/domain/entities/comment.dart';
import '../../../feed/domain/repositories/feed_repository.dart';
import '../../../feed/presentation/navigation/open_post_detail.dart';
import '../cubit/profile_comments_cubit.dart';

final _dateFormat = DateFormat('dd/MM/yyyy HH:mm');

/// The "Comentarios" tab: comments written by [userId] (the signed-in user
/// when null), rendered inline so it fits a profile page's `ListView`.
/// Tapping one opens its post with that comment highlighted.
///
/// Owns its [ProfileCommentsCubit], so it loads when the tab is shown and
/// reloads whenever [refreshTick] changes (pull-to-refresh, tab re-selection).
class ProfileCommentsList extends StatelessWidget {
  const ProfileCommentsList({
    required this.emptyMessage,
    this.userId,
    this.refreshTick = 0,
    super.key,
  });

  final int? userId;
  final String emptyMessage;
  final int refreshTick;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      // A new key restarts the cubit, which reloads from the first page.
      key: ValueKey('$userId-$refreshTick'),
      create: (context) =>
          ProfileCommentsCubit(context.read<FeedRepository>(), userId: userId)
            ..load(),
      child: _ProfileCommentsView(emptyMessage: emptyMessage),
    );
  }
}

class _ProfileCommentsView extends StatelessWidget {
  const _ProfileCommentsView({required this.emptyMessage});

  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileCommentsCubit, ProfileCommentsState>(
      listenWhen: (_, current) => current.actionErrorMessage != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(state.actionErrorMessage!)),
        );
        context.read<ProfileCommentsCubit>().dismissActionError();
      },
      builder: (context, state) {
        if (state.isLoading || !state.hasLoaded) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (state.loadErrorMessage != null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
            child: Column(
              children: [
                Text(state.loadErrorMessage!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: context.read<ProfileCommentsCubit>().load,
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          );
        }
        if (state.comments.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
            child: Center(child: Text(emptyMessage)),
          );
        }
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final comment in state.comments)
                _ProfileCommentItem(comment: comment),
              if (state.isLoadingMore)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.hasMore)
                TextButton(
                  onPressed: context.read<ProfileCommentsCubit>().loadNextPage,
                  child: const Text('Ver mais'),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ProfileCommentItem extends StatelessWidget {
  const _ProfileCommentItem({required this.comment});

  final Comment comment;

  @override
  Widget build(BuildContext context) {
    final postId = comment.postId;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        key: ValueKey('profile-comment-${comment.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: postId == null
            ? null
            : () => openPostDetail(context, postId, commentId: comment.id),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (comment.content != null) Text(comment.content!),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.favorite_border, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    '${comment.likesCount}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const Spacer(),
                  Text(
                    _dateFormat.format(comment.createdAt),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
