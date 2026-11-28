import '../models/player_color.dart';

/// Kinds of logical board locations.
enum CellKind { base, track, lane, home }

/// A logical board location. Pure value type, independent of rendering.
class CellId {
  const CellId._(this.kind, this.index, this.color);

  /// Shared outer-circuit cell `index` (0 .. trackLength-1).
  const CellId.track(int index) : this._(CellKind.track, index, null);

  /// Private home-lane cell of [color] (0 .. laneLength-1, 0 = nearest track).
  const CellId.lane(PlayerColor color, int index) : this._(CellKind.lane, index, color);

  /// Base slot [index] of [color].
  const CellId.base(PlayerColor color, int index) : this._(CellKind.base, index, color);

  /// Final home (finish) area of [color].
  const CellId.home(PlayerColor color) : this._(CellKind.home, 0, color);

  final CellKind kind;
  final int index;
  final PlayerColor? color;

  @override
  bool operator ==(Object other) =>
      other is CellId && other.kind == kind && other.index == index && other.color == color;

  @override
  int get hashCode => Object.hash(kind, index, color);

  @override
  String toString() => switch (kind) {
        CellKind.track => 'track:$index',
        CellKind.lane => 'lane:${color!.name}:$index',
        CellKind.base => 'base:${color!.name}:$index',
        CellKind.home => 'home:${color!.name}',
      };
}

/// A point in board world-space. One unit = one cell. y is up; the playing
/// surface is at y = 0. The renderer adds tile height on top.
class WorldPoint {
  const WorldPoint(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;

  @override
  bool operator ==(Object other) => other is WorldPoint && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => 'WorldPoint($x, $y, $z)';
}

/// Token progress convention used everywhere:
///  * `-1` – in base
///  * `0 .. lastTrackProgress` – on the shared circuit, relative to own start
///  * `lastTrackProgress+1 .. finishProgress-1` – in own home lane
///  * `finishProgress` – finished
const int kInBase = -1;

/// Abstract board layout. A future 5- or 6-player board implements this with
/// its own geometry; the rules engine only talks to this interface.
abstract class BoardGeometry {
  List<PlayerColor> get seats;
  int get trackLength;
  int get laneLength;
  int get tokensPerPlayer;

  /// Track index where [color] enters the board.
  int startIndex(PlayerColor color);

  /// Number of shared-track cells a token visits: 0 .. trackLength-2.
  int get lastTrackProgress => trackLength - 2;

  /// Progress value meaning "finished".
  int get finishProgress => lastTrackProgress + laneLength + 1;

  /// Cells explicitly marked safe (start cells and star cells).
  Set<int> get safeTrackIndices;

  /// World coordinates of a cell's centre.
  WorldPoint getWorldPosition(CellId cell);

  /// Maps a token's progress to a logical cell.
  CellId cellForProgress(PlayerColor color, int progress, {int tokenIndex = 0}) {
    if (progress == kInBase) return CellId.base(color, tokenIndex);
    if (progress < 0 || progress > finishProgress) {
      throw RangeError.range(progress, kInBase, finishProgress, 'progress');
    }
    if (progress <= lastTrackProgress) {
      return CellId.track((startIndex(color) + progress) % trackLength);
    }
    if (progress < finishProgress) return CellId.lane(color, progress - lastTrackProgress - 1);
    return CellId.home(color);
  }

  WorldPoint getTrackPosition(PlayerColor color, int progress) =>
      getWorldPosition(cellForProgress(color, progress));

  WorldPoint getHomeLanePosition(PlayerColor color, int laneIndex) =>
      getWorldPosition(CellId.lane(color, laneIndex));

  WorldPoint getBasePosition(PlayerColor color, int tokenIndex) =>
      getWorldPosition(CellId.base(color, tokenIndex));

  /// Ordered list of every cell a token of [color] visits from its start cell
  /// to the finish (index == progress).
  List<CellId> getTokenRoute(PlayerColor color) =>
      [for (var p = 0; p <= finishProgress; p++) cellForProgress(color, p)];

  bool isSafeCell(CellId cell) =>
      cell.kind != CellKind.track || safeTrackIndices.contains(cell.index);

  /// Whether this cell is a start cell (used for visuals).
  bool isStartCell(CellId cell) =>
      cell.kind == CellKind.track && seats.any((c) => startIndex(c) == cell.index);

  /// Which colour owns this start cell, if any.
  PlayerColor? startOwner(int trackIndex) {
    for (final c in seats) {
      if (startIndex(c) == trackIndex) return c;
    }
    return null;
  }
}
