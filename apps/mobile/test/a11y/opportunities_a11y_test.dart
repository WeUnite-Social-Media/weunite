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

import '../helpers/fake_network_images.dart';

const _athlete = AppUser(
  id: 1,
  name: 'Alice',
  username: 'alice',
  email: 'a@a.com',
  role: 'ATHLETE',
);

const _club = AppUser(
  id: 9,
  name: 'Santos FC',
  username: 'santos',
  email: 's@s.com',
  role: 'COMPANY',
);

Opportunity _opportunity({bool saved = false, bool subscribed = false}) =>
    Opportunity(
      id: 1,
      title: 'Peneira Sub-17',
      description: 'Procuramos atletas para a base.',
      companyName: 'Santos FC',
      companyId: 9,
      companyAvatar: 'https://res.cloudinary.com/demo/image/upload/v1/s.jpg',
      dateEnd: DateTime.utc(2027, 2, 15),
      location: 'Santos - SP',
      skills: const ['Drible', 'Velocidade'],
      subscribersCount: 12,
      isSaved: saved,
      isSubscribed: subscribed,
    );

/// Opportunity card and detail for screen-reader users, seen by an athlete
/// (save / apply) and by the owning club (edit / delete / candidates).
void main() {
  setUpAll(useFakeNetworkImages);

  Future<void> pump(
    WidgetTester tester, {
    required AppUser viewer,
    required Widget child,
    bool scrollable = true,
  }) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthCubit(_Auth(viewer), SessionEvents());
    addTearDown(auth.close);
    await auth.restoreSession();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: BlocProvider.value(
          value: auth,
          child: Scaffold(
            body: scrollable ? SingleChildScrollView(child: child) : child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> expectGuidelines(WidgetTester tester) async {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  for (final viewer in [_athlete, _club]) {
    testWidgets('card meets the a11y guidelines (${viewer.role})',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        viewer: viewer,
        child: OpportunityCard(
          opportunity: _opportunity(),
          onToggleSaved: () {},
          onToggleSubscription: () {},
          onOpenDetail: () {},
          onEdit: () {},
          onDelete: () {},
          onViewCandidates: () {},
        ),
      );
      await expectGuidelines(tester);
      handle.dispose();
    });

    testWidgets('detail meets the a11y guidelines (${viewer.role})',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        viewer: viewer,
        scrollable: false,
        child: OpportunityDetailSheet(
          opportunity: _opportunity(),
          onToggleSaved: () {},
          onToggleSubscription: () {},
          onEdit: () {},
          onDelete: () {},
          onViewCandidates: () {},
        ),
      );
      await expectGuidelines(tester);
      handle.dispose();
    });
  }

  for (final saved in [false, true]) {
    testWidgets('save and apply say what they will do (saved: $saved)',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        viewer: _athlete,
        child: OpportunityCard(
          opportunity: _opportunity(saved: saved, subscribed: saved),
          onToggleSaved: () {},
          onToggleSubscription: () {},
          onOpenDetail: () {},
        ),
      );

      expect(
        find.byTooltip(saved ? 'Remover dos salvos' : 'Salvar oportunidade'),
        findsOneWidget,
      );
      expect(
        find.text(saved ? 'Cancelar candidatura' : 'Candidatar-se'),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.text('Santos FC')),
        isSemantics(isLink: true),
      );
      handle.dispose();
    });
  }
}

class _Auth implements AuthRepository {
  _Auth(this.currentUser);

  @override
  final AppUser currentUser;

  @override
  Future<AppUser?> restoreSession() async => currentUser;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
