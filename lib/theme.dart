import 'package:flutter/material.dart';

class KColors {
  static const bg = Color(0xFF0A0314);
  static const bgDeep = Color(0xFF14062B);
  static const purple = Color(0xFF7C2CFF);
  static const purpleSoft = Color(0xFFB36BFF);
  static const gold = Color(0xFFFFC21A);
  static const goldSoft = Color(0xB3FFC21A);
  static const glass = Color(0x73140A28);
  static const glassBorder = Color(0x33FFFFFF);
  static const textDim = Color(0xB3FFFFFF);
  static const ink = Color(0xFF1A0B33);
}

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: KColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: KColors.purple,
      secondary: KColors.gold,
      surface: KColors.bgDeep,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
  );
}
