import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/post_events.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/presentation/screens/post_detail_screen.dart';
import 'package:weunite_mobile/features/reporting/domain/repositories/report_repository.dart';

/// Post detail with its comments for screen-reader users: every tappable
/// thing labelled and at least 48dp, the comment like state announced, and
/// readable secondary text.
void main() {
  Future<void> pump(WidgetTester tester) async {
    final auth = AuthCubit(_Auth(), SessionEvents());
    addTearDown(auth.close);
    await auth.restoreSession();
    final events = PostEvents();
    addTearDown(events.dispose);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<FeedRepository>.value(value: _Feed()),
          RepositoryProvider<PostEvents>.value(value: events),
          RepositoryProvider<ReportRepository>.value(value: _Report()),
        ],
        child: BlocProvider.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const PostDetailScreen(postId: 5),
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

  testWidgets('a comment like announces its label and state', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);

    expect(
      tester.getSemantics(find.byKey(const ValueKey('comment-like-1'))),
      isSemantics(
        label: 'Curtir comentario',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
      ),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('comment-like-2'))),
      isSemantics(isToggled: false, hasToggledState: true),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('comment-likes-count-1'))),
      isSemantics(label: '3 curtidas', isButton: true),
    );
    handle.dispose();
  });
}

class _Feed implements FeedRepository {
  @override
  Future<Post> getPost({required int postId}) async => Post(
        id: 5,
        content: 'Gol de placa',
        authorName: 'Bob Silva',
        authorUsername: 'bob',
        authorId: 2,
        createdAt: DateTime.utc(2026, 9, 26),
        likesCount: 3,
        commentsCount: 2,
      );

  @override
  Future<List<Comment>> getComments({
    required int postId,
    int page = 0,
  }) async =>
      page > 0
          ? const []
          : [
              Comment(
                id: 1,
                content: 'Que golaco!',
                authorName: 'Ana',
                authorUsername: 'ana',
                authorId: 3,
                createdAt: DateTime.utc(2026, 9, 27),
                likesCount: 3,
                likedByViewer: true,
              ),
              Comment(
                id: 2,
                content: 'Demais',
                authorName: 'Caio',
                authorUsername: 'caio',
                authorId: 4,
                createdAt: DateTime.utc(2026, 9, 27),
              ),
            ];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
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
