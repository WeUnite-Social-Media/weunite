import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/presentation/widgets/opportunity_card.dart';

import '../../helpers/large_text.dart';

const _athlete = AppUser(
  id: 1,
  name: 'Alice',
  username: 'alice',
  email: 'alice@weunite.com',
  role: 'ATHLETE',
);

const _club = AppUser(
  id: 9,
  name: 'Santos FC',
  username: 'santosfc',
  email: 'clube@weunite.com',
  role: 'COMPANY',
);

final _opportunity = Opportunity(
  id: 1,
  title: 'Sereias da Vila - Seletiva Feminina Sub-17 para a temporada 2027',
  description: 'Procuramos atletas para a categoria de base. ' * 8,
  companyName: 'Santos Futebol Clube - Departamento de Base Feminino',
  companyId: 9,
  companyUsername: 'santosfc_base_feminina_oficial',
  dateEnd: DateTime.utc(2027, 2, 15),
  location: 'Centro de Treinamento Rei Pele, Santos - Sao Paulo',
  skills: const [
    'Drible',
    'Passe longo',
    'Finalizacao de fora da area',
    'Lideranca',
  ],
  subscribersCount: 123456,
  isSaved: true,
  isSubscribed: true,
);

/// The opportunity card and its detail sheet with large text on narrow
/// phones, for an athlete (save/apply) and for the owning club
/// (edit/delete/candidates).
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required double width,
    required AppUser viewer,
    required Widget child,
    bool scrollable = true,
  }) async {
    useLargeTextPhone(tester, width: width, height: scrollable ? 1400 : 640);
    final authCubit = AuthCubit(_FakeAuthRepository(viewer), SessionEvents());
    addTearDown(authCubit.close);
    await authCubit.restoreSession();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: BlocProvider.value(
          value: authCubit,
          // The card sits in a list; the detail sheet scrolls by itself.
          child: Scaffold(
            body: scrollable ? SingleChildScrollView(child: child) : child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final width in kNarrowPhoneWidths) {
    for (final viewer in [_athlete, _club]) {
      group(
          'at ${width.toInt()}dp, text scale $kLargeTextScale, '
          'seen by ${viewer.role}', () {
        testWidgets('card', (tester) async {
          await pump(
            tester,
            width: width,
            viewer: viewer,
            child: OpportunityCard(
              opportunity: _opportunity,
              onToggleSaved: () {},
              onToggleSubscription: () {},
              onOpenDetail: () {},
              onEdit: () {},
              onDelete: () {},
              onViewCandidates: () {},
            ),
          );
          expectNoLayoutErrors(tester);
        });

        testWidgets('detail', (tester) async {
          await pump(
            tester,
            width: width,
            viewer: viewer,
            scrollable: false,
            child: OpportunityDetailSheet(
              opportunity: _opportunity,
              onToggleSaved: () {},
              onToggleSubscription: () {},
              onEdit: () {},
              onDelete: () {},
              onViewCandidates: () {},
            ),
          );
          expectNoLayoutErrors(tester);
        });
      });
    }
  }
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this.currentUser);

  @override
  final AppUser currentUser;

  @override
  Future<AppUser?> restoreSession() async => currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
