import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_floor_map.dart';

LiteRun _enter(int seed) {
  final base = LiteRun(
    seed: seed,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.difficile,
  );
  final run = LiteRun.fromJson(
    base.toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
  );
  expect(run.enterSecretAct(), isTrue);
  return run;
}

Iterable<(LiteMapSector, double, double, double, double, bool)> _geometry(
  List<LiteFloorPlatform> platforms,
) => platforms.map(
  (p) => (p.sector, p.left, p.top, p.right, p.bottom, p.bridge),
);

double _walk(LiteRun run, Iterable<Point<double>> points) {
  var distance = 0.0;
  for (final end in points) {
    for (var i = 0; i < 900 && run.position.distanceTo(end) > .12; i++) {
      final before = run.position;
      run.step(.04, move: end - before, walk: true);
      distance += run.position.distanceTo(before);
    }
    expect(
      run.position.distanceTo(end),
      lessThanOrEqualTo(.12),
      reason:
          'Seed ${run.seed}, piano ${run.secretDepth}, da ${run.position} a $end',
    );
  }
  return distance;
}

const _west = [Point<double>(5.2, 54), Point<double>(5.2, 30)];

List<Point<double>> _east(LiteRun run) {
  final lanes = run.secretFloor!.platforms.where(
    (p) => p.sector == LiteMapSector.retro && p.right < 20,
  );
  final outer = lanes.singleWhere((p) => p.bottom > 52);
  final turn = lanes.singleWhere(
    (p) => p.top == outer.top && p.bottom < outer.bottom,
  );
  final turnY = (turn.top + turn.bottom) / 2;
  final outerX = (outer.left + outer.right) / 2;
  final halfWidth = (turn.bottom - turn.top) / 2;
  final innerX = turn.left + halfWidth;
  return [
    Point(outerX, 54),
    Point(outerX, turnY),
    Point(innerX, turnY),
    Point(innerX, 30),
  ];
}

void main() {
  testWidgets(
    'La mappa estesa si apre sul piano nuovo e sul checkpoint precedente',
    (tester) async {
      final current = _enter(251);
      final frame = current.toJson()..['position'] = [7, 27];
      (frame['secret'] as Map).remove('mapRevision');
      final legacy = LiteRun.fromJson(frame);

      for (final run in [current, legacy]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(child: OculumLiteFloorMap(run: run)),
            ),
          ),
        );
        await tester.tap(find.byType(OculumLiteFloorMap));
        await tester.pumpAndSettle();
        expect(find.text('Mappa del piano'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Chiudi'));
        await tester.pumpAndSettle();
      }
    },
  );

  test('Tutti i 33 piani hanno due vie reali da e verso il nuovo atrio', () {
    var run = _enter(251);
    final branches = <String>{};
    for (var depth = 1; depth <= LiteSecretAct.stageCount; depth++) {
      expect(run.secretDepth, depth);
      expect(run.usesExpandedSecretFloor, isTrue);
      expect(run.width, 84);
      expect(run.height, 84);
      expect(run.position, run.secretFloorArrival);
      expect(run.inExplorationAtrium(run.position), isTrue);
      expect(run.inExplorationAtrium(LiteSecretAct.arrival), isTrue);
      expect(run.portalPosition, LiteSecretAct.exit);
      expect(
        run.floorRooms
            .singleWhere((room) => room.sector == LiteMapSector.uscita)
            .label,
        run.secretFloor!.label,
      );
      expect(run.floorSectorAt(const Point(10, 50)), isNull);

      final authored = LiteSecretAct.floors[depth - 1].platforms;
      expect(
        _geometry(run.secretFloor!.platforms.take(authored.length).toList()),
        _geometry(authored),
      );
      // Stop attacks during the route inspection, including on the last floor.
      run = LiteRun.fromJson(
        run.toJson()
          ..['stageClear'] = true
          ..['enemies'] = <Object>[],
      );
      final initial = run.secretFloorArrival;
      const junction = LiteSecretAct.arrival;
      final east = _east(run);
      branches.add(east.join('/'));
      final westLength = _walk(run, [..._west, junction]);
      expect(westLength, greaterThan(29));
      final eastLength = _walk(run, [...east.reversed, initial]);
      expect(eastLength, greaterThan(30));

      final checkpoint = LiteRun.fromJson(run.toJson());
      expect(checkpoint.usesExpandedSecretFloor, isTrue);
      expect(checkpoint.position, run.position);
      expect(
        _geometry(checkpoint.secretFloor!.platforms),
        _geometry(run.secretFloor!.platforms),
      );
      run = checkpoint;
      _walk(run, [...east, junction]);
      _walk(run, [..._west.reversed, initial]);
      _walk(run, [
        ..._west,
        junction,
        const Point<double>(26, 27),
        const Point<double>(35.25, 22.5),
        const Point<double>(55.5, 22.5),
        const Point<double>(56, 27),
        run.portalPosition,
      ]);
      if (depth < LiteSecretAct.stageCount) {
        expect(run.advance(), isTrue);
      } else {
        expect(run.advance(), isFalse);
      }
    }
    expect(branches, hasLength(8));
  });

  test(
    'Il checkpoint precedente resta sulla geometria originale fino al varco',
    () {
      final current = _enter(252);
      final saved = current.toJson()
        ..['position'] = [12.5, 27.1]
        ..['stageClear'] = true
        ..['enemies'] = <Object>[];
      final secret = saved['secret'] as Map;
      expect(secret.remove('mapRevision'), 1);
      final old = LiteRun.fromJson(saved);
      expect(old.usesExpandedSecretFloor, isFalse);
      expect(old.position, const Point(12.5, 27.1));
      expect(old.secretFloorArrival, LiteSecretAct.arrival);
      expect(old.width, 84);
      expect(old.height, 54);
      expect(old.secretMazeSocket, isNull);
      expect(
        _geometry(old.secretFloor!.platforms),
        _geometry(LiteSecretAct.floors.first.platforms),
      );
      expect((old.toJson()['secret'] as Map)['mapRevision'], isNull);
      final roundTrip = LiteRun.fromJson(old.toJson());
      expect(roundTrip.position, old.position);
      _walk(roundTrip, [
        const Point<double>(26, 27),
        const Point<double>(35.25, 22.5),
        const Point<double>(55.5, 22.5),
        const Point<double>(56, 27),
        roundTrip.portalPosition,
      ]);
      expect(roundTrip.advance(), isTrue);
      expect(roundTrip.secretDepth, 2);
      expect(roundTrip.usesExpandedSecretFloor, isTrue);
      expect(roundTrip.position, roundTrip.secretFloorArrival);
      expect((roundTrip.toJson()['secret'] as Map)['mapRevision'], 1);
    },
  );
}
