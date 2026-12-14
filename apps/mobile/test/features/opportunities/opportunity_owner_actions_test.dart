import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/repositories/opportunity_repository.dart';
import 'package:weunite_mobile/features/opportunities/presentation/widgets/opportunity_owner_actions.dart';

class _FakeOpportunityRepository implements OpportunityRepository {
  final deleted = <int>[];
  bool failDelete = false;

  @override
  Future<void> deleteOpportunity({required int opportunityId}) async {
    if (failDelete) {
      throw const AppException('Nao foi possivel excluir a oportunidade.');
    }
    deleted.add(opportunityId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} not used here');
}

final _opportunity = Opportunity(
  id: 5,
  title: 'Peneira sub-20',
  description: 'Selecao para atletas de base',
  companyName: 'Clube Teste',
  companyId: 9,
  dateEnd: DateTime.utc(2026, 10, 17),
  subscribersCount: 7,
);

Future<void> _pump(
  WidgetTester tester,
  _FakeOpportunityRepository repository, {
  VoidCallback? onChanged,
}) async {
  await tester.pumpWidget(
    RepositoryProvider<OpportunityRepository>.value(
      value: repository,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                // The detail sheet is a route; the actions pop it on success.
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: OpportunityOwnerActions(
                        opportunity: _opportunity,
                        onChanged: onChanged,
                      ),
                    ),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the applicants count, edit and delete', (tester) async {
    await _pump(tester, _FakeOpportunityRepository());

    expect(find.text('Inscritos (7)'), findsOneWidget);
    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Excluir'), findsOneWidget);
  });

  testWidgets('cancelling the confirmation keeps the opportunity',
      (tester) async {
    final repository = _FakeOpportunityRepository();
    var changed = 0;
    await _pump(tester, repository, onChanged: () => changed++);

    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    expect(find.text('Excluir oportunidade?'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(repository.deleted, isEmpty);
    expect(changed, 0);
    expect(find.text('Inscritos (7)'), findsOneWidget);
  });

  testWidgets('confirming deletes it, closes the sheet and reloads the list',
      (tester) async {
    final repository = _FakeOpportunityRepository();
    var changed = 0;
    await _pump(tester, repository, onChanged: () => changed++);

    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Excluir'));
    await tester.pumpAndSettle();

    expect(repository.deleted, [5]);
    expect(changed, 1);
    expect(find.text('Inscritos (7)'), findsNothing);
  });

  testWidgets('a failed delete shows the error and keeps the sheet',
      (tester) async {
    final repository = _FakeOpportunityRepository()..failDelete = true;
    var changed = 0;
    await _pump(tester, repository, onChanged: () => changed++);

    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Excluir'));
    await tester.pumpAndSettle();

    expect(find.text('Nao foi possivel excluir a oportunidade.'),
        findsOneWidget);
    expect(changed, 0);
    expect(find.text('Inscritos (7)'), findsOneWidget);
  });
}
