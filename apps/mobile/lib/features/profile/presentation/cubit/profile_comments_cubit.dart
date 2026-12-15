import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../../feed/domain/entities/comment.dart';
import '../../../feed/domain/repositories/feed_repository.dart';
import '../../../feed/feed_constants.dart';

part 'profile_comments_state.dart';

/// Comments written by one user, shown on the "Comentarios" tab of a profile.
/// Without [userId] it lists the signed-in user's own comments. Route/tab
/// scoped: created when the tab is first shown, so it always starts fresh.
class ProfileCommentsCubit extends Cubit<ProfileCommentsState> {
  ProfileCommentsCubit(this._repository, {this.userId})
      : super(const ProfileCommentsState());

  final FeedRepository _repository;

  /// Bumped by every first-page load, so a next page that answers after a
  /// refresh is dropped instead of appended to the fresh first page.
  int _generation = 0;

  /// Author whose comments are listed; `null` means the signed-in user.
  final int? userId;

  Future<List<Comment>> _fetch(int page) {
    final id = userId;
    return id == null
        ? _repository.getMyComments(page: page)
        : _repository.getUserComments(userId: id, page: page);
  }

  Future<void> load() async {
    final generation = ++_generation;
    emit(
      state.copyWith(
        isLoading: true,
        page: 0,
        isLoadingMore: false,
        loadErrorMessage: () => null,
      ),
    );
    try {
      final comments = await _fetch(0);
      if (isClosed || generation != _generation) {
        return;
      }
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          comments: comments,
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
          loadErrorMessage: () => error.message,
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
      final comments = await _fetch(nextPage);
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

  void dismissActionError() {
    if (state.actionErrorMessage == null) {
      return;
    }
    emit(state.copyWith(actionErrorMessage: () => null));
  }
}
