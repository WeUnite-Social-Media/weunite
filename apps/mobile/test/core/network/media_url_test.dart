import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/network/media_url.dart';

void main() {
  final api = Uri.parse('http://10.0.2.2:18080/api');

  group('resolveMediaUrl', () {
    test('completes a relative chat attachment path with the API origin', () {
      expect(
        resolveMediaUrl('/uploads/chat/1/2/abc.png', apiBase: api),
        'http://10.0.2.2:18080/uploads/chat/1/2/abc.png',
      );
    });

    test('rewrites a loopback upload URL onto the API origin', () {
      expect(
        resolveMediaUrl(
          'http://127.0.0.1:18080/uploads/profile/abc.png',
          apiBase: api,
        ),
        'http://10.0.2.2:18080/uploads/profile/abc.png',
      );
      expect(
        resolveMediaUrl(
          'http://localhost:8080/uploads/posts/abc.jpg?v=2',
          apiBase: api,
        ),
        'http://10.0.2.2:18080/uploads/posts/abc.jpg?v=2',
      );
    });

    test('leaves Cloudinary and other https URLs untouched', () {
      const cloudinary = 'https://res.cloudinary.com/demo/image/upload/a.png';
      expect(resolveMediaUrl(cloudinary, apiBase: api), cloudinary);
    });

    test('leaves non-loopback hosts and non-upload loopback paths untouched',
        () {
      const lan = 'http://192.168.15.5:18080/uploads/posts/a.png';
      const other = 'http://127.0.0.1:18080/api/users/1';
      expect(resolveMediaUrl(lan, apiBase: api), lan);
      expect(resolveMediaUrl(other, apiBase: api), other);
    });

    test('does not treat a protocol-relative URL as a path', () {
      const value = '//cdn.example.com/a.png';
      expect(resolveMediaUrl(value, apiBase: api), value);
    });

    test('keeps the original URL when there is no usable API base', () {
      const value = '/uploads/a.png';
      expect(resolveMediaUrl(value, apiBase: Uri.parse('/api')), value);
    });
  });

  group('isVideoMediaUrl', () {
    test('detects video files by extension, ignoring case and query', () {
      expect(isVideoMediaUrl('http://h/uploads/posts/a.mp4'), isTrue);
      expect(isVideoMediaUrl('http://h/uploads/posts/a.WEBM?x=1'), isTrue);
      expect(isVideoMediaUrl('http://h/uploads/posts/a.mov'), isTrue);
    });

    test('does not flag images', () {
      expect(isVideoMediaUrl('http://h/uploads/posts/a.png'), isFalse);
      expect(isVideoMediaUrl('http://h/uploads/posts/a.jpg'), isFalse);
    });
  });
}
