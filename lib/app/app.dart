import 'package:flutter/material.dart';

import '../features/home/presentation/splash_screen.dart';
import 'theme.dart';

class HoppyLudoApp extends StatelessWidget {
  const HoppyLudoApp({super.key, this.home});

  /// Overridable for tests.
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hoppy Ludo 3D',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: home ?? const SplashScreen(),
    );
  }
}
