import 'dart:async';
import 'dart:math' as math;

/// Centralised animation timing. All durations scale with [speed].
class AnimationConfig {
  const AnimationConfig({this.speed = 1.0});

  /// 0.6 = slow, 1.0 = normal, 1.6 = fast.
  final double speed;

  Duration scaled(int ms) => Duration(milliseconds: (ms / speed).round());

  Duration get hopPerTile => scaled(165);
  Duration get diceRoll => scaled(850);
  Duration get capture => scaled(650);
  Duration get release => scaled(320);
  Duration get celebrate => scaled(600);
  Duration get aiThink => scaled(420);
  Duration get turnPause => scaled(250);
}

typedef TweenUpdate = void Function(double t);

class _Tween {
  _Tween(this.duration, this.update, this.completer);
  final double duration;
  final TweenUpdate update;
  final Completer<void> completer;
  double elapsed = 0;
}

/// Drives time-based tweens from the renderer's ticker. Every tween returns a
/// Future so game flow can `await` visuals without owning the clock.
class TweenRunner {
  final List<_Tween> _active = [];

  bool get isAnimating => _active.isNotEmpty;

  Future<void> run(Duration duration, TweenUpdate update) {
    final c = Completer<void>();
    final d = math.max(1, duration.inMicroseconds) / 1e6;
    _active.add(_Tween(d, update, c));
    update(0);
    return c.future;
  }

  void tick(double dt) {
    if (_active.isEmpty) return;
    for (final t in [..._active]) {
      t.elapsed += dt;
      final p = (t.elapsed / t.duration).clamp(0.0, 1.0);
      t.update(p);
      if (p >= 1) {
        _active.remove(t);
        if (!t.completer.isCompleted) t.completer.complete();
      }
    }
  }

  /// Completes everything immediately (dispose / skip).
  void finishAll() {
    for (final t in [..._active]) {
      t.update(1);
      if (!t.completer.isCompleted) t.completer.complete();
    }
    _active.clear();
  }
}

class Easing {
  static double outCubic(double t) => 1 - math.pow(1 - t, 3).toDouble();
  static double inOutCubic(double t) => t < 0.5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;
  static double outBack(double t) {
    const c1 = 1.70158, c3 = c1 + 1;
    return 1 + c3 * math.pow(t - 1, 3) + c1 * math.pow(t - 1, 2);
  }

  static double outBounce(double t) {
    const n1 = 7.5625, d1 = 2.75;
    if (t < 1 / d1) return n1 * t * t;
    if (t < 2 / d1) return n1 * (t -= 1.5 / d1) * t + 0.75;
    if (t < 2.5 / d1) return n1 * (t -= 2.25 / d1) * t + 0.9375;
    return n1 * (t -= 2.625 / d1) * t + 0.984375;
  }
}
