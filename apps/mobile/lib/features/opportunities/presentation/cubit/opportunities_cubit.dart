import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/opportunity.dart';
import '../../domain/repositories/opportunity_repository.dart';

part 'opportunities_state.dart';

/// Listing of one [OpportunityType]: the Opportunities screen keeps one
/// cubit for try-outs ("Peneiras") and one for job openings ("Vagas",
/// [JobOpportunitiesCubit]). Loads the first page, then more on demand.
class OpportunitiesCubit extends Cubit<OpportunitiesState> {
  OpportunitiesCubit(
    this._repository, {
    this.type = OpportunityType.tryout,
  }) : super(const OpportunitiesState());

  final OpportunityRepository _repository;

  /// What this cubit lists, and what [createOpportunity] publishes.
  final OpportunityType type;

  Future<void> loadOpportunities() async {
    final hadOpportunities = state.opportunities.isNotEmpty;
    emit(
      state.copyWith(
        isLoading: !hadOpportunities,
        loadErrorMessage: () => null,
        actionErrorMessage: () => null,
      ),
    );
    try {
      final opportunities = await _repository.getOpportunities(type: type);
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          opportunities: opportunities,
          nextPage: 1,
          hasMore: opportunities.length >= kOpportunitiesPageSize,
          isLoadingMore: false,
        ),
      );
    } on AppException catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          loadErrorMessage: hadOpportunities ? null : () => error.message,
          actionErrorMessage: hadOpportunities ? () => error.message : null,
        ),
      );
    }
  }

  /// Appends the next page (called as the list scrolls near its end). A full
  /// page means there may be more; a short or empty one ends the list.
  Future<void> loadMore() async {
    if (!state.hasLoaded ||
        !state.hasMore ||
        state.isLoading ||
        state.isLoadingMore) {
      return;
    }
    emit(state.copyWith(isLoadingMore: true, actionErrorMessage: () => null));
    try {
      final page = await _repository.getOpportunities(
        page: state.nextPage,
        type: type,
      );
      final knownIds = state.opportunities.map((item) => item.id).toSet();
      final fresh = page.where((item) => !knownIds.contains(item.id)).toList();
      emit(
        state.copyWith(
          isLoadingMore: false,
          opportunities: [...state.opportunities, ...fresh],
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

  /// Bookmarks or unbookmarks an opportunity. The card flips immediately and
  /// is then reconciled with what the API reports; a failure reverts it.
  Future<void> toggleSaved({required int opportunityId}) async {
    await _toggle(
      opportunityId: opportunityId,
      optimistic: (opportunity) =>
          opportunity.copyWith(isSaved: !opportunity.isSaved),
      call: () => _repository.toggleSaved(opportunityId: opportunityId),
      applyResult: (opportunity, saved) => opportunity.copyWith(isSaved: saved),
    );
  }

  /// Applies to (or withdraws from) an opportunity, keeping the applicant
  /// counter in sync.
  Future<void> toggleSubscription({required int opportunityId}) async {
    await _toggle(
      opportunityId: opportunityId,
      optimistic: (opportunity) => _withSubscription(
        opportunity,
        !opportunity.isSubscribed,
      ),
      call: () => _repository.toggleSubscription(opportunityId: opportunityId),
      applyResult: _withSubscription,
    );
  }

  Opportunity _withSubscription(Opportunity opportunity, bool subscribed) {
    if (subscribed == opportunity.isSubscribed) {
      return opportunity;
    }
    final next = subscribed
        ? opportunity.subscribersCount + 1
        : opportunity.subscribersCount - 1;
    return opportunity.copyWith(
      isSubscribed: subscribed,
      subscribersCount: next < 0 ? 0 : next,
    );
  }

  Future<void> _toggle({
    required int opportunityId,
    required Opportunity Function(Opportunity opportunity) optimistic,
    required Future<bool> Function() call,
    required Opportunity Function(Opportunity opportunity, bool result)
        applyResult,
  }) async {
    if (state.pendingIds.contains(opportunityId)) {
      return;
    }
    final original = state.opportunities
        .where((opportunity) => opportunity.id == opportunityId)
        .firstOrNull;
    if (original == null) {
      return;
    }

    emit(
      state.copyWith(
        opportunities: _map(state.opportunities, opportunityId, optimistic),
        pendingIds: {...state.pendingIds, opportunityId},
        actionErrorMessage: () => null,
      ),
    );
    try {
      final result = await call();
      emit(
        state.copyWith(
          opportunities: _map(
            state.opportunities,
            opportunityId,
            (opportunity) => applyResult(opportunity, result),
          ),
          pendingIds: {...state.pendingIds}..remove(opportunityId),
        ),
      );
    } on AppException catch (error) {
      emit(
        state.copyWith(
          opportunities: _map(
            state.opportunities,
            opportunityId,
            (_) => original,
          ),
          pendingIds: {...state.pendingIds}..remove(opportunityId),
          actionErrorMessage: () => error.message,
        ),
      );
    }
  }

  List<Opportunity> _map(
    List<Opportunity> opportunities,
    int opportunityId,
    Opportunity Function(Opportunity opportunity) update,
  ) {
    return [
      for (final opportunity in opportunities)
        if (opportunity.id == opportunityId)
          update(opportunity)
        else
          opportunity,
    ];
  }

  /// Publishes a new opportunity (company accounts only) and reloads the
  /// listing so it shows up right away, the same way the web refreshes its
  /// query cache after a successful `createOpportunityRequest`.
  Future<void> createOpportunity({
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {
    emit(state.copyWith(isSubmitting: true, actionErrorMessage: () => null));
    try {
      await _repository.createOpportunity(
        title: title,
        description: description,
        location: location,
        dateEnd: dateEnd,
        skills: skills,
        type: type,
      );
      emit(state.copyWith(isSubmitting: false));
      await loadOpportunities();
    } on AppException catch (error) {
      emit(
        state.copyWith(
          isSubmitting: false,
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

/// The job-openings ("Vagas") listing. A separate type only so the router can
/// provide it next to the try-outs [OpportunitiesCubit] (providers are looked
/// up by type); the Opportunities screen re-provides whichever one a tab shows
/// as an [OpportunitiesCubit], so everything under the tab is shared.
class JobOpportunitiesCubit extends OpportunitiesCubit {
  JobOpportunitiesCubit(OpportunityRepository repository)
      : super(repository, type: OpportunityType.job);
}
