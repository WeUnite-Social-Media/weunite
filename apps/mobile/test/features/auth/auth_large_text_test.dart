import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/send_reset_password_screen.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/signup_screen.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/verify_email_screen.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/verify_reset_token_screen.dart';

import '../../helpers/large_text.dart';

/// The login, sign-up and password screens with large text on narrow phones,
/// including the error messages that make the forms taller and wider.
void main() {
  late SessionEvents sessionEvents;
  late AuthCubit cubit;

  setUp(() {
    sessionEvents = SessionEvents();
    cubit = AuthCubit(_FailingAuthRepository(), sessionEvents);
  });

  tearDown(() async {
    await cubit.close();
    sessionEvents.dispose();
  });

  Future<void> pumpAt(
    WidgetTester tester,
    String location, {
    required double width,
  }) async {
    useLargeTextPhone(tester, width: width);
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
        GoRoute(
          path: '/verify-reset-token',
          builder: (_, __) => const VerifyResetTokenScreen(email: _longEmail),
        ),
        GoRoute(
          path: '/reset-password',
          builder: (_, __) =>
              const ResetPasswordScreen(email: _longEmail, code: '123456'),
        ),
        GoRoute(
          path: '/verify-email',
          builder: (_, __) => const VerifyEmailScreen(email: _longEmail),
        ),
      ],
    );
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

  /// Taps the screen's main button (scrolling to it first) so the field
  /// validators and the API error show up too.
  Future<void> submit(WidgetTester tester, String label) async {
    final button = find.text(label);
    await tester.ensureVisible(button.last);
    await tester.pumpAndSettle();
    await tester.tap(button.last);
    await tester.pumpAndSettle();
  }

  for (final width in kNarrowPhoneWidths) {
    group('at ${width.toInt()}dp with text scale $kLargeTextScale', () {
      testWidgets('login, with the API error', (tester) async {
        await pumpAt(tester, '/login', width: width);
        expectNoLayoutErrors(tester);

        await tester.enterText(find.byType(TextFormField).first, 'joaosilva');
        await tester.enterText(find.byType(TextFormField).last, 'senha123');
        await submit(tester, 'Entrar');
        expect(find.byType(SnackBar), findsOneWidget);
        expectNoLayoutErrors(tester);
      });

      for (final tab in ['athlete', 'company']) {
        testWidgets('sign-up ($tab), with every field error', (tester) async {
          await pumpAt(tester, '/signup?tab=$tab', width: width);
          expectNoLayoutErrors(tester);

          await submit(tester, 'Cadastrar');
          expectNoLayoutErrors(tester);
        });
      }

      testWidgets('forgot password, code and new password', (tester) async {
        await pumpAt(tester, '/send-reset-password', width: width);
        await submit(tester, 'Confirmar');
        expectNoLayoutErrors(tester);

        await pumpAt(tester, '/verify-reset-token', width: width);
        expectNoLayoutErrors(tester);

        await pumpAt(tester, '/reset-password', width: width);
        await submit(tester, 'Redefinir');
        expectNoLayoutErrors(tester);
      });

      testWidgets('e-mail verification', (tester) async {
        await pumpAt(tester, '/verify-email', width: width);
        expectNoLayoutErrors(tester);
      });
    });
  }
}

const _longEmail = 'maria.fernanda.dos.santos.oliveira@provedor-exemplo.com.br';
const _apiError = 'Usuario ou senha invalidos';

class _FailingAuthRepository implements AuthRepository {
  @override
  AppUser? get currentUser => null;

  @override
  Future<AppUser?> restoreSession() async => null;

  @override
  Future<AppUser> login({
    required String username,
    required String password,
  }) async =>
      throw const AppException(_apiError);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<String?>.value('Nao foi possivel concluir agora.');
}
