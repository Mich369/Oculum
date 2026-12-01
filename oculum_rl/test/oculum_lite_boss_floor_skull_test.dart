import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

LiteRun room(String grade) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.spadaScudo,
    biome: LiteBiome.dungeon,
    explorationRoutes: true,
    suspendedRoutes: true,
  );
  while (run.chamberGrade != grade && run.stage < 5) {
    run
      ..stageClear = true
      ..position = run.portalPosition;
    if (run.awaitsRestHub) expect(run.enterRestHub(), isTrue);
    run.position = run.portalPosition;
    expect(run.advance(LiteBiome.dungeon), isTrue);
  }
  expect(run.chamberGrade, grade);
  expect(run.bossFloorSkullSite, isNotNull);
  return run;
}

void complete(LiteRun run) {
  for (var i = 0; i < 10 && !run.stageClear; i++) {
    for (final enemy in run.enemies) {
      enemy.hp = 0;
    }
    run.step(.05);
  }
  expect(run.stageClear, isTrue);
}

void main() {
  for (final grade in ['Élite', 'Mini-boss', 'Boss']) {
    test('il teschio di $grade si rompe al completamento', () {
      final run = room(grade);
      final actors = run.enemies.toList();
      expect(actors.length, greaterThan(1));
      for (final enemy in actors.skip(1)) {
        enemy.hp = 0;
      }
      run.step(.04);
      expect(run.stageClear, isFalse);
      expect(run.bossFloorSkullStartedAt, isNull);
      complete(run);
      final start = run.bossFloorSkullStartedAt!;
      final remote = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(remote.bossFloorSkullStartedAt, start);
      expect(remote.bossFloorSkullSite, run.bossFloorSkullSite);
      final saved = LiteRun.fromJson(run.toJson());
      expect(saved.stageClear, isTrue);
      expect(saved.bossFloorSkullStartedAt, isNull);
      run.step(.10);
      expect(run.bossFloorSkullStartedAt, start);
    });
  }

  testWidgets('il pavimento disegna crepe, frammenti e dissolvenza', (
    tester,
  ) async {
    final run = room('Élite');
    final frame = ValueNotifier<int>(0);
    addTearDown(frame.dispose);
    final key = GlobalKey();
    run.position = run.bossFloorSkullSite! - const Point<double>(2.7, 0);
    tester.view.physicalSize = const Size(1024, 576);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: OculumLiteArena(run: run, view: frame),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 350));
    });
    await tester.pump();
    final output = Platform.environment['OCULUM_SKULL_CAPTURE'];
    Future<List<int>?> capture(String name) => tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      try {
        final result = (await image.toByteData(format: ui.ImageByteFormat.png))!
            .buffer
            .asUint8List();
        if (output != null) {
          await File('$output/$name.png').writeAsBytes(result);
        }
        return result;
      } finally {
        image.dispose();
      }
    });
    final solid = await capture('01-inciso');
    complete(run);
    frame.value++;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final cracked = await capture('02-crepe');
    await tester.pump(const Duration(milliseconds: 720));
    final falling = await capture('03-frammenti');
    await tester.pump(const Duration(seconds: 1));
    final gone = await capture('04-dissolto');
    expect(solid, isNot(equals(cracked)));
    expect(cracked, isNot(equals(falling)));
    expect(falling, isNot(equals(gone)));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
