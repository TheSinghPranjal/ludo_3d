import 'package:flutter/material.dart';

/// Floating banner (Six!, captured!, bonus roll...).
class BannerToast extends StatelessWidget {
  const BannerToast({super.key, required this.text, required this.color});
  final String? text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: c),
      child: text == null
          ? const SizedBox.shrink()
          : Container(
              key: ValueKey(text),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 4))],
              ),
              child: Text(text!,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: 0.5)),
            ),
    );
  }
}
