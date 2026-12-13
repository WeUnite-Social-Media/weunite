import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/send_reset_password_screen.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/signup_screen.dart';

/// Login, sign-up and "Esqueceu sua senha?" for screen-reader users:
/// labelled controls, 48dp tap targets and readable secondary text.
void main() {
  late SessionEvents sessionEvents;
  late AuthCubit cubit;

  setUp(() {
    sessionEvents = SessionEvents();
    cubit = AuthCubit(_Auth(), sessionEvents);
  });

  tearDown(() async {
    await cubit.close();
    sessionEvents.dispose();
  });

  Future<void> pumpAt(WidgetTester tester, String location) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(
          path: '/signup',
          builder: (_, state) => SignUpScreen(
            initialTab: state.uri.queryParameters['tab'] == 'company'
                ? SignUpTab.company
                : SignUpTab.athlete,
          ),
        ),
        GoRoute(
          path: '/send-reset-password',
          builder: (_, __) => const SendResetPasswordScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final location in [
    '/login',
    '/signup',
    '/signup?tab=company',
    '/send-reset-password',
  ]) {
    testWidgets('$location meets the a11y guidelines', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpAt(tester, location);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }

  testWidgets(
      'the terms row is one checkbox that announces and toggles its state',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAt(tester, '/signup');

    final terms = find.bySemanticsLabel(
      'Aceito os termos para criar minha conta.',
    );
    expect(
      tester.getSemantics(terms),
      isSemantics(hasCheckedState: true, isChecked: false),
    );

    tester.semantics.tap(
      find.semantics.byLabel('Aceito os termos para criar minha conta.'),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(terms),
      isSemantics(hasCheckedState: true, isChecked: true),
    );
    expect(
      tester.getSemantics(find.text('Ler termos e condições')),
      isSemantics(isLink: true),
    );
    handle.dispose();
  });

  testWidgets('"clube" and "atleta" are links and the logo is an image',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAt(tester, '/login');

    for (final link in ['clube', 'atleta']) {
      expect(tester.getSemantics(find.text(link)), isSemantics(isLink: true));
    }
    expect(
      tester.getSemantics(find.bySemanticsLabel('Logo WeUnite')),
      isSemantics(isImage: true),
    );
    handle.dispose();
  });
}

class _Auth implements AuthRepository {
  @override
  AppUser? get currentUser => null;
  @override
  Future<AppUser?> restoreSession() async => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
