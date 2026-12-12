import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/features/feed/data/feed_models.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';

import '../../fixtures/api_payloads.dart';

/// The shared fixture with [overrides]; a null override drops the key, the
/// way the API omits null fields.
Post _summary(Map<String, Object?> overrides) {
  final json = {...feedPostSummaryJson, ...overrides}
    ..removeWhere((key, value) => value == null);
  return FeedPostSummaryDto.fromJson(json).toEntity();
}

void main() {
  group('post media type', () {
    test('a VIDEO summary is a video even when its URL says nothing', () {
      final post = _summary({
        'imageUrl': 'https://cdn.example.com/media/clip',
        'mediaType': 'VIDEO',
      });

      expect(post.hasVideo, isTrue);
    });

    test('an IMAGE summary stays an image whatever its URL looks like', () {
      final post = _summary({
        'imageUrl': 'https://cdn.example.com/video/upload/poster.mp4',
        'mediaType': 'IMAGE',
      });

      expect(post.hasVideo, isFalse);
    });

    test('without mediaType (older API) the URL still decides', () {
      final video = _summary({
        'imageUrl': 'https://res.cloudinary.com/x/video/upload/v1/clip.mp4',
        'mediaType': null,
      });
      final image = _summary({
        'imageUrl': 'https://example.com/post.png',
        'mediaType': null,
      });

      expect(video.hasVideo, isTrue);
      expect(image.hasVideo, isFalse);
    });

    test('an unknown mediaType is rejected like any malformed field', () {
      expect(
        () => _summary({'mediaType': 'GIF'}),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('the post detail DTO carries mediaType too', () {
      final post = PostDetailDto.fromJson({
        'id': '10',
        'text': 'Treino',
        'imageUrl': 'https://cdn.example.com/media/clip',
        'mediaType': 'VIDEO',
        'likes': const [],
        'comments': const [],
        'createdAt': '2026-09-15T12:00:00Z',
        'user': userSummaryJson,
      }).toEntity(viewerId: null);

      expect(post.hasVideo, isTrue);
    });

    test('editing keeps the saved media type with the saved media', () {
      final before = _summary({'imageUrl': 'https://example.com/post.png'});
      final edited = before.copyWith(
        mediaUrl: 'https://cdn.example.com/media/clip',
        mediaType: PostMediaType.video,
      );

      expect(edited.hasVideo, isTrue);
    });
  });
}
