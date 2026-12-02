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
}
