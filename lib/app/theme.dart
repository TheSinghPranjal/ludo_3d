import 'package:flutter/material.dart';

import 'tone.dart';

/// Brand palette for Hoppy Ludo 3D.
class AppColors {
  static const ink = Color(0xFF1F2430);
  static const inkSoft = Color(0xFF4A5060);
  static const leaf = Color(0xFF2E7D46);
  static const leafDark = Color(0xFF1E5A31);
  static const meadow = Color(0xFFEAF3E4);
  static const meadowDeep = Color(0xFFCFE6C2);
  static const sun = Color(0xFFF2C14E);
  static const card = Colors.white;
  static const line = Color(0xFFD5DECF);
}

/// Light by default; [dark] gives the same theme in night colours.
ThemeData buildAppTheme({bool dark = false}) {
  final ink = inkFor(AppColors.ink, dark: dark);
  final meadow = surfaceFor(AppColors.meadow, dark: dark);
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.leaf,
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: inkFor(AppColors.leaf, dark: dark),
      surface: meadow,
    ),
    scaffoldBackgroundColor: meadow,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink).copyWith(
          headlineMedium: TextStyle(fontWeight: FontWeight.w900, color: ink, fontSize: 26),
          titleLarge: TextStyle(fontWeight: FontWeight.w800, color: ink, fontSize: 20),
          titleMedium: TextStyle(fontWeight: FontWeight.w800, color: ink, fontSize: 16),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      foregroundColor: ink,
      titleTextStyle: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 22, color: ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 17),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        foregroundColor: ink,
        side: BorderSide(color: ink, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.leaf,
        selectedForegroundColor: Colors.white,
        textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800),
        minimumSize: const Size(44, 44),
      ),
    ),
    // Read on every build, so an open sheet follows a theme switch.
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: meadow, modalBackgroundColor: meadow),
    cardTheme: CardThemeData(
      color: surfaceFor(AppColors.card, dark: dark),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    sliderTheme: const SliderThemeData(activeTrackColor: AppColors.leaf, thumbColor: AppColors.leaf),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.leaf : null),
    ),
  );
}
