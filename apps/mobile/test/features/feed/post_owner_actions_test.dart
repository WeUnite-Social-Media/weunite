import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/post_events.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/post_detail_cubit.dart';
import 'package:weunite_mobile/features/feed/presentation/widgets/post_card.dart';

const _viewer = AppUser(
  id: 1,
  name: 'Alice',
  username: 'alice',
  email: 'alice@weunite.com',
  role: 'ATHLETE',
);

final _post = Post(
  id: 10,
  content: 'Texto antigo',
  authorName: 'Alice',
  authorUsername: 'alice',
  authorId: _viewer.id,
  createdAt: DateTime.utc(2026, 9, 26),
  likesCount: 3,
);

class _FakeAuthRepository extends Fake implements AuthRepository {
  @override
  AppUser? get currentUser => _viewer;

  @override
  Future<AppUser?> restoreSession() async => _viewer;
}

class _FakeFeedRepository extends Fake implements FeedRepository {
  _FakeFeedRepository({this.deleteError});

  final AppException? deleteError;
  final deleted = <int>[];
  final updates = <({int postId, String content})>[];

  @override
  Future<List<Post>> getTimeline({int page = 0}) async => [_post];

  @override
  Future<Post> getPost({required int postId}) async => _post;

  @override
  Future<void> deletePost({required int postId}) async {
    if (deleteError != null) {
      throw deleteError!;
    }
    deleted.add(postId);
  }

  @override
  Future<Post> updatePost({
    required int postId,
    required String content,
    String? mediaPath,
  }) async {
    updates.add((postId: postId, content: content));
    return Post(
      id: postId,
      content: content,
      authorName: 'Alice',
      authorUsername: 'alice',
      createdAt: _post.createdAt,
    );
  }
}

Future<PostEvents> _pumpCard(
  WidgetTester tester,
  _FakeFeedRepository repository,
) async {
  final events = PostEvents();
  addTearDown(events.dispose);
  final authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents())
    ..restoreSession();
  addTearDown(authCubit.close);

  await tester.pumpWidget(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<FeedRepository>.value(value: repository),
        RepositoryProvider<PostEvents>.value(value: events),
      ],
      child: BlocProvider.value(
        value: authCubit,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: PostCard(post: _post)),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return events;
}

Future<void> _openMenuItem(WidgetTester tester, String label) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Excluir asks first, then deletes and announces it',
      (tester) async {
    final repository = _FakeFeedRepository();
    final events = await _pumpCard(tester, repository);
    final published = <PostEvent>[];
    events.stream.listen(published.add);

    await _openMenuItem(tester, 'Excluir');
    expect(find.text('Excluir publicacao?'), findsOneWidget);
    expect(repository.deleted, isEmpty);

    await tester.tap(find.widgetWithText(TextButton, 'Excluir'));
    await tester.pumpAndSettle();

    expect(repository.deleted, [10]);
    expect(published.single, isA<PostDeleted>());
    expect(find.text('Publicacao excluida.'), findsOneWidget);
  });

  testWidgets('cancelling the dialog deletes nothing', (tester) async {
    final repository = _FakeFeedRepository();
    await _pumpCard(tester, repository);

    await _openMenuItem(tester, 'Excluir');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(repository.deleted, isEmpty);
    expect(find.text('Excluir publicacao?'), findsNothing);
  });

  testWidgets('a failed delete shows the API message and keeps the post',
      (tester) async {
    final repository = _FakeFeedRepository(
      deleteError: const AppException('Sem conexao.'),
    );
    final events = await _pumpCard(tester, repository);
    final published = <PostEvent>[];
    events.stream.listen(published.add);

    await _openMenuItem(tester, 'Excluir');
    await tester.tap(find.widgetWithText(TextButton, 'Excluir'));
    await tester.pumpAndSettle();

    expect(find.text('Sem conexao.'), findsOneWidget);
    expect(published, isEmpty);
  });

  testWidgets('Editar opens the sheet filled in and saves the new text',
      (tester) async {
    final repository = _FakeFeedRepository();
    final events = await _pumpCard(tester, repository);
    final published = <PostEvent>[];
    events.stream.listen(published.add);

    await _openMenuItem(tester, 'Editar');
    expect(find.text('Editar publicacao'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Texto antigo'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Texto novo');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repository.updates, [(postId: 10, content: 'Texto novo')]);
    final updated = (published.single as PostUpdated).post;
    expect(updated.content, 'Texto novo');
    // Counters come from the post on screen, not the update answer.
    expect(updated.likesCount, 3);
    expect(find.text('Editar publicacao'), findsNothing);
  });

  test('the feed drops a deleted post', () async {
    final events = PostEvents();
    final cubit = FeedCubit(_FakeFeedRepository(), events: events);
    await cubit.loadTimeline();
    expect(cubit.state.posts, hasLength(1));

    events.postDeleted(10);
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.posts, isEmpty);
    await cubit.close();
    await events.dispose();
  });

  test('the detail screen learns its post was deleted', () async {
    final events = PostEvents();
    final cubit = PostDetailCubit(
      postId: 10,
      repository: _FakeFeedRepository(),
      events: events,
    );
    await cubit.load();

    events.postDeleted(99);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.isDeleted, isFalse);

    events.postDeleted(10);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.isDeleted, isTrue);
    await cubit.close();
    await events.dispose();
  });
}
