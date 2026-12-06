import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment_liker.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/feed/presentation/cubit/create_post_cubit.dart';

class _FakeFeedRepository implements FeedRepository {
  _FakeFeedRepository({this.createPostThrows = false});

  final bool createPostThrows;
  final createPostCalls = <({String content, String? mediaPath})>[];

  @override
  Future<List<Post>> getTimeline({int page = 0}) async => const [];

  @override
  Future<List<Comment>> getMyComments({int page = 0}) async => const [];

  @override
  Future<List<Comment>> getUserComments({
    required int userId,
    int page = 0,
  }) async =>
      const [];

  @override
  Future<void> toggleCommentLike({required int commentId}) async {}

  @override
  Future<List<CommentLiker>> getCommentLikes({required int commentId}) async =>
      const [];

  @override
  Future<void> updateComment({
    required int commentId,
    required String content,
  }) async {}

  @override
  Future<void> deleteComment({required int commentId}) async {}

  @override
  Future<Post> getPost({required int postId}) async =>
      throw UnimplementedError();

  @override
  Future<List<Post>> getMyPosts({int page = 0}) async => const [];

  @override
  Future<List<Post>> getUserPosts({required int userId, int page = 0}) async =>
      const [];

  @override
  Future<List<Post>> searchPosts({required String query, int page = 0}) async =>
      const [];

  @override
  Future<void> createPost({required String content, String? mediaPath}) async {
    createPostCalls.add((content: content, mediaPath: mediaPath));
    if (createPostThrows) {
      throw const AppException('Nao foi possivel publicar.');
    }
  }

  @override
  Future<void> toggleLike({required int postId}) async {}

  @override
  Future<List<Comment>> getComments({
    required int postId,
    int page = 0,
  }) async =>
      const [];

  @override
  Future<void> createComment({
    required int postId,
    required String content,
  }) async {}
}

void main() {
  group('CreatePostCubit.submit', () {
    blocTest<CreatePostCubit, CreatePostState>(
      'emits isSuccess when the repository call succeeds',
      build: () => CreatePostCubit(_FakeFeedRepository()),
      act: (cubit) => cubit.submit(content: 'Ola mundo'),
      expect: () => const [
        CreatePostState(isSubmitting: true),
        CreatePostState(isSuccess: true),
      ],
    );

    blocTest<CreatePostCubit, CreatePostState>(
      'emits errorMessage when the repository call fails',
      build: () => CreatePostCubit(_FakeFeedRepository(createPostThrows: true)),
      act: (cubit) => cubit.submit(content: 'Ola mundo'),
      expect: () => const [
        CreatePostState(isSubmitting: true),
        CreatePostState(errorMessage: 'Nao foi possivel publicar.'),
      ],
    );

    final withImage = _FakeFeedRepository();
    blocTest<CreatePostCubit, CreatePostState>(
      'sends the selected image path with the post',
      build: () => CreatePostCubit(withImage),
      act: (cubit) async {
        cubit.selectMedia('/tmp/foto.jpg');
        await cubit.submit(content: 'Com foto');
      },
      expect: () => const [
        CreatePostState(mediaPath: '/tmp/foto.jpg'),
        CreatePostState(isSubmitting: true, mediaPath: '/tmp/foto.jpg'),
        CreatePostState(isSuccess: true, mediaPath: '/tmp/foto.jpg'),
      ],
      verify: (_) {
        expect(withImage.createPostCalls, [
          (content: 'Com foto', mediaPath: '/tmp/foto.jpg'),
        ]);
      },
    );

    test('flags a picked video file', () {
      const video = CreatePostState(mediaPath: '/tmp/clipe.mp4');
      const image = CreatePostState(mediaPath: '/tmp/foto.jpg');
      expect(video.hasVideo, isTrue);
      expect(image.hasVideo, isFalse);
      expect(const CreatePostState().hasVideo, isFalse);
    });

    final imageOnly = _FakeFeedRepository();
    blocTest<CreatePostCubit, CreatePostState>(
      'asks for a caption instead of sending an image without text',
      build: () => CreatePostCubit(imageOnly),
      act: (cubit) async {
        cubit.selectMedia('/tmp/foto.png');
        await cubit.submit(content: '   ');
      },
      skip: 1,
      expect: () => const [
        CreatePostState(
          mediaPath: '/tmp/foto.png',
          errorMessage: 'Escreva uma legenda para publicar.',
        ),
      ],
      verify: (_) => expect(imageOnly.createPostCalls, isEmpty),
    );

    final empty = _FakeFeedRepository();
    blocTest<CreatePostCubit, CreatePostState>(
      'asks for a caption when there is neither text nor media',
      build: () => CreatePostCubit(empty),
      act: (cubit) => cubit.submit(content: ''),
      expect: () => const [
        CreatePostState(errorMessage: 'Escreva uma legenda para publicar.'),
      ],
      verify: (_) => expect(empty.createPostCalls, isEmpty),
    );

    final tooLong = _FakeFeedRepository();
    blocTest<CreatePostCubit, CreatePostState>(
      'rejects a caption longer than kMaxPostTextLength',
      build: () => CreatePostCubit(tooLong),
      act: (cubit) => cubit.submit(content: 'a' * (kMaxPostTextLength + 1)),
      expect: () => const [
        CreatePostState(
          errorMessage: 'A legenda deve ter no maximo 500 caracteres.',
        ),
      ],
      verify: (_) => expect(tooLong.createPostCalls, isEmpty),
    );

    final removed = _FakeFeedRepository();
    blocTest<CreatePostCubit, CreatePostState>(
      'does not send an image that was removed before publishing',
      build: () => CreatePostCubit(removed),
      act: (cubit) async {
        cubit
          ..selectMedia('/tmp/foto.jpg')
          ..removeMedia();
        await cubit.submit(content: 'Sem foto');
      },
      verify: (_) {
        expect(removed.createPostCalls.single.mediaPath, isNull);
      },
    );
  });
}
