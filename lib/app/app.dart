import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/settings/app_settings.dart';
import '../features/home/presentation/splash_screen.dart';
import 'theme.dart';
import 'tone.dart';

class HoppyLudoApp extends ConsumerWidget {
  const HoppyLudoApp({super.key, this.home});

  /// Overridable for tests.
  final Widget? home;

  static final _light = buildAppTheme();
  static final _darkTheme = buildAppTheme(dark: true);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return MaterialApp(
      title: 'Hoppy Ludo 3D',
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _darkTheme,
      themeMode: mode,
      // Toned colours switch at once, so the theme does not cross-fade.
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => ToneScope(
        dark: switch (mode) {
          ThemeMode.light => false,
          ThemeMode.dark => true,
          ThemeMode.system => MediaQuery.platformBrightnessOf(context) == Brightness.dark,
        },
        child: child!,
      ),
      home: home ?? const SplashScreen(),
    );
  }
}
