import '../../../core/error/app_exception.dart';
import '../../../core/session/current_user_provider.dart';
import '../domain/entities/opportunity.dart';
import '../domain/entities/opportunity_candidate.dart';
import '../domain/repositories/opportunity_repository.dart';
import 'opportunity_remote_data_source.dart';

class OpportunityRepositoryImpl implements OpportunityRepository {
  const OpportunityRepositoryImpl({
    required OpportunityRemoteDataSource remoteDataSource,
    required CurrentUserProvider currentUserProvider,
  })  : _remoteDataSource = remoteDataSource,
        _currentUserProvider = currentUserProvider;

  final OpportunityRemoteDataSource _remoteDataSource;
  final CurrentUserProvider _currentUserProvider;

  @override
  Future<List<Opportunity>> getOpportunities({int page = 0}) async {
    final opportunities = await _remoteDataSource.getOpportunities(page: page);
    return _withViewerFlags(
      opportunities.map((item) => item.toEntity()).toList(),
    );
  }

  @override
  Future<List<Opportunity>> getCompanyOpportunities({
    required int companyId,
    int page = 0,
  }) async {
    final opportunities = await _remoteDataSource.getCompanyOpportunities(
      companyId: companyId,
      page: page,
    );
    // Same flags as the main listing, so saving and applying work from a
    // company profile exactly like they do on the Opportunities tab.
    return _withViewerFlags(
      opportunities.map((item) => item.toEntity()).toList(),
    );
  }

  @override
  Future<List<Opportunity>> getSavedOpportunities() async {
    // Athlete-only on the API: never fire the request for anyone else.
    if (!_currentUserProvider.isAthlete) {
      return const [];
    }
    final athleteId = _currentUserProvider.requireUserId();
    final saved = await _remoteDataSource.getSavedOpportunities(
      athleteId: athleteId,
    );
    // Same unwrapping the web does (`savedOpportunity.opportunity`). They are
    // saved by definition; the applied flag still has to be resolved.
    final entities = saved
        .map((item) => item.opportunity.toEntity().copyWith(isSaved: true))
        .toList();
    final subscribedIds = await _idsOrEmpty(
      () async => (await _remoteDataSource.getSubscriptions(
        athleteId: athleteId,
      ))
          .map((item) => item.opportunity.id)
          .toSet(),
    );
    return entities
        .map(
          (opportunity) => opportunity.copyWith(
            isSubscribed: subscribedIds.contains(opportunity.id),
          ),
        )
        .toList();
  }

  @override
  Future<List<Opportunity>> getMySubscriptions() async {
    if (!_currentUserProvider.isAthlete) {
      return const [];
    }
    final athleteId = _currentUserProvider.requireUserId();
    final subscriptions = await _remoteDataSource.getSubscriptions(
      athleteId: athleteId,
    );
    // Same unwrapping as getSavedOpportunities, mirrored: applied by
    // definition, the saved flag still has to be resolved.
    final entities = subscriptions
        .map((item) => item.opportunity.toEntity().copyWith(isSubscribed: true))
        .toList();
    final savedIds = await _idsOrEmpty(
      () async => (await _remoteDataSource.getSavedOpportunities(
        athleteId: athleteId,
      ))
          .map((item) => item.opportunity.id)
          .toSet(),
    );
    return entities
        .map(
          (opportunity) => opportunity.copyWith(
            isSaved: savedIds.contains(opportunity.id),
          ),
        )
        .toList();
  }

  Future<List<Opportunity>> _withViewerFlags(
    List<Opportunity> entities,
  ) async {
    final athleteId = _currentUserProvider.currentUserId;
    if (athleteId == null || !_currentUserProvider.isAthlete) {
      return entities;
    }

    // The listing endpoint knows nothing about the viewer, so the saved and
    // applied sets are fetched once and merged in here. Both are athlete-only
    // on the API, so they are only requested for an athlete; the flags stay
    // false for everyone else.
    final savedIds = await _idsOrEmpty(
      () async => (await _remoteDataSource.getSavedOpportunities(
        athleteId: athleteId,
      ))
          .map((item) => item.opportunity.id)
          .toSet(),
    );
    final subscribedIds = await _idsOrEmpty(
      () async => (await _remoteDataSource.getSubscriptions(
        athleteId: athleteId,
      ))
          .map((item) => item.opportunity.id)
          .toSet(),
    );

    return entities
        .map(
          (opportunity) => opportunity.copyWith(
            isSaved: savedIds.contains(opportunity.id),
            isSubscribed: subscribedIds.contains(opportunity.id),
          ),
        )
        .toList();
  }

  Future<Set<int>> _idsOrEmpty(Future<Set<int>> Function() load) async {
    try {
      return await load();
    } catch (_) {
      return const <int>{};
    }
  }

  void _requireAthlete() {
    if (!_currentUserProvider.isAthlete) {
      throw const AppException('Apenas atletas podem realizar esta ação.');
    }
  }

  @override
  Future<bool> toggleSaved({required int opportunityId}) async {
    _requireAthlete();
    final athleteId = _currentUserProvider.requireUserId();
    await _remoteDataSource.toggleSaved(
      athleteId: athleteId,
      opportunityId: opportunityId,
    );
    return _remoteDataSource.isSaved(
      athleteId: athleteId,
      opportunityId: opportunityId,
    );
  }

  @override
  Future<bool> toggleSubscription({required int opportunityId}) async {
    _requireAthlete();
    final athleteId = _currentUserProvider.requireUserId();
    await _remoteDataSource.toggleSubscription(
      athleteId: athleteId,
      opportunityId: opportunityId,
    );
    return _remoteDataSource.isSubscribed(
      athleteId: athleteId,
      opportunityId: opportunityId,
    );
  }

  @override
  Future<void> createOpportunity({
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {
    final companyId = _currentUserProvider.requireUserId();
    await _remoteDataSource.createOpportunity(
      companyId: companyId,
      title: title,
      description: description,
      location: location,
      dateEnd: dateEnd,
      skills: skills,
    );
  }

  @override
  Future<Opportunity> updateOpportunity({
    required int opportunityId,
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {
    final companyId = _currentUserProvider.requireUserId();
    final updated = await _remoteDataSource.updateOpportunity(
      companyId: companyId,
      opportunityId: opportunityId,
      title: title,
      description: description,
      location: location,
      dateEnd: dateEnd,
      skills: skills,
    );
    return updated.toEntity();
  }

  @override
  Future<void> deleteOpportunity({required int opportunityId}) async {
    final companyId = _currentUserProvider.requireUserId();
    await _remoteDataSource.deleteOpportunity(
      companyId: companyId,
      opportunityId: opportunityId,
    );
  }

  @override
  Future<List<OpportunityCandidate>> getOpportunitySubscribers({
    required int opportunityId,
    int page = 0,
    int size = 20,
  }) async {
    final subscribers = await _remoteDataSource.getOpportunitySubscribers(
      opportunityId: opportunityId,
      page: page,
      size: size,
    );
    return subscribers.map((item) => item.toEntity()).toList();
  }
}
