import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/presentation/widgets/post_card.dart';
import 'package:weunite_mobile/features/feed/presentation/widgets/post_video.dart';

const _videoUrl = 'https://res.cloudinary.com/demo/video/upload/v1/clipe.mp4';

void main() {
  late AuthCubit authCubit;

  setUp(() => authCubit = AuthCubit(_FakeAuthRepository(), SessionEvents()));
  tearDown(() => authCubit.close());

  Future<void> pumpCard(
    WidgetTester tester, {
    required String mediaUrl,
    required VideoControllerFactory factory,
  }) {
    return tester.pumpWidget(
      BlocProvider.value(
        value: authCubit,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PostCard(
                post: Post(
                  id: 1,
                  content: 'Olha o gol',
                  authorName: 'Autor',
                  authorUsername: 'autor',
                  createdAt: DateTime(2026),
                  mediaUrl: mediaUrl,
                ),
                videoControllerFactory: factory,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a video post shows a play button and loads nothing until tapped',
      (tester) async {
    final requested = <Uri>[];
    await pumpCard(
      tester,
      mediaUrl: _videoUrl,
      factory: (url) {
        requested.add(url);
        return _FailingController(url);
      },
    );

    expect(find.byType(PostVideo), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(requested, isEmpty);
  });

  testWidgets('a video that fails to load shows a retry message, not a crash',
      (tester) async {
    final requested = <Uri>[];
    await pumpCard(
      tester,
      mediaUrl: _videoUrl,
      factory: (url) {
        requested.add(url);
        return _FailingController(url);
      },
    );

    await tester.tap(find.byType(PostVideo));
    await tester.pump();
    await tester.pump();

    expect(requested, [Uri.parse(_videoUrl)]);
    expect(
      find.textContaining('Nao foi possivel carregar o video'),
      findsOneWidget,
    );

    // Tapping again retries with a fresh player.
    await tester.tap(find.byType(PostVideo));
    await tester.pump();
    await tester.pump();
    expect(requested, hasLength(2));
  });

  testWidgets('an image post does not use the video player', (tester) async {
    await pumpCard(
      tester,
      mediaUrl: 'https://res.cloudinary.com/demo/image/upload/v1/foto.jpg',
      factory: (url) => fail('no player for images'),
    );

    expect(find.byType(PostVideo), findsNothing);
  });
}

/// A player whose platform side never answers: `initialize` fails like a
/// broken URL or no network would.
class _FailingController extends VideoPlayerController {
  _FailingController(super.url) : super.networkUrl();

  @override
  Future<void> initialize() async => throw Exception('sem rede');

  @override
  // ignore: must_call_super
  Future<void> dispose() async {}
}

class _FakeAuthRepository extends Fake implements AuthRepository {}
