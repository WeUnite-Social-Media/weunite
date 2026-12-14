import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity_subscriber.dart';
import 'package:weunite_mobile/features/opportunities/domain/repositories/opportunity_repository.dart';
import 'package:weunite_mobile/features/opportunities/presentation/cubit/opportunities_cubit.dart';
import 'package:weunite_mobile/features/opportunities/presentation/widgets/opportunity_card.dart';

Opportunity _opportunity({
  bool saved = false,
  bool subscribed = false,
  int subscribers = 2,
}) {
  return Opportunity(
    id: 1,
    title: 'Peneira sub-20',
    description: 'Descricao',
    companyName: 'Marca Teste',
    dateEnd: DateTime.utc(2026, 10, 17),
    subscribersCount: subscribers,
    isSaved: saved,
    isSubscribed: subscribed,
  );
}

class _FakeOpportunityRepository implements OpportunityRepository {
  _FakeOpportunityRepository({
    this.throwsOnToggle = false,
    this.throwsOnCreate = false,
  });

  final bool throwsOnToggle;
  final bool throwsOnCreate;
  List<Opportunity> opportunities = [_opportunity()];
  int toggleSavedCalls = 0;
  int toggleSubscriptionCalls = 0;
  int createOpportunityCalls = 0;
  bool savedResult = true;
  bool subscribedResult = true;
  Map<String, Object?>? lastCreateOpportunity;
  OpportunityType? lastCreateType;

  /// Pages answered by `getOpportunities`; `opportunities` when null.
  Map<int, List<Opportunity>>? pagedResults;
  int? failOnPage;
  final requestedPages = <int>[];
  final requestedTypes = <OpportunityType>[];

  @override
  Future<List<Opportunity>> getSavedOpportunities() async => const [];

  @override
  Future<List<Opportunity>> getMySubscriptions() async => const [];

  @override
  Future<List<Opportunity>> getOpportunities({
    int page = 0,
    OpportunityType type = OpportunityType.tryout,
  }) async {
    requestedPages.add(page);
    requestedTypes.add(type);
    if (failOnPage == page) {
      throw const AppException('Nao foi possivel carregar a pagina.');
    }
    final paged = pagedResults;
    if (paged != null) {
      return paged[page] ?? const [];
    }
    return opportunities;
  }

  @override
  Future<List<Opportunity>> getCompanyOpportunities({
    required int companyId,
    int page = 0,
  }) async =>
      const [];

  @override
  Future<bool> toggleSaved({required int opportunityId}) async {
    toggleSavedCalls++;
    if (throwsOnToggle) {
      throw const AppException('Nao foi possivel salvar a oportunidade.');
    }
    return savedResult;
  }

  @override
  Future<bool> toggleSubscription({required int opportunityId}) async {
    toggleSubscriptionCalls++;
    if (throwsOnToggle) {
      throw const AppException('Nao foi possivel enviar a candidatura.');
    }
    return subscribedResult;
  }

  @override
  Future<void> updateOpportunity({
    required int opportunityId,
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {}

  @override
  Future<void> deleteOpportunity({required int opportunityId}) async {}

  @override
  Future<List<OpportunitySubscriber>> getSubscribers({
    required int opportunityId,
    int page = 0,
  }) async =>
      const [];

  @override
  Future<void> createOpportunity({
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
    OpportunityType type = OpportunityType.tryout,
  }) async {
    createOpportunityCalls++;
    lastCreateType = type;
    lastCreateOpportunity = {
      'title': title,
      'description': description,
      'location': location,
      'dateEnd': dateEnd,
      'skills': skills,
    };
    if (throwsOnCreate) {
      throw const AppException('Nao foi possivel criar a oportunidade.');
    }
  }
}

List<Opportunity> _page(int firstId, int count) {
  return [
    for (var id = firstId; id < firstId + count; id++)
      Opportunity(
        id: id,
        title: 'Oportunidade $id',
        description: 'Descricao',
        companyName: 'Marca Teste',
        dateEnd: DateTime.utc(2026, 10, 17),
      ),
  ];
}

void main() {
  group('OpportunitiesCubit.toggleSaved', () {
    blocTest<OpportunitiesCubit, OpportunitiesState>(
      'marks the opportunity as saved and keeps what the API reports',
      build: () => OpportunitiesCubit(_FakeOpportunityRepository()),
      seed: () => OpportunitiesState(
        hasLoaded: true,
        opportunities: [_opportunity()],
      ),
      act: (cubit) => cubit.toggleSaved(opportunityId: 1),
      expect: () => [
        OpportunitiesState(
          hasLoaded: true,
          opportunities: [_opportunity(saved: true)],
          pendingIds: const {1},
        ),
        OpportunitiesState(
          hasLoaded: true,
          opportunities: [_opportunity(saved: true)],
        ),
      ],
    );

    blocTest<OpportunitiesCubit, OpportunitiesState>(
      'reverts and reports the error when the API call fails',
      build: () =>
          OpportunitiesCubit(_FakeOpportunityRepository(throwsOnToggle: true)),
      seed: () => OpportunitiesState(
        hasLoaded: true,
        opportunities: [_opportunity()],
      ),
      act: (cubit) => cubit.toggleSaved(opportunityId: 1),
      expect: () => [
        OpportunitiesState(
          hasLoaded: true,
          opportunities: [_opportunity(saved: true)],
          pendingIds: const {1},
        ),
        OpportunitiesState(
          hasLoaded: true,
          opportunities: [_opportunity()],
          actionErrorMessage: 'Nao foi possivel salvar a oportunidade.',
        ),
      ],
    );

    test('ignores a second tap while the first is in flight', () async {
      final repository = _FakeOpportunityRepository();
      final cubit = OpportunitiesCubit(repository);
      await cubit.loadOpportunities();

      await Future.wait([
        cubit.toggleSaved(opportunityId: 1),
        cubit.toggleSaved(opportunityId: 1),
      ]);

      expect(repository.toggleSavedCalls, 1);
      await cubit.close();
    });
  });

  group('OpportunitiesCubit.toggleSubscription', () {
    blocTest<OpportunitiesCubit, OpportunitiesState>(
      'applies and bumps the applicant counter',
      build: () => OpportunitiesCubit(_FakeOpportunityRepository()),
      seed: () => OpportunitiesState(
        hasLoaded: true,
        opportunities: [_opportunity()],
      ),
      act: (cubit) => cubit.toggleSubscription(opportunityId: 1),
      expect: () => [
        OpportunitiesState(
          hasLoaded: true,
          opportunities: [_opportunity(subscribed: true, subscribers: 3)],
          pendingIds: const {1},
        ),
        OpportunitiesState(
          hasLoaded: true,
          opportunities: [_opportunity(subscribed: true, subscribers: 3)],
        ),
      ],
    );

    blocTest<OpportunitiesCubit, OpportunitiesState>(
      'withdrawing decreases the applicant counter',
      build: () => OpportunitiesCubit(
        _FakeOpportunityRepository()..subscribedResult = false,
      ),
      seed: () => OpportunitiesState(
        hasLoaded: true,
        opportunities: [_opportunity(subscribed: true, subscribers: 3)],
      ),
      act: (cubit) => cubit.toggleSubscription(opportunityId: 1),
      expect: () => [
        OpportunitiesState(
          hasLoaded: true,
          opportunities: [_opportunity(subscribers: 2)],
          pendingIds: const {1},
        ),
        OpportunitiesState(
          hasLoaded: true,
          opportunities: [_opportunity(subscribers: 2)],
        ),
      ],
    );
  });

  group('OpportunitiesCubit.createOpportunity', () {
    test('creates and reloads the listing on success', () async {
      final repository = _FakeOpportunityRepository()
        ..opportunities = [_opportunity()];
      final cubit = OpportunitiesCubit(repository);

      final future = cubit.createOpportunity(
        title: 'Peneira sub-20',
        description: 'Descricao',
        location: 'Sao Paulo',
        dateEnd: DateTime.utc(2026, 12, 1),
        skills: ['Velocidade'],
      );
      expect(cubit.state.isSubmitting, isTrue);
      await future;

      expect(repository.createOpportunityCalls, 1);
      expect(repository.lastCreateOpportunity, {
        'title': 'Peneira sub-20',
        'description': 'Descricao',
        'location': 'Sao Paulo',
        'dateEnd': DateTime.utc(2026, 12, 1),
        'skills': ['Velocidade'],
      });
      expect(cubit.state.isSubmitting, isFalse);
      // Reloaded from the repository afterwards.
      expect(cubit.state.hasLoaded, isTrue);
      expect(cubit.state.opportunities, [_opportunity()]);

      await cubit.close();
    });

    test('reports the error in actionErrorMessage and does not reload',
        () async {
      final repository = _FakeOpportunityRepository(throwsOnCreate: true);
      final cubit = OpportunitiesCubit(repository);

      await cubit.createOpportunity(
        title: 'Peneira sub-20',
        description: 'Descricao',
        location: 'Sao Paulo',
        dateEnd: DateTime.utc(2026, 12, 1),
        skills: const ['Velocidade'],
      );

      expect(cubit.state.isSubmitting, isFalse);
      expect(
        cubit.state.actionErrorMessage,
        'Nao foi possivel criar a oportunidade.',
      );
      expect(cubit.state.hasLoaded, isFalse);

      await cubit.close();
    });
  });

  group('isOpportunityClosed', () {
    final deadline = DateTime(2026, 10, 17);

    test('is open on the deadline day', () {
      expect(
        isOpportunityClosed(deadline, now: DateTime(2026, 10, 17, 20)),
        isFalse,
      );
    });

    test('is closed the day after', () {
      expect(
        isOpportunityClosed(deadline, now: DateTime(2026, 10, 18, 8)),
        isTrue,
      );
    });
  });

  group('OpportunitiesCubit.loadMore', () {
    test('appends the next page and stops once a page comes back short',
        () async {
      final repository = _FakeOpportunityRepository()
        ..pagedResults = {
          0: _page(1, kOpportunitiesPageSize),
          1: _page(100, kOpportunitiesPageSize),
          2: _page(200, 5),
        };
      final cubit = OpportunitiesCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadOpportunities();
      expect(cubit.state.opportunities, hasLength(20));
      expect(cubit.state.hasMore, isTrue);

      await cubit.loadMore();
      expect(cubit.state.opportunities, hasLength(40));
      expect(cubit.state.hasMore, isTrue);

      await cubit.loadMore();
      expect(cubit.state.opportunities, hasLength(45));
      expect(cubit.state.hasMore, isFalse);

      await cubit.loadMore();
      expect(repository.requestedPages, [0, 1, 2]);
    });

    test('a first page that is not full has nothing more to load', () async {
      final repository = _FakeOpportunityRepository()
        ..pagedResults = {0: _page(1, 3)};
      final cubit = OpportunitiesCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadOpportunities();
      await cubit.loadMore();

      expect(cubit.state.hasMore, isFalse);
      expect(repository.requestedPages, [0]);
    });

    test('does not repeat an opportunity a later page returns again',
        () async {
      final repository = _FakeOpportunityRepository()
        ..pagedResults = {
          0: _page(1, kOpportunitiesPageSize),
          1: _page(20, 3),
        };
      final cubit = OpportunitiesCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadOpportunities();
      await cubit.loadMore();

      final ids = cubit.state.opportunities.map((item) => item.id).toList();
      expect(ids, hasLength(22));
      expect(ids.toSet(), hasLength(22));
    });

    test('a failed page keeps the list, reports the error and can retry',
        () async {
      final repository = _FakeOpportunityRepository()
        ..pagedResults = {
          0: _page(1, kOpportunitiesPageSize),
          1: _page(100, 2),
        }
        ..failOnPage = 1;
      final cubit = OpportunitiesCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadOpportunities();
      await cubit.loadMore();

      expect(cubit.state.opportunities, hasLength(20));
      expect(cubit.state.isLoadingMore, isFalse);
      expect(cubit.state.hasMore, isTrue);
      expect(
        cubit.state.actionErrorMessage,
        'Nao foi possivel carregar a pagina.',
      );

      repository.failOnPage = null;
      await cubit.loadMore();
      expect(cubit.state.opportunities, hasLength(22));
    });

    test('a refresh goes back to the first page', () async {
      final repository = _FakeOpportunityRepository()
        ..pagedResults = {
          0: _page(1, kOpportunitiesPageSize),
          1: _page(100, kOpportunitiesPageSize),
        };
      final cubit = OpportunitiesCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadOpportunities();
      await cubit.loadMore();
      expect(cubit.state.opportunities, hasLength(40));

      await cubit.loadOpportunities();
      expect(cubit.state.opportunities, hasLength(20));
      expect(cubit.state.nextPage, 1);
    });
  });

  group('OpportunitiesCubit type', () {
    test('lists try-outs by default', () async {
      final repository = _FakeOpportunityRepository();
      final cubit = OpportunitiesCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadOpportunities();

      expect(cubit.type, OpportunityType.tryout);
      expect(repository.requestedTypes, [OpportunityType.tryout]);
    });

    test('JobOpportunitiesCubit lists and publishes job openings', () async {
      final repository = _FakeOpportunityRepository();
      final cubit = JobOpportunitiesCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadOpportunities();
      await cubit.createOpportunity(
        title: 'Analista de desempenho',
        description: 'Descricao da vaga',
        location: 'Sao Paulo',
        dateEnd: DateTime.utc(2026, 12, 1),
        skills: const ['Analise de desempenho'],
      );

      expect(cubit.type, OpportunityType.job);
      expect(repository.lastCreateType, OpportunityType.job);
      expect(
        repository.requestedTypes,
        everyElement(OpportunityType.job),
      );
    });
  });
}
