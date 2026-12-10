import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _surface = Size(900, 600);
const _at = Point<double>(17, 11);
const _poseColors = [
  Color(0xff00ff40),
  Color(0xffff00d0),
  Color(0xff00dfff),
  Color(0xffffeb00),
  Color(0xff1754ff),
  Color(0xffff3420),
];

// Test-only cells make it possible to assert the source rectangle at raster.
Future<ByteData> _fixtureAtlas() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (var index = 0; index < _poseColors.length; index++) {
    canvas.drawRect(
      Rect.fromLTWH(index % 3 * 256.0 + 92, index ~/ 3 * 256.0 + 98, 72, 131),
      Paint()..color = _poseColors[index],
    );
  }
  final picture = recorder.endRecording();
  final atlas = await picture.toImage(768, 512);
  final bytes = (await atlas.toByteData(format: ui.ImageByteFormat.png))!;
  atlas.dispose();
  picture.dispose();
  return bytes;
}

class _MotionBundle extends CachingAssetBundle {
  _MotionBundle(this.atlas, {this.hold = false});

  final ByteData? atlas;
  final bool hold;
  final requests = <String>[];
  final _held = <String, Completer<ByteData>>{};

  @override
  Future<ByteData> load(String key) {
    if (!RegExp(r'/(golem-carne|rondine-guglie|gambio)-.+-motion-ink\.png$')
        .hasMatch(key)) {
      return rootBundle.load(key);
    }
    requests.add(key.split('/').last);
    if (!hold) {
      final fixture = atlas;
      return fixture == null ? rootBundle.load(key) : Future.value(fixture);
    }
    return (_held[key] = Completer<ByteData>()).future;
  }

  void release({bool missing = false}) {
    final key = _held.keys.single;
    final request = _held.remove(key)!;
    if (missing) {
      request.completeError(FlutterError('Test asset is unavailable'));
    } else {
      request.complete(atlas!);
    }
  }
}

LiteRun _scene({int seed = 250, LiteBiome biome = LiteBiome.orea}) =>
    LiteRun(
        seed: seed,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.guanti,
        biome: biome,
      )
      ..position = const Point(6, 11)
      ..stageClear = false
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear();

LiteRun _pose(
  LiteEnemyKind kind,
  LiteEnemyLivery? livery,
  int frame, {
  int seed = 250,
}) {
  final golem = kind == LiteEnemyKind.golemCarne;
  final rondine = kind == LiteEnemyKind.rondineGuglie;
  final run = _scene(
    seed: seed,
    biome: golem || rondine ? LiteBiome.dungeon : LiteBiome.orea,
  )..time = 4;
  if (golem || rondine) run.position = const Point(29, 11);
  if (rondine) {
    run.stage = run.lastStage;
    run.thirdRoom =
        LiteThirdAct.rooms.indexWhere(
          (room) => room.enemies.contains(LiteEnemyKind.rondineGuglie),
        ) +
        1;
  }
  final actor = LiteEnemy(100, kind, _at, 90)..livery = livery;
  switch (kind) {
    case LiteEnemyKind.golemCarne:
      if (frame == 3) actor.windup = .45;
    case LiteEnemyKind.rondineGuglie:
      if (frame == 3 || frame == 4) actor.windup = frame == 3 ? .45 : .15;
    case LiteEnemyKind.gambio:
      if (frame == 4) run.time = 6.5;
      if (frame == 5) run.time = 7;
      if (frame == 3) {
        actor.shockSource = const Point(14, 11);
        actor.shockRemaining = .25;
      }
    default:
      throw ArgumentError.value(kind);
  }
  final fauna = kind == LiteEnemyKind.gambio;
  (fauna ? run.fauna : run.enemies).add(actor);
  final snapshot = run.toJson(includeEffects: true);
  final models = snapshot[fauna ? 'fauna' : 'enemies'] as List;
  final model = models.single as Map;
  model['bodyFacingRight'] = true;
  if (frame == 1 || frame == 2 || fauna && frame == 3) {
    final secondStride = switch (kind) {
      LiteEnemyKind.golemCarne => .90,
      LiteEnemyKind.rondineGuglie => .68,
      _ => .46,
    };
    model['stride'] = [frame == 2 ? secondStride : .05, 1, 1];
  }
  if (kind == LiteEnemyKind.golemCarne && frame >= 4) {
    model['strikePose'] = frame == 4 ? .35 : .15;
  } else if (kind == LiteEnemyKind.rondineGuglie && frame == 5) {
    model['strikePose'] = .30;
  }
  return LiteRun.fromJson(snapshot);
}

Future<void> _mount(
  WidgetTester tester,
  GlobalKey key,
  LiteRun run,
  _MotionBundle bundle,
) async {
  await tester.pumpWidget(
    DefaultAssetBundle(
      bundle: bundle,
      child: MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: OculumLiteArena(run: run, wholeArena: true),
        ),
      ),
    ),
  );
  final context = tester.element(find.byType(OculumLiteArena));
  await tester.runAsync(() async {
    for (final body in {
      for (final enemy in run.visibleFightBodies)
        if (OculumLiteArena.bestiaryBodies[enemy.kind] case final base?) base,
    }) {
      await precacheImage(body, context, onError: (error, _) => throw error);
    }
  });
  await tester.pump();
}

Future<void> _tickImages(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 35)),
  );
  await tester.pump();
}

Future<void> _awaitRequests(
  WidgetTester tester,
  _MotionBundle bundle,
  int count,
) async {
  for (var i = 0; i < 32 && bundle.requests.length < count; i++) {
    await _tickImages(tester);
  }
  expect(bundle.requests, hasLength(count));
}

Future<bool> _containsPose(GlobalKey key, LiteRun run, Color marker) async {
  final repaint =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await repaint.toImage();
  final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final width = image.width;
  image.dispose();
  final scale = min(
    _surface.width / run.width,
    _surface.height / (run.height * .79),
  );
  final anchor =
      _surface.center(Offset.zero) +
      Offset(
        (_at.x - run.width / 2) * scale,
        (_at.y - run.height / 2) * scale * .79,
      );
  var matches = 0;
  for (var y = anchor.dy.floor() - 112; y < anchor.dy - 5; y++) {
    for (var x = anchor.dx.floor() - 28; x < anchor.dx + 28; x++) {
      final offset = (y * width + x) * 4;
      if ((pixels.getUint8(offset) - marker.red).abs() <= 12 &&
          (pixels.getUint8(offset + 1) - marker.green).abs() <= 12 &&
          (pixels.getUint8(offset + 2) - marker.blue).abs() <= 12) {
        matches++;
      }
    }
  }
  return matches >= 20;
}

Future<void> _expectPose(
  WidgetTester tester,
  GlobalKey key,
  LiteRun run,
  int frame,
) async {
  for (var i = 0; i < 28; i++) {
    if (await tester.runAsync(
          () => _containsPose(key, run, _poseColors[frame]),
        ) ==
        true)
      return;
    await _tickImages(tester);
  }
  fail('No painted pixels from authored pose cell $frame');
}

Future<double> _gambioCellError(
  GlobalKey key,
  LiteRun run,
  ByteData atlas,
  int pose, {
  String? capture,
}) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage();
  final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final width = image.width;
  if (capture != null) {
    final directory = Platform.environment['OCULUM_GAMBIO_CAPTURE'];
    if (directory != null) {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('$directory/$capture.png')
          .writeAsBytes(png.buffer.asUint8List());
    }
  }
  image.dispose();
  final scale = min(
    _surface.width / run.width,
    _surface.height / (run.height * .79),
  );
  final anchor =
      _surface.center(Offset.zero) +
      Offset(
        (_at.x - run.width / 2) * scale,
        (_at.y - run.height / 2) * scale * .79,
      );
  final factor = scale * .88 * 1.88 / 256;
  var total = 0;
  var counted = 0;
  for (var y = 16; y < 246; y += 6) {
    for (var x = 16; x < 240; x += 6) {
      final input = ((pose ~/ 3 * 256 + y) * 768 + pose % 3 * 256 + x) * 4;
      if (atlas.getUint8(input + 3) < 251) continue;
      final screenX = (anchor.dx + (x + .5 - 128) * factor).floor();
      final screenY = (anchor.dy + (y + .5 - 236) * factor * .79).floor();
      final output = (screenY * width + screenX) * 4;
      for (var channel = 0; channel < 3; channel++) {
        total +=
            (atlas.getUint8(input + channel) - rgba.getUint8(output + channel))
                .abs();
        counted++;
      }
    }
  }
  expect(counted, greaterThan(60));
  return total / counted;
}

Future<List<double>> _canonicalEnemyCellErrors(
  GlobalKey key,
  LiteRun run,
  ByteData atlas, {
  String? capture,
}) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage();
  final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final width = image.width;
  final enemy = run.enemies.single;
  final rondine = enemy.kind == LiteEnemyKind.rondineGuglie;
  final directory = Platform
      .environment[rondine ? 'OCULUM_RONDINE_CAPTURE' : 'OCULUM_GOLEM_CAPTURE'];
  if (capture != null && directory != null) {
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    await File('$directory/$capture.png')
        .writeAsBytes(png.buffer.asUint8List());
  }
  image.dispose();
  final scale = min(
    _surface.width / run.width,
    _surface.height / (run.height * .79),
  );
  final anchor =
      _surface.center(Offset.zero) +
      Offset(
        (_at.x - run.width / 2) * scale,
        (_at.y - run.height / 2) * scale * .79,
      );
  final stride = enemy.stride;
  final enemyTime = run.time + enemy.id * .31;
  final bob = rondine
      ? .09 * sin(enemyTime * 6.2) +
            (enemy.windup > 0 && enemy.windup < .22 ? .09 : 0)
      : stride.speed > .08
      ? .035 * (1 - cos(stride.distance * 2.3 * pi))
      : 0.0;
  final rotation = rondine && enemy.windup <= 0
      ? .065 * sin(enemyTime * 4.8)
      : 0.0;
  final actorScale = scale * (rondine ? 1.12 : 1.42);
  final spriteUnit = (rondine ? 2.78 : 3.44) / 256;
  const rotationY = -.96;
  return List<double>.generate(6, (pose) {
    var total = 0;
    var counted = 0;
    for (var y = 20; y < 234; y += 4) {
      for (var x = 16; x < 240; x += 4) {
        final input = ((pose ~/ 3 * 256 + y) * 768 + pose % 3 * 256 + x) * 4;
        if (atlas.getUint8(input + 3) < 251) continue;
        final localX = (x + .5 - 128) * spriteUnit;
        final localY = (y + .5 - 236) * spriteUnit - bob - rotationY;
        final displayX = localX * cos(rotation) - localY * sin(rotation);
        final displayY =
            localX * sin(rotation) + localY * cos(rotation) + rotationY;
        final screenX = (anchor.dx + displayX * actorScale).floor();
        final screenY = (anchor.dy + displayY * actorScale * .79).floor();
        final output = (screenY * width + screenX) * 4;
        for (var channel = 0; channel < 3; channel++) {
          total +=
              (atlas.getUint8(input + channel) -
                      rgba.getUint8(output + channel))
                  .abs();
          counted++;
        }
      }
    }
    expect(counted, greaterThan(60));
    return total / counted;
  });
}

void main() {
  testWidgets(
    'the loading queue follows the current viewport after a room change',
    (tester) async {
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final bytes = (await tester.runAsync(_fixtureAtlas))!;
      final bundle = _MotionBundle(bytes, hold: true);
      final key = GlobalKey();

      final firstRoom = _scene();
      firstRoom.enemies.addAll([
        LiteEnemy(1, LiteEnemyKind.golemCarne, const Point(17, 10), 90)
          ..livery = LiteEnemyLivery.marmo,
        LiteEnemy(2, LiteEnemyKind.golemCarne, const Point(17, 12), 90)
          ..livery = LiteEnemyLivery.natura,
      ]);
      await _mount(tester, key, firstRoom, bundle);
      await _awaitRequests(tester, bundle, 1);
      expect(bundle.requests, ['golem-carne-i1-motion-ink.png']);

      final nextRoom = _scene();
      nextRoom.fauna.add(
        LiteEnemy(3, LiteEnemyKind.gambio, const Point(18, 14), 90),
      );
      await _mount(tester, key, nextRoom, bundle);
      await _tickImages(tester);
      expect(bundle.requests, hasLength(1));

      await tester.runAsync(() async => bundle.release());
      await _awaitRequests(tester, bundle, 2);
      final nextAtlas = bundle.requests.last;
      if (nextAtlas != 'gambio-c-motion-ink.png') {
        await tester.runAsync(() async => bundle.release());
        await _awaitRequests(tester, bundle, 3);
        await tester.runAsync(() async => bundle.release());
        await _tickImages(tester);
      }
      expect(
        nextAtlas,
        'gambio-c-motion-ink.png',
        reason: 'Loading order after room change: ${bundle.requests}',
      );

      await _mount(tester, key, firstRoom, bundle);
      await _tickImages(tester);
      expect(bundle.requests, hasLength(2));
      await tester.runAsync(() async => bundle.release(missing: true));
      await _awaitRequests(tester, bundle, 3);
      await tester.runAsync(() async => bundle.release());
      await _tickImages(tester);
      expect(bundle.requests, [
        'golem-carne-i1-motion-ink.png',
        'gambio-c-motion-ink.png',
        'golem-carne-j1-motion-ink.png',
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  const enemySheets = [
    (LiteEnemyKind.golemCarne, null, 'Golem', 'golem-carne', 'g'),
    (
      LiteEnemyKind.golemCarne,
      LiteEnemyLivery.marmo,
      'Golem',
      'golem-carne',
      'i1',
    ),
    (
      LiteEnemyKind.golemCarne,
      LiteEnemyLivery.natura,
      'Golem',
      'golem-carne',
      'j1',
    ),
    (LiteEnemyKind.rondineGuglie, null, 'Rondine', 'rondine-guglie', 'f'),
    (
      LiteEnemyKind.rondineGuglie,
      LiteEnemyLivery.ocra,
      'Rondine',
      'rondine-guglie',
      'i',
    ),
    (
      LiteEnemyKind.rondineGuglie,
      LiteEnemyLivery.perlaMagenta,
      'Rondine',
      'rondine-guglie',
      'j',
    ),
  ];
  for (final (kind, livery, name, prefix, slot) in enemySheets) {
    testWidgets('bundled $name $slot paints six real poses after restore', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final bundle = _MotionBundle(null);
      final key = GlobalKey();
      final motion = '$prefix-$slot-motion-ink.png';
      final asset = livery == null ? '$prefix-ink.webp' : motion;
      final rgba = (await tester.runAsync(() async {
        final bytes = await rootBundle.load('assets/oculum/lite/$asset');
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(),
        );
        final image = (await codec.getNextFrame()).image;
        expect((image.width, image.height), (768, 512));
        final samples = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        codec.dispose();
        image.dispose();
        return samples;
      }))!;
      for (var pose = 0; pose < 6; pose++) {
        final run = _pose(kind, livery, pose);
        if (kind == LiteEnemyKind.rondineGuglie) {
          expect(run.thirdEncounter?.region, LiteThirdRegion.sommerso);
        }
        await _mount(tester, key, run, bundle);
        if (livery != null) await _awaitRequests(tester, bundle, 1);
        var matches = false;
        var errors = <double>[];
        for (var frame = 0; frame < 24 && !matches; frame++) {
          await _tickImages(tester);
          errors = (await tester.runAsync(
            () => _canonicalEnemyCellErrors(key, run, rgba),
          ))!;
          matches = errors[pose] < 31 && errors[pose] == errors.reduce(min);
        }
        expect(
          matches,
          isTrue,
          reason: '$name $slot, pose $pose, distances $errors',
        );
        await tester.runAsync(
          () => _canonicalEnemyCellErrors(
            key,
            run,
            rgba,
            capture: '${name.toUpperCase()}-$slot-$pose',
          ),
        );
      }
      expect(bundle.requests, livery == null ? isEmpty : [motion]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'only visible atlas keys load, after the previous decode or failure',
    (tester) async {
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final bytes = (await tester.runAsync(_fixtureAtlas))!;
      final bundle = _MotionBundle(bytes, hold: true);
      final run = _scene();
      run.enemies.addAll([
        LiteEnemy(1, LiteEnemyKind.golemCarne, const Point(17, 10), 90)
          ..livery = LiteEnemyLivery.marmo,
        LiteEnemy(2, LiteEnemyKind.rondineGuglie, const Point(17, 12), 90)
          ..livery = LiteEnemyLivery.perlaMagenta,
        LiteEnemy(3, LiteEnemyKind.golemCarne, const Point(200, 30), 90)
          ..livery = LiteEnemyLivery.natura,
      ]);
      run.fauna.add(
        LiteEnemy(4, LiteEnemyKind.gambio, const Point(18, 14), 90),
      );
      await _mount(tester, GlobalKey(), run, bundle);
      await _awaitRequests(tester, bundle, 1);
      await _tickImages(tester);
      expect(bundle.requests, ['golem-carne-i1-motion-ink.png']);
      await tester.runAsync(() async {
        bundle.release(missing: true);
      });
      await _awaitRequests(tester, bundle, 2);
      expect(bundle.requests.last, 'rondine-guglie-j-motion-ink.png');
      await tester.runAsync(() async {
        bundle.release();
      });
      await _awaitRequests(tester, bundle, 3);
      expect(bundle.requests.last, 'gambio-c-motion-ink.png');
      await tester.runAsync(() async {
        bundle.release();
      });
      await _tickImages(tester);
      expect(bundle.requests, hasLength(3));
      expect(tester.takeException(), isNull);
    },
  );

  const variants = [
    (LiteEnemyKind.golemCarne, LiteEnemyLivery.marmo, 'golem-carne-i1'),
    (LiteEnemyKind.golemCarne, LiteEnemyLivery.natura, 'golem-carne-j1'),
    (LiteEnemyKind.rondineGuglie, LiteEnemyLivery.ocra, 'rondine-guglie-i'),
    (
      LiteEnemyKind.rondineGuglie,
      LiteEnemyLivery.perlaMagenta,
      'rondine-guglie-j',
    ),
    (LiteEnemyKind.gambio, null, 'gambio-c'),
    (LiteEnemyKind.gambio, LiteEnemyLivery.indacoSalvia, 'gambio-i'),
    (LiteEnemyKind.gambio, LiteEnemyLivery.gelsoAmbra, 'gambio-j'),
  ];
  for (final (kind, livery, name) in variants) {
    testWidgets('$name uses all six pose cells after network restore', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final bytes = (await tester.runAsync(_fixtureAtlas))!;
      final bundle = _MotionBundle(bytes);
      final key = GlobalKey();
      for (var frame = 0; frame < 6; frame++) {
        final run = _pose(kind, livery, frame);
        await _mount(tester, key, run, bundle);
        await _expectPose(tester, key, run, frame);
      }
      expect(bundle.requests, ['$name-motion-ink.png']);
      expect(tester.takeException(), isNull);
    });
  }

  const gambioSheets = [
    (null, 'c', 0),
    (LiteEnemyLivery.indacoSalvia, 'i', 1675664),
    (LiteEnemyLivery.gelsoAmbra, 'j', 733103),
  ];
  for (final (livery, slot, seed) in gambioSheets) {
    testWidgets(
      'bundled Gambio $slot paints the approved asset after restore',
      (tester) async {
        await tester.binding.setSurfaceSize(_surface);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final bundle = _MotionBundle(null);
        final key = GlobalKey();
        final asset = 'gambio-$slot-motion-ink.png';
        final rgba = (await tester.runAsync(() async {
          final bytes = await rootBundle.load('assets/oculum/lite/$asset');
          final codec = await ui.instantiateImageCodec(
            bytes.buffer.asUint8List(),
          );
          final image = (await codec.getNextFrame()).image;
          expect((image.width, image.height), (768, 512));
          final samples = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          codec.dispose();
          image.dispose();
          return samples;
        }))!;
        for (final pose in [0, 4, 5]) {
          final run = _pose(LiteEnemyKind.gambio, livery, pose, seed: seed);
          await _mount(tester, key, run, bundle);
          await _awaitRequests(tester, bundle, 1);
          var error = double.infinity;
          for (var frame = 0; frame < 24 && error >= 35; frame++) {
            await _tickImages(tester);
            error = (await tester.runAsync(
              () => _gambioCellError(key, run, rgba, pose),
            ))!;
          }
          expect(error, lessThan(35), reason: 'Gambio $slot, pose $pose');
          if (pose == 5) {
            await tester.runAsync(
              () => _gambioCellError(
                key,
                run,
                rgba,
                pose,
                capture: 'GAMBIO-$slot',
              ),
            );
          }
        }
        expect(bundle.requests, [asset]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Gambio H keeps the original atlas for an odd checkpoint seed', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(_surface);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final bytes = (await tester.runAsync(_fixtureAtlas))!;
    final bundle = _MotionBundle(bytes);
    await _mount(
      tester,
      GlobalKey(),
      _pose(LiteEnemyKind.gambio, null, 0, seed: 251),
      bundle,
    );
    for (var i = 0; i < 4; i++) {
      await _tickImages(tester);
    }
    expect(bundle.requests, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
