import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/presentation/widgets/opportunity_suggestions_carousel.dart';
import 'package:weunite_mobile/features/profile/domain/entities/follow_list_kind.dart';
import 'package:weunite_mobile/features/profile/domain/entities/mutual_followers.dart';
import 'package:weunite_mobile/features/profile/domain/entities/profile.dart';
import 'package:weunite_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:weunite_mobile/features/profile/presentation/screens/follow_list_screen.dart';
import 'package:weunite_mobile/features/profile/presentation/widgets/mutual_followers_row.dart';

import '../helpers/fake_network_images.dart';

const _avatar = 'https://res.cloudinary.com/demo/image/upload/v1/avatar.jpg';

/// Avatars in lists go through `resizedNetworkImage`: decoded at the size
/// they are drawn and fetched as a small Cloudinary derivative, instead of
/// the full-size upload (often several megapixels) for a 40dp circle.
void main() {
  setUpAll(useFakeNetworkImages);

  void expectResized(WidgetTester tester) {
    final providers = [
      for (final avatar
          in tester.widgetList<CircleAvatar>(find.byType(CircleAvatar)))
        if (avatar.backgroundImage != null) avatar.backgroundImage!,
    ];
    expect(providers, isNotEmpty);
    for (final provider in providers) {
      expect(provider, isA<ResizeImage>());
      final url = ((provider as ResizeImage).imageProvider as NetworkImage).url;
      expect(url, contains('/image/upload/w_'), reason: url);
    }
  }

  testWidgets('followers list', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<ProfileRepository>.value(
          value: _FakeProfileRepository(),
          child: const FollowListScreen(
            userId: 9,
            kind: FollowListKind.followers,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expectResized(tester);
  });

  testWidgets('"Seguido por" row', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MutualFollowersRow(
            mutualFollowers: MutualFollowers(total: 3, users: [_person]),
          ),
        ),
      ),
    );
    await tester.pump();

    expectResized(tester);
  });

  testWidgets('opportunity suggestions carousel', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OpportunitySuggestionsCarousel(
            opportunities: [
              Opportunity(
                id: 1,
                title: 'Peneira',
                description: 'Descricao',
                companyName: 'Clube',
                companyAvatar: _avatar,
                dateEnd: DateTime.utc(2027, 2, 15),
              ),
            ],
            onOpenDetail: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    expectResized(tester);
  });
}

const _person = Profile(
  id: 3,
  name: 'Joao Pedro',
  username: 'joaopedro',
  role: 'ATHLETE',
  profileImg: _avatar,
);

class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<List<Profile>> getFollowList(
    int userId, {
    required FollowListKind kind,
    required int page,
  }) async =>
      page == 0 ? const [_person] : const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
