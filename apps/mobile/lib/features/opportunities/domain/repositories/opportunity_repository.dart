import '../entities/opportunity.dart';
import '../entities/opportunity_candidate.dart';

abstract class OpportunityRepository {
  /// Opportunities already flagged with whether the signed-in athlete saved
  /// them (`isSaved`) or applied to them (`isSubscribed`).
  Future<List<Opportunity>> getOpportunities({int page = 0});

  /// Opportunities published by [companyId].
  Future<List<Opportunity>> getCompanyOpportunities({
    required int companyId,
    int page = 0,
  });

  /// Opportunities the signed-in athlete saved, newest first — the same list
  /// the web "Oportunidades salvas" page shows.
  Future<List<Opportunity>> getSavedOpportunities();

  /// Opportunities the signed-in athlete applied to — the same list the web
  /// "Minhas candidaturas" page shows. Applied by definition
  /// (`isSubscribed: true`); `isSaved` is still resolved per item.
  Future<List<Opportunity>> getMySubscriptions();

  /// Saves or unsaves the opportunity for the signed-in athlete; returns the
  /// resulting state (`true` = saved), read back from the API.
  Future<bool> toggleSaved({required int opportunityId});

  /// Applies to or withdraws from the opportunity for the signed-in athlete;
  /// returns the resulting state (`true` = applied), read back from the API.
  Future<bool> toggleSubscription({required int opportunityId});

  /// Publishes a new opportunity for the signed-in company. The company id
  /// is never passed in — it always comes from the signed-in session.
  Future<void> createOpportunity({
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  });

  /// Updates an opportunity owned by the signed-in company and returns the
  /// updated entity reported by the API.
  Future<Opportunity> updateOpportunity({
    required int opportunityId,
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  });

  /// Deletes an opportunity owned by the signed-in company.
  Future<void> deleteOpportunity({required int opportunityId});

  /// Athletes subscribed to [opportunityId] (paginated, company owner only).
  Future<List<OpportunityCandidate>> getOpportunitySubscribers({
    required int opportunityId,
    int page = 0,
    int size = 20,
  });
}
