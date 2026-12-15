import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/comment.dart';
import '../../domain/repositories/feed_repository.dart';
import '../../feed_constants.dart';

part 'comments_state.dart';

class CommentsCubit extends Cubit<CommentsState> {
  CommentsCubit({
    required int postId,
    required FeedRepository repository,
  })  : _postId = postId,
        _repository = repository,
        super(const CommentsState());

  final int _postId;
  final FeedRepository _repository;

  Future<void> loadComments() async {
    final hadComments = state.comments.isNotEmpty;
    emit(
      state.copyWith(
        isLoading: !hadComments,
        page: 0,
        hasMore: true,
        loadErrorMessage: () => null,
        actionErrorMessage: () => null,
      ),
    );
    try {
      final comments = await _repository.getComments(
        postId: _postId,
        page: 0,
      );
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          comments: comments,
          page: 0,
          hasMore: comments.length >= kFeedPageSize,
        ),
      );
    } on AppException catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          loadErrorMessage: hadComments ? null : () => error.message,
          actionErrorMessage: hadComments ? () => error.message : null,
        ),
      );
    }
  }

  Future<void> loadNextPage() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) {
      return;
    }

    final nextPage = state.page + 1;
    emit(state.copyWith(isLoadingMore: true, actionErrorMessage: () => null));
    try {
      final comments = await _repository.getComments(
        postId: _postId,
        page: nextPage,
      );
      emit(
        state.copyWith(
          isLoadingMore: false,
          comments: [...state.comments, ...comments],
          page: nextPage,
          hasMore: comments.length >= kFeedPageSize,
        ),
      );
    } on AppException catch (error) {
      emit(
        state.copyWith(
          isLoadingMore: false,
          actionErrorMessage: () => error.message,
        ),
      );
    }
  }

  Future<void> createComment({required String content}) async {
    emit(state.copyWith(isSubmitting: true, actionErrorMessage: () => null));
    try {
      await _repository.createComment(postId: _postId, content: content);
      final comments = await _repository.getComments(
        postId: _postId,
        page: 0,
      );
      emit(
        state.copyWith(
          isSubmitting: false,
          comments: comments,
          page: 0,
          hasMore: comments.length >= kFeedPageSize,
          commentCreatedTick: state.commentCreatedTick + 1,
        ),
      );
    } on AppException catch (error) {
      emit(
        state.copyWith(
          isSubmitting: false,
          actionErrorMessage: () => error.message,
        ),
      );
    }
  }

  /// Optimistic like/unlike; reverted when the request fails.
  Future<void> toggleLike(int commentId) async {
    if (state.pendingLikes.contains(commentId)) {
      return;
    }
    final liked = state.comments
        .where((comment) => comment.id == commentId)
        .firstOrNull
        ?.likedByViewer;
    if (liked == null) {
      return;
    }
    emit(
      state.copyWith(
        comments: _withLike(state.comments, commentId, liked: !liked),
        pendingLikes: {...state.pendingLikes, commentId},
        actionErrorMessage: () => null,
      ),
    );
    try {
      await _repository.toggleCommentLike(commentId: commentId);
      final pendingLikes = {...state.pendingLikes}..remove(commentId);
      emit(state.copyWith(pendingLikes: pendingLikes));
    } on AppException catch (error) {
      // Undo only the like, on the comment as it is now: an edit saved or a
      // reload that landed while the request was in flight must stay.
      emit(
        state.copyWith(
          comments: _withLike(state.comments, commentId, liked: liked),
          pendingLikes: {...state.pendingLikes}..remove(commentId),
          actionErrorMessage: () => error.message,
        ),
      );
    }
  }

  /// Sets the viewer's like on [commentId], moving the counter by one. A
  /// comment already in that state (e.g. fresh from a reload) is left alone.
  List<Comment> _withLike(
    List<Comment> comments,
    int commentId, {
    required bool liked,
  }) {
    return [
      for (final comment in comments)
        if (comment.id != commentId || comment.likedByViewer == liked)
          comment
        else
          comment.copyWith(
            likedByViewer: liked,
            likesCount: liked
                ? comment.likesCount + 1
                : (comment.likesCount > 0 ? comment.likesCount - 1 : 0),
          ),
    ];
  }

  /// Author-only edit. Returns whether it succeeded, so the dialog can stay
  /// open on failure.
  Future<bool> editComment(int commentId, String content) async {
    emit(state.copyWith(isSubmitting: true, actionErrorMessage: () => null));
    try {
      await _repository.updateComment(commentId: commentId, content: content);
      emit(
        state.copyWith(
          isSubmitting: false,
          comments: [
            for (final comment in state.comments)
              if (comment.id == commentId)
                comment.copyWith(content: content)
              else
                comment,
          ],
        ),
      );
      return true;
    } on AppException catch (error) {
      emit(
        state.copyWith(
          isSubmitting: false,
          actionErrorMessage: () => error.message,
        ),
      );
      return false;
    }
  }

  /// Author-only delete. Bumps [CommentsState.commentDeletedTick] so the post
  /// counters elsewhere are decremented through `PostEvents`.
  Future<void> deleteComment(int commentId) async {
    emit(state.copyWith(actionErrorMessage: () => null));
    try {
      await _repository.deleteComment(commentId: commentId);
      emit(
        state.copyWith(
          comments: [
            for (final comment in state.comments)
              if (comment.id != commentId) comment,
          ],
          commentDeletedTick: state.commentDeletedTick + 1,
        ),
      );
    } on AppException catch (error) {
      emit(state.copyWith(actionErrorMessage: () => error.message));
    }
  }

  void dismissActionError() {
    if (state.actionErrorMessage == null) {
      return;
    }
    emit(state.copyWith(actionErrorMessage: () => null));
  }
}
