import '../models/player_color.dart';
import 'board_geometry.dart';

/// Integer/fractional grid coordinate on the 15x15 classic board.
class GridPoint {
  const GridPoint(this.col, this.row);
  final double col;
  final double row;

  @override
  bool operator ==(Object other) => other is GridPoint && other.col == col && other.row == row;

  @override
  int get hashCode => Object.hash(col, row);

  @override
  String toString() => '($col,$row)';
}

/// The conventional 4-player 15x15 board with a 52-cell circuit and 5-cell
/// private home lanes.
///
/// Layout (row 0 at the far edge, columns left→right):
///  * Red base top-left, Green top-right, Yellow bottom-right, Blue bottom-left.
///  * Play proceeds clockwise: Red → Green → Yellow → Blue.
class ClassicBoardGeometry extends BoardGeometry {
  ClassicBoardGeometry() : _track = _buildTrack();

  static const int gridSize = 15;
  static const double cellSize = 1.0;

  final List<GridPoint> _track;

  @override
  List<PlayerColor> get seats => PlayerColor.values;

  @override
  int get trackLength => 52;

  @override
  int get laneLength => 5;

  @override
  int get tokensPerPlayer => 4;

  @override
  int startIndex(PlayerColor color) => switch (color) {
        PlayerColor.red => 0,
        PlayerColor.green => 13,
        PlayerColor.yellow => 26,
        PlayerColor.blue => 39,
      };

  /// Start cells plus the "star" cell eight steps after each start.
  @override
  Set<int> get safeTrackIndices => const {0, 8, 13, 21, 26, 34, 39, 47};

  /// Ordered grid cells of the shared circuit, index 0 = Red's start cell.
  List<GridPoint> get trackGrid => List.unmodifiable(_track);

  static List<GridPoint> _buildTrack() {
    final cells = <GridPoint>[];
    void add(int c, int r) => cells.add(GridPoint(c.toDouble(), r.toDouble()));
    for (var c = 1; c <= 5; c++) {
      add(c, 6);
    }
    for (var r = 5; r >= 0; r--) {
      add(6, r);
    }
    add(7, 0);
    add(8, 0);
    for (var r = 1; r <= 5; r++) {
      add(8, r);
    }
    for (var c = 9; c <= 14; c++) {
      add(c, 6);
    }
    add(14, 7);
    add(14, 8);
    for (var c = 13; c >= 9; c--) {
      add(c, 8);
    }
    for (var r = 9; r <= 14; r++) {
      add(8, r);
    }
    add(7, 14);
    add(6, 14);
    for (var r = 13; r >= 9; r--) {
      add(6, r);
    }
    for (var c = 5; c >= 0; c--) {
      add(c, 8);
    }
    add(0, 7);
    add(0, 6);
    assert(cells.length == 52);
    return cells;
  }

  /// Grid cell of each colour's lane (index 0 nearest the track).
  GridPoint laneGrid(PlayerColor color, int index) => switch (color) {
        PlayerColor.red => GridPoint(1.0 + index, 7),
        PlayerColor.green => GridPoint(7, 1.0 + index),
        PlayerColor.yellow => GridPoint(13.0 - index, 7),
        PlayerColor.blue => GridPoint(7, 13.0 - index),
      };

  /// Top-left grid corner of a colour's 6x6 base yard.
  GridPoint baseCorner(PlayerColor color) => switch (color) {
        PlayerColor.red => const GridPoint(0, 0),
        PlayerColor.green => const GridPoint(9, 0),
        PlayerColor.yellow => const GridPoint(9, 9),
        PlayerColor.blue => const GridPoint(0, 9),
      };

  /// Centre of a colour's base yard.
  GridPoint baseCentre(PlayerColor color) {
    final c = baseCorner(color);
    return GridPoint(c.col + 2.5, c.row + 2.5);
  }

  /// Where finished tokens gather inside the central triangle.
  GridPoint homeGrid(PlayerColor color) => switch (color) {
        PlayerColor.red => const GridPoint(6.35, 7),
        PlayerColor.green => const GridPoint(7, 6.35),
        PlayerColor.yellow => const GridPoint(7.65, 7),
        PlayerColor.blue => const GridPoint(7, 7.65),
      };

  GridPoint gridOf(CellId cell) {
    switch (cell.kind) {
      case CellKind.track:
        return _track[cell.index];
      case CellKind.lane:
        return laneGrid(cell.color!, cell.index);
      case CellKind.home:
        return homeGrid(cell.color!);
      case CellKind.base:
        final centre = baseCentre(cell.color!);
        const offsets = [(-1.1, -1.1), (1.1, -1.1), (-1.1, 1.1), (1.1, 1.1)];
        final o = offsets[cell.index % 4];
        return GridPoint(centre.col + o.$1, centre.row + o.$2);
    }
  }

  /// Converts a grid coordinate to world-space (board centred at origin).
  static WorldPoint gridToWorld(GridPoint g) =>
      WorldPoint((g.col - 7) * cellSize, 0, (g.row - 7) * cellSize);

  @override
  WorldPoint getWorldPosition(CellId cell) => gridToWorld(gridOf(cell));
}
