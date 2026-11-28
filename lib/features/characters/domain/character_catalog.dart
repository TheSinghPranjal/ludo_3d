/// Ear shapes used by the procedural character builder.
enum EarStyle { none, round, long, pointy, big, side }

/// Snout/face shapes.
enum SnoutStyle { muzzle, fox, croc, beak, trunk, carrot, dino }

/// Distinctive extra parts.
enum CharacterExtra { pandaPatches, mane, stripes, snowmanHat, spikes, tusks, bushyTail, cottonTail, curlyTail, scales }

/// Data-only description of an animal character. Rendering code turns this
/// into a 3D model; a future GLB pack can map [id] to a model file instead.
class CharacterSpec {
  const CharacterSpec({
    required this.id,
    required this.name,
    required this.body,
    required this.belly,
    required this.ears,
    required this.snout,
    this.head,
    this.limbs,
    this.accent = 0xFF2B2B2B,
    this.extras = const {},
    this.bodyScale = 1.0,
  });

  final String id;
  final String name;
  final int body;
  final int belly;
  final int? head;
  final int? limbs;
  final int accent;
  final EarStyle ears;
  final SnoutStyle snout;
  final Set<CharacterExtra> extras;
  final double bodyScale;

  int get headColor => head ?? body;
  int get limbColor => limbs ?? body;
}

class CharacterCatalog {
  static const List<CharacterSpec> all = [
    CharacterSpec(
      id: 'panda',
      name: 'Panda',
      body: 0xFFF7F5F0,
      belly: 0xFFFFFFFF,
      limbs: 0xFF2E2E33,
      accent: 0xFF2E2E33,
      ears: EarStyle.round,
      snout: SnoutStyle.muzzle,
      extras: {CharacterExtra.pandaPatches},
    ),
    CharacterSpec(
      id: 'bear',
      name: 'Bear',
      body: 0xFF9A6438,
      belly: 0xFFE2B98A,
      accent: 0xFF5A3418,
      ears: EarStyle.round,
      snout: SnoutStyle.muzzle,
    ),
    CharacterSpec(
      id: 'rabbit',
      name: 'Rabbit',
      body: 0xFFF1E9E4,
      belly: 0xFFFFFFFF,
      accent: 0xFFF2A3B5,
      ears: EarStyle.long,
      snout: SnoutStyle.muzzle,
      extras: {CharacterExtra.cottonTail},
    ),
    CharacterSpec(
      id: 'fox',
      name: 'Fox',
      body: 0xFFE9772E,
      belly: 0xFFFFF4E6,
      limbs: 0xFF4A2E22,
      accent: 0xFF2B2B2B,
      ears: EarStyle.pointy,
      snout: SnoutStyle.fox,
      extras: {CharacterExtra.bushyTail},
    ),
    CharacterSpec(
      id: 'lion',
      name: 'Lion',
      body: 0xFFE9B54F,
      belly: 0xFFF8E2AE,
      accent: 0xFFA85A1E,
      ears: EarStyle.round,
      snout: SnoutStyle.muzzle,
      extras: {CharacterExtra.mane},
    ),
    CharacterSpec(
      id: 'tiger',
      name: 'Tiger',
      body: 0xFFF08A24,
      belly: 0xFFFFF3E3,
      accent: 0xFF2B2420,
      ears: EarStyle.round,
      snout: SnoutStyle.muzzle,
      extras: {CharacterExtra.stripes},
    ),
    CharacterSpec(
      id: 'crocodile',
      name: 'Crocodile',
      body: 0xFF5FA845,
      belly: 0xFFD6E6A2,
      accent: 0xFF3E7A2C,
      ears: EarStyle.none,
      snout: SnoutStyle.croc,
      extras: {CharacterExtra.scales},
    ),
    CharacterSpec(
      id: 'penguin',
      name: 'Penguin',
      body: 0xFF2D3442,
      belly: 0xFFFFFFFF,
      limbs: 0xFFF29A2E,
      accent: 0xFFF29A2E,
      ears: EarStyle.none,
      snout: SnoutStyle.beak,
    ),
    CharacterSpec(
      id: 'elephant',
      name: 'Elephant',
      body: 0xFFA7B3C2,
      belly: 0xFFC9D2DD,
      accent: 0xFFF3B6C3,
      ears: EarStyle.big,
      snout: SnoutStyle.trunk,
      extras: {CharacterExtra.tusks},
      bodyScale: 1.08,
    ),
    CharacterSpec(
      id: 'monkey',
      name: 'Monkey',
      body: 0xFF8A5530,
      belly: 0xFFF1CFA5,
      accent: 0xFFF1CFA5,
      ears: EarStyle.side,
      snout: SnoutStyle.muzzle,
      extras: {CharacterExtra.curlyTail},
    ),
    CharacterSpec(
      id: 'snowman',
      name: 'Snowman',
      body: 0xFFF7FBFF,
      belly: 0xFFFFFFFF,
      limbs: 0xFF7A4E2D,
      accent: 0xFF2E2E33,
      ears: EarStyle.none,
      snout: SnoutStyle.carrot,
      extras: {CharacterExtra.snowmanHat},
    ),
    CharacterSpec(
      id: 'dinosaur',
      name: 'Dinosaur',
      body: 0xFF7CC576,
      belly: 0xFFF3EDB0,
      accent: 0xFFF2A33C,
      ears: EarStyle.none,
      snout: SnoutStyle.dino,
      extras: {CharacterExtra.spikes},
    ),
  ];

  static CharacterSpec byId(String id) => all.firstWhere((c) => c.id == id, orElse: () => all.first);
}
