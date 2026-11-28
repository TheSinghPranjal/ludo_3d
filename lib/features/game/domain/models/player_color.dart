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

  /// ARGB colour used by UI and renderer (rich, not fully saturated).
  int get argb => switch (this) {
        PlayerColor.red => 0xFFD9463E,
        PlayerColor.green => 0xFF2F9B4F,
        PlayerColor.yellow => 0xFFF0B429,
        PlayerColor.blue => 0xFF2F6FD6,
      };

  /// Lighter tint for tiles/backgrounds.
  int get lightArgb => switch (this) {
        PlayerColor.red => 0xFFF2A49C,
        PlayerColor.green => 0xFF9ED7A8,
        PlayerColor.yellow => 0xFFF9DE8E,
        PlayerColor.blue => 0xFF9FC0F2,
      };
}
