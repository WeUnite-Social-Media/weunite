import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/presentation/widgets/post_card.dart';
import 'package:weunite_mobile/features/reporting/domain/entities/report_entity_type.dart';
import 'package:weunite_mobile/features/reporting/domain/repositories/report_repository.dart';

import '../../helpers/large_text.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<AppUser> verifyEmail({
    required String email,
    required String verificationToken,
  }) async =>
      throw UnimplementedError();

  @override
  AppUser? currentUser;

  @override
  Future<AppUser?> restoreSession() async => currentUser;

  @override
  Future<AppUser> login({
    required String username,
    required String password,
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

class _FakeReportRepository implements ReportRepository {
  @override
  Future<String?> submitReport({
    required ReportEntityType type,
    required int entityId,
    required String reason,
  }) async =>
      null;
}

const _viewer = AppUser(
  id: 1,
  name: 'Alice',
  username: 'alice',
  email: 'alice@weunite.com',
  role: 'ATHLETE',
);

Post _post({required int authorId}) {
  return Post(
    id: 10,
    content: 'Ola mundo',
    authorName: 'Bob',
    authorUsername: 'bob',
    authorId: authorId,
    createdAt: DateTime.utc(2026, 9, 26),
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required int authorId,
  Post? post,
  bool scrollable = false,
}) async {
  final authRepository = _FakeAuthRepository()..currentUser = _viewer;
  final authCubit = AuthCubit(authRepository, SessionEvents())
    ..restoreSession();
  addTearDown(authCubit.close);

  await tester.pumpWidget(
    MaterialApp(
      home: MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ReportRepository>.value(
            value: _FakeReportRepository(),
          ),
        ],
        child: BlocProvider.value(
          value: authCubit,
          child: Scaffold(
            body: Builder(
              builder: (context) {
                final card = PostCard(post: post ?? _post(authorId: authorId));
                // In the feed the card sits in a list, so a long post scrolls.
                return scrollable ? SingleChildScrollView(child: card) : card;
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final width in kNarrowPhoneWidths) {
    testWidgets(
        'a post with long names and big counts fits at ${width.toInt()}dp '
        'with text scale $kLargeTextScale', (tester) async {
      useLargeTextPhone(tester, width: width);
      await _pump(
        tester,
        authorId: 2,
        scrollable: true,
        post: Post(
          id: 10,
          content: 'Treino de hoje no CT. ' * 12,
          authorName: 'Maria Fernanda dos Santos Oliveira Albuquerque',
          authorUsername: 'mariafernanda_santos_oliveira_oficial',
          authorId: 2,
          createdAt: DateTime.utc(2026, 9, 26),
          likesCount: 1234567,
          commentsCount: 98765,
          likedByViewer: true,
        ),
      );

      expectNoLayoutErrors(tester);
    });
  }

  testWidgets('shows the three-dot menu for a post from someone else',
      (tester) async {
    await _pump(tester, authorId: _viewer.id + 1);

    expect(find.byIcon(Icons.more_vert), findsOneWidget);
  });

  testWidgets('the post author gets Editar/Excluir instead of Denunciar',
      (tester) async {
    await _pump(tester, authorId: _viewer.id);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();

    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Excluir'), findsOneWidget);
    expect(find.text('Denunciar'), findsNothing);
  });

  testWidgets('tapping Denunciar opens the report sheet', (tester) async {
    await _pump(tester, authorId: _viewer.id + 1);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Denunciar'), findsOneWidget);

    await tester.tap(find.text('Denunciar'));
    await tester.pumpAndSettle();

    expect(find.text('Denunciar Post'), findsOneWidget);
    expect(find.text('Denunciando: '), findsNothing);
    expect(find.textContaining('Denunciando:'), findsOneWidget);
  });

  testWidgets('the report sheet lays out on a phone-sized screen',
      (tester) async {
    // Regression: the action buttons used to get an unbounded width inside
    // their Row, which only blew up on a narrow screen — the sheet opened
    // empty on the emulator while the wider default test surface passed.
    await tester.binding.setSurfaceSize(const Size(360, 690));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await _pump(tester, authorId: _viewer.id + 1);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Denunciar'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Enviar Denúncia'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
  });
}
