import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _north = AssetImage('assets/oculum/lite/fayrek-camminata-nord-ink.webp');
const _south = AssetImage('assets/oculum/lite/fayrek-camminata-sud-ink.webp');
const _start = Point<double>(17, 11);
const _towardNorth = Point<double>(17, 2);
const _towardSouth = Point<double>(17, 20);

class _RecordingCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

typedef _Frame = ({Rect source, Rect target, double scaleX});

LiteRun _scene(Point<double> target) {
  final campaign = LiteRun(
    seed: 5,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    biome: LiteBiome.campo,
    explorationRoutes: true,
    suspendedRoutes: true,
  )..enemies.clear();
  campaign.step(.02);
  final boss = campaign.enemies.single;
  expect(boss.kind, LiteEnemyKind.fayrek);

  final run =
      LiteRun(
          seed: 5,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          biome: LiteBiome.campo,
        )
        ..position = target
        ..stageClear = true
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
  run.enemies.add(
    boss
      ..position = _start
      ..cooldown = 5,
  );
  run.step(1 / 24);
  return run;
}

Future<ui.Image> _atlas(BuildContext context, AssetImage asset) async {
  final ready = Completer<ui.Image>();
  final stream = asset.resolve(createLocalImageConfiguration(context));
  final listener = ImageStreamListener((info, _) {
    final image = info.image.clone();
    info.dispose();
    ready.complete(image);
  }, onError: (error, stack) => ready.completeError(error, stack));
  stream.addListener(listener);
  try {
    return await ready.future;
  } finally {
    stream.removeListener(listener);
  }
}

Future<({CustomPainter painter, ui.Image north, ui.Image south})> _mount(
  WidgetTester tester,
  LiteRun run,
) async {
  final arena = find.byType(OculumLiteArena);
  await tester.pumpWidget(
    MaterialApp(home: OculumLiteArena(run: run, wholeArena: true)),
  );
  final images = (await tester.runAsync(() async {
    final context = tester.element(arena);
    await precacheImage(
      OculumLiteArena.bestiaryBodies[LiteEnemyKind.fayrek]!,
      context,
      onError: (error, _) => throw error,
    );
    return (await _atlas(context, _north), await _atlas(context, _south));
  }))!;
  addTearDown(images.$1.dispose);
  addTearDown(images.$2.dispose);
  await tester.pumpAndSettle();
  return (
    painter: tester
        .widget<CustomPaint>(
          find.descendant(of: arena, matching: find.byType(CustomPaint)),
        )
        .painter!,
    north: images.$1,
    south: images.$2,
  );
}

List<_Frame> _walkFrames(CustomPainter painter, ui.Image atlas) {
  final canvas = _RecordingCanvas();
  painter.paint(canvas, const Size(800, 600));
  final frames = <_Frame>[];
  var scaleX = 0.0;
  for (final entry in canvas.invocations) {
    final call = entry.invocation;
    final args = call.positionalArguments;
    if (call.memberName == #scale) scaleX = (args.first as num).toDouble();
    if (call.memberName != #drawImageRect) continue;
    if (!(args.first as ui.Image).isCloneOf(atlas)) continue;
    frames.add((
      source: args[1] as Rect,
      target: args[2] as Rect,
      scaleX: scaleX,
    ));
  }
  return frames;
}

void main() {
  testWidgets('a real Fayrek cycles all six true north and south walk cels', (
    tester,
  ) async {
    for (final (target, heading) in [
      (_towardNorth, LiteActorFacing.north),
      (_towardSouth, LiteActorFacing.south),
    ]) {
      final run = _scene(target);
      final actor = run.enemies.single;
      final arena = await _mount(tester, run);
      final north = heading == LiteActorFacing.north;
      final atlas = north ? arena.north : arena.south;
      final otherAtlas = north ? arena.south : arena.north;
      expect((atlas.width, atlas.height), (1536, 256));

      final cels = <int>{};
      for (var tick = 0; tick < 25; tick++) {
        expect(actor.stride.movingFacing, heading);
        expect(actor.stride.speed, closeTo(3.234, 1e-8));
        final frame = _walkFrames(arena.painter, atlas).single;
        final expectedCel = (actor.stride.distance / 1.62 * 6).floor() % 6;
        expect(frame.source, Rect.fromLTWH(expectedCel * 256.0, 0, 256, 256));
        expect(frame.target.width, 3.22);
        expect(frame.target.height, 3.22);
        expect(frame.target.left + frame.target.width * .5, closeTo(0, 1e-8));
        expect(
          frame.target.top + frame.target.height * 238 / 256,
          closeTo(0, 1e-8),
        );
        expect(frame.scaleX, greaterThan(0));
        cels.add(expectedCel);
        if (tick == 6) expect(_walkFrames(arena.painter, otherAtlas), isEmpty);
        if (tick < 24) run.step(1 / 24);
      }
      expect(cels, {0, 1, 2, 3, 4, 5});

      final replica = LiteRun.fromJson(
        run.toJson(includeEffects: true),
        fromCoopFrame: true,
      );
      final restored = await _mount(tester, replica);
      expect(
        _walkFrames(restored.painter, north ? restored.north : restored.south),
        _walkFrames(arena.painter, atlas),
      );
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('other headings, fast travel and combat poses keep their art', (
    tester,
  ) async {
    final run = _scene(_towardNorth);
    final boss = run.enemies.single;
    final arena = await _mount(tester, run);
    expect(_walkFrames(arena.painter, arena.north), hasLength(1));

    void expectExistingPose() {
      expect(_walkFrames(arena.painter, arena.north), isEmpty);
      expect(_walkFrames(arena.painter, arena.south), isEmpty);
    }

    boss.windup = .32;
    expect(boss.attacking, isTrue);
    expectExistingPose();
    boss.combatCycle = 2;
    expect(boss.fayrekGuarding, isTrue);
    expectExistingPose();
    boss
      ..windup = 0
      ..clashRemaining = .13;
    expectExistingPose();
    boss
      ..clashRemaining = 0
      ..stunned = .25;
    expectExistingPose();
    boss
      ..stunned = 0
      ..hp = 0;
    expectExistingPose();
    boss.hp = boss.maxHp;

    final frame = run.toJson(includeEffects: true);
    final savedBoss = (frame['enemies'] as List).single as Map;
    for (final (heading, speed) in [
      (LiteActorFacing.east, 2.45),
      (LiteActorFacing.northWest, 2.45),
      (LiteActorFacing.southEast, 2.45),
      (LiteActorFacing.north, 4.0),
      (LiteActorFacing.south, 0.0),
    ]) {
      savedBoss
        ..['f'] = heading.index
        ..['stride'] = [.32, 1.0, speed];
      final replica = LiteRun.fromJson(frame, fromCoopFrame: true);
      expect(replica.enemies.single.stride.speed, speed);
      if (speed > 0) {
        expect(replica.enemies.single.stride.movingFacing, heading);
      }
      final previous = await _mount(tester, replica);
      expect(_walkFrames(previous.painter, previous.north), isEmpty);
      expect(_walkFrames(previous.painter, previous.south), isEmpty);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
