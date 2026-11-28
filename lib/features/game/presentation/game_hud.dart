import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../app/widgets.dart';
import '../domain/models/game_state.dart';

/// Compact player chip shown along the top of the game screen.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({super.key, required this.player, required this.active, required this.finishProgress});
  final PlayerState player;
  final bool active;
  final int finishProgress;

  @override
  Widget build(BuildContext context) {
    final color = Color(player.color.argb);
    final home = player.finishedCount(finishProgress);
    final label = player.seat.isAi ? '${player.seat.name} · ${player.seat.difficulty.name}' : player.seat.name;
    return Semantics(
      label: '$label, ${player.color.label}, $home of 4 home${active ? ', current turn' : ''}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: active ? 1 : 0.86),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: active ? color : Colors.transparent, width: 3),
          boxShadow: active ? [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 10)] : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CharacterAvatar(characterId: player.seat.characterId, color: color, size: 34, active: active),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(player.seat.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: AppColors.ink)),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < 4; i++)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(right: 2, top: 2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < home ? color : color.withValues(alpha: 0.18),
                        ),
                      ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Large dice button with pips showing the last value.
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
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.enabled ? 'Roll dice' : 'Dice ${widget.value ?? ''}',
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          final s = widget.enabled ? 1 + 0.06 * _pulse.value : 1.0;
          return Transform.scale(scale: s, child: child);
        },
        child: GestureDetector(
          onTap: widget.enabled ? widget.onTap : null,
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: widget.enabled ? widget.color : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.ink, width: 2.5),
              boxShadow: const [BoxShadow(color: AppColors.ink, offset: Offset(0, 4))],
            ),
            child: widget.enabled
                ? const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.casino_rounded, color: Colors.white, size: 34),
                      Text('ROLL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
                    ],
                  )
                : Padding(padding: const EdgeInsets.all(12), child: _Pips(value: widget.value)),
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
                    width: 12,
                    height: 12,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFD9463E)))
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
