import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  test('Remote drag and snap respect a low wall at ground level only', () {
    final scene = OculumVttScene.empty()..snapToGrid = false;
    const a = Offset(.2, .5);
    const b = Offset(.8, .5);
    final barrier = <String, dynamic>{
      'type': 'halfWall',
      'a': [.5, .2],
      'b': [.5, .8],
      'blocksMovement': true,
      'blocksVision': false,
      'blocksShots': false,
    };
    scene.walls.add(barrier);
    Offset drop(double height, {bool enabled = true}) => oculumVttRemoteDrop(
      origin: a,
      end: b,
      board: const Size.square(400),
      scene: scene,
      wallsEnabled: enabled,
      token: {'elevationMeters': height},
    );
    expect(drop(0), a);
    expect(drop(0, enabled: false), b);
    expect(drop(1.25), b);
    scene
      ..gridType = 'square'
      ..gridSizePx = 40
      ..snapToGrid = true;
    barrier['a'] = [.58, .2];
    barrier['b'] = [.58, .8];
    Offset snap(double altitude) => oculumVttRemoteDrop(
      origin: a,
      end: const Offset(.56, .5),
      board: const Size.square(400),
      scene: scene,
      wallsEnabled: true,
      token: {'elevationMeters': altitude},
    );
    expect(snap(0), const Offset(.56, .5));
    expect(snap(1), const Offset(.6, .5));
    scene.snapToGrid = false;
    barrier['type'] = 'wall';
    expect(drop(1.25), a);
    barrier['halfHeight'] = true;
    expect(drop(0), a);
    expect(drop(1.25), b);
    expect(drop(double.nan), a);
    expect(drop(double.infinity), a);
    barrier['type'] = 'door';
    expect(drop(1.25), a);
    barrier['open'] = true;
    expect(drop(0), b);
  });

  testWidgets(
    'Half wall blocks ground movement only, survives sharing and undo',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final board = state.vttState as OculumVttState;
      board.masterBypassCollisions = true;
      final dialog = p.boardModules();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final switcher = find.byKey(const ValueKey('vtt-master-bypass'));
      await tester.tap(switcher);
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Salva'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await dialog;
      expect(board.masterBypassCollisions, isFalse);
      board.activeScene.snapToGrid = false;
      const half = OculumVttTool.halfWall;
      board.modules['walls_doors'] = false;
      expect(p.boardTools, isNot(contains(half)));
      board.modules['walls_doors'] = true;
      expect(p.boardTools, contains(half));
      p.drawBoardSegment(half, const Offset(45, 50), const Offset(45, 50));
      expect(board.activeScene.walls, isEmpty);
      p.drawBoardSegment(half, const Offset(200, 30), const Offset(200, 370));
      await tester.pump();
      final segment = board.activeScene.walls.single;
      expect(segment['type'], 'halfWall');
      expect(segment['blocksMovement'], isTrue);
      expect(segment['blocksVision'], isFalse);
      expect(segment['blocksShots'], isFalse);
      final shared = OculumVttScene.fromJson(
        board.activeScene.toJson(includePrivate: false),
      );
      expect(shared.walls.single, segment);
      const step = Offset(200, 0);
      final pawn = <String, dynamic>{'x': .25, 'y': .5};
      expect(p.boardStep(pawn, step), Offset.zero);
      for (final invalid in [-1, 0, 'NaN', 'Infinity']) {
        expect(
          p.boardStep({...pawn, 'elevationMeters': invalid}, step),
          Offset.zero,
        );
      }
      expect(p.boardStep({...pawn, 'elevationMeters': 2}, step), step);
      p.undoBoard();
      await tester.pump();
      expect((state.vttState as OculumVttState).activeScene.walls, isEmpty);
      p.redoBoard();
      await tester.pump();
      expect(
        (state.vttState as OculumVttState).activeScene.walls.single,
        segment,
      );
      await closeFixture(tester, p);
    },
  );
}
