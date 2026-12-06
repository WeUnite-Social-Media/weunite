import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity_candidate.dart';
import 'package:weunite_mobile/features/opportunities/domain/repositories/opportunity_repository.dart';
import 'package:weunite_mobile/features/opportunities/presentation/cubit/company_opportunities_cubit.dart';

Opportunity _opportunity(int id) => Opportunity(
      id: id,
      title: 'Peneira sub-20',
      description: 'Descricao',
      dateEnd: DateTime.utc(2026, 10, 17),
      companyName: 'Marca Teste',
      companyId: 3,
    );

class _FakeOpportunityRepository implements OpportunityRepository {
  List<Opportunity> companyOpportunities = [];
  AppException? failure;
  AppException? updateFailure;
  AppException? deleteFailure;
  final companyIds = <int>[];
  int deleteCalls = 0;

  @override
  Future<List<Opportunity>> getCompanyOpportunities({
    required int companyId,
    int page = 0,
  }) async {
    companyIds.add(companyId);
    if (failure != null) {
      throw failure!;
    }
    return companyOpportunities;
  }

  @override
  Future<List<Opportunity>> getSavedOpportunities() async => const [];

  @override
  Future<List<Opportunity>> getMySubscriptions() async => const [];

  @override
  Future<List<Opportunity>> getOpportunities({int page = 0}) async => const [];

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
  }) async {
    if (updateFailure != null) {
      throw updateFailure!;
    }
    return Opportunity(
      id: opportunityId,
      title: title,
      description: description,
      location: location,
      dateEnd: dateEnd,
      companyName: 'Marca Teste',
      companyId: 3,
      skills: skills,
    );
  }

  @override
  Future<void> deleteOpportunity({required int opportunityId}) async {
    deleteCalls++;
    if (deleteFailure != null) {
      throw deleteFailure!;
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
  group('CompanyOpportunitiesCubit', () {
    test('loads the opportunities of that company only', () async {
      final repository = _FakeOpportunityRepository()
        ..companyOpportunities = [_opportunity(1), _opportunity(2)];
      final cubit = CompanyOpportunitiesCubit(repository, companyId: 3);

      await cubit.load();

      expect(repository.companyIds, [3]);
      expect(cubit.state.opportunities.map((item) => item.id), [1, 2]);
      expect(cubit.state.hasLoaded, isTrue);
      expect(cubit.state.isLoading, isFalse);
      await cubit.close();
    });

    test('an empty listing still counts as loaded', () async {
      final cubit = CompanyOpportunitiesCubit(
        _FakeOpportunityRepository(),
        companyId: 3,
      );

      await cubit.load();

      expect(cubit.state.opportunities, isEmpty);
      expect(cubit.state.hasLoaded, isTrue);
      expect(cubit.state.loadErrorMessage, isNull);
      await cubit.close();
    });

    test('reports the failure message', () async {
      final repository = _FakeOpportunityRepository()
        ..failure = const AppException('Nao foi possivel carregar.');
      final cubit = CompanyOpportunitiesCubit(repository, companyId: 3);

      await cubit.load();

      expect(cubit.state.loadErrorMessage, 'Nao foi possivel carregar.');
      expect(cubit.state.isLoading, isFalse);
      await cubit.close();
    });

    test('updates an opportunity in place without reloading', () async {
      final repository = _FakeOpportunityRepository()
        ..companyOpportunities = [_opportunity(1), _opportunity(2)];
      final cubit = CompanyOpportunitiesCubit(repository, companyId: 3);
      await cubit.load();

      final ok = await cubit.updateOpportunity(
        opportunityId: 1,
        title: 'Titulo atualizado',
        description: 'Nova descricao',
        location: 'Rio de Janeiro',
        dateEnd: DateTime.utc(2026, 11, 1),
        skills: const ['Velocidade'],
      );

      expect(ok, isTrue);
      expect(repository.companyIds, [3]);
      expect(cubit.state.opportunities.first.title, 'Titulo atualizado');
      expect(cubit.state.opportunities.last.id, 2);
      await cubit.close();
    });

    test('deletes an opportunity without reloading the company listing',
        () async {
      final repository = _FakeOpportunityRepository()
        ..companyOpportunities = [_opportunity(1), _opportunity(2)];
      final cubit = CompanyOpportunitiesCubit(repository, companyId: 3);
      await cubit.load();

      final ok = await cubit.deleteOpportunity(opportunityId: 1);

      expect(ok, isTrue);
      expect(repository.deleteCalls, 1);
      expect(repository.companyIds, [3]);
      expect(cubit.state.opportunities.map((item) => item.id), [2]);
      await cubit.close();
    });
  });
}
