import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/post.dart';
import '../../domain/post_events.dart';
import '../../domain/repositories/feed_repository.dart';

part 'post_detail_state.dart';

/// Holds the single post of `/posts/:postId`. Likes go through [PostEvents]
/// like the feed's, so the feed and profile lists reflect them on return, and
/// likes/comments made elsewhere update this screen too.
class PostDetailCubit extends Cubit<PostDetailState> {
  PostDetailCubit({
    required int postId,
    required FeedRepository repository,
    PostEvents? events,
  })  : _postId = postId,
        _repository = repository,
        _events = events,
        super(const PostDetailState()) {
    _eventsSubscription = events?.stream.listen(_onPostEvent);
  }

  final int _postId;
  final FeedRepository _repository;
  final PostEvents? _events;
  StreamSubscription<PostEvent>? _eventsSubscription;

  void _onPostEvent(PostEvent event) {
    final post = state.post;
    if (post == null) {
      return;
    }
    switch (event) {
      case PostUpdated(post: final updated) when updated.id == _postId:
        emit(state.copyWith(post: updated));
      case PostCommentAdded(:final postId) when postId == _postId:
        emit(
          state.copyWith(
            post: post.copyWith(commentsCount: post.commentsCount + 1),
          ),
        );
      case PostCommentRemoved(:final postId) when postId == _postId:
        emit(
          state.copyWith(
            post: post.copyWith(
              commentsCount:
                  post.commentsCount > 0 ? post.commentsCount - 1 : 0,
            ),
          ),
        );
      case PostDeleted(:final postId) when postId == _postId:
        emit(state.copyWith(isDeleted: true));
      default:
    }
  }

  Future<void> load() async {
    emit(
      state.copyWith(
        isLoading: true,
        loadErrorMessage: () => null,
        notFound: false,
      ),
    );
    try {
      final post = await _repository.getPost(postId: _postId);
      emit(state.copyWith(isLoading: false, post: post));
    } on AppException catch (error) {
      if (error.statusCode == 404) {
        emit(state.copyWith(isLoading: false, notFound: true));
      } else {
        emit(
          state.copyWith(
            isLoading: false,
            loadErrorMessage: () => error.message,
          ),
        );
      }
    }
  }

  Future<void> toggleLike() async {
    final previous = state.post;
    if (previous == null || state.isLikePending) {
      return;
    }
    final nextLiked = !previous.likedByViewer;
    final nextLikes = previous.likesCount + (nextLiked ? 1 : -1);
    final optimistic = previous.copyWith(
      likedByViewer: nextLiked,
      likesCount: nextLikes < 0 ? 0 : nextLikes,
    );
    emit(
      state.copyWith(
        post: optimistic,
        isLikePending: true,
        actionErrorMessage: () => null,
      ),
    );
    _events?.postUpdated(optimistic);
    try {
      await _repository.toggleLike(postId: _postId);
      emit(state.copyWith(isLikePending: false));
    } on AppException catch (error) {
      emit(
        state.copyWith(
          post: previous,
          isLikePending: false,
          actionErrorMessage: () => error.message,
        ),
      );
      _events?.postUpdated(previous);
    }
  }

  void dismissActionError() {
    if (state.actionErrorMessage == null) {
      return;
    }
    emit(state.copyWith(actionErrorMessage: () => null));
  }

  @override
  Future<void> close() async {
    await _eventsSubscription?.cancel();
    return super.close();
  }
}
