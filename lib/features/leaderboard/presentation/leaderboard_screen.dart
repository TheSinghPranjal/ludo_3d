import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tone.dart';
import '../../../core/settings/app_settings.dart';
import '../../customization/presentation/customize_screen.dart';
import '../../home/presentation/mode_select_screen.dart';
import '../../home/presentation/widgets/award_art.dart';
import '../../home/presentation/widgets/home_art.dart';
import '../../home/presentation/widgets/home_components.dart';

Color get _ink => toneInk(const Color(0xFF0C0A4E));
Color get _soft => toneInk(const Color(0xFF4A4658));
Color get _green => toneInk(const Color(0xFF0B6B1A));

TextStyle _text(double size, {FontWeight weight = FontWeight.w900, Color? color}) =>
    TextStyle(fontFamily: 'Nunito', fontWeight: weight, fontSize: size, color: color ?? _ink, height: 1.15);

/// Records kept on this device.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final stats = ref.watch(statsProvider);
    return SignScrollPage(
      title: 'Leaderboard',
      cornerBushes: true,
      builder: (context, k, wide) => Column(
        children: [
          _hero(k),
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: double.infinity,
                  margin: EdgeInsets.only(bottom: (wide ? 56 : 44) * k),
                  padding: EdgeInsets.fromLTRB(14 * k, 38 * k, 14 * k, 24 * k),
                  decoration: creamPanel(k),
                  child: Column(
                    children: [
                      _playerCard(k, wide, s, stats),
                      SizedBox(height: 14 * k),
                      _wifiNote(k, wide),
                      SizedBox(height: 20 * k),
                      const Spacer(),
                      if (stats.games == 0) ..._empty(k, wide) else _records(k, stats),
                      SizedBox(height: 16 * k),
                      _PlayNowButton(
                        k: k,
                        onTap: () => Navigator.of(
                          context,
                        ).push(MaterialPageRoute<void>(builder: (_) => const ModeSelectScreen())),
                      ),
                      const Spacer(),
                      SizedBox(height: 30 * k),
                    ],
                  ),
                ),
                Positioned(
                  left: 22 * k,
                  top: -25 * k,
                  child: _DeviceTab(k: k),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Trophy on a light-up stage between two laurels.
  Widget _hero(double k) => SizedBox(
    width: 270 * k,
    height: 143 * k,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 68 * k,
          top: 93 * k,
          width: 134 * k,
          height: 50 * k,
          child: const CustomPaint(painter: StagePainter(rays: true)),
        ),
        for (final flip in [false, true])
          Positioned(
            left: flip ? null : 0,
            right: flip ? 0 : null,
            top: 14 * k,
            width: 56 * k,
            height: 90 * k,
            child: CustomPaint(
              painter: LaurelPainter(flip: flip, color: const Color(0xFFFFC21E)),
            ),
          ),
        Positioned(
          left: 80 * k,
          top: 0,
          width: 110 * k,
          height: 103 * k,
          child: const CustomPaint(painter: TrophyPainter(plinth: Color(0xFF4A2412))),
        ),
      ],
    ),
  );

  Widget _playerCard(double k, bool wide, AppSettings s, PlayerStats stats) {
    final avatar = (wide ? 90 : 72) * k;
    return Container(
      padding: EdgeInsets.fromLTRB(11 * k, 7 * k, 13 * k, 7 * k),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22 * k),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [toneSurface(Colors.white), toneSurface(const Color(0xFFFFF3E0))],
        ),
        boxShadow: [
          BoxShadow(color: toneSurface(const Color(0xFFD9BE96)), offset: Offset(0, 3 * k)),
          BoxShadow(color: Colors.black.withValues(alpha: 0.12), offset: Offset(0, 6 * k), blurRadius: 6 * k),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: avatar,
            height: avatar,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFC8E8BC),
                    border: Border.all(color: const Color(0xFF14702A), width: 4 * k),
                  ),
                  padding: EdgeInsets.all(3 * k),
                  child: ClipOval(
                    child: Portrait(characterId: s.characterId, teamColor: menuScarf(s.characterId), showcase: true),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: -16 * k,
                  child: Center(
                    child: SizedBox(
                      width: 34 * k,
                      height: 24 * k,
                      child: const CustomPaint(painter: CrownPainter()),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: (wide ? 23 : 12) * k),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.playerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: _text((wide ? 27 : 22) * k)),
                SizedBox(height: 4 * k),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${stats.games} games • ${stats.captures} captures',
                    style: _text((wide ? 19 : 14) * k, weight: FontWeight.w700, color: _soft),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8 * k),
          Container(
            constraints: BoxConstraints(minWidth: (wide ? 136 : 100) * k),
            height: (wide ? 76 : 64) * k,
            padding: EdgeInsets.symmetric(horizontal: (wide ? 16 : 9) * k),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24 * k),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [toneSurface(const Color(0xFFD6F2C4)), toneSurface(const Color(0xFFBDE9A6))],
              ),
            ),
            child: Center(
              widthFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    SizedBox(
                      width: (wide ? 47 : 34) * k,
                      height: (wide ? 44 : 32) * k,
                      child: const CustomPaint(painter: TrophyPainter()),
                    ),
                    SizedBox(width: 6 * k),
                    Column(
                      children: [
                        Text('${stats.wins}', style: _text((wide ? 36 : 28) * k, color: _green).copyWith(height: 1)),
                        Text('Wins', style: _text((wide ? 18 : 15) * k)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _wifiNote(double k, bool wide) => Container(
    constraints: BoxConstraints(minHeight: 58 * k),
    padding: EdgeInsets.symmetric(horizontal: 24 * k, vertical: 9 * k),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(29 * k),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [toneSurface(const Color(0xFFD0E3FF)), toneSurface(const Color(0xFFB2CEFA))],
      ),
      border: Border.all(color: toneRim(Colors.white), width: 3 * k),
      boxShadow: [BoxShadow(color: toneSurface(const Color(0xFF9DB6DC)), offset: Offset(0, 2.5 * k))],
    ),
    child: Row(
      children: [
        Icon(Icons.wifi_rounded, color: toneInk(const Color(0xFF1248E8)), size: 37 * k),
        SizedBox(width: 14 * k),
        Expanded(
          child: Text(
            'Wins from Wi-Fi matches count too. Records stay on this phone.',
            style: _text((wide ? 16.5 : 14) * k, weight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );

  List<Widget> _empty(double k, bool wide) => [
    SizedBox(
      width: (wide ? 298 : 218) * k,
      height: (wide ? 186 : 136) * k,
      child: const CustomPaint(painter: RankingBoardPainter()),
    ),
    SizedBox(height: 12 * k),
    Text('No leaderboard data yet!', textAlign: TextAlign.center, style: _text(24 * k)),
    SizedBox(height: 4 * k),
    Text(
      'Play some matches to see your results here.',
      textAlign: TextAlign.center,
      style: _text((wide ? 16.5 : 14) * k, weight: FontWeight.w700, color: _soft),
    ),
  ];

  /// Shown instead of the empty state once a match has been finished.
  Widget _records(double k, PlayerStats stats) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: 440 * k),
    child: Column(
      children: [
        Text('Your records', style: _text(24 * k)),
        SizedBox(height: 8 * k),
        for (final (label, value, art, tint) in <(String, String, CustomPainter, Color)>[
          (
            'Win rate',
            '${(stats.winRate * 100).round()}%',
            const TargetPainter(),
            toneSurface(const Color(0xFFFFDCE2)),
          ),
          ('Captures', '${stats.captures}', const RedDicePainter(), toneSurface(const Color(0xFFE4D6FF))),
          ('Sixes', '${stats.sixes}', const SixFacePainter(), toneSurface(const Color(0xFFFFE9A8))),
          ('Tokens home', '${stats.tokensHome}', const HousePainter(), toneSurface(const Color(0xFFC4F3E8))),
        ])
          Container(
            height: 52 * k,
            margin: EdgeInsets.only(bottom: 8 * k),
            padding: EdgeInsets.symmetric(horizontal: 18 * k),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18 * k),
              color: tint,
              border: Border.all(color: toneRim(Colors.white), width: 2 * k),
              boxShadow: [BoxShadow(color: Color.lerp(tint, Colors.black, 0.25)!, offset: Offset(0, 2 * k))],
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 34 * k,
                  height: 34 * k,
                  child: CustomPaint(painter: art),
                ),
                SizedBox(width: 16 * k),
                Expanded(child: Text(label, style: _text(18 * k))),
                Text(value, style: _text(24 * k, color: _green)),
              ],
            ),
          ),
      ],
    ),
  );
}

class _DeviceTab extends StatelessWidget {
  const _DeviceTab({required this.k});
  final double k;

  @override
  Widget build(BuildContext context) => Container(
    height: 50 * k,
    padding: EdgeInsets.symmetric(horizontal: 32 * k),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(25 * k),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF9A3CC8), Color(0xFF6E1C9E), Color(0xFF561280)],
      ),
      border: Border.all(color: const Color(0xFFFFCF5A), width: 2.4 * k),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), offset: Offset(0, 3 * k), blurRadius: 4 * k)],
    ),
    child: Row(
      children: [
        Icon(Icons.laptop_rounded, color: Colors.white, size: 30 * k),
        SizedBox(width: 11 * k),
        Text('On this device', style: outlinedText(22 * k, shadow: const Color(0xFF33084E))),
      ],
    ),
  );
}

class _PlayNowButton extends StatelessWidget {
  const _PlayNowButton({required this.k, required this.onTap});
  final double k;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const plum = Color(0xFF35085E);
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Play Now',
      child: Container(
        width: 336 * k,
        height: 66 * k,
        padding: EdgeInsets.symmetric(horizontal: 34 * k),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(33 * k),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFDC4A), Color(0xFFFFC61A), Color(0xFFFFAE0A)],
          ),
          border: Border.all(color: const Color(0xFFFFEB8C), width: 2 * k),
          boxShadow: [
            BoxShadow(color: const Color(0xFFCB5A0A), offset: Offset(0, 5 * k)),
            BoxShadow(color: Colors.black.withValues(alpha: 0.22), offset: Offset(0, 9 * k), blurRadius: 7 * k),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(
              width: 48 * k,
              height: 34 * k,
              child: const CustomPaint(
                painter: GamepadPainter(color: plum, buttons: Color(0xFFFFD63C)),
              ),
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Play Now', style: _text(27 * k, color: plum)),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: plum, size: 38 * k),
          ],
        ),
      ),
    );
  }
}
