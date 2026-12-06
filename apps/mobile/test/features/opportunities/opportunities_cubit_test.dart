import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity_candidate.dart';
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
    this.throwsOnUpdate = false,
    this.throwsOnDelete = false,
  });

  final bool throwsOnToggle;
  final bool throwsOnCreate;
  final bool throwsOnUpdate;
  final bool throwsOnDelete;
  List<Opportunity> opportunities = [_opportunity()];
  int getOpportunitiesCalls = 0;
  int toggleSavedCalls = 0;
  int toggleSubscriptionCalls = 0;
  int createOpportunityCalls = 0;
  int updateOpportunityCalls = 0;
  int deleteOpportunityCalls = 0;
  bool savedResult = true;
  bool subscribedResult = true;
  Map<String, Object?>? lastCreateOpportunity;
  Map<String, Object?>? lastUpdateOpportunity;
  int? lastDeletedOpportunityId;

  @override
  Future<List<Opportunity>> getSavedOpportunities() async => const [];

  @override
  Future<List<Opportunity>> getMySubscriptions() async => const [];

  @override
  Future<List<Opportunity>> getOpportunities({int page = 0}) async {
    getOpportunitiesCalls++;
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
  Future<void> createOpportunity({
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {
    createOpportunityCalls++;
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

  @override
  Future<Opportunity> updateOpportunity({
    required int opportunityId,
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {
    updateOpportunityCalls++;
    lastUpdateOpportunity = {
      'opportunityId': opportunityId,
      'title': title,
      'description': description,
      'location': location,
      'dateEnd': dateEnd,
      'skills': skills,
    };
    if (throwsOnUpdate) {
      throw const AppException('Nao foi possivel atualizar a oportunidade.');
    }
    return Opportunity(
      id: opportunityId,
      title: title,
      description: description,
      location: location,
      companyName: 'Marca Teste',
      dateEnd: dateEnd,
      skills: skills,
      subscribersCount: 2,
    );
  }

  @override
  Future<void> deleteOpportunity({required int opportunityId}) async {
    deleteOpportunityCalls++;
    lastDeletedOpportunityId = opportunityId;
    if (throwsOnDelete) {
      throw const AppException('Nao foi possivel excluir a oportunidade.');
    }
  }

  @override
  Future<List<OpportunityCandidate>> getOpportunitySubscribers({
    required int opportunityId,
    int page = 0,
    int size = 20,
  }) async =>
      const [];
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

  group('OpportunitiesCubit.updateOpportunity', () {
    test('replaces the updated opportunity in place without reloading',
        () async {
      final repository = _FakeOpportunityRepository();
      final cubit = OpportunitiesCubit(repository);
      await cubit.loadOpportunities();
      expect(repository.getOpportunitiesCalls, 1);

      final updated = await cubit.updateOpportunity(
        opportunityId: 1,
        title: 'Peneira sub-20 editada',
        description: 'Nova descricao',
        location: 'Campinas, SP',
        dateEnd: DateTime.utc(2026, 12, 20),
        skills: const ['Passe', 'Finalizacao'],
      );

      expect(updated, isTrue);
      expect(repository.updateOpportunityCalls, 1);
      expect(repository.getOpportunitiesCalls, 1);
      expect(cubit.state.isSubmitting, isFalse);
      expect(cubit.state.opportunities.single.title, 'Peneira sub-20 editada');
      expect(cubit.state.opportunities.single.location, 'Campinas, SP');
      expect(
        cubit.state.opportunities.single.skills,
        ['Passe', 'Finalizacao'],
      );

      await cubit.close();
    });

    test('reports error in actionErrorMessage and returns false on failure',
        () async {
      final repository = _FakeOpportunityRepository(throwsOnUpdate: true);
      final cubit = OpportunitiesCubit(repository);
      await cubit.loadOpportunities();

      final updated = await cubit.updateOpportunity(
        opportunityId: 1,
        title: 'Editada',
        description: 'Nova',
        location: 'SP',
        dateEnd: DateTime.utc(2026, 12, 20),
        skills: const ['Passe'],
      );

      expect(updated, isFalse);
      expect(cubit.state.isSubmitting, isFalse);
      expect(
        cubit.state.actionErrorMessage,
        'Nao foi possivel atualizar a oportunidade.',
      );
      expect(cubit.state.opportunities.single.title, 'Peneira sub-20');

      await cubit.close();
    });
  });

  group('OpportunitiesCubit.deleteOpportunity', () {
    test('removes the opportunity from the list without reloading', () async {
      final repository = _FakeOpportunityRepository();
      final cubit = OpportunitiesCubit(repository);
      await cubit.loadOpportunities();
      expect(repository.getOpportunitiesCalls, 1);

      final deleted = await cubit.deleteOpportunity(opportunityId: 1);

      expect(deleted, isTrue);
      expect(repository.deleteOpportunityCalls, 1);
      expect(repository.lastDeletedOpportunityId, 1);
      expect(repository.getOpportunitiesCalls, 1);
      expect(cubit.state.opportunities, isEmpty);
      expect(cubit.state.pendingIds, isEmpty);

      await cubit.close();
    });

    test('keeps the list intact and reports actionErrorMessage on failure',
        () async {
      final repository = _FakeOpportunityRepository(throwsOnDelete: true);
      final cubit = OpportunitiesCubit(repository);
      await cubit.loadOpportunities();

      final deleted = await cubit.deleteOpportunity(opportunityId: 1);

      expect(deleted, isFalse);
      expect(cubit.state.opportunities, hasLength(1));
      expect(cubit.state.pendingIds, isEmpty);
      expect(
        cubit.state.actionErrorMessage,
        'Nao foi possivel excluir a oportunidade.',
      );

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
}
