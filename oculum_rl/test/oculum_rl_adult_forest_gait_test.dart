import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _adultMotion = AssetImage(
  'assets/oculum/lite/forest-demon-adulto-est-camminata-corsa-v1.webp',
);
const _juvenileMotion = AssetImage(
  'assets/oculum/lite/baby-forest-demon-pose-ink.webp',
);
const _start = Point<double>(17, 11);

class _RecordingCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

typedef _Frame = ({int atlasWidth, Rect source, Rect target, double scaleX});

Future<CustomPainter> _arenaPainter(WidgetTester tester, LiteRun run) async {
  final arena = find.byType(OculumLiteArena);
  await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
  await tester.runAsync(() async {
    final context = tester.element(arena);
    for (final asset in [
      _adultMotion,
      _juvenileMotion,
      OculumLiteArena.forestGait,
    ]) {
      await precacheImage(asset, context, onError: (error, _) => throw error);
    }
  });
  await tester.pumpAndSettle();
  return tester
      .widget<CustomPaint>(
        find.descendant(of: arena, matching: find.byType(CustomPaint)),
      )
      .painter!;
}

List<_Frame> _forestDraws(CustomPainter painter) {
  final canvas = _RecordingCanvas();
  painter.paint(canvas, const Size(800, 600));
  final frames = <_Frame>[];
  var scaleX = 0.0;
  for (final call in canvas.invocations.map((entry) => entry.invocation)) {
    final args = call.positionalArguments;
    if (call.memberName == #scale) scaleX = (args[0] as num).toDouble();
    if (call.memberName != #drawImageRect) continue;
    final image = args[0] as ui.Image;
    final source = args[1] as Rect;
    final target = args[2] as Rect;
    if (image.width == 1920 && image.height == 512 && source.width == 320 ||
        image.width == 2048 &&
            image.height == 256 &&
            source.width == 256 &&
            target.height == 2.72 ||
        image.width == 864 && image.height == 864 && target.height == 2.80) {
      frames.add((
        atlasWidth: image.width,
        source: source,
        target: target,
        scaleX: scaleX,
      ));
    }
  }
  return frames;
}

LiteRun _scene() =>
    LiteRun(
        seed: 251,
        hero: LiteHero.ashley,
        weapon: LiteWeapon.guanti,
        biome: LiteBiome.foresta,
      )
      ..position = const Point(11, 11)
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear()
      ..enemies.add(LiteEnemy(501, LiteEnemyKind.forestDemon, _start, 150));

void _expectGroundPivot(_Frame frame) {
  expect(frame.source.size, const Size(320, 256));
  expect(frame.target.center.dx, closeTo(0, 1e-8));
  expect(frame.target.height, 2.72);
  expect(frame.target.width / 320, closeTo(2.72 / 256, 1e-8));
  expect(frame.target.top + frame.target.height * 240 / 256, closeTo(0, 1e-8));
  expect(frame.scaleX, 1.50);
}

void main() {
  testWidgets('adult Forest Demon walks then runs east in the arena', (
    tester,
  ) async {
    final run = _scene();
    final enemy = run.enemies.single;
    enemy.guard = LiteGuard(_start)
      ..mode = LiteGuardMode.indaga
      ..target = const Point(23, 11)
      ..attention = 12;
    enemy.cooldown = 3;
    final painter = await _arenaPainter(tester, run);

    Set<int> advanceGait({required bool running}) {
      final displayedColumns = <int>{};
      for (var tick = 0; tick < 30; tick++) {
        run.step(1 / 24);
        expect(enemy.stride.movingFacing, LiteActorFacing.east);
        expect(
          enemy.stride.speed,
          running ? greaterThan(1.9) : inInclusiveRange(1.45, 1.7),
        );
        final frame = _forestDraws(painter).single;
        expect(frame.atlasWidth, 1920);
        _expectGroundPivot(frame);
        expect(frame.source.top, running ? 256 : 0);
        displayedColumns.add(frame.source.left ~/ 320);
      }
      return displayedColumns;
    }

    expect(advanceGait(running: false), {0, 1, 2, 3, 4, 5});
    // Place the next target east and let the ordinary enemy AI close the gap.
    run.position = const Point(28, 11);
    enemy.guard = null;
    expect(advanceGait(running: true), {0, 1, 2, 3, 4, 5});

    final wire = jsonDecode(
      jsonEncode(run.toJson(includeEffects: true)),
    ) as Map<String, dynamic>;
    final restored = LiteRun.fromJson(wire);
    final restoredPainter = await _arenaPainter(tester, restored);
    expect(_forestDraws(restoredPainter), _forestDraws(painter));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('non-gait states and the juvenile use their existing atlases', (
    tester,
  ) async {
    final state = _scene().toJson(includeEffects: true);
    final adult = (state['enemies'] as List).single as Map;
    adult['strideFacing'] = LiteActorFacing.east.index;

    Future<_Frame> withFrame(
      double speed, {
      LiteActorFacing facing = LiteActorFacing.east,
      String? flag,
      num value = 0,
    }) async {
      adult
        ..['stride'] = [.18, 1, speed]
        ..['strideFacing'] = facing.index;
      if (flag != null) adult[flag] = value;
      final painter = await _arenaPainter(tester, LiteRun.fromJson(state));
      final frame = _forestDraws(painter).single;
      if (flag != null) adult.remove(flag);
      return frame;
    }

    final idle = await withFrame(0);
    expect(idle.atlasWidth, 2048);
    expect(idle.source.left, 1024);
    for (final facing in LiteActorFacing.values.skip(1)) {
      expect((await withFrame(2.15, facing: facing)).atlasWidth, 2048);
    }
    final windup = await withFrame(2.15, flag: 'windup', value: .3);
    expect(windup.atlasWidth, 2048);
    expect(windup.source.left, 1536);
    final strike = await withFrame(2.15, flag: 'strikePose', value: .15);
    expect(strike.atlasWidth, 2048);
    expect(strike.source.left, 1792);
    expect(
      (await withFrame(2.15, flag: 'clashRemaining', value: .10)).atlasWidth,
      2048,
    );
    final fallen = await withFrame(2.15, flag: 'hp', value: 0);
    expect(fallen.atlasWidth, 2048);
    expect(fallen.source.left, 1024);

    adult['hp'] = 150;
    adult['kind'] = LiteEnemyKind.babyForestDemon.name;
    final juvenile = await withFrame(3.4);
    expect(juvenile.atlasWidth, 864);
    await tester.pumpWidget(const SizedBox());
  });
}
