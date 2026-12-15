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

  /// Bumped by every first-page load, so a next page that answers after a
  /// refresh is dropped instead of appended to the fresh first page.
  int _generation = 0;

  Future<void> loadComments() async {
    final generation = ++_generation;
    final hadComments = state.comments.isNotEmpty;
    emit(
      state.copyWith(
        isLoading: !hadComments,
        page: 0,
        isLoadingMore: false,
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
      if (isClosed || generation != _generation) {
        return;
      }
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
      if (isClosed || generation != _generation) {
        return;
      }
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
    final generation = _generation;
    emit(state.copyWith(isLoadingMore: true, actionErrorMessage: () => null));
    try {
      final comments = await _repository.getComments(
        postId: _postId,
        page: nextPage,
      );
      if (isClosed || generation != _generation) {
        return;
      }
      emit(
        state.copyWith(
          isLoadingMore: false,
          comments: [...state.comments, ...comments],
          page: nextPage,
          hasMore: comments.length >= kFeedPageSize,
        ),
      );
    } on AppException catch (error) {
      if (isClosed || generation != _generation) {
        return;
      }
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
    final previous = state.comments;
    if (!previous.any((comment) => comment.id == commentId)) {
      return;
    }
    emit(
      state.copyWith(
        comments: [
          for (final comment in previous)
            if (comment.id == commentId)
              comment.copyWith(
                likedByViewer: !comment.likedByViewer,
                likesCount: comment.likedByViewer
                    ? (comment.likesCount > 0 ? comment.likesCount - 1 : 0)
                    : comment.likesCount + 1,
              )
            else
              comment,
        ],
        pendingLikes: {...state.pendingLikes, commentId},
        actionErrorMessage: () => null,
      ),
    );
    try {
      await _repository.toggleCommentLike(commentId: commentId);
      final pendingLikes = {...state.pendingLikes}..remove(commentId);
      emit(state.copyWith(pendingLikes: pendingLikes));
    } on AppException catch (error) {
      emit(
        state.copyWith(
          comments: [
            for (final comment in state.comments)
              if (comment.id == commentId)
                previous.firstWhere((c) => c.id == commentId)
              else
                comment,
          ],
          pendingLikes: {...state.pendingLikes}..remove(commentId),
          actionErrorMessage: () => error.message,
        ),
      );
    }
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
