import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Text scale a person with "large text" turned on commonly ends up with.
const double kLargeTextScale = 1.3;

/// A common small Android phone and the narrowest width the app supports.
const List<double> kNarrowPhoneWidths = [360, 320];

/// Makes the test window a [width]-wide phone with [kLargeTextScale] text.
///
/// Goes through `tester.view`/`platformDispatcher` (what `MaterialApp`'s
/// `MediaQuery` reads), so any screen's own pump helper picks it up without
/// changes. Call it after a helper that sets its own `tester.view` size.
void useLargeTextPhone(
  WidgetTester tester, {
  required double width,
  double height = 640,
}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = kLargeTextScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Fails on any layout error (e.g. "A RenderFlex overflowed") raised while
/// the current frame was built.
void expectNoLayoutErrors(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}
