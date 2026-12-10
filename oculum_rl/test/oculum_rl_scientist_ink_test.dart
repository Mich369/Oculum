import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _surface = Size(1280, 720);
const _bossAt = Point<double>(17, 11);
const _cell = 256;
const _directions = [
  Point<double>(3, 0),
  Point<double>(2.2, 2.2),
  Point<double>(0, 3),
  Point<double>(-2.2, 2.2),
  Point<double>(-3, 0),
  Point<double>(-2.2, -2.2),
  Point<double>(0, -3),
  Point<double>(2.2, -2.2),
];

Future<ui.Image> _decode(AssetImage provider) async {
  final bytes = await rootBundle.load(provider.assetName);
  final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

LiteRun _scene(int direction) {
  final run =
      LiteRun(
          seed: 13,
          biome: LiteBiome.postea,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: LiteDifficulty.moltoFacile,
        )
        ..position = _bossAt + _directions[direction]
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
  run.enemies.add(
    LiteEnemy(608, LiteEnemyKind.scienziatoPazzo, _bossAt, 380)..cooldown = 100,
  );
  run.step(.005);
  return run;
}

double _worldScale(LiteRun run) =>
    min(_surface.width / run.width, _surface.height / (run.height * .79));

Offset _screenAnchor(LiteRun run, {required double height}) {
  final boss = run.enemies.single;
  final scale = _worldScale(run);
  return _surface.center(Offset.zero) +
      Offset(
        (boss.position.x - run.width / 2) * scale,
        (boss.position.y - run.height / 2 - height) * scale * .79,
      );
}

double _cellError(
  ByteData atlas,
  int cell,
  ByteData arena,
  LiteRun run, {
  bool mirror = false,
  double height = 0,
}) {
  final anchor = _screenAnchor(run, height: height);
  final pixelsPerCellPixel = _worldScale(run) * 1.66 * 2.45 / _cell;
  var total = 0;
  var samples = 0;
  for (var y = 16; y <= 246; y += 7) {
    for (var x = 16; x < 240; x += 7) {
      final source =
          (((cell ~/ 4) * _cell + y) * 1024 + (cell % 4) * _cell + x) * 4;
      if (atlas.getUint8(source + 3) < 247) continue;
      final localX = (x + .5 - 128) * pixelsPerCellPixel;
      final screenX = (anchor.dx + (mirror ? -localX : localX)).floor();
      final screenY = (anchor.dy + (y + .5 - 249) * pixelsPerCellPixel * .79)
          .floor();
      final dest = (screenY * _surface.width.toInt() + screenX) * 4;
      for (var channel = 0; channel < 3; channel++) {
        total +=
            (atlas.getUint8(source + channel) - arena.getUint8(dest + channel))
                .abs();
        samples++;
      }
    }
  }
  return total / samples;
}

const _atlas = OculumLiteArena.scientistDirectionalArt;
const _directionLabels = ['E', 'SE', 'S', 'SO', 'O', 'NO', 'N', 'NE'];

void _advance(LiteRun run, double seconds) {
  for (var pending = seconds; pending > 1e-10;) {
    final step = min(pending, .005);
    run.step(step);
    pending -= step;
  }
}

Future<ui.Image> _capture(
  WidgetTester tester,
  GlobalKey key,
  LiteRun run,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: RepaintBoundary(
        key: key,
        child: OculumLiteArena(run: run, wholeArena: true),
      ),
    ),
  );
  await tester.runAsync(() async {
    final context = key.currentContext!;
    await Future.wait([
      precacheImage(_atlas, context),
      precacheImage(OculumLiteArena.posteaGround, context),
      // The tiled floor takes precedence over the legacy scene. Both frames
      // in the shadow comparison must use it, not different fallbacks.
      precacheImage(OculumLiteArena.posteaGroundTile, context),
    ]);
  });
  await tester.pump();
  return (await tester.runAsync(() {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    return boundary.toImage();
  }))!;
}

(int, int, int) _pixel(ByteData frame, Offset point) {
  final index =
      (point.dy.floor() * _surface.width.toInt() + point.dx.floor()) * 4;
  return (
    frame.getUint8(index),
    frame.getUint8(index + 1),
    frame.getUint8(index + 2),
  );
}

double _healthBarY(ByteData frame, LiteRun run) {
  final ground = _screenAnchor(run, height: 0);
  final x = ground.dx.roundToDouble();
  final rows = <int>[];
  for (var y = ground.dy.floor() - 180; y < ground.dy; y++) {
    if ([-7, 0, 7].every((dx) {
      final (r, g, b) = _pixel(frame, Offset(x + dx, y.toDouble()));
      return (r - 226).abs() + (g - 116).abs() + (b - 113).abs() < 12;
    })) {
      rows.add(y);
    }
  }
  expect(rows, isNotEmpty);
  return rows.reduce((a, b) => a + b) / rows.length + .5;
}

Future<void> _expectGroundShadow(
  WidgetTester tester,
  GlobalKey key,
  ByteData frame,
  LiteRun run,
) async {
  final bare = LiteRun.fromJson(run.toJson(includeEffects: true));
  bare.enemies.clear();
  final control = await _capture(tester, key, bare);
  final background = (await tester.runAsync(() => _rgba(control)))!;
  control.dispose();
  final ground = _screenAnchor(run, height: 0);
  final scale = _worldScale(run);
  // Sample west of the feet, away from the shock warning east of the boss.
  final foot = ground + Offset(-.46 * scale, .19 * scale * .79);
  final outside = ground + Offset(-1.15 * scale, .19 * scale * .79);
  int brightness(ByteData pixels, Offset at) {
    final (r, g, b) = _pixel(pixels, at);
    return r + g + b;
  }

  // Contrast against a frame of the same terrain with only the boss removed.
  expect(
    brightness(background, foot) - brightness(frame, foot),
    greaterThan(40),
  );
  expect(
    brightness(frame, outside),
    closeTo(brightness(background, outside), 12),
  );
}

Future<ByteData> _rgba(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;

Future<ByteData> _atlasBytes(WidgetTester tester) async {
  return (await tester.runAsync(() async {
    final atlas = await _decode(_atlas);
    expect((atlas.width, atlas.height), (1024, 512));
    final bytes = await _rgba(atlas);
    atlas.dispose();
    return bytes;
  }))!;
}

Future<void> _saveFrame(ui.Image image, String name) async {
  final directory = Platform.environment['OCULUM_SCIENTIST_INK_CAPTURE'];
  if (directory == null) return;
  final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  await File('$directory/$name.png').writeAsBytes(data.buffer.asUint8List());
}

void main() {
  testWidgets('the Scientist heal warning is rendered after a frame restore', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(_surface);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key = GlobalKey();
    final run = _scene(0)..position = const Point(22, 11);
    run.enemies.single
      ..hp = 200
      ..cooldown = 0;
    _advance(run, .35);
    final resumed = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(resumed.enemies.single.scientistHealRemaining, greaterThan(0));
    final frame = await _capture(tester, key, resumed);
    final pixels = (await tester.runAsync(() => _rgba(frame)))!;
    final anchor = _screenAnchor(resumed, height: 0);
    final scale = _worldScale(resumed);
    var jade = 0;
    for (var dy = -1.4 * scale; dy < .85 * scale; dy++) {
      for (var dx = -1.8 * scale; dx < 1.8 * scale; dx++) {
        final (r, g, b) = _pixel(pixels, anchor + Offset(dx, dy));
        if ((r - 117).abs() + (g - 194).abs() + (b - 162).abs() < 17) jade++;
      }
    }
    expect(jade, greaterThan(10));
    await tester.runAsync(() => _saveFrame(frame, 'SCIENZIATO-RIGENERAZIONE'));
    frame.dispose();
  });

  testWidgets(
    'the Scientist projects all eight cels after checkpoint restore',
    (tester) async {
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final atlas = await _atlasBytes(tester);
      final key = GlobalKey();
      for (var facing = 0; facing < 8; facing++) {
        final before = _scene(facing);
        final run = LiteRun.fromJson(before.toJson(includeEffects: true));
        expect(run.enemies.single.posteaBossFacing?.index, facing);
        expect(run.enemies.single.position, before.enemies.single.position);
        final frame = await _capture(tester, key, run);
        final raw = (await tester.runAsync(() => _rgba(frame)))!;
        final matching = _cellError(atlas, facing, raw, run);
        final rival = [
          for (var other = 0; other < 8; other++)
            if (other != facing) _cellError(atlas, other, raw, run),
          _cellError(atlas, facing, raw, run, mirror: true),
        ].reduce(min);
        expect(matching, lessThan(27), reason: 'sector $facing');
        expect(matching, lessThan(rival), reason: 'sector $facing');
        await tester.runAsync(
          () => _saveFrame(frame, 'SCIENZIATO-${_directionLabels[facing]}'),
        );
        frame.dispose();
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the rendered Scientist follows the saved leap and lands on cue',
    (tester) async {
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final atlas = await _atlasBytes(tester);
      final key = GlobalKey();
      final run = _scene(0)..position = const Point(22, 11);
      final boss = run.enemies.single
        ..cooldown = 0
        ..combatCycle = 1;
      _advance(run, .005);
      expect(boss.scientistCue?.attack, LitePosteaScientistAttack.schianto);
      final health = run.hp;
      final origin = boss.position;
      _advance(run, .68);
      expect(boss.position, origin);
      expect(boss.scientistLeapHeight, 0);
      expect(run.hp, health);
      final ready = await _capture(tester, key, run);
      final groundRaw = (await tester.runAsync(() => _rgba(ready)))!;
      final groundBarY = _healthBarY(groundRaw, run);
      final groundToBar = _screenAnchor(run, height: 0).dy - groundBarY;
      expect(
        groundToBar,
        closeTo((2.25 * 1.66 + .13) * _worldScale(run) * .79, 1.5),
      );
      await _expectGroundShadow(tester, key, groundRaw, run);
      await tester.runAsync(() => _saveFrame(ready, 'SCIENZIATO-ANTICIPO'));
      ready.dispose();
      _advance(run, .23);
      expect(boss.scientistLeapHeight, greaterThan(1.5));
      expect(run.hp, health);
      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      final copy = restored.enemies.single;
      expect(copy.position, boss.position);
      expect(copy.scientistLeapHeight, boss.scientistLeapHeight);
      expect(copy.posteaBossFacing, LitePosteaBossFacing.east);
      final flying = await _capture(tester, key, restored);
      final raw = (await tester.runAsync(() => _rgba(flying)))!;
      final expected = _cellError(
        atlas,
        0,
        raw,
        restored,
        height: copy.scientistLeapHeight,
      );
      expect(expected, lessThan(27));
      expect(expected, lessThan(_cellError(atlas, 0, raw, restored)));
      final airborneGroundToBar =
          _screenAnchor(restored, height: 0).dy - _healthBarY(raw, restored);
      expect(
        airborneGroundToBar - groundToBar,
        closeTo(copy.scientistLeapHeight * _worldScale(restored) * .79, 1.5),
      );
      await _expectGroundShadow(tester, key, raw, restored);
      await tester.runAsync(() => _saveFrame(flying, 'SCIENZIATO-VOLO'));
      flying.dispose();
      _advance(restored, .269);
      expect(restored.hp, health);
      _advance(restored, .001);
      expect(copy.scientistLeapHeight, 0);
      expect(copy.position, const Point(22, 11));
      expect(restored.hp, lessThan(health));
      expect(
        restored.combatImpacts.where(
          (impact) => impact.target == LiteImpactTarget.scientistShock,
        ),
        hasLength(1),
      );
      final landing = await _capture(tester, key, restored);
      await tester.runAsync(() => _saveFrame(landing, 'SCIENZIATO-IMPATTO'));
      landing.dispose();
      expect(tester.takeException(), isNull);
    },
  );
}
