import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/async_state_view.dart';
import '../../../search/presentation/widgets/home_search_bar.dart';
import '../../domain/entities/post.dart';
import '../cubit/feed_cubit.dart';
import '../navigation/open_post_detail.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/create_post_sheet.dart';
import '../widgets/post_card.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    if (!context.read<FeedCubit>().state.hasLoaded) {
      context.read<FeedCubit>().loadTimeline();
    }
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.extentAfter < 320) {
      context.read<FeedCubit>().loadNextPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<FeedCubit, FeedState>(
          listenWhen: (previous, current) =>
              previous.actionErrorMessage != current.actionErrorMessage &&
              current.actionErrorMessage != null,
          listener: (context, state) {
            final message = state.actionErrorMessage;
            if (message == null) {
              return;
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(message)),
            );
            context.read<FeedCubit>().dismissActionError();
          },
        ),
        // A page that doesn't fill the viewport can't be scrolled, so
        // `_onScroll` would never ask for the next one: once the new posts
        // are laid out, check again (extentAfter is 0 when nothing scrolls).
        // Stops by itself when `hasMore` turns false or a load fails.
        BlocListener<FeedCubit, FeedState>(
          listenWhen: (previous, current) =>
              previous.posts.length != current.posts.length,
          listener: (context, state) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _onScroll();
              }
            });
          },
        ),
      ],
      child: Scaffold(
        body: Column(
          children: [
            const HomeSearchBar(),
            Expanded(
              child: BlocBuilder<FeedCubit, FeedState>(
                buildWhen: _shouldRebuildFeedList,
                builder: (context, state) {
                  return AsyncStateView(
                    isLoading: state.isLoading,
                    errorMessage: state.loadErrorMessage,
                    onRetry: context.read<FeedCubit>().loadTimeline,
                    child: RefreshIndicator(
                      onRefresh: context.read<FeedCubit>().loadTimeline,
                      child: ListView.separated(
                        controller: _scrollController,
                        // Needed for pull-to-refresh when the posts don't fill the
                        // screen: with an explicit controller the list isn't primary
                        // and would not scroll (so never overscroll) otherwise.
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount:
                            state.posts.length + (state.isLoadingMore ? 1 : 0),
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          if (index >= state.posts.length) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          final postId = state.posts[index].id;
                          return _FeedPostItem(
                            key: ValueKey('feed_post_$postId'),
                            postId: postId,
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => showCreatePostSheet(context),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}

bool _shouldRebuildFeedList(FeedState previous, FeedState current) {
  if (previous.isLoading != current.isLoading ||
      previous.loadErrorMessage != current.loadErrorMessage ||
      previous.isLoadingMore != current.isLoadingMore) {
    return true;
  }
  return !_hasSamePostOrder(previous.posts, current.posts);
}

bool _hasSamePostOrder(List<Post> previous, List<Post> current) {
  if (identical(previous, current)) {
    return true;
  }
  if (previous.length != current.length) {
    return false;
  }
  for (var i = 0; i < previous.length; i++) {
    if (previous[i].id != current[i].id) {
      return false;
    }
  }
  return true;
}

class _FeedPostItem extends StatelessWidget {
  const _FeedPostItem({
    required this.postId,
    super.key,
  });

  final int postId;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<FeedCubit, FeedState, Post?>(
      selector: (state) => _findPostById(state.posts, postId),
      builder: (context, post) {
        if (post == null) {
          return const SizedBox.shrink();
        }
        return PostCard(
          key: ValueKey(post.id),
          post: post,
          onLike: () => context.read<FeedCubit>().toggleLike(
                postId: post.id,
              ),
          onComments: () => showCommentsSheet(context, postId: post.id),
          onOpen: () => openPostDetail(context, post.id),
        );
      },
    );
  }
}

Post? _findPostById(List<Post> posts, int postId) {
  for (final post in posts) {
    if (post.id == postId) {
      return post;
    }
  }
  return null;
}
