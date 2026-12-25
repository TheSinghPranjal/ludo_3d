import 'package:flutter/material.dart';

import '../../home/presentation/widgets/home_components.dart';
import '../domain/models/game_state.dart';

/// Player pill shown in the 2×2 grid at the top of the game screen.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({super.key, required this.player, required this.active, required this.finishProgress});
  final PlayerState player;
  final bool active;
  final int finishProgress;

  @override
  Widget build(BuildContext context) {
    final color = Color(player.color.argb);
    final light = Color(player.color.lightArgb);
    final home = player.finishedCount(finishProgress);
    final label = player.seat.isAi ? '${player.seat.name} · ${player.seat.difficulty.name}' : player.seat.name;
    return Semantics(
      label: '$label, ${player.color.label}, $home of 4 home${active ? ', current turn' : ''}',
      child: AnimatedScale(
        scale: active ? 1.04 : 1,
        duration: const Duration(milliseconds: 250),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: 58,
          padding: const EdgeInsets.fromLTRB(5, 4, 12, 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Color.lerp(light, Colors.white, active ? 0.35 : 0.6)!],
            ),
            border: Border.all(color: color, width: active ? 3.5 : 2.5),
            boxShadow: [
              BoxShadow(color: Color.lerp(color, Colors.black, 0.2)!.withValues(alpha: 0.7), offset: const Offset(0, 3)),
              if (active) BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 14),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [Colors.white, light]),
                  ),
                  child: ClipOval(child: Portrait(characterId: player.seat.characterId, teamColor: player.color.argb, showcase: true)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(player.seat.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF14213D))),
                    const SizedBox(height: 3),
                    Row(children: [
                      for (var i = 0; i < 4; i++)
                        Container(
                          width: 11,
                          height: 11,
                          margin: const EdgeInsets.only(right: 3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < home ? color : color.withValues(alpha: 0.25),
                          ),
                        ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Big ROLL button; shows the last rolled value as a die face while locked.
class DiceButton extends StatefulWidget {
  const DiceButton({super.key, required this.value, required this.enabled, required this.onTap, required this.color});
  final int? value;
  final bool enabled;
  final VoidCallback onTap;
  final Color color;

  @override
  State<DiceButton> createState() => _DiceButtonState();
}

class _DiceButtonState extends State<DiceButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final enabled = widget.enabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: enabled ? 'Roll dice' : 'Dice ${widget.value ?? ''}',
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          final s = enabled ? 1 + 0.05 * _pulse.value : 1.0;
          return Transform.scale(scale: s, child: child);
        },
        child: GestureDetector(
          onTap: enabled ? widget.onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: enabled
                    ? [Color.lerp(c, Colors.white, 0.2)!, c, Color.lerp(c, Colors.black, 0.25)!]
                    : const [Colors.white, Color(0xFFF1EEE8), Color(0xFFE2DDD4)],
              ),
              border: Border.all(color: enabled ? const Color(0xFFFFD54A) : const Color(0xFFD5CFC4), width: 4),
              boxShadow: [
                BoxShadow(color: enabled ? const Color(0xFFC98A10) : const Color(0xFFB8B0A2), offset: const Offset(0, 5)),
                if (enabled) BoxShadow(color: const Color(0xFFFFD54A).withValues(alpha: 0.7), blurRadius: 16),
              ],
            ),
            child: enabled
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 2), blurRadius: 3)],
                        ),
                        child: const _Pips(value: 5),
                      ),
                      const SizedBox(height: 6),
                      Text('ROLL', style: outlinedText(22, shadow: Color.lerp(c, Colors.black, 0.55)!)),
                    ],
                  )
                : Padding(padding: const EdgeInsets.all(18), child: _Pips(value: widget.value)),
          ),
        ),
      ),
    );
  }
}

class _Pips extends StatelessWidget {
  const _Pips({required this.value});
  final int? value;

  @override
  Widget build(BuildContext context) {
    final v = value;
    if (v == null) return const Center(child: Text('–', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)));
    const layouts = {
      1: [4],
      2: [0, 8],
      3: [0, 4, 8],
      4: [0, 2, 6, 8],
      5: [0, 2, 4, 6, 8],
      6: [0, 2, 3, 5, 6, 8],
    };
    final on = layouts[v]!.toSet();
    return GridView.count(
      crossAxisCount: 3,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        for (var i = 0; i < 9; i++)
          Center(
            child: on.contains(i)
                ? Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE3242B)))
                : null,
          ),
      ],
    );
  }
}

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
