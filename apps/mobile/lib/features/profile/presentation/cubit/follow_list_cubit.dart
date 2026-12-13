import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/follow_list_kind.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/profile_repository.dart';

part 'follow_list_state.dart';

/// What the API says (403) for a private account's lists; used when the
/// response carries no message.
const kPrivateAccountMessage = 'Esta conta e privada.';

/// Paginated followers / following of one user, loaded page by page as the
/// list is scrolled.
class FollowListCubit extends Cubit<FollowListState> {
  FollowListCubit({
    required ProfileRepository repository,
    required this.userId,
    required this.kind,
  })  : _repository = repository,
        super(const FollowListState());

  final ProfileRepository _repository;
  final int userId;
  final FollowListKind kind;

  Future<void> load() async {
    emit(
      state.copyWith(
        isLoading: state.users.isEmpty,
        loadErrorMessage: () => null,
        isPrivate: false,
        actionErrorMessage: () => null,
      ),
    );
    try {
      final users = await _repository.getFollowList(
        userId,
        kind: kind,
        page: 0,
      );
      emit(
        FollowListState(
          isLoading: false,
          hasLoaded: true,
          users: users,
          nextPage: 1,
          hasMore: users.length >= kFollowPageSize,
        ),
      );
    } on AppException catch (error) {
      if (error.statusCode == 403) {
        emit(
          FollowListState(
            isLoading: false,
            hasLoaded: true,
            isPrivate: true,
            loadErrorMessage:
                error.message.isEmpty ? kPrivateAccountMessage : error.message,
          ),
        );
        return;
      }
      final hadUsers = state.users.isNotEmpty;
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          loadErrorMessage: hadUsers ? null : () => error.message,
          actionErrorMessage: hadUsers ? () => error.message : null,
        ),
      );
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoading || state.isLoadingMore) {
      return;
    }
    emit(state.copyWith(isLoadingMore: true));
    try {
      final page = await _repository.getFollowList(
        userId,
        kind: kind,
        page: state.nextPage,
      );
      final known = state.users.map((user) => user.id).toSet();
      emit(
        state.copyWith(
          isLoadingMore: false,
          users: [
            ...state.users,
            ...page.where((user) => !known.contains(user.id)),
          ],
          nextPage: state.nextPage + 1,
          hasMore: page.length >= kFollowPageSize,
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

  void dismissActionError() {
    emit(state.copyWith(actionErrorMessage: () => null));
  }
}
