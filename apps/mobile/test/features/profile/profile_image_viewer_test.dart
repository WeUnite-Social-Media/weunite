import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/features/profile/domain/entities/profile.dart';
import 'package:weunite_mobile/features/profile/presentation/widgets/profile_header.dart';
import 'package:weunite_mobile/features/profile/presentation/widgets/profile_image_viewer.dart';

const _club = Profile(
  id: 9,
  name: 'Clube Uniao',
  username: 'clubeuniao',
  role: 'COMPANY',
  profileImg: 'https://res.cloudinary.com/demo/image/upload/v1/logo.png',
  bannerImg: 'https://res.cloudinary.com/demo/image/upload/v1/capa.png',
);

Future<void> _pumpHeader(WidgetTester tester, Profile profile) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: ProfileHeader(profile: profile)),
      ),
    ),
  );
}

void main() {
  testWidgets('tapping the banner opens it full screen with the club info',
      (tester) async {
    await _pumpHeader(tester, _club);

    await tester.tap(find.bySemanticsLabel('Capa de Clube Uniao'));
    await tester.pumpAndSettle();

    final viewer = find.byType(ProfileImageViewer);
    expect(viewer, findsOneWidget);
    expect(
      tester.widget<ProfileImageViewer>(viewer).imageUrl,
      _club.bannerImg,
    );
    expect(
      find.descendant(of: viewer, matching: find.text('Foto de capa')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: viewer, matching: find.text('Clube Uniao')),
      findsOneWidget,
    );
    expect(find.text('@clubeuniao'), findsWidgets);

    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileImageViewer), findsNothing);
  });

  testWidgets('tapping the profile photo opens the photo', (tester) async {
    await _pumpHeader(tester, _club);

    await tester.tap(find.byType(CircleAvatar).first);
    await tester.pumpAndSettle();

    final viewer = find.byType(ProfileImageViewer);
    final opened = tester.widget<ProfileImageViewer>(viewer);
    expect(opened.imageUrl, _club.profileImg);
    expect(
      find.descendant(of: viewer, matching: find.text('Foto de perfil')),
      findsOneWidget,
    );
  });

  testWidgets('a profile without photo or banner opens nothing',
      (tester) async {
    await _pumpHeader(
      tester,
      const Profile(id: 1, name: 'Ana', username: 'ana', role: 'ATHLETE'),
    );

    await tester.tap(find.byType(CircleAvatar).first);
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileImageViewer), findsNothing);
  });
}
