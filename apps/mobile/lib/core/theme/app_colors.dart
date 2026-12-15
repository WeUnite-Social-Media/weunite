import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  static const background = Color(0xFFEEEEEE);
  static const foreground = Color(0xFF0A0A0A);
  static const card = Color(0xFFFFFFFF);
  static const muted = Color(0xFFF5F5F5);
  // #6B6B6B (was #737373, as in the web): 4.6:1 on `background`. WCAG AA
  // asks 4.5:1 for body text, and #737373 on #EEEEEE gave 4.09:1.
  static const mutedForeground = Color(0xFF6B6B6B);
  static const primary = Color(0xFF171717);
  static const primaryForeground = Color(0xFFFAFAFA);
  static const accentGreen = Color(0xFF22C55E);

  /// Text on light green surfaces (tags, badges): accentGreen itself is too
  /// light to read there. green-800 on [accentGreenSurface] is ~7:1.
  static const accentGreenStrong = Color(0xFF166534);
  static const accentGreenSurface = Color(0xFFDCFCE7);

  /// Read receipt tick. Blue instead of the brand green: on the light green
  /// bubble of my own messages a green tick is nearly invisible at 12px.
  static const readReceipt = Color(0xFF1D7BF5);

  static const border = Color(0xFFE5E5E5);
  static const destructive = Color(0xFFE7000B);
  static const sidebar = Color(0xFFFFFFFF);
}
