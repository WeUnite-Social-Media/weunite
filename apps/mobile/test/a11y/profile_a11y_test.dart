import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/chat/domain/repositories/chat_repository.dart';
import 'package:weunite_mobile/features/profile/domain/entities/mutual_followers.dart';
import 'package:weunite_mobile/features/profile/domain/entities/profile.dart';
import 'package:weunite_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:weunite_mobile/features/profile/presentation/cubit/user_profile_cubit.dart';
import 'package:weunite_mobile/features/profile/presentation/widgets/about_profile.dart';
import 'package:weunite_mobile/features/profile/presentation/widgets/mutual_followers_row.dart';
import 'package:weunite_mobile/features/profile/presentation/widgets/profile_header.dart';
import 'package:weunite_mobile/features/profile/presentation/widgets/profile_tabs.dart';
import 'package:weunite_mobile/features/profile/presentation/widgets/user_profile_actions.dart';

import '../helpers/fake_network_images.dart';

const _athlete = Profile(
  id: 2,
  name: 'Maria Fernanda',
  username: 'mariafernanda',
  role: 'ATHLETE',
  bio: 'Meio-campista.',
  followersCount: 120,
  followingCount: 80,
  height: 1.72,
  weight: 64,
  footDomain: 'Direito',
  position: 'Meio-campista',
  skills: ['Drible', 'Passe longo'],
  profileImg: 'https://res.cloudinary.com/demo/image/upload/v1/maria.jpg',
  bannerImg: 'https://res.cloudinary.com/demo/image/upload/v1/capa.jpg',
);

/// Another user's profile (header, Seguir/Conversar, "Seguido por", tabs,
/// "Sobre") for screen-reader users.
void main() {
  setUpAll(useFakeNetworkImages);

  Future<UserProfileCubit> pump(
    WidgetTester tester, {
    bool following = false,
  }) async {
    // Wide enough that the test font (square glyphs) does not trip the
    // follower counters row, which #74 turns into a Wrap.
    tester.view.physicalSize = const Size(600, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cubit = UserProfileCubit(
      userId: 2,
      repository: _Profiles(following: following),
      chatRepository: _Chat(),
    );
    addTearDown(cubit.close);
    await cubit.load();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: BlocProvider.value(
          value: cubit,
          child: Scaffold(
            body: ListView(
              children: [
                ProfileHeader(
                  profile: cubit.state.profile!,
                  actions: const UserProfileActions(),
                ),
                MutualFollowersRow(
                  mutualFollowers: cubit.state.mutualFollowers,
                ),
                ProfileTabs(
                  labels: const ['Posts', 'Sobre', 'Comentarios'],
                  currentIndex: 1,
                  onChanged: (_) {},
                ),
                AboutProfile(profile: cubit.state.profile!),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return cubit;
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

  testWidgets('photo, cover and counters say what they are', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Foto de Maria Fernanda')),
      isSemantics(isButton: true, hint: 'Ampliar'),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Capa de Maria Fernanda')),
      isSemantics(isButton: true, hint: 'Ampliar'),
    );
    for (final counter in ['120 seguidores', '80 seguindo']) {
      expect(
        tester.getSemantics(find.text(counter)),
        isSemantics(isLink: true),
      );
    }
    handle.dispose();
  });
}

class _Profiles implements ProfileRepository {
  _Profiles({required this.following});

  final bool following;

  @override
  Future<Profile> getProfile(int userId) async => following
      ? const Profile(
          id: 2,
          name: 'Maria Fernanda',
          username: 'mariafernanda',
          role: 'ATHLETE',
          isFollowing: true,
        )
      : _athlete;

  @override
  Future<MutualFollowers> getMutualFollowers(int userId) async =>
      const MutualFollowers(
        total: 5,
        users: [
          Profile(id: 3, name: 'Joao', username: 'joao', role: 'ATHLETE'),
        ],
      );

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Chat implements ChatRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
