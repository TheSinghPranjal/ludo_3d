import 'dart:math';

/// Source of dice values. Every player – human, AI or remote – uses the same
/// roller, so the distribution is identical for everyone.
abstract class DiceRoller {
  int roll();
}

/// Uniform 1..6 using a cryptographically secure generator where available.
class FairDiceRoller implements DiceRoller {
  FairDiceRoller([Random? random]) : _random = random ?? _secureOrDefault();

  final Random _random;

  static Random _secureOrDefault() {
    try {
      return Random.secure();
    } on UnsupportedError {
      return Random();
    }
  }

  @override
  int roll() => _random.nextInt(6) + 1;
}

/// Deterministic roller for tests and scripted scenarios.
class ScriptedDiceRoller implements DiceRoller {
  ScriptedDiceRoller(this.values);
  final List<int> values;
  int _i = 0;

  @override
  int roll() => values[_i++ % values.length];
}
