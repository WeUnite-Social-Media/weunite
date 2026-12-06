import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/post_events.dart';
import '../../domain/repositories/feed_repository.dart';
import '../cubit/comments_cubit.dart';
import 'comment_widgets.dart';

/// Opens [CommentsSheet] for [postId] from any screen inside the session
/// (feed, profile). New comments are announced through [PostEvents], so every
/// list holding the post updates its counter.
Future<void> showCommentsSheet(BuildContext context, {required int postId}) {
  final repository = context.read<FeedRepository>();
  final events = context.read<PostEvents>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => RepositoryProvider.value(
      value: events,
      child: BlocProvider(
        create: (_) => CommentsCubit(postId: postId, repository: repository)
          ..loadComments(),
        child: CommentsSheet(postId: postId),
      ),
    ),
  );
}

class CommentsSheet extends StatelessWidget {
  const CommentsSheet({
    required this.postId,
    super.key,
  });

  final int postId;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.44,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return CommentsEffects(
          postId: postId,
          child: BlocBuilder<CommentsCubit, CommentsState>(
            builder: (context, state) {
              final comments = state.comments;

              return Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 12,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Theme.of(context).dividerColor,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Comentarios',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: state.loadErrorMessage != null
                          ? Center(child: Text(state.loadErrorMessage!))
                          : state.isLoading && comments.isEmpty
                              ? const Center(
                                  child: CircularProgressIndicator(),
                                )
                              : comments.isEmpty
                                  ? const Center(
                                      child: Text('Ainda sem comentarios.'),
                                    )
                                  : NotificationListener<ScrollNotification>(
                                      onNotification: (notification) {
                                        if (notification.metrics.extentAfter <
                                            kCommentsLoadMoreExtent) {
                                          context
                                              .read<CommentsCubit>()
                                              .loadNextPage();
                                        }
                                        return false;
                                      },
                                      child: ListView.separated(
                                        controller: scrollController,
                                        itemCount: comments.length +
                                            (state.isLoadingMore ? 1 : 0),
                                        separatorBuilder: (_, __) =>
                                            const Divider(height: 24),
                                        itemBuilder: (context, index) {
                                          if (index >= comments.length) {
                                            return const Padding(
                                              padding: EdgeInsets.symmetric(
                                                vertical: 8,
                                              ),
                                              child: Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              ),
                                            );
                                          }
                                          return CommentTile(
                                            comment: comments[index],
                                            closeCurrentRoute: true,
                                          );
                                        },
                                      ),
                                    ),
                    ),
                    const SizedBox(height: 12),
                    const CommentComposer(),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
