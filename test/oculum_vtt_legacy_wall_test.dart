import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_vtt_controls_test.dart' show openVttMap;

class _Transport extends OculumRealtimeService {
  _Transport()
    : super(
        roomId: 'vtt-test',
        playerName: 'Local',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'co_master';
  }
  @override
  bool get isConnected => true;
}

void main() {
  testWidgets(
    'Both current and 409 half walls support height changes without losing other wall data',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        final scene = state.vttState.activeScene as OculumVttScene;
        state.vttState.masterBypassCollisions = false;
        final barrier = <String, dynamic>{
          'type': 'wall',
          'halfHeight': true,
          'id': 'old',
          'blocksVision': false,
          'blocksMovement': true,
          'a': [.50, .25],
          'b': [.50, .75],
          'note': 'keep',
        };
        scene.walls.add(barrier);
        await openVttMap(tester, state);
        final canvas = find.byKey(const ValueKey('vtt-board-canvas'));
        Future<void> menu(String name, {bool disable = false}) async {
          await tester.longPressAt(tester.getCenter(canvas));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(name));
          await tester.pumpAndSettle();
          if (disable) {
            state.vttState.modules['walls_doors'] = false;
          }
          await tester.tap(find.text(name));
          await tester.pumpAndSettle();
          p.cancelPendingSave();
        }

        bool blocked(double elevation) => oculumVttMovementBlocked(
          const Offset(.1, .5),
          const Offset(.9, .5),
          scene.walls,
          token: {'elevationMeters': elevation},
        );
        expect(blocked(0), isTrue);
        expect(blocked(1), isFalse);
        await menu('Alza a muro intero');
        expect(blocked(1), isTrue);
        expect(barrier.containsKey('halfHeight'), isFalse);
        expect(barrier['blocksVision'], isTrue);
        await menu('Abbassa a mezzo muro');
        expect(barrier['type'], 'halfWall');
        expect(barrier['halfHeight'], isTrue);
        expect(barrier['blocksVision'], isFalse);
        expect(barrier['blocksShots'], isFalse);
        expect(blocked(1), isFalse);
        expect(barrier['note'], 'keep');
        await menu('Alza a muro intero', disable: true);
        expect(barrier['type'], 'halfWall');
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets(
    'Stale local Master flag cannot grant a co-Master the collision override',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        state.modalitaMaster = true;
        state.realtimeService = _Transport();
        state.sonoCoMaster = true;
        final dialog = p.boardModules();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('vtt-master-bypass')), findsNothing);
        if (find.byType(AlertDialog).evaluate().isNotEmpty) {
          await tester.tap(find.text('Annulla').last);
          await tester.pumpAndSettle();
        }
        await dialog;
        expect(tester.takeException(), isNull);
      } finally {
        state.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );
}
