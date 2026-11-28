/// Visual environment theme. Board layout and rules never change with theme.
enum EnvironmentKind { garden, snow, desert, candy, jungle }

class BoardTheme {
  const BoardTheme({
    required this.id,
    required this.name,
    required this.kind,
    required this.ground,
    required this.groundAlt,
    required this.slab,
    required this.slabRim,
    required this.tile,
    required this.star,
    required this.skyTop,
    required this.skyBottom,
    required this.fog,
    required this.hemiGround,
    required this.sun,
    required this.uiAccent,
  });

  final String id;
  final String name;
  final EnvironmentKind kind;
  final int ground;
  final int groundAlt;
  final int slab;
  final int slabRim;
  final int tile;
  final int star;
  final int skyTop;
  final int skyBottom;
  final int fog;
  final int hemiGround;
  final int sun;
  final int uiAccent;
}

class BoardThemes {
  static const garden = BoardTheme(
    id: 'garden',
    name: 'Fantasy Garden',
    kind: EnvironmentKind.garden,
    ground: 0xFF7CC15A,
    groundAlt: 0xFF68AE4C,
    slab: 0xFFF4E9D2,
    slabRim: 0xFFB9834F,
    tile: 0xFFFFFBF2,
    star: 0xFFF2C14E,
    skyTop: 0xFF7EC8F0,
    skyBottom: 0xFFDDF2FB,
    fog: 0xFFCDE9D2,
    hemiGround: 0xFF7E9C5E,
    sun: 0xFFFFF1D6,
    uiAccent: 0xFF2E7D46,
  );

  static const snow = BoardTheme(
    id: 'snow',
    name: 'Snow & Ice Kingdom',
    kind: EnvironmentKind.snow,
    ground: 0xFFEFF5FB,
    groundAlt: 0xFFDCE8F4,
    slab: 0xFFE3EEF8,
    slabRim: 0xFF6E8FB5,
    tile: 0xFFFFFFFF,
    star: 0xFF7FC8EF,
    skyTop: 0xFF8FB8E0,
    skyBottom: 0xFFE8F1FA,
    fog: 0xFFE4EEF7,
    hemiGround: 0xFFB8C8DA,
    sun: 0xFFF2F6FF,
    uiAccent: 0xFF3D6FA8,
  );

  static const desert = BoardTheme(
    id: 'desert',
    name: 'Desert Adventure',
    kind: EnvironmentKind.desert,
    ground: 0xFFE8C487,
    groundAlt: 0xFFDBB070,
    slab: 0xFFF6E4C1,
    slabRim: 0xFF9C6338,
    tile: 0xFFFFF8EA,
    star: 0xFFE07B39,
    skyTop: 0xFFF2B36B,
    skyBottom: 0xFFFBE6C4,
    fog: 0xFFF4DDB4,
    hemiGround: 0xFFB8925E,
    sun: 0xFFFFE6C0,
    uiAccent: 0xFFB0602A,
  );

  static const candy = BoardTheme(
    id: 'candy',
    name: 'Candy World',
    kind: EnvironmentKind.candy,
    ground: 0xFFF6B7D2,
    groundAlt: 0xFFF29CC2,
    slab: 0xFFFFF0F6,
    slabRim: 0xFFB45F8F,
    tile: 0xFFFFFFFF,
    star: 0xFF8ED8E8,
    skyTop: 0xFFB9A6F2,
    skyBottom: 0xFFFDE3F1,
    fog: 0xFFF8DDEB,
    hemiGround: 0xFFD99BB8,
    sun: 0xFFFFF0F7,
    uiAccent: 0xFFC2427F,
  );

  static const jungle = BoardTheme(
    id: 'jungle',
    name: 'Jungle World',
    kind: EnvironmentKind.jungle,
    ground: 0xFF4E9A45,
    groundAlt: 0xFF3E8239,
    slab: 0xFFE9DDBF,
    slabRim: 0xFF6E4A2A,
    tile: 0xFFFBF6E8,
    star: 0xFFF0B429,
    skyTop: 0xFF6FB7A8,
    skyBottom: 0xFFD6EFD9,
    fog: 0xFFB9D9B8,
    hemiGround: 0xFF4F7A45,
    sun: 0xFFFFF0CF,
    uiAccent: 0xFF2F6B35,
  );

  static const all = [garden, snow, desert, candy, jungle];

  static BoardTheme byId(String id) => all.firstWhere((t) => t.id == id, orElse: () => garden);
}

/// Cosmetic dice skins. Never affect dice probability.
class DiceSkin {
  const DiceSkin({required this.id, required this.name, required this.body, required this.pip, this.edge});
  final String id;
  final String name;
  final int body;
  final int pip;
  final int? edge;

  static const classic = DiceSkin(id: 'classic', name: 'Classic', body: 0xFFFDFDFB, pip: 0xFFD9463E);
  static const golden = DiceSkin(id: 'golden', name: 'Golden', body: 0xFFF2C14E, pip: 0xFF5A3A0A);
  static const wooden = DiceSkin(id: 'wooden', name: 'Wooden', body: 0xFFC08A55, pip: 0xFF3D2412);
  static const ice = DiceSkin(id: 'ice', name: 'Ice', body: 0xFFCDEBFA, pip: 0xFF2C6FA8);
  static const candy = DiceSkin(id: 'candy', name: 'Candy', body: 0xFFF7A8CC, pip: 0xFFFFFFFF);
  static const neon = DiceSkin(id: 'neon', name: 'Neon', body: 0xFF22223A, pip: 0xFF4CF2C8);

  static const all = [classic, golden, wooden, ice, candy, neon];

  static DiceSkin byId(String id) => all.firstWhere((d) => d.id == id, orElse: () => classic);
}
