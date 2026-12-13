import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/theme/app_theme.dart';
import 'package:weunite_mobile/core/widgets/app_bottom_nav.dart';

import '../../helpers/large_text.dart';

/// The bottom navigation (four labelled tabs, chat badge) with large text on
/// narrow phones, with each tab selected.
void main() {
  for (final width in kNarrowPhoneWidths) {
    for (final tab in AppTab.values) {
      testWidgets(
          'bottom nav with ${tab.name} selected fits at ${width.toInt()}dp '
          'with text scale $kLargeTextScale', (tester) async {
        useLargeTextPhone(tester, width: width);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              bottomNavigationBar: AppBottomNav(
                currentTab: tab,
                onTabSelected: (_) {},
                chatUnreadCount: 120,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expectNoLayoutErrors(tester);
      });
    }
  }
}
