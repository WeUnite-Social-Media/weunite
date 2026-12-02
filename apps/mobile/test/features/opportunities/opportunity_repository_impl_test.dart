import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/session/current_user_provider.dart';
import 'package:weunite_mobile/features/opportunities/data/opportunity_models.dart';
import 'package:weunite_mobile/features/opportunities/data/opportunity_remote_data_source.dart';
import 'package:weunite_mobile/features/opportunities/data/opportunity_repository_impl.dart';

class _RecordingDataSource implements OpportunityRemoteDataSource {
  final calls = <String>[];

  @override
  Future<List<OpportunityDto>> getOpportunities({int page = 0}) async {
    calls.add('getOpportunities');
    return const [];
  }

  @override
  Future<List<OpportunityDto>> getCompanyOpportunities({
    required int companyId,
    int page = 0,
  }) async {
    calls.add('getCompanyOpportunities');
    return const [];
  }

  @override
  Future<List<SavedOpportunityDto>> getSavedOpportunities({
    required int athleteId,
  }) async {
    calls.add('getSavedOpportunities');
    return const [];
  }

  @override
  Future<List<SubscriberDto>> getSubscriptions({
    required int athleteId,
  }) async {
    calls.add('getSubscriptions');
    return const [];
  }

  @override
  Future<bool> isSaved({
    required int athleteId,
    required int opportunityId,
  }) async {
    calls.add('isSaved');
    return true;
  }

  @override
  Future<bool> isSubscribed({
    required int athleteId,
    required int opportunityId,
  }) async {
    calls.add('isSubscribed');
    return true;
  }

  @override
  Future<void> toggleSaved({
    required int athleteId,
    required int opportunityId,
  }) async {
    calls.add('toggleSaved');
  }

  @override
  Future<void> toggleSubscription({
    required int athleteId,
    required int opportunityId,
  }) async {
    calls.add('toggleSubscription');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUser implements CurrentUserProvider {
  _FakeUser({required this.isAthlete});

  @override
  final bool isAthlete;

  @override
  int? get currentUserId => 7;

  @override
  int requireUserId() => 7;
}

OpportunityRepositoryImpl _repository(
  _RecordingDataSource dataSource, {
  required bool isAthlete,
}) {
  return OpportunityRepositoryImpl(
    remoteDataSource: dataSource,
    currentUserProvider: _FakeUser(isAthlete: isAthlete),
  );
}

void main() {
  group('non-athlete (admin / company)', () {
    test('listings never request athlete-only endpoints', () async {
      final dataSource = _RecordingDataSource();
      final repository = _repository(dataSource, isAthlete: false);

      await repository.getOpportunities();
      await repository.getCompanyOpportunities(companyId: 1);
      expect(await repository.getSavedOpportunities(), isEmpty);
      expect(await repository.getMySubscriptions(), isEmpty);

      expect(dataSource.calls, ['getOpportunities', 'getCompanyOpportunities']);
    });

    test('save and apply are rejected without calling the API', () async {
      final dataSource = _RecordingDataSource();
      final repository = _repository(dataSource, isAthlete: false);

      await expectLater(
        repository.toggleSaved(opportunityId: 1),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        repository.toggleSubscription(opportunityId: 1),
        throwsA(isA<AppException>()),
      );

      expect(dataSource.calls, isEmpty);
    });
  });

  group('athlete', () {
    test('listings merge the saved and applied sets', () async {
      final dataSource = _RecordingDataSource();
      final repository = _repository(dataSource, isAthlete: true);

      await repository.getOpportunities();
      await repository.getSavedOpportunities();
      await repository.getMySubscriptions();

      expect(dataSource.calls, containsAll(['getSavedOpportunities']));
      expect(dataSource.calls, contains('getSubscriptions'));
    });

    test('save and apply reach the API', () async {
      final dataSource = _RecordingDataSource();
      final repository = _repository(dataSource, isAthlete: true);

      await repository.toggleSaved(opportunityId: 1);
      await repository.toggleSubscription(opportunityId: 1);

      expect(
        dataSource.calls,
        ['toggleSaved', 'isSaved', 'toggleSubscription', 'isSubscribed'],
      );
    });
  });
}
