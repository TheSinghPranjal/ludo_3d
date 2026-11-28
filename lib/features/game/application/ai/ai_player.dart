import 'dart:math';

import '../../domain/board_geometry/board_geometry.dart';
import '../../domain/models/game_state.dart';
import '../../domain/models/player_color.dart';
import '../../domain/rules/rules_engine.dart';

/// Tunable scoring weights for move evaluation.
class AiWeights {
  const AiWeights({
    this.capture = 60,
    this.capturedProgressBonus = 30,
    this.finish = 70,
    this.enterLane = 35,
    this.release = 40,
    this.safe = 22,
    this.risk = 28,
    this.escape = 26,
    this.progress = 18,
    this.blockade = 12,
    this.considerOriginRisk = true,
  });

  final double capture;
  final double capturedProgressBonus;
  final double finish;
  final double enterLane;
  final double release;
  final double safe;
  final double risk;
  final double escape;
  final double progress;
  final double blockade;
  final bool considerOriginRisk;

  static const hard = AiWeights();
  static const medium = AiWeights(risk: 18, escape: 0, considerOriginRisk: false, capturedProgressBonus: 10);
}

/// Picks a move from the legal moves the engine produced. It only reads the
/// public [GameState]; it never touches dice generation, so difficulty changes
/// decision quality, not luck.
class AiPlayer {
  AiPlayer(this.engine, {Random? random}) : _random = random ?? Random();

  final RulesEngine engine;
  final Random _random;

  BoardGeometry get _g => engine.geometry;

  Move chooseMove(GameState s, AiDifficulty difficulty) {
    final moves = s.legalMoves;
    if (moves.isEmpty) throw StateError('No legal moves');
    if (moves.length == 1) return moves.first;
    return switch (difficulty) {
      AiDifficulty.easy => _easy(s, moves),
      AiDifficulty.medium => _best(s, moves, AiWeights.medium),
      AiDifficulty.hard => _best(s, moves, AiWeights.hard),
    };
  }

  Move _easy(GameState s, List<Move> moves) {
    if (_random.nextDouble() < 0.35) return moves[_random.nextInt(moves.length)];
    final release = moves.where((m) => m.isRelease).firstOrNull;
    if (release != null) return release;
    if (_random.nextBool()) {
      final cap = moves.where((m) => capturesIfPlayed(s, m).isNotEmpty).firstOrNull;
      if (cap != null) return cap;
    }
    final sorted = [...moves]..sort((a, b) => b.to.compareTo(a.to));
    return sorted.first;
  }

  Move _best(GameState s, List<Move> moves, AiWeights w) {
    Move best = moves.first;
    var bestScore = double.negativeInfinity;
    for (final m in moves) {
      final sc = score(s, m, w);
      if (sc > bestScore) {
        bestScore = sc;
        best = m;
      }
    }
    return best;
  }

  /// Tokens that would be captured if [m] were played.
  List<TokenRef> capturesIfPlayed(GameState s, Move m) {
    if (m.to > _g.lastTrackProgress) return const [];
    final idx = engine.trackIndexOf(m.token.color, m.to);
    if (engine.isSafeTrackIndex(s, idx)) return const [];
    final occ = engine.trackOccupancy(s)[idx] ?? const [];
    final enemies = occ.where((t) => t.color != m.token.color).toList();
    if (s.rules.blockades && s.rules.blockadeProtectsFromCapture) {
      final counts = <PlayerColor, int>{};
      for (final e in enemies) {
        counts[e.color] = (counts[e.color] ?? 0) + 1;
      }
      if (counts.values.any((c) => c >= 2)) return const [];
    }
    return enemies;
  }

  /// Number of opponent tokens that could land on [trackIndex] with one roll.
  int threatsAt(GameState s, PlayerColor me, int trackIndex) {
    if (engine.isSafeTrackIndex(s, trackIndex)) return 0;
    var threats = 0;
    for (final p in s.players) {
      if (p.color == me) continue;
      for (final prog in p.tokens) {
        if (prog < 0 || prog > _g.lastTrackProgress) continue;
        final theirIdx = engine.trackIndexOf(p.color, prog);
        final d = (trackIndex - theirIdx) % _g.trackLength;
        if (d >= 1 && d <= 6 && prog + d <= _g.lastTrackProgress) threats++;
      }
      // Opponents still in base threaten their own start cell (not safe only
      // when safe squares are disabled).
      if (trackIndex == _g.startIndex(p.color) && p.tokens.contains(kInBase)) threats++;
    }
    return threats;
  }

  double score(GameState s, Move m, AiWeights w) {
    final me = m.token.color;
    final last = _g.lastTrackProgress;
    var sc = 0.0;

    final caps = capturesIfPlayed(s, m);
    for (final c in caps) {
      final victimProgress = s.playerOf(c.color).tokens[c.index];
      sc += w.capture + w.capturedProgressBonus * (victimProgress / last);
    }
    if (m.to == _g.finishProgress) sc += w.finish;
    if (m.from <= last && m.to > last && m.to < _g.finishProgress) sc += w.enterLane;
    if (m.isRelease) sc += w.release;

    if (m.to <= last) {
      final destIdx = engine.trackIndexOf(me, m.to);
      if (engine.isSafeTrackIndex(s, destIdx)) sc += w.safe;
      sc -= w.risk * threatsAt(s, me, destIdx) * (0.5 + m.to / last);
      if (s.rules.blockades) {
        final own = (engine.trackOccupancy(s)[destIdx] ?? const []).where((t) => t.color == me).length;
        if (own == 1) sc += w.blockade;
      }
    }

    if (w.considerOriginRisk && m.from >= 0 && m.from <= last) {
      final originThreat = threatsAt(s, me, engine.trackIndexOf(me, m.from));
      sc += w.escape * originThreat * (0.5 + m.from / last);
    }

    final advance = m.isRelease ? 1 : (m.to - m.from);
    sc += w.progress * advance / 6 * (0.6 + (m.from.clamp(0, last)) / last);
    return sc;
  }
}
