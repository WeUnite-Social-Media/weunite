import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/opportunity_subscriber.dart';
import '../../domain/repositories/opportunity_repository.dart';

part 'opportunity_subscribers_state.dart';

/// Athletes who applied to one opportunity, for the company that owns it
/// (the web's `OpportunitySubscribers`). Pages of [kOpportunitiesPageSize],
/// the next one on demand.
class OpportunitySubscribersCubit extends Cubit<OpportunitySubscribersState> {
  OpportunitySubscribersCubit(
    this._repository, {
    required this.opportunityId,
  }) : super(const OpportunitySubscribersState());

  final OpportunityRepository _repository;
  final int opportunityId;

  Future<void> load() async {
    emit(
      state.copyWith(
        isLoading: true,
        loadErrorMessage: () => null,
        actionErrorMessage: () => null,
      ),
    );
    try {
      final subscribers = await _repository.getSubscribers(
        opportunityId: opportunityId,
      );
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          subscribers: subscribers,
          nextPage: 1,
          hasMore: subscribers.length >= kOpportunitiesPageSize,
          isLoadingMore: false,
        ),
      );
    } on AppException catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          loadErrorMessage: () => error.message,
        ),
      );
    }
  }

  Future<void> loadMore() async {
    if (!state.hasLoaded ||
        !state.hasMore ||
        state.isLoading ||
        state.isLoadingMore) {
      return;
    }
    emit(state.copyWith(isLoadingMore: true, actionErrorMessage: () => null));
    try {
      final page = await _repository.getSubscribers(
        opportunityId: opportunityId,
        page: state.nextPage,
      );
      final knownIds = state.subscribers.map((item) => item.id).toSet();
      final fresh = page.where((item) => !knownIds.contains(item.id)).toList();
      emit(
        state.copyWith(
          isLoadingMore: false,
          subscribers: [...state.subscribers, ...fresh],
          nextPage: state.nextPage + 1,
          hasMore: page.length >= kOpportunitiesPageSize,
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
    if (state.actionErrorMessage == null) {
      return;
    }
    emit(state.copyWith(actionErrorMessage: () => null));
  }
}
