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

import '../../helpers/large_text.dart';

const _athlete = Profile(
  id: 2,
  name: 'Maria Fernanda dos Santos Oliveira Albuquerque',
  username: 'mariafernanda_santos_oliveira_oficial',
  role: 'ATHLETE',
  bio: 'Meio-campista, apaixonada por futebol e por treinar todos os dias.',
  followersCount: 1234567,
  followingCount: 98765,
  height: 1.72,
  weight: 64,
  footDomain: 'Ambidestro',
  position: 'Meio-campista ofensiva',
  birthDate: null,
  skills: ['Drible', 'Passe longo', 'Finalizacao de fora da area', 'Lideranca'],
  isFollowing: true,
);

/// Another user's profile (header with Seguir/Conversar, "Seguido por",
/// tabs and the "Sobre" tab) with large text on narrow phones — the pieces
/// `UserProfileScreen` stacks in its list.
void main() {
  for (final width in kNarrowPhoneWidths) {
    testWidgets(
        'profile fits at ${width.toInt()}dp with text scale $kLargeTextScale',
        (tester) async {
      useLargeTextPhone(tester, width: width, height: 2400);
      final cubit = UserProfileCubit(
        userId: _athlete.id,
        repository: _FakeProfileRepository(),
        chatRepository: _UnusedChatRepository(),
      );
      addTearDown(cubit.close);
      await cubit.load();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider.value(
            value: cubit,
            child: Scaffold(
              appBar: AppBar(title: const Text('Perfil')),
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
                    labels: const [
                      'Posts',
                      'Sobre',
                      'Comentarios',
                      'Oportunidades',
                    ],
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

      expect(find.text('Deixar de seguir'), findsOneWidget);
      expectNoLayoutErrors(tester);
    });
  }
}

class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<Profile> getProfile(int userId) async => _athlete;

  @override
  Future<MutualFollowers> getMutualFollowers(int userId) async =>
      const MutualFollowers(
        total: 48,
        users: [
          Profile(
            id: 3,
            name: 'Joao Pedro Carvalho',
            username: 'joaopedro',
            role: 'ATHLETE',
          ),
          Profile(
            id: 4,
            name: 'Ana Beatriz Moreira',
            username: 'anabeatriz',
            role: 'ATHLETE',
          ),
        ],
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedChatRepository implements ChatRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
