/// Named rule presets.
enum RulesPreset { classic, indianClassic, custom }

/// Centralised, immutable rule configuration. Every rule is enforced only by
/// [RulesEngine]; widgets and renderers never check rules themselves.
class LudoRules {
  const LudoRules({
    this.preset = RulesPreset.classic,
    this.sixRequiredToRelease = true,
    this.extraRollOnSix = true,
    this.extraRollOnCapture = true,
    this.extraRollOnFinish = true,
    this.threeSixesForfeit = true,
    this.safeSquaresEnabled = true,
    this.exactFinish = true,
    this.friendlyStacking = true,
    this.blockades = false,
    this.blockadeProtectsFromCapture = true,
  });

  /// Common international rules.
  static const classic = LudoRules();

  /// Popular Indian house rules: pairs form blockades that cannot be passed
  /// or captured.
  static const indianClassic = LudoRules(
    preset: RulesPreset.indianClassic,
    blockades: true,
    blockadeProtectsFromCapture: true,
  );

  final RulesPreset preset;

  /// Only a six may bring a token out of base (otherwise any roll can).
  final bool sixRequiredToRelease;
  final bool extraRollOnSix;
  final bool extraRollOnCapture;

  /// Bonus roll when a token reaches home.
  final bool extraRollOnFinish;

  /// A third consecutive six forfeits the turn.
  final bool threeSixesForfeit;

  /// Safe squares protect from capture.
  final bool safeSquaresEnabled;

  /// A token must land exactly on home; overshooting rolls are illegal.
  final bool exactFinish;

  /// Several tokens of one colour may share a track cell.
  final bool friendlyStacking;

  /// Two or more same-colour tokens on a track cell block opponents from
  /// passing or landing.
  final bool blockades;

  /// When blockades are on: a blockade cannot be captured.
  final bool blockadeProtectsFromCapture;

  LudoRules copyWith({
    RulesPreset? preset,
    bool? sixRequiredToRelease,
    bool? extraRollOnSix,
    bool? extraRollOnCapture,
    bool? extraRollOnFinish,
    bool? threeSixesForfeit,
    bool? safeSquaresEnabled,
    bool? exactFinish,
    bool? friendlyStacking,
    bool? blockades,
    bool? blockadeProtectsFromCapture,
  }) =>
      LudoRules(
        preset: preset ?? this.preset,
        sixRequiredToRelease: sixRequiredToRelease ?? this.sixRequiredToRelease,
        extraRollOnSix: extraRollOnSix ?? this.extraRollOnSix,
        extraRollOnCapture: extraRollOnCapture ?? this.extraRollOnCapture,
        extraRollOnFinish: extraRollOnFinish ?? this.extraRollOnFinish,
        threeSixesForfeit: threeSixesForfeit ?? this.threeSixesForfeit,
        safeSquaresEnabled: safeSquaresEnabled ?? this.safeSquaresEnabled,
        exactFinish: exactFinish ?? this.exactFinish,
        friendlyStacking: friendlyStacking ?? this.friendlyStacking,
        blockades: blockades ?? this.blockades,
        blockadeProtectsFromCapture: blockadeProtectsFromCapture ?? this.blockadeProtectsFromCapture,
      );

  static LudoRules forPreset(RulesPreset preset, {LudoRules? custom}) => switch (preset) {
        RulesPreset.classic => classic,
        RulesPreset.indianClassic => indianClassic,
        RulesPreset.custom => (custom ?? classic).copyWith(preset: RulesPreset.custom),
      };

  /// Human-readable summary shown in settings and room screens.
  List<String> describe() => [
        sixRequiredToRelease ? 'Roll a 6 to bring a token out' : 'Any roll brings a token out',
        if (extraRollOnSix) 'Extra roll after a 6',
        if (extraRollOnCapture) 'Extra roll after a capture',
        if (extraRollOnFinish) 'Extra roll when a token gets home',
        if (threeSixesForfeit) 'Three 6s in a row forfeits the turn',
        safeSquaresEnabled ? 'Start and star squares are safe' : 'No safe squares',
        exactFinish ? 'Exact roll needed to finish' : 'Overshooting home still finishes',
        friendlyStacking ? 'Own tokens may share a square' : 'Own tokens may not share a square',
        if (blockades) 'Two same-colour tokens form an uncrossable blockade',
        'After a win, the others play on until one player is left',
      ];

  Map<String, dynamic> toJson() => {
        'preset': preset.name,
        'sixRequiredToRelease': sixRequiredToRelease,
        'extraRollOnSix': extraRollOnSix,
        'extraRollOnCapture': extraRollOnCapture,
        'extraRollOnFinish': extraRollOnFinish,
        'threeSixesForfeit': threeSixesForfeit,
        'safeSquaresEnabled': safeSquaresEnabled,
        'exactFinish': exactFinish,
        'friendlyStacking': friendlyStacking,
        'blockades': blockades,
        'blockadeProtectsFromCapture': blockadeProtectsFromCapture,
      };

  factory LudoRules.fromJson(Map<String, dynamic> j) => LudoRules(
        preset: RulesPreset.values.byName(j['preset'] as String? ?? 'classic'),
        sixRequiredToRelease: j['sixRequiredToRelease'] as bool? ?? true,
        extraRollOnSix: j['extraRollOnSix'] as bool? ?? true,
        extraRollOnCapture: j['extraRollOnCapture'] as bool? ?? true,
        extraRollOnFinish: j['extraRollOnFinish'] as bool? ?? true,
        threeSixesForfeit: j['threeSixesForfeit'] as bool? ?? true,
        safeSquaresEnabled: j['safeSquaresEnabled'] as bool? ?? true,
        exactFinish: j['exactFinish'] as bool? ?? true,
        friendlyStacking: j['friendlyStacking'] as bool? ?? true,
        blockades: j['blockades'] as bool? ?? false,
        blockadeProtectsFromCapture: j['blockadeProtectsFromCapture'] as bool? ?? true,
      );
}
