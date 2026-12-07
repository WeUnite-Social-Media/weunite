import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubit/comments_cubit.dart';
import '../cubit/post_detail_cubit.dart';
import '../../domain/post_events.dart';
import '../../domain/repositories/feed_repository.dart';
import '../widgets/comment_widgets.dart';
import '../widgets/post_card.dart';
import '../widgets/post_video.dart';

/// `/posts/:postId`: one post with its comments below. Likes and new comments
/// are published on [PostEvents], so the feed and profile lists are already
/// up to date when the user goes back.
///
/// [highlightCommentId] tints that comment when it is on the first page of
/// comments (a notification deep link will pass it).
class PostDetailScreen extends StatelessWidget {
  const PostDetailScreen({
    required this.postId,
    this.highlightCommentId,
    this.videoControllerFactory,
    super.key,
  });

  final int postId;
  final int? highlightCommentId;

  /// Player factory for video posts; tests inject a fake.
  final VideoControllerFactory? videoControllerFactory;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<FeedRepository>();
    final events = context.read<PostEvents>();
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => PostDetailCubit(
            postId: postId,
            repository: repository,
            events: events,
          )..load(),
        ),
        BlocProvider(
          create: (_) => CommentsCubit(postId: postId, repository: repository)
            ..loadComments(),
        ),
      ],
      child: CommentsEffects(
        postId: postId,
        child: _PostDetailView(
          postId: postId,
          highlightCommentId: highlightCommentId,
          videoControllerFactory: videoControllerFactory,
        ),
      ),
    );
  }
}

class _PostDetailView extends StatelessWidget {
  const _PostDetailView({
    required this.postId,
    required this.highlightCommentId,
    required this.videoControllerFactory,
  });

  final int postId;
  final int? highlightCommentId;
  final VideoControllerFactory? videoControllerFactory;

  Future<void> _refresh(BuildContext context) {
    return Future.wait([
      context.read<PostDetailCubit>().load(),
      context.read<CommentsCubit>().loadComments(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<PostDetailCubit, PostDetailState>(
      // Deleted (from this screen's menu or elsewhere): nothing left to show.
      listenWhen: (previous, current) =>
          !previous.isDeleted && current.isDeleted,
      listener: (context, state) {
        final router = GoRouter.of(context);
        if (router.canPop()) {
          router.pop();
        } else {
          router.go('/feed');
        }
      },
      child: _content(),
    );
  }

  Widget _content() {
    return BlocConsumer<PostDetailCubit, PostDetailState>(
      listenWhen: (previous, current) =>
          current.actionErrorMessage != null &&
          previous.actionErrorMessage != current.actionErrorMessage,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(state.actionErrorMessage!)),
        );
        context.read<PostDetailCubit>().dismissActionError();
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Publicacao')),
          body: _body(context, state),
        );
      },
    );
  }

  Widget _body(BuildContext context, PostDetailState state) {
    final post = state.post;
    if (post == null) {
      if (state.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (state.notFound) {
        return const _Message(
          icon: Icons.search_off,
          text: 'Esta publicacao nao existe mais ou foi removida.',
        );
      }
      return _Message(
        icon: Icons.error_outline,
        text:
            state.loadErrorMessage ?? 'Nao foi possivel carregar a publicacao.',
        onRetry: () => context.read<PostDetailCubit>().load(),
      );
    }

    return Column(
      children: [
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.extentAfter < kCommentsLoadMoreExtent) {
                context.read<CommentsCubit>().loadNextPage();
              }
              return false;
            },
            child: RefreshIndicator(
              onRefresh: () => _refresh(context),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  PostCard(
                    post: post,
                    videoControllerFactory: videoControllerFactory,
                    onLike: () => context.read<PostDetailCubit>().toggleLike(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Comentarios',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  _CommentsSection(highlightCommentId: highlightCommentId),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.of(context).viewInsets.bottom + 8,
            ),
            child: const CommentComposer(),
          ),
        ),
      ],
    );
  }
}

class _CommentsSection extends StatelessWidget {
  const _CommentsSection({required this.highlightCommentId});

  final int? highlightCommentId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<CommentsCubit>().state;
    if (state.loadErrorMessage != null) {
      return Column(
        children: [
          Text(state.loadErrorMessage!),
          TextButton(
            onPressed: () => context.read<CommentsCubit>().loadComments(),
            child: const Text('Tentar novamente'),
          ),
        ],
      );
    }
    if (state.isLoading && state.comments.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.comments.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: Text('Ainda sem comentarios.')),
      );
    }
    return Column(
      children: [
        for (final comment in state.comments) ...[
          CommentTile(
            comment: comment,
            highlighted: comment.id == highlightCommentId,
          ),
          const Divider(height: 24),
        ],
        if (state.isLoadingMore)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: Theme.of(context).disabledColor),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Tentar novamente'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
