import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/repositories/opportunity_repository.dart';
import 'package:weunite_mobile/features/opportunities/presentation/cubit/opportunities_cubit.dart';

Opportunity _opportunity(int id) => Opportunity(
      id: id,
      title: 'Peneira $id',
      description: 'Descricao',
      companyName: 'Clube',
      dateEnd: DateTime.utc(2027, 10, 17),
      subscribersCount: 2,
    );

/// Saving or applying on one card while another card's request is still in
/// flight: each answer must only touch its own card, not bring back the list
/// as it was when that request started.
void main() {
  late _GatedRepository repository;
  late OpportunitiesCubit cubit;

  setUp(() async {
    repository = _GatedRepository();
    cubit = OpportunitiesCubit(repository);
    await cubit.loadOpportunities();
  });

  tearDown(() => cubit.close());

  Opportunity card(int id) =>
      cubit.state.opportunities.firstWhere((item) => item.id == id);

  test('a failed save on one card does not undo the save on another',
      () async {
    final saveA = cubit.toggleSaved(opportunityId: 1);
    final saveB = cubit.toggleSaved(opportunityId: 2);
    expect([card(1).isSaved, card(2).isSaved], [true, true]);

    repository.fail(1, const AppException('Falhou'));
    await saveA;
    expect(card(1).isSaved, isFalse, reason: 'A reverted');
    expect(card(2).isSaved, isTrue, reason: 'B still optimistic');

    repository.answer(2, true);
    await saveB;
    expect(card(1).isSaved, isFalse, reason: 'A failed: stays unsaved');
    expect(card(2).isSaved, isTrue);
    expect(cubit.state.pendingIds, isEmpty);
  });

  test('a confirmed save is not lost when another card answers later',
      () async {
    final saveA = cubit.toggleSaved(opportunityId: 1);
    final applyB = cubit.toggleSubscription(opportunityId: 2);

    repository.answer(2, true);
    await applyB;
    repository.answer(1, true);
    await saveA;

    expect(card(1).isSaved, isTrue);
    expect(card(2).isSubscribed, isTrue);
    expect(card(2).subscribersCount, 3);
  });

  test('an answer that lands after a reload keeps the reloaded list',
      () async {
    final saveA = cubit.toggleSaved(opportunityId: 1);
    repository.opportunities = [
      _opportunity(1),
      _opportunity(2),
      _opportunity(3),
    ];
    await cubit.loadOpportunities();

    repository.answer(1, true);
    await saveA;

    expect(cubit.state.opportunities.map((item) => item.id), [1, 2, 3]);
    expect(card(1).isSaved, isTrue);
  });
}

class _GatedRepository implements OpportunityRepository {
  List<Opportunity> opportunities = [_opportunity(1), _opportunity(2)];
  final _pending = <int, Completer<bool>>{};

  Future<bool> _hold(int opportunityId) =>
      (_pending[opportunityId] = Completer<bool>()).future;

  void answer(int opportunityId, bool result) =>
      _pending.remove(opportunityId)!.complete(result);

  void fail(int opportunityId, Object error) =>
      _pending.remove(opportunityId)!.completeError(error);

  @override
  Future<List<Opportunity>> getOpportunities({int page = 0}) async =>
      opportunities;

  @override
  Future<bool> toggleSaved({required int opportunityId}) =>
      _hold(opportunityId);

  @override
  Future<bool> toggleSubscription({required int opportunityId}) =>
      _hold(opportunityId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
