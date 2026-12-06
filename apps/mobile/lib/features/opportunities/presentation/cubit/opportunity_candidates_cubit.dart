import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/opportunity_candidate.dart';
import '../../domain/repositories/opportunity_repository.dart';

part 'opportunity_candidates_state.dart';

const kOpportunityCandidatesPageSize = 20;

/// Paginated list of athletes subscribed to one opportunity
/// (`GET /subscriber/subscribers/{opportunityId}`), company owner only.
class OpportunityCandidatesCubit extends Cubit<OpportunityCandidatesState> {
  OpportunityCandidatesCubit({
    required OpportunityRepository repository,
    required this.opportunityId,
  })  : _repository = repository,
        super(const OpportunityCandidatesState());

  final OpportunityRepository _repository;
  final int opportunityId;

  Future<void> load() async {
    final hadCandidates = state.candidates.isNotEmpty;
    emit(
      state.copyWith(
        isLoading: !hadCandidates,
        loadErrorMessage: () => null,
        actionErrorMessage: () => null,
      ),
    );
    try {
      final candidates = await _repository.getOpportunitySubscribers(
        opportunityId: opportunityId,
        page: 0,
        size: kOpportunityCandidatesPageSize,
      );
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          candidates: candidates,
          page: 0,
          hasMore: candidates.length >= kOpportunityCandidatesPageSize,
        ),
      );
    } on AppException catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          loadErrorMessage: hadCandidates ? null : () => error.message,
          actionErrorMessage: hadCandidates ? () => error.message : null,
        ),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) {
      return;
    }
    final nextPage = state.page + 1;
    emit(state.copyWith(isLoadingMore: true, actionErrorMessage: () => null));
    try {
      final more = await _repository.getOpportunitySubscribers(
        opportunityId: opportunityId,
        page: nextPage,
        size: kOpportunityCandidatesPageSize,
      );
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          isLoadingMore: false,
          candidates: [...state.candidates, ...more],
          page: nextPage,
          hasMore: more.length >= kOpportunityCandidatesPageSize,
        ),
      );
    } on AppException catch (error) {
      if (isClosed) {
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
