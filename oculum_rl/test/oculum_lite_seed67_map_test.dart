import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_floor_map.dart';

LiteRun _run(
  int seed, {
  bool enableSeed67Map = true,
  int players = 1,
  LiteBiome? biome,
  LiteDifficulty difficulty = LiteDifficulty.medio,
}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.spadaScudo,
  biome: biome ?? LiteBiome.startingZone(seed),
  difficulty: difficulty,
  explorationRoutes: true,
  suspendedRoutes: true,
  compassChambers: true,
  enableSeed67Map: enableSeed67Map,
  playerCount: players,
);

LiteRun _restore(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
  enableCompassChambers: true,
);

List<List<Object>> _platforms(LiteRun run) => [
  for (final p in run.visibleSuspendedPlatforms)
    [p.sector.name, p.left, p.top, p.right, p.bottom, p.bridge],
];

String _layoutHash(LiteRun run) =>
    sha256.convert(utf8.encode(jsonEncode(_platforms(run)))).toString();

void _walkTo(LiteRun run, Point<double> goal) {
  const step = 1 / 120;
  for (var i = 0; i < 1400; i++) {
    final delta = goal - run.position;
    final distance = delta.magnitude;
    if (distance < .07) return;
    run.step(step, move: delta * (1 / distance), walk: true);
  }
  fail('Could not walk from ${run.position} to $goal (${run.message})');
}

const _routeToFight = [
  Point<double>(8, 16),
  Point<double>(21.5, 16),
  Point<double>(21.5, 27.5),
  Point<double>(35.25, 27.5),
  Point<double>(35.25, 17),
  Point<double>(55.5, 17),
  Point<double>(55.5, 31.5),
  Point<double>(71, 31.5),
];

void main() {
  test('seed 67 has supported n and o rooms and an empty counter', () {
    final run = _run(67);
    expect(run.usesSeed67Map, isTrue);
    expect(run.hasFloorMap, isTrue);
    expect(run.hasMapped(LiteMapSector.uscita), isFalse);
    for (final (solid, hole) in const [
      (Point<double>(8, 35), Point<double>(15, 35)),
      (Point<double>(21, 35), Point<double>(28, 35)),
      (Point<double>(45, 15), Point<double>(45, 26)),
      (Point<double>(45, 37), Point<double>(64, 37)),
      (Point<double>(75, 35), Point<double>(75, 20)),
    ]) {
      expect(run.canChamberStrike(solid), isTrue, reason: '$solid');
      expect(run.canChamberStrike(hole), isFalse, reason: '$hole');
    }
    expect(run.suspendedCrossings, isEmpty);
    expect(run.enemies, hasLength(3));
    final dot = run.visibleSuspendedPlatforms.singleWhere(
      (p) => p.sector == LiteMapSector.uscita,
    );
    expect(dot.contains(run.chamberCenter), isTrue);
    expect(dot.contains(run.portalPosition), isTrue);
    for (final enemy in run.enemies) {
      expect(dot.contains(enemy.position), isTrue);
      expect(run.canChamberStrike(enemy.position), isTrue);
    }
    expect(run.canChamberStrike(run.restPosition), isTrue);
    for (final station in run.explorationStations) {
      expect(run.canChamberStrike(run.restStationPoint(station)), isTrue);
    }
    for (final chest in run.floorChests) {
      expect(run.canChamberStrike(chest.position), isTrue);
    }
  });

  test('walk to the dot, defeat both waves and take the real portal', () {
    final run = _run(67, difficulty: LiteDifficulty.moltoFacile);
    for (final at in _routeToFight) {
      _walkTo(run, at);
    }
    expect(run.hasMapped(LiteMapSector.uscita), isTrue);
    final beforeFight = _restore(run);
    _walkTo(beforeFight, beforeFight.portalPosition);
    expect(beforeFight.hasPortalNearby, isFalse);
    expect(beforeFight.advance(), isFalse);
    final arena = run.visibleSuspendedPlatforms.singleWhere(
      (p) => p.sector == LiteMapSector.uscita,
    );
    var facedElite = false;
    for (var frame = 0; frame < 9000 && !run.stageClear; frame++) {
      if (run.finished) break;
      final enemy = run.enemies.where((e) => !run.isFloorMimic(e)).firstOrNull;
      if (enemy == null) {
        run.step(1 / 120);
        continue;
      }
      if (enemy.chamberSeat != null && !facedElite) {
        expect(arena.contains(enemy.position), isTrue);
        expect(run.advance(), isFalse);
        facedElite = true;
      }
      final delta = enemy.position - run.position;
      final distance = delta.magnitude;
      if (distance <= run.weaponReach(run.weapon) + enemy.radius - .15) {
        run.attack(enemy.position);
        run.step(1 / 120);
      } else {
        run.step(1 / 120, move: delta * (1 / distance));
      }
    }
    expect(
      facedElite,
      isTrue,
      reason:
          '${run.message} / ${run.hp} HP at ${run.position}; '
          'enemies: ${run.enemies.map((e) => '${e.kind.name}/${e.hp}@${e.position}').join(', ')}',
    );
    expect(run.stageClear, isTrue, reason: run.message);
    expect(run.eliteDefeated, isTrue);
    _walkTo(run, run.portalPosition);
    expect(run.hasPortalNearby, isTrue);
    expect(run.advance(), isTrue);
    expect(run.stage, 1);
    expect(run.usesSeed67Map, isFalse);
    expect(run.toJson().containsKey('seed67Map'), isFalse);
    expect(_platforms(run), _platforms(_restore(run)));
  });

  test('new seed-67 snapshots keep geometry and guest positions', () {
    final host = _run(67, players: 2);
    expect(
      host.addCoopFighter('peer', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    expect(host.coopPortalOpen, isFalse);
    final guest = host.coopFighter('peer')!;
    expect(host.canChamberStrike(guest.position), isTrue);
    for (final at in _routeToFight.take(4)) {
      _walkTo(host, at);
    }
    final reopened = _restore(host);
    expect(reopened.usesSeed67Map, isTrue);
    expect(reopened.usesSuspendedFloor, isTrue);
    expect(reopened.position, host.position);
    expect(reopened.coopFighter('peer')?.position, guest.position);
    expect(reopened.portalPosition, host.portalPosition);
    expect(reopened.coopPortalOpen, isFalse);
    expect(_platforms(reopened), _platforms(host));
    for (final at in _routeToFight.skip(4)) {
      _walkTo(reopened, at);
    }
    expect(reopened.hasMapped(LiteMapSector.uscita), isTrue);
  });

  test('legacy 67 checkpoint and seeds 76 and 3690 retain original layouts', () {
    final original = _run(67, enableSeed67Map: false);
    final legacy = _restore(original);
    expect(legacy.usesSeed67Map, isFalse);
    expect(legacy.position, const Point<double>(31.25, 27));
    expect(legacy.chamberCenter, const Point<double>(61.5, 7.45));
    expect(legacy.portalPosition, const Point<double>(64.3, 7.45));
    expect(_platforms(legacy), _platforms(original));
    expect(_platforms(legacy), hasLength(55));
    expect(
      _layoutHash(legacy),
      '0bf003c69998ee327375ceeb44ece8a177125552bd31d1cc29e83a1b613ea55a',
    );
    expect(
      legacy.enemies.map((e) => e.position),
      original.enemies.map((e) => e.position),
    );
    // Recorded directly from the 0.9.80 simulator before adding the new floor.
    for (final (seed, slabs, hash) in [
      (
        76,
        54,
        '327487a406966a11a479c0e8bca0b4842b72a358aa09a74481081c0b6f0f40ef',
      ),
      (
        3690,
        53,
        '0a9636d495a22f9a3db694ee59e58772c9aefb0ac93b84f959fc02c880cf12de',
      ),
    ]) {
      final run = _run(seed);
      expect(run.usesSeed67Map, isFalse);
      expect(_platforms(run), hasLength(slabs));
      expect(_layoutHash(run), hash);
      expect(_platforms(run), _platforms(_run(seed, enableSeed67Map: false)));
    }
  });

  for (final tiny in [false, true]) {
    testWidgets('seed 67 silhouette visible before exploration ($tiny)', (
      tester,
    ) async {
      final run = _run(67);
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: key,
              child: OculumLiteFloorMap(run: run, tiny: tiny),
            ),
          ),
        ),
      );
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final data = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        int pixel(double x, double y) => data.getUint32(
          ((y * image.height / run.height).floor() * image.width +
                  (x * image.width / run.width).floor()) *
              4,
        );
        expect(pixel(45, 26), 0x08070cff);
        expect(pixel(15, 35), 0x08070cff);
        expect(pixel(64, 37), 0x08070cff);
        expect(pixel(45, 15), isNot(0x08070cff));
        expect(pixel(21, 35), isNot(0x08070cff));
        expect(pixel(74.5, 33.5), 0x624c60ff);
        expect(run.hasMapped(LiteMapSector.uscita), isFalse);
        final captureDir = Platform.environment['OCULUM_SEED67_CAPTURE_DIR'];
        if (captureDir != null) {
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          File('$captureDir/minimappa-${tiny ? '98' : '128'}.png')
              .writeAsBytesSync(png.buffer.asUint8List());
        }
        image.dispose();
      });
    });
  }

  testWidgets('the opened map shows the three ground silhouettes', (
    tester,
  ) async {
    final run = _run(67);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => RepaintBoundary(key: key, child: child),
        home: Center(child: OculumLiteFloorMap(run: run)),
      ),
    );
    await tester.tap(find.byType(OculumLiteFloorMap));
    await tester.pumpAndSettle();
    final map = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.painter.runtimeType.toString() == '_FloorMapPaint',
      ),
    );
    expect(map, findsOneWidget);
    final scene = tester.getRect(find.byKey(key));
    final viewport = tester.getRect(map).shift(-scene.topLeft);
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final recorder = ui.PictureRecorder();
      final cropped = Offset.zero & viewport.size;
      Canvas(recorder).drawImageRect(image, viewport, cropped, Paint());
      final picture = recorder.endRecording();
      final mapImage = await picture.toImage(
        viewport.width.round(),
        viewport.height.round(),
      );
      final data = (await mapImage.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      int pixel(double x, double y) => data.getUint32(
        ((y * mapImage.height / run.height).floor() * mapImage.width +
                (x * mapImage.width / run.width).floor()) *
            4,
      );
      expect(pixel(45, 26), 0x08070cff);
      expect(pixel(15, 35), 0x08070cff);
      expect(pixel(64, 37), 0x08070cff);
      expect(pixel(45, 15), isNot(0x08070cff));
      expect(pixel(21, 35), isNot(0x08070cff));
      expect(pixel(74.5, 33.5), 0x624c60ff);
      expect(run.hasMapped(LiteMapSector.uscita), isFalse);
      final captureDir = Platform.environment['OCULUM_SEED67_CAPTURE_DIR'];
      if (captureDir != null) {
        final png = (await mapImage.toByteData(
          format: ui.ImageByteFormat.png,
        ))!;
        File('$captureDir/mappa-aperta.png')
            .writeAsBytesSync(png.buffer.asUint8List());
      }
      mapImage.dispose();
      picture.dispose();
      image.dispose();
    });
  });
}
