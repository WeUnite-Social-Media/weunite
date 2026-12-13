import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/profile/domain/entities/follow_list_kind.dart';
import 'package:weunite_mobile/features/profile/domain/entities/profile.dart';
import 'package:weunite_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:weunite_mobile/features/profile/presentation/screens/follow_list_screen.dart';

/// A private account's followers/following answer 403 "Esta conta e privada."
/// to anyone who isn't the owner or an accepted follower. That is not a
/// failure to retry, so the screen shows a locked state instead.
void main() {
  Future<_FakeProfileRepository> pump(
    WidgetTester tester,
    AppException error,
  ) async {
    final repository = _FakeProfileRepository(error);
    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<ProfileRepository>.value(
          value: repository,
          child: const FollowListScreen(
            userId: 9,
            kind: FollowListKind.followers,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('403 shows the private-account state without a retry button',
      (tester) async {
    await pump(
      tester,
      const AppException('Esta conta e privada.', statusCode: 403),
    );

    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.text('Esta conta e privada.'), findsOneWidget);
    expect(find.text('Tentar novamente'), findsNothing);
  });

  testWidgets('403 without a message still says the account is private',
      (tester) async {
    await pump(tester, const AppException('', statusCode: 403));

    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.text('Esta conta e privada.'), findsOneWidget);
  });

  testWidgets('any other error keeps the retry button', (tester) async {
    final repository = await pump(
      tester,
      const AppException('Erro no servidor', statusCode: 500),
    );

    expect(find.byIcon(Icons.lock_outline), findsNothing);
    expect(find.text('Erro no servidor'), findsOneWidget);

    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(repository.calls, 2);
  });
}

class _FakeProfileRepository implements ProfileRepository {
  _FakeProfileRepository(this.error);

  final AppException error;
  int calls = 0;

  @override
  Future<List<Profile>> getFollowList(
    int userId, {
    required FollowListKind kind,
    required int page,
  }) async {
    calls++;
    throw error;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
