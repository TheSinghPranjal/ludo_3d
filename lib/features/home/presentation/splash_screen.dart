import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/settings/app_settings.dart';
import '../../game/rendering/preview_scene.dart';
import 'home_screen.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..forward().whenComplete(_go);

  bool _left = false;

  void _go() {
    if (!mounted || _left) return;
    _left = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => const HomeScreen(),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final character = ref.watch(settingsProvider).characterId;
    return Scaffold(
      backgroundColor: AppColors.leaf,
      body: GestureDetector(
        onTap: _go,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = Curves.easeOutBack.transform((_c.value * 2).clamp(0, 1));
            final bar = (_c.value * 1.1).clamp(0.0, 1.0);
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: 0.6 + 0.4 * t,
                    child: SizedBox(
                      width: 220,
                      height: 220,
                      child: Preview3D.character(characterId: character, teamColor: 0xFFD9463E),
                    ),
                  ),
                  Opacity(
                    opacity: t.clamp(0, 1),
                    child: const Text(
                      'Hoppy Ludo 3D',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Roll · Hop · Capture · Home',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    width: 200,
                    height: 10,
                    decoration: BoxDecoration(color: AppColors.leafDark, borderRadius: BorderRadius.circular(5)),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: bar,
                      child: Container(
                        decoration: BoxDecoration(color: AppColors.sun, borderRadius: BorderRadius.circular(5)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
