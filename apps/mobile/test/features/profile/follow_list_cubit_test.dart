import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/profile/domain/entities/follow_list_kind.dart';
import 'package:weunite_mobile/features/profile/domain/entities/profile.dart';
import 'package:weunite_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:weunite_mobile/features/profile/presentation/cubit/follow_list_cubit.dart';

List<Profile> _users(int from, int count) => [
      for (var id = from; id < from + count; id++)
        Profile(
          id: id,
          name: 'User $id',
          username: 'user$id',
          role: 'ATHLETE',
        ),
    ];

class _FakeProfileRepository implements ProfileRepository {
  final pages = <int, List<Profile>>{};
  AppException? failure;
  final requestedPages = <int>[];

  @override
  Future<List<Profile>> getFollowList(
    int userId, {
    required FollowListKind kind,
    required int page,
  }) async {
    requestedPages.add(page);
    if (failure != null) {
      throw failure!;
    }
    return pages[page] ?? const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

FollowListCubit _cubit(_FakeProfileRepository repository) => FollowListCubit(
      repository: repository,
      userId: 7,
      kind: FollowListKind.followers,
    );

void main() {
  test('load shows the first page and no more when it is short', () async {
    final repository = _FakeProfileRepository()..pages[0] = _users(1, 3);
    final cubit = _cubit(repository);
    addTearDown(cubit.close);

    await cubit.load();

    expect(cubit.state.users.map((user) => user.id), [1, 2, 3]);
    expect(cubit.state.hasMore, isFalse);
    expect(cubit.state.isLoading, isFalse);
  });

  test('loadMore appends the next page while a full page was returned',
      () async {
    final repository = _FakeProfileRepository()
      ..pages[0] = _users(1, kFollowPageSize)
      ..pages[1] = _users(100, 2);
    final cubit = _cubit(repository);
    addTearDown(cubit.close);

    await cubit.load();
    expect(cubit.state.hasMore, isTrue);
    await cubit.loadMore();

    expect(cubit.state.users, hasLength(kFollowPageSize + 2));
    expect(cubit.state.hasMore, isFalse);
    expect(repository.requestedPages, [0, 1]);

    await cubit.loadMore();
    expect(repository.requestedPages, [0, 1]);
  });

  test('a failed first load reports loadErrorMessage', () async {
    final repository = _FakeProfileRepository()
      ..failure = const AppException('falhou');
    final cubit = _cubit(repository);
    addTearDown(cubit.close);

    await cubit.load();

    expect(cubit.state.loadErrorMessage, 'falhou');
    expect(cubit.state.users, isEmpty);
  });

  test('a failed loadMore keeps the list and reports an action error',
      () async {
    final repository = _FakeProfileRepository()
      ..pages[0] = _users(1, kFollowPageSize);
    final cubit = _cubit(repository);
    addTearDown(cubit.close);

    await cubit.load();
    repository.failure = const AppException('sem rede');
    await cubit.loadMore();

    expect(cubit.state.users, hasLength(kFollowPageSize));
    expect(cubit.state.actionErrorMessage, 'sem rede');
    expect(cubit.state.loadErrorMessage, isNull);
    expect(cubit.state.isLoadingMore, isFalse);
  });
}
