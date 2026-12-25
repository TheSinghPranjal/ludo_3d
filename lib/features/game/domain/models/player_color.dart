/// The four seat colours of the classic board, in clockwise turn order.
enum PlayerColor {
  red,
  green,
  yellow,
  blue;

  String get label => switch (this) {
        PlayerColor.red => 'Red',
        PlayerColor.green => 'Green',
        PlayerColor.yellow => 'Yellow',
        PlayerColor.blue => 'Blue',
      };

  /// ARGB colour used by UI and renderer (bright toy colours).
  int get argb => switch (this) {
        PlayerColor.red => 0xFFE3242B,
        PlayerColor.green => 0xFF149A3A,
        PlayerColor.yellow => 0xFFFBB70C,
        PlayerColor.blue => 0xFF1470EC,
      };

  /// Lighter tint for tiles/backgrounds.
  int get lightArgb => switch (this) {
        PlayerColor.red => 0xFFF2A49C,
        PlayerColor.green => 0xFF9ED7A8,
        PlayerColor.yellow => 0xFFF9DE8E,
        PlayerColor.blue => 0xFF9FC0F2,
      };
}
