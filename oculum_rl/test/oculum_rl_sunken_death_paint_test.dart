import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _lite = 'assets/oculum/lite';

class _RecordingCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

LiteRun _run() => LiteRun(
  seed: 251,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  playerCount: 2,
  difficulty: LiteDifficulty.difficile,
);

void _defeat(LiteRun run, LiteEnemy enemy) {
  run.projectiles.add(
    LiteProjectile(
      position: enemy.position - const Point(.65, 0),
      direction: const Point(1, 0),
      speed: 15,
      remaining: 5,
      damage: 10000,
      fromEnemy: false,
    ),
  );
  run.step(.065);
  expect(enemy.hp, 0);
  expect(run.defeats.map((effect) => effect.subjectId), contains(enemy.id));
}

Future<({List<Rect> cells, bool settled})> _draw(
  WidgetTester tester,
  LiteRun run,
  AssetImage art, {
  double? thickness,
}) async {
  await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
  final arena = find.byType(OculumLiteArena);
  final assetContext = tester.element(arena);
  ImageInfo? artInfo;
  await tester.runAsync(() async {
    for (final body in {
      for (final enemy in run.visibleFightBodies)
        if (OculumLiteArena.bestiaryBodies[enemy.kind] case final base?) base,
    }) {
      await precacheImage(body, assetContext, onError: (error, _) => throw error);
    }
    await precacheImage(art, assetContext);
    final stream = art.resolve(createLocalImageConfiguration(assetContext));
    final listener = ImageStreamListener((info, _) => artInfo = info);
    stream.addListener(listener);
    stream.removeListener(listener);
  });
  expect(artInfo, isNotNull, reason: art.assetName);
  await tester.pumpAndSettle();
  final painter = tester
      .widget<CustomPaint>(
        find.descendant(of: arena, matching: find.byType(CustomPaint)),
      )
      .painter!;
  final canvas = _RecordingCanvas();
  painter.paint(canvas, const Size(800, 600));
  final cells = <Rect>[];
  var settled = false;
  for (final call in canvas.invocations) {
    final invocation = call.invocation;
    final args = invocation.positionalArguments;
    if (invocation.memberName == #drawImageRect &&
        (args[0] as ui.Image).isCloneOf(artInfo!.image)) {
      cells.add(args[1] as Rect);
    }
    if (thickness != null &&
        invocation.memberName == #scale &&
        args[0] == 1 &&
        args[1] == thickness) {
      settled = true;
    }
  }
  artInfo!.dispose();
  return (cells: cells, settled: settled);
}

void main() {
  for (final (kind, livery, asset, column, row, width, height, thickness) in [
    (
      LiteEnemyKind.rondineGuglie,
      null,
      'rondine-guglie-ink.webp',
      0,
      0,
      256.0,
      256.0,
      .47,
    ),
    (
      LiteEnemyKind.rondineGuglie,
      LiteEnemyLivery.ocra,
      'rondine-guglie-i-motion-ink.png',
      0,
      0,
      256.0,
      256.0,
      .47,
    ),
    (
      LiteEnemyKind.rondineGuglie,
      LiteEnemyLivery.perlaMagenta,
      'rondine-guglie-j-motion-ink.png',
      0,
      0,
      256.0,
      256.0,
      .47,
    ),
    (
      LiteEnemyKind.gelycryn,
      null,
      'funerys-gelycryn-andature.webp',
      4,
      0,
      256.0,
      256.0,
      .62,
    ),
    (
      LiteEnemyKind.rasvyr,
      null,
      'curatore-e-combattenti.png',
      2,
      4,
      360.0,
      240.0,
      .56,
    ),
    (LiteEnemyKind.sacrycrab, null, null, 8, 7, 288.0, 176.0, null),
    (LiteEnemyKind.thalvyr, null, null, 8, 8, 288.0, 176.0, null),
  ]) {
    final label = livery == null
        ? kind.label
        : '${kind.label} (${livery.name})';
    testWidgets('$label draws its defeat pose', (tester) async {
      final enemy = LiteEnemy(992, kind, const Point(10, 11), 10)
        ..livery = livery
        ..cooldown = 20;
      final run = _run()
        ..position = const Point(8, 11)
        ..enemies.clear()
        ..enemies.add(enemy)
        ..obstacles.clear()
        ..fauna.clear();
      final art = asset == null
          ? OculumLiteArena.rosterMotion
          : AssetImage('$_lite/$asset');
      final alive = await _draw(tester, run, art, thickness: thickness);
      expect(alive.cells, isNotEmpty);
      expect(alive.settled, isFalse);

      _defeat(run, enemy);
      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      final fallen = await _draw(tester, restored, art, thickness: thickness);
      expect(
        fallen.cells,
        contains(Rect.fromLTWH(column * width, row * height, width, height)),
      );
      if (thickness != null) expect(fallen.settled, isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a drowned foe keeps its defeat cel when the next wave spawns', (
    tester,
  ) async {
    final checkpoint = _run().toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'];
    final run = LiteRun.fromJson(checkpoint);
    expect(run.enterSecretAct(), isTrue);
    while (run.secretDepth < 7) {
      while (!run.stageClear) {
        for (final enemy in run.enemies) {
          enemy.hp = 0;
        }
        run.step(.065);
      }
      run.position = LiteSecretAct.exit;
      expect(run.advance(), isTrue);
    }
    final firstWave = run.enemies.toList();
    final razziatore = firstWave.last;
    run.position = razziatore.position - const Point(3, 0);
    run.obstacles.clear();
    for (final enemy in firstWave) {
      enemy.cooldown = 20;
      _defeat(run, enemy);
    }
    expect(run.enemies.single.id, isNot(razziatore.id));
    expect(run.secretEnemyId(razziatore), isNull);

    const art = AssetImage('$_lite/secret/razziatore-fronde.webp');
    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    for (final view in [run, restored]) {
      final drawn = await _draw(tester, view, art);
      expect(drawn.cells, contains(const Rect.fromLTWH(768, 256, 256, 256)));
    }
    await tester.pumpWidget(const SizedBox());
  });
}
