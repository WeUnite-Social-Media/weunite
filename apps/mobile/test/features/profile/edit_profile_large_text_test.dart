import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/profile/domain/entities/profile.dart';
import 'package:weunite_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:weunite_mobile/features/profile/presentation/screens/edit_profile_screen.dart';

import '../../helpers/large_text.dart';

/// The edit-profile form (athlete fields and skills, club fields) with large
/// text on narrow phones, scrolled top to bottom.
void main() {
  final profiles = {
    'athlete': Profile(
      id: 2,
      name: 'Maria Fernanda dos Santos Oliveira Albuquerque',
      username: 'mariafernanda_santos_oliveira_oficial',
      role: 'ATHLETE',
      bio: 'Meio-campista, apaixonada por futebol. ' * 3,
      height: 1.72,
      weight: 64,
      footDomain: 'Ambidestro',
      position: 'Meio-campista ofensiva',
      birthDate: DateTime(2008, 5, 17),
      skills: const ['Drible', 'Finalizacao de fora da area'],
    ),
    'club': const Profile(
      id: 9,
      name: 'Santos Futebol Clube - Departamento de Base Feminino',
      username: 'santosfc_base_feminina_oficial',
      role: 'COMPANY',
      bio: 'Clube formador de atletas.',
    ),
  };

  for (final width in kNarrowPhoneWidths) {
    for (final entry in profiles.entries) {
      testWidgets(
          'edit profile (${entry.key}) fits at ${width.toInt()}dp with text '
          'scale $kLargeTextScale', (tester) async {
        useLargeTextPhone(tester, width: width);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: RepositoryProvider<ProfileRepository>.value(
              value: _FakeProfileRepository(),
              child: EditProfileScreen(profile: entry.value),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expectNoLayoutErrors(tester);

        // Walk down the whole form so every field gets laid out.
        final scrollable = find.byType(Scrollable).first;
        for (var i = 0; i < 12; i++) {
          await tester.drag(scrollable, const Offset(0, -400));
          await tester.pumpAndSettle();
          expectNoLayoutErrors(tester);
        }
      });
    }
  }
}

class _FakeProfileRepository implements ProfileRepository {
  @override
  Future<List<String>> getAvailableSkills() async => const [
        'Drible',
        'Passe longo',
        'Finalizacao de fora da area',
        'Lideranca em campo',
        'Cabeceio',
        'Velocidade',
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
