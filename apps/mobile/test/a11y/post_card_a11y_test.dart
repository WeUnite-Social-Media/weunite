import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/presentation/widgets/post_card.dart';
import 'package:weunite_mobile/features/reporting/domain/repositories/report_repository.dart';

/// Post card for screen-reader users: labelled actions, the like state
/// announced, 48dp tap targets and readable secondary text.
void main() {
  Future<void> pump(WidgetTester tester, {bool liked = false}) async {
    final auth = AuthCubit(_Auth(), SessionEvents());
    addTearDown(auth.close);
    await auth.restoreSession();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: RepositoryProvider<ReportRepository>.value(
          value: _Report(),
          child: BlocProvider.value(
            value: auth,
            child: Scaffold(
              body: SingleChildScrollView(
                child: PostCard(
                  post: Post(
                    id: 1,
                    content: 'Treino de hoje',
                    authorName: 'Bob Silva',
                    authorUsername: 'bob',
                    authorId: 2,
                    createdAt: DateTime.utc(2026, 9, 26),
                    likesCount: 5,
                    commentsCount: 2,
                    likedByViewer: liked,
                  ),
                  onLike: () {},
                  onComments: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('meets the tap target, label and text contrast guidelines',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  for (final liked in [false, true]) {
    testWidgets('the like button announces its label and state (liked: $liked)',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, liked: liked);

      expect(
        tester.getSemantics(find.byTooltip('Curtir')),
        isSemantics(
          tooltip: 'Curtir',
          isButton: true,
          hasToggledState: true,
          isToggled: liked,
        ),
      );
      expect(
        tester.getSemantics(find.byTooltip('Comentarios')),
        isSemantics(tooltip: 'Comentarios', isButton: true),
      );
      handle.dispose();
    });
  }
}

class _Auth implements AuthRepository {
  @override
  AppUser? get currentUser => const AppUser(
        id: 1,
        name: 'Alice',
        username: 'alice',
        email: 'a@a.com',
        role: 'ATHLETE',
      );
  @override
  Future<AppUser?> restoreSession() async => currentUser;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Report implements ReportRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
