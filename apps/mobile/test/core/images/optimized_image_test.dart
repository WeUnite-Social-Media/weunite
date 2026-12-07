import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/images/optimized_image.dart';

void main() {
  const base = 'https://res.cloudinary.com/demo/image/upload';

  test('inserts transformation before the version segment', () {
    expect(
      optimizedImageUrl('$base/v123/a/b.jpg', width: 750),
      '$base/w_800,c_limit,q_auto,f_auto/v123/a/b.jpg',
    );
  });

  test('keeps urls that already have a transformation', () {
    final url = '$base/w_200,c_fill/v1/a.jpg';
    expect(optimizedImageUrl(url, width: 750), url);
  });

  test('ignores non-cloudinary urls', () {
    const url = 'https://example.com/a.jpg';
    expect(optimizedImageUrl(url, width: 750), url);
  });

  test('buckets and clamps widths', () {
    expect(bucketWidth(1), 100);
    expect(bucketWidth(801), 900);
    expect(bucketWidth(5000), 2048);
  });
  group('videoPosterUrl', () {
    const video = 'https://res.cloudinary.com/demo/video/upload';

    test('asks Cloudinary for a sized JPEG of the first frame', () {
      expect(
        videoPosterUrl('$video/v123/posts/7/clipe.mp4', width: 750),
        '$video/so_0,w_800,c_limit,q_auto/v123/posts/7/clipe.jpg',
      );
    });

    test('drops the query string and handles a missing extension', () {
      expect(
        videoPosterUrl('$video/v1/clipe?_a=x', width: 100),
        '$video/so_0,w_100,c_limit,q_auto/v1/clipe.jpg',
      );
    });

    test('has no poster for images or videos hosted elsewhere', () {
      expect(videoPosterUrl('$base/v1/a.jpg', width: 100), isNull);
      expect(videoPosterUrl('https://example.com/a.mp4', width: 100), isNull);
    });
  });

  group('resizedNetworkImage', () {
    Future<ImageProvider> resolve(WidgetTester tester, double width) async {
      late ImageProvider provider;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 3),
          child: Builder(
            builder: (context) {
              provider = resizedNetworkImage(
                context,
                '$base/v1/a.jpg',
                logicalWidth: width,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return provider;
    }

    testWidgets('decodes at logical width x device pixel ratio',
        (tester) async {
      final provider = await resolve(tester, 100);
      expect(provider, isA<ResizeImage>());
      final resize = provider as ResizeImage;
      expect(resize.width, 300);
      expect(
        (resize.imageProvider as NetworkImage).url,
        '$base/w_300,c_limit,q_auto,f_auto/v1/a.jpg',
      );
    });

    testWidgets('falls back to the original image for unusable widths',
        (tester) async {
      for (final width in [0.0, -1.0, double.infinity, double.nan]) {
        final provider = await resolve(tester, width);
        expect(provider, isA<NetworkImage>(), reason: 'width $width');
        expect((provider as NetworkImage).url, '$base/v1/a.jpg');
      }
    });
  });
}
