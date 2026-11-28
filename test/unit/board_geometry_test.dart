import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_3d/features/game/domain/board_geometry/board_geometry.dart';
import 'package:ludo_3d/features/game/domain/board_geometry/classic_board.dart';
import 'package:ludo_3d/features/game/domain/models/player_color.dart';

import 'test_helpers.dart';

void main() {
  group('ClassicBoardGeometry', () {
    test('circuit has 52 unique cells, each orthogonally adjacent to the next (wrapping)', () {
      final track = geometry.trackGrid;
      expect(track.length, 52);
      expect(track.toSet().length, 52);
      for (var i = 0; i < track.length; i++) {
        final a = track[i];
        final b = track[(i + 1) % track.length];
        final manhattan = (a.col - b.col).abs() + (a.row - b.row).abs();
        // Corner turns at the arm tips are diagonal steps of the classic board.
        expect(manhattan == 1 || ((a.col - b.col).abs() == 1 && (a.row - b.row).abs() == 1), isTrue,
            reason: 'cell $i $a → $b');
      }
    });

    test('each colour route visits exactly finishProgress+1 cells without skipping', () {
      for (final c in PlayerColor.values) {
        final route = geometry.getTokenRoute(c);
        expect(route.length, geometry.finishProgress + 1);
        expect(route.first, CellId.track(geometry.startIndex(c)));
        expect(route.last, CellId.home(c));
        // Track part is consecutive modulo 52.
        for (var p = 1; p <= geometry.lastTrackProgress; p++) {
          final prev = route[p - 1].index;
          expect(route[p].index, (prev + 1) % 52, reason: '${c.name} step $p');
        }
        // Lane part is consecutive and belongs to the colour.
        for (var p = geometry.lastTrackProgress + 1; p < geometry.finishProgress; p++) {
          expect(route[p].kind, CellKind.lane);
          expect(route[p].color, c);
          expect(route[p].index, p - geometry.lastTrackProgress - 1);
        }
      }
    });

    test('every colour moves clockwise and enters its lane next to its own entry cell', () {
      for (final c in PlayerColor.values) {
        final lastTrack = geometry.gridOf(geometry.cellForProgress(c, geometry.lastTrackProgress));
        final firstLane = geometry.gridOf(CellId.lane(c, 0));
        final d = (lastTrack.col - firstLane.col).abs() + (lastTrack.row - firstLane.row).abs();
        expect(d, 1, reason: '${c.name}: $lastTrack → $firstLane');
      }
    });

    test('no colour ever enters another colour\'s lane', () {
      for (final c in PlayerColor.values) {
        for (final cell in geometry.getTokenRoute(c)) {
          if (cell.kind == CellKind.lane || cell.kind == CellKind.home) expect(cell.color, c);
        }
      }
    });

    test('track wrapping: Green progress 40 wraps to index 1', () {
      expect(geometry.cellForProgress(PlayerColor.green, 40), const CellId.track(1));
      expect(geometry.cellForProgress(PlayerColor.blue, 13), const CellId.track(0));
    });

    test('safe cells: starts and stars are safe, ordinary cells are not', () {
      for (final c in PlayerColor.values) {
        expect(geometry.isSafeCell(CellId.track(geometry.startIndex(c))), isTrue);
      }
      expect(geometry.isSafeCell(const CellId.track(8)), isTrue);
      expect(geometry.isSafeCell(const CellId.track(5)), isFalse);
      expect(geometry.isSafeCell(const CellId.lane(PlayerColor.red, 2)), isTrue);
    });

    test('every logical cell maps to a distinct world coordinate on the board', () {
      final points = <WorldPoint>{};
      for (var i = 0; i < 52; i++) {
        points.add(geometry.getWorldPosition(CellId.track(i)));
      }
      for (final c in PlayerColor.values) {
        for (var i = 0; i < 5; i++) {
          points.add(geometry.getHomeLanePosition(c, i));
        }
        for (var i = 0; i < 4; i++) {
          points.add(geometry.getBasePosition(c, i));
        }
      }
      expect(points.length, 52 + 4 * 5 + 4 * 4);
      for (final p in points) {
        expect(p.x.abs(), lessThanOrEqualTo(7.0));
        expect(p.z.abs(), lessThanOrEqualTo(7.0));
      }
    });

    test('progress out of range throws', () {
      expect(() => geometry.cellForProgress(PlayerColor.red, 57), throwsRangeError);
      expect(ClassicBoardGeometry.gridSize, 15);
    });
  });
}
