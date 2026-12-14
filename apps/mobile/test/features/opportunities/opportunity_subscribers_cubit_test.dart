import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity_subscriber.dart';
import 'package:weunite_mobile/features/opportunities/domain/repositories/opportunity_repository.dart';
import 'package:weunite_mobile/features/opportunities/presentation/cubit/opportunity_subscribers_cubit.dart';

class _FakeOpportunityRepository implements OpportunityRepository {
  Map<int, List<OpportunitySubscriber>> pages = {};
  int? failOnPage;
  final requested = <({int opportunityId, int page})>[];

  @override
  Future<List<OpportunitySubscriber>> getSubscribers({
    required int opportunityId,
    int page = 0,
  }) async {
    requested.add((opportunityId: opportunityId, page: page));
    if (failOnPage == page) {
      throw const AppException('Nao foi possivel carregar os inscritos.');
    }
    return pages[page] ?? const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} not used here');
}

List<OpportunitySubscriber> _subscribers(int firstId, int count) {
  return [
    for (var id = firstId; id < firstId + count; id++)
      OpportunitySubscriber(
        id: id,
        athleteId: 1000 + id,
        name: 'Atleta $id',
        username: 'atleta$id',
      ),
  ];
}

void main() {
  group('OpportunitySubscribersCubit', () {
    test('load asks for the first page of the given opportunity', () async {
      final repository = _FakeOpportunityRepository()
        ..pages = {0: _subscribers(1, 3)};
      final cubit =
          OpportunitySubscribersCubit(repository, opportunityId: 42);
      addTearDown(cubit.close);

      await cubit.load();

      expect(repository.requested.single, (opportunityId: 42, page: 0));
      expect(cubit.state.hasLoaded, isTrue);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.subscribers, hasLength(3));
      expect(cubit.state.hasMore, isFalse);
    });

    test('a full first page can load more, a short one ends the list',
        () async {
      final repository = _FakeOpportunityRepository()
        ..pages = {
          0: _subscribers(1, kOpportunitiesPageSize),
          1: _subscribers(100, 4),
        };
      final cubit =
          OpportunitySubscribersCubit(repository, opportunityId: 42);
      addTearDown(cubit.close);

      await cubit.load();
      expect(cubit.state.hasMore, isTrue);

      await cubit.loadMore();
      expect(cubit.state.subscribers, hasLength(24));
      expect(cubit.state.hasMore, isFalse);

      await cubit.loadMore();
      expect(repository.requested.map((call) => call.page), [0, 1]);
    });

    test('a first page that fails reports the error', () async {
      final repository = _FakeOpportunityRepository()..failOnPage = 0;
      final cubit =
          OpportunitySubscribersCubit(repository, opportunityId: 42);
      addTearDown(cubit.close);

      await cubit.load();

      expect(cubit.state.hasLoaded, isTrue);
      expect(cubit.state.subscribers, isEmpty);
      expect(
        cubit.state.loadErrorMessage,
        'Nao foi possivel carregar os inscritos.',
      );
    });

    test('a later page that fails keeps the list and can be dismissed',
        () async {
      final repository = _FakeOpportunityRepository()
        ..pages = {0: _subscribers(1, kOpportunitiesPageSize)}
        ..failOnPage = 1;
      final cubit =
          OpportunitySubscribersCubit(repository, opportunityId: 42);
      addTearDown(cubit.close);

      await cubit.load();
      await cubit.loadMore();

      expect(cubit.state.subscribers, hasLength(kOpportunitiesPageSize));
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.isLoadingMore, isFalse);
      expect(cubit.state.actionErrorMessage, isNotNull);

      cubit.dismissActionError();
      expect(cubit.state.actionErrorMessage, isNull);
    });

    test('loadMore does nothing before the first page is loaded', () async {
      final repository = _FakeOpportunityRepository();
      final cubit =
          OpportunitySubscribersCubit(repository, opportunityId: 42);
      addTearDown(cubit.close);

      await cubit.loadMore();

      expect(repository.requested, isEmpty);
    });
  });
}
