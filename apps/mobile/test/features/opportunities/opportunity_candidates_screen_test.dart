import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity_candidate.dart';
import 'package:weunite_mobile/features/opportunities/domain/repositories/opportunity_repository.dart';
import 'package:weunite_mobile/features/opportunities/presentation/screens/opportunity_candidates_screen.dart';

const _company = AppUser(
  id: 9,
  name: 'Clube FC',
  username: 'clubefc',
  email: 'clube@weunite.com',
  role: 'COMPANY',
);

class _FakeAuthRepository implements AuthRepository {
  @override
  AppUser? currentUser = _company;

  @override
  Future<AppUser?> restoreSession() async => currentUser;

  @override
  Future<AppUser> login({
    required String username,
    required String password,
  }) async =>
      throw UnimplementedError();

  @override
  Future<AppUser> verifyEmail({
    required String email,
    required String verificationToken,
  }) async =>
      throw UnimplementedError();

  @override
  Future<String?> signUpAthlete({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async =>
      null;

  @override
  Future<String?> signUpCompany({
    required String name,
    required String username,
    required String email,
    required String cnpj,
    required String password,
  }) async =>
      null;

  @override
  Future<String?> sendResetPassword({required String email}) async => null;

  @override
  Future<String?> verifyResetToken({
    required String email,
    required String verificationToken,
  }) async =>
      null;

  @override
  Future<String?> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async =>
      null;

  @override
  Future<void> logout() async {}
}

class _FakeOpportunityRepository implements OpportunityRepository {
  Future<List<OpportunityCandidate>> Function(int opportunityId, int page)?
      onGetSubscribers;

  @override
  Future<List<OpportunityCandidate>> getOpportunitySubscribers({
    required int opportunityId,
    int page = 0,
    int size = 20,
  }) async {
    return onGetSubscribers?.call(opportunityId, page) ?? const [];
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

Future<void> _pumpScreen(
  WidgetTester tester, {
  required _FakeOpportunityRepository repository,
  void Function(String location)? onOpenedProfile,
}) async {
  final authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents())
    ..restoreSession();
  addTearDown(authCubit.close);

  final router = GoRouter(
    initialLocation: '/opportunities/5/candidates',
    routes: [
      GoRoute(
        path: '/opportunities/:opportunityId/candidates',
        builder: (context, state) => OpportunityCandidatesScreen(
          opportunityId: int.parse(state.pathParameters['opportunityId']!),
        ),
      ),
      GoRoute(
        path: '/profile/:userId',
        builder: (context, state) {
          onOpenedProfile?.call(state.uri.toString());
          return Scaffold(
            body: Text('Perfil ${state.pathParameters['userId']}'),
          );
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    RepositoryProvider<OpportunityRepository>.value(
      value: repository,
      child: BlocProvider.value(
        value: authCubit,
        child: MaterialApp.router(routerConfig: router),
      ),
    ),
  );
}

void main() {
  testWidgets('shows loading state while fetching candidates', (tester) async {
    final completer = Completer<List<OpportunityCandidate>>();
    final repository = _FakeOpportunityRepository()
      ..onGetSubscribers = (_, __) => completer.future;

    await _pumpScreen(tester, repository: repository);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Carregando candidatos...'), findsOneWidget);

    completer.complete(const []);
    await tester.pumpAndSettle();
  });

  testWidgets('shows empty state when there are no candidates', (tester) async {
    final repository = _FakeOpportunityRepository()
      ..onGetSubscribers = (_, __) async => const [];

    await _pumpScreen(tester, repository: repository);
    await tester.pumpAndSettle();

    expect(find.text('Nenhum atleta inscrito ainda'), findsOneWidget);
  });

  testWidgets('shows error state and retries when tapping Tentar novamente',
      (tester) async {
    var attempts = 0;
    final repository = _FakeOpportunityRepository()
      ..onGetSubscribers = (_, __) async {
        attempts++;
        if (attempts == 1) {
          throw const AppException('Erro ao carregar candidatos.');
        }
        return const [
          OpportunityCandidate(
            subscriptionId: 1,
            athleteId: 42,
            name: 'Lucas Mendes',
            username: 'lucasm',
          ),
        ];
      };

    await _pumpScreen(tester, repository: repository);
    await tester.pumpAndSettle();

    expect(find.text('Erro ao carregar candidatos.'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(find.text('Lucas Mendes'), findsOneWidget);
    expect(find.text('@lucasm'), findsOneWidget);
  });

  testWidgets('tapping a candidate opens their profile', (tester) async {
    String? openedRoute;
    final repository = _FakeOpportunityRepository()
      ..onGetSubscribers = (_, __) async => const [
            OpportunityCandidate(
              subscriptionId: 1,
              athleteId: 42,
              name: 'Lucas Mendes',
              username: 'lucasm',
            ),
          ];

    await _pumpScreen(
      tester,
      repository: repository,
      onOpenedProfile: (location) => openedRoute = location,
    );
    await tester.pumpAndSettle();

    expect(find.text('Lucas Mendes'), findsOneWidget);
    expect(find.text('@lucasm'), findsOneWidget);

    await tester.tap(find.text('Lucas Mendes'));
    await tester.pumpAndSettle();

    expect(openedRoute, '/profile/42');
    expect(find.text('Perfil 42'), findsOneWidget);
  });
}
