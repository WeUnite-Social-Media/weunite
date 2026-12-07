import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity_candidate.dart';
import 'package:weunite_mobile/features/opportunities/domain/repositories/opportunity_repository.dart';
import 'package:weunite_mobile/features/opportunities/presentation/cubit/opportunity_candidates_cubit.dart';

OpportunityCandidate _candidate(int id) => OpportunityCandidate(
      subscriptionId: 100 + id,
      athleteId: id,
      name: 'Atleta $id',
      username: 'atleta$id',
    );

class _FakeOpportunityRepository implements OpportunityRepository {
  Map<int, List<OpportunityCandidate>> pages = {};
  AppException? failure;
  final requestedPages = <int>[];

  @override
  Future<List<OpportunityCandidate>> getOpportunitySubscribers({
    required int opportunityId,
    int page = 0,
    int size = 20,
  }) async {
    requestedPages.add(page);
    if (failure != null) {
      throw failure!;
    }
    return pages[page] ?? const [];
  }

  @override
  Future<List<Opportunity>> getOpportunities({int page = 0}) async => const [];

  @override
  Future<List<Opportunity>> getCompanyOpportunities({
    required int companyId,
    int page = 0,
  }) async =>
      const [];

  @override
  Future<List<Opportunity>> getSavedOpportunities() async => const [];

  @override
  Future<List<Opportunity>> getMySubscriptions() async => const [];

  @override
  Future<bool> toggleSaved({required int opportunityId}) async => false;

  @override
  Future<bool> toggleSubscription({required int opportunityId}) async => false;

  @override
  Future<void> createOpportunity({
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {}

  @override
  Future<Opportunity> updateOpportunity({
    required int opportunityId,
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> deleteOpportunity({required int opportunityId}) async {}
}

void main() {
  group('OpportunityCandidatesCubit', () {
    test('loads first page of candidates and marks hasMore when full',
        () async {
      final page0 = List.generate(
        kOpportunityCandidatesPageSize,
        (index) => _candidate(index + 1),
      );
      final repository = _FakeOpportunityRepository()..pages = {0: page0};
      final cubit = OpportunityCandidatesCubit(
        repository: repository,
        opportunityId: 5,
      );

      await cubit.load();

      expect(repository.requestedPages, [0]);
      expect(cubit.state.candidates, hasLength(kOpportunityCandidatesPageSize));
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.hasLoaded, isTrue);
      expect(cubit.state.isLoading, isFalse);
      await cubit.close();
    });

    test('loadMore appends the next page and stops when page is short',
        () async {
      final page0 = List.generate(
        kOpportunityCandidatesPageSize,
        (index) => _candidate(index + 1),
      );
      final page1 = [_candidate(101), _candidate(102)];
      final repository = _FakeOpportunityRepository()
        ..pages = {0: page0, 1: page1};
      final cubit = OpportunityCandidatesCubit(
        repository: repository,
        opportunityId: 5,
      );

      await cubit.load();
      await cubit.loadMore();
      await cubit.loadMore();

      expect(repository.requestedPages, [0, 1]);
      expect(
        cubit.state.candidates,
        hasLength(kOpportunityCandidatesPageSize + 2),
      );
      expect(cubit.state.hasMore, isFalse);
      await cubit.close();
    });

    test('reports loadErrorMessage when initial load fails', () async {
      final repository = _FakeOpportunityRepository()
        ..failure = const AppException('Sem permissao.');
      final cubit = OpportunityCandidatesCubit(
        repository: repository,
        opportunityId: 5,
      );

      await cubit.load();

      expect(cubit.state.loadErrorMessage, 'Sem permissao.');
      expect(cubit.state.actionErrorMessage, isNull);
      expect(cubit.state.candidates, isEmpty);
      await cubit.close();
    });

    test('reports actionErrorMessage on refresh failure while keeping list',
        () async {
      final repository = _FakeOpportunityRepository()
        ..pages = {
          0: [_candidate(1)],
        };
      final cubit = OpportunityCandidatesCubit(
        repository: repository,
        opportunityId: 5,
      );
      await cubit.load();

      repository.failure = const AppException('Falha de rede.');
      await cubit.load();

      expect(cubit.state.candidates, [_candidate(1)]);
      expect(cubit.state.loadErrorMessage, isNull);
      expect(cubit.state.actionErrorMessage, 'Falha de rede.');
      await cubit.close();
    });
  });
}
