import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/opportunity.dart';
import '../../domain/repositories/opportunity_repository.dart';

part 'opportunities_state.dart';

class OpportunitiesCubit extends Cubit<OpportunitiesState> {
  OpportunitiesCubit(this._repository) : super(const OpportunitiesState());

  final OpportunityRepository _repository;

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
      final opportunities = await _repository.getOpportunities();
      emit(
        state.copyWith(
          isLoading: false,
          hasLoaded: true,
          opportunities: opportunities,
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
    final optimisticCard = optimistic(original);

    emit(
      state.copyWith(
        opportunities: _map(state.opportunities, opportunityId, (_) {
          return optimisticCard;
        }),
        pendingIds: {...state.pendingIds, opportunityId},
        actionErrorMessage: () => null,
      ),
    );
    // The answer is applied to the list as it is *now*, not to a snapshot
    // taken before the request: another card may have been toggled, or the
    // list reloaded, while this one was in flight.
    try {
      final result = await call();
      emit(
        state.copyWith(
          opportunities: _map(
            state.opportunities,
            opportunityId,
            (current) => applyResult(current, result),
          ),
          pendingIds: {...state.pendingIds}..remove(opportunityId),
        ),
      );
    } on AppException catch (error) {
      emit(
        state.copyWith(
          // Undo only our own optimistic change; a card a reload replaced
          // meanwhile already shows what the server has.
          opportunities: _map(
            state.opportunities,
            opportunityId,
            (current) =>
                identical(current, optimisticCard) ? original : current,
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

  /// Updates an existing opportunity owned by the signed-in company and
  /// replaces it in place in the listing.
  Future<bool> updateOpportunity({
    required int opportunityId,
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {
    emit(state.copyWith(isSubmitting: true, actionErrorMessage: () => null));
    try {
      final updated = await _repository.updateOpportunity(
        opportunityId: opportunityId,
        title: title,
        description: description,
        location: location,
        dateEnd: dateEnd,
        skills: skills,
      );
      if (isClosed) {
        return false;
      }
      emit(
        state.copyWith(
          isSubmitting: false,
          opportunities: _map(
            state.opportunities,
            opportunityId,
            (_) => updated,
          ),
        ),
      );
      return true;
    } on AppException catch (error) {
      if (isClosed) {
        return false;
      }
      emit(
        state.copyWith(
          isSubmitting: false,
          actionErrorMessage: () => error.message,
        ),
      );
      return false;
    }
  }

  /// Deletes an opportunity owned by the signed-in company and removes it
  /// from the list without reloading everything.
  Future<bool> deleteOpportunity({required int opportunityId}) async {
    if (state.pendingIds.contains(opportunityId)) {
      return false;
    }
    emit(
      state.copyWith(
        pendingIds: {...state.pendingIds, opportunityId},
        actionErrorMessage: () => null,
      ),
    );
    try {
      await _repository.deleteOpportunity(opportunityId: opportunityId);
      if (isClosed) {
        return false;
      }
      emit(
        state.copyWith(
          opportunities: state.opportunities
              .where((item) => item.id != opportunityId)
              .toList(),
          pendingIds: {...state.pendingIds}..remove(opportunityId),
        ),
      );
      return true;
    } on AppException catch (error) {
      if (isClosed) {
        return false;
      }
      emit(
        state.copyWith(
          pendingIds: {...state.pendingIds}..remove(opportunityId),
          actionErrorMessage: () => error.message,
        ),
      );
      return false;
    }
  }

  void dismissActionError() {
    if (state.actionErrorMessage == null) {
      return;
    }
    emit(state.copyWith(actionErrorMessage: () => null));
  }
}
