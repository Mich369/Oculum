import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:oculum_rl/widgets/oculum_lite_floor_map.dart';
import 'package:oculum_rl/widgets/oculum_lite_floor_map.dart';

LiteRun _atDepth(int depth) {
  final fresh = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.guanti,
    difficulty: LiteDifficulty.difficile,
  );
  final world = LiteRun.fromJson(
    fresh.toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
  );
  expect(world.enterSecretAct(), isTrue);
  while (world.secretDepth < depth) {
    final waves = world.secretFloor!.waves.length;
    for (var wave = 0; wave < waves && !world.stageClear; wave++) {
      _finishWave(world);
    }
    expect(
      world.stageClear,
      isTrue,
      reason: 'setup plane ${world.secretDepth}',
    );
    world.position = world.portalPosition;
    expect(world.advance(), isTrue);
  }
  expect(world.usesExpandedSecretFloor, isTrue);
  return world;
}

void _finishWave(LiteRun world) {
  for (final foe in world.enemies) {
    foe.hp = 0;
  }
  world.step(1 / 60);
}

LiteRun _legacyTwin(LiteRun world) {
  final snapshot = world.toJson(includeEffects: true);
  (snapshot['secret'] as Map).remove('mapRevision');
  final twin = LiteRun.fromJson(snapshot);
  expect(twin.usesExpandedSecretFloor, isFalse);
  expect(twin.secretDepth, world.secretDepth);
  return twin;
}

void _tick(LiteRun world, double seconds) {
  for (var elapsed = 0.0; elapsed < seconds - 1e-8; elapsed += 1 / 120) {
    world.step(min(1 / 120, seconds - elapsed));
  }
}

Point<double> _damageSite(LiteRun run, LiteSecretCue cue) {
  for (final slab in run.secretFloor!.platforms) {
    for (var y = slab.top + .6; y < slab.bottom - .4; y += .55) {
      for (var x = slab.left + .6; x < slab.right - .4; x += .55) {
        final at = Point<double>(x, y);
        if (cue.covers(at) && run.canChamberStrike(at)) return at;
      }
    }
  }
  throw StateError('Expected a real hazard on floor ${run.secretDepth}');
}

void main() {
  for (final depth in [1, 16, 33]) {
    test('terrain ramps for expanded floor $depth and keeps its warning', () {
      final current = _atDepth(depth);
      final legacy = _legacyTwin(current);
      for (final run in [current, legacy]) {
        run.hp = 500;
        run.shield = 0;
        for (final foe in run.enemies) {
          foe.stunned = 30;
          foe.cooldown = 30;
        }
        _tick(run, 2.25);
      }
      final warning = current.secretTerrainCue!;
      expect(
        warning.remaining,
        closeTo(legacy.secretTerrainCue!.remaining, 1e-8),
      );
      final at = _damageSite(legacy, warning);
      current.position = legacy.position = at;
      _tick(current, 1.4);
      _tick(legacy, 1.4);
      final legacyLoss = 500 - legacy.hp;
      final currentLoss = 500 - current.hp;
      expect(legacyLoss, greaterThan(0));
      expect(
        currentLoss / legacyLoss,
        closeTo(1.10 + .26 * (depth - 1) / 32, 1e-5),
      );
    });
  }

  for (final depth in [1, 16, 31]) {
    test('newly spawned wave on expanded $depth has higher Life', () {
      final current = _atDepth(depth);
      final legacy = _legacyTwin(current);
      expect(current.secretFloor!.waves.length, greaterThan(1));
      _finishWave(current);
      _finishWave(legacy);
      final foe = current.enemies.last;
      final earlier = legacy.enemies.last;
      expect(current.secretEnemyId(foe), legacy.secretEnemyId(earlier));
      expect(
        foe.maxHp / earlier.maxHp,
        closeTo(1.15 + .30 * (depth - 1) / 32, 1e-8),
      );
    });
  }

  testWidgets('raster captures forest, drowned realm, ice and final forge', (
    tester,
  ) async {
    const directory = String.fromEnvironment('OCULUM_SECRET_SCREENSHOTS');
    final capture = directory.isNotEmpty;
    final renderKey = GlobalKey();
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final depth in [3, 9, 18, 33]) {
      final run = _atDepth(depth);
      final enemy = run.enemies.first;
      final at = enemy.position - const Point<double>(3, 0);
      run.position = run.canChamberStrike(at) ? at : enemy.position;
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: renderKey,
            child: OculumLiteArena(run: run),
          ),
        ),
      );
      await tester.runAsync(() async {
        final context = tester.element(find.byType(OculumLiteArena));
        final tile = switch (depth) {
          3 => 'terreno-foresta-tile-ink.webp',
          9 => 'terreno-ali-affogato.webp',
          18 => 'terreno-deserto-tile-ink.webp',
          _ => 'terreno-sotterraneo-tile-ink.webp',
        };
        final boss = switch (depth) {
          3 => 'dendral-ink.webp',
          9 => 'regina-abissi-respirabili.webp',
          18 => 'drago-notte-polare.webp',
          _ => 'iridefice-ink.webp',
        };
        await Future.wait([
          precacheImage(AssetImage('assets/oculum/lite/$tile'), context),
          precacheImage(AssetImage('assets/oculum/lite/secret/$boss'), context),
        ]);
      });
      await tester.pumpAndSettle();
      final pane = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(renderKey),
      );
      expect(pane.size, const Size(1280, 720));
      if (capture) {
        await tester.runAsync(() async {
          final image = await pane.toImage();
          try {
            final file = File(
              '$directory/secret-$depth-${run.secretFloor!.plane}.png',
            );
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await file.create(recursive: true);
            await file.writeAsBytes(png.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the expanded Secret map opens with its recorded landmarks', (
    tester,
  ) async {
    final world = _atDepth(18);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: OculumLiteFloorMap(run: world, tiny: false)),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Apri mappa del piano'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Chiudi'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
