import 'package:flutter/widgets.dart';

final _cloudinaryUpload =
    RegExp(r'^(https?://res\.cloudinary\.com/[^/]+/image/upload/)(.*)$');

/// Matches a transformation segment such as `w_300,c_limit` (but not a
/// version segment such as `v1712345` or a plain public id).
final _transformSegment = RegExp(r'^[a-z]{1,3}_[^/]*$');

/// Rounds [width] up to a multiple of 100 so nearby layout widths share the
/// same Cloudinary derivative (better CDN/image-cache hit rate).
int bucketWidth(num width) => ((width / 100).ceil() * 100).clamp(100, 2048);

/// Inserts `w_<width>,c_limit,q_auto,f_auto` into a Cloudinary delivery URL.
/// Non-Cloudinary URLs and URLs that already carry a transformation are
/// returned unchanged.
String optimizedImageUrl(String url, {required num width}) {
  final match = _cloudinaryUpload.firstMatch(url);
  if (match == null) {
    return url;
  }
  final rest = match.group(2)!;
  if (_transformSegment.hasMatch(rest.split('/').first)) {
    return url;
  }
  return '${match.group(1)}w_${bucketWidth(width)},c_limit,q_auto,f_auto/$rest';
}

/// Network image decoded no larger than [logicalWidth] x device pixel ratio,
/// served through [optimizedImageUrl].
///
/// A width that isn't a positive finite number (an unbounded or collapsed
/// layout) falls back to the original image: `ResizeImage` asserts on a
/// non-positive width and `double.infinity.ceil()` throws.
ImageProvider resizedNetworkImage(
  BuildContext context,
  String url, {
  required double logicalWidth,
}) {
  if (!logicalWidth.isFinite || logicalWidth <= 0) {
    return NetworkImage(url);
  }
  final pixels = (logicalWidth * MediaQuery.devicePixelRatioOf(context)).ceil();
  return ResizeImage(
    NetworkImage(optimizedImageUrl(url, width: pixels)),
    width: pixels,
    allowUpscaling: false,
  );
}
