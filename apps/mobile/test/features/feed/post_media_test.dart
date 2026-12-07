import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/post_media.dart';

void main() {
  group('isVideoUrl', () {
    test('detects Cloudinary video uploads, whatever the extension', () {
      expect(
        isVideoUrl('https://res.cloudinary.com/d/video/upload/v1/clipe'),
        isTrue,
      );
    });

    test('detects video extensions, ignoring case and query strings', () {
      expect(isVideoUrl('https://cdn.example.com/a.MP4'), isTrue);
      expect(isVideoUrl('https://cdn.example.com/a.mov?token=1'), isTrue);
      expect(isVideoUrl('https://cdn.example.com/a.webm'), isTrue);
    });

    test('treats images as images', () {
      expect(
        isVideoUrl('https://res.cloudinary.com/d/image/upload/v1/a.jpg'),
        isFalse,
      );
      expect(isVideoUrl('https://cdn.example.com/a.png'), isFalse);
      expect(isVideoUrl('https://cdn.example.com/mp4/a.png'), isFalse);
    });
  });

  test('isVideoFile looks at the picked file extension', () {
    expect(isVideoFile('/storage/DCIM/clipe.mp4'), isTrue);
    expect(isVideoFile(r'C:\videos\clipe.MOV'), isTrue);
    expect(isVideoFile('/storage/DCIM/foto.jpg'), isFalse);
    expect(isVideoFile('/storage/DCIM/sem_extensao'), isFalse);
  });

  test('Post.hasVideo follows the media URL', () {
    Post post(String? mediaUrl) => Post(
          id: 1,
          content: null,
          authorName: 'A',
          authorUsername: 'a',
          createdAt: DateTime(2026),
          mediaUrl: mediaUrl,
        );

    const cloudinary = 'https://res.cloudinary.com/d';
    expect(post('$cloudinary/video/upload/v1/a.mp4').hasVideo, isTrue);
    expect(post('$cloudinary/image/upload/v1/a.jpg').hasVideo, isFalse);
    expect(post(null).hasVideo, isFalse);
  });
}
