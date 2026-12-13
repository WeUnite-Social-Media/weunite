import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/post_events.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/repositories/opportunity_repository.dart';
import 'package:weunite_mobile/features/profile/domain/entities/profile.dart';
import 'package:weunite_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:weunite_mobile/features/reporting/domain/repositories/report_repository.dart';
import 'package:weunite_mobile/features/search/presentation/screens/search_screen.dart';

import '../../helpers/large_text.dart';

const _name = 'Santos Futebol Clube - Departamento de Base Feminino';
const _username = 'santosfc_base_feminina_oficial';

/// The search screen's results (people, posts and opportunities) with large
/// text on narrow phones.
void main() {
  for (final width in kNarrowPhoneWidths) {
    testWidgets(
        'search results fit at ${width.toInt()}dp with text scale '
        '$kLargeTextScale', (tester) async {
      useLargeTextPhone(tester, width: width);
      final authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents());
      addTearDown(authCubit.close);
      await authCubit.restoreSession();
      final events = PostEvents();
      addTearDown(events.dispose);

      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<ProfileRepository>.value(
              value: _FakeProfileRepository(),
            ),
            RepositoryProvider<FeedRepository>.value(
              value: _FakeFeedRepository(),
            ),
            RepositoryProvider<OpportunityRepository>.value(
              value: _FakeOpportunityRepository(),
            ),
            RepositoryProvider<ReportRepository>.value(
              value: _FakeReportRepository(),
            ),
            RepositoryProvider<PostEvents>.value(value: events),
          ],
          child: BlocProvider.value(
            value: authCubit,
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const SearchScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectNoLayoutErrors(tester);

      await tester.enterText(find.byType(TextField).first, 'Santos');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text(_name), findsWidgets);
      expectNoLayoutErrors(tester);
    });
  }
}

class _FakeAuthRepository implements AuthRepository {
  @override
  AppUser? get currentUser => const AppUser(
        id: 1,
        name: 'Alice',
        username: 'alice',
        email: 'alice@weunite.com',
        role: 'ATHLETE',
      );

  @override
  Future<AppUser?> restoreSession() async => currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<List<Profile>> searchUsers(String query) async => const [
        Profile(id: 9, name: _name, username: _username, role: 'COMPANY'),
        Profile(id: 10, name: _name, username: _username, role: 'ATHLETE'),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFeedRepository implements FeedRepository {
  @override
  Future<List<Post>> searchPosts({required String query, int page = 0}) async =>
      page > 0
          ? const []
          : [
              Post(
                id: 5,
                content: 'Santos abre seletiva feminina sub-17. ' * 5,
                authorName: _name,
                authorUsername: _username,
                authorId: 9,
                createdAt: DateTime.utc(2026, 9, 26),
                likesCount: 1234567,
                commentsCount: 98765,
              ),
            ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeOpportunityRepository implements OpportunityRepository {
  @override
  Future<List<Opportunity>> getOpportunities({int page = 0}) async => page > 0
      ? const []
      : [
          Opportunity(
            id: 1,
            title: 'Santos - Seletiva Feminina Sub-17 para a temporada 2027',
            description: 'Procuramos atletas para a base. ' * 4,
            companyName: _name,
            companyId: 9,
            dateEnd: DateTime.utc(2027, 2, 15),
            location: 'Centro de Treinamento Rei Pele, Santos - Sao Paulo',
            subscribersCount: 123456,
          ),
        ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReportRepository implements ReportRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
