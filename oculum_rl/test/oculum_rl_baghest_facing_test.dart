import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _at = Point<double>(17, 11);
const _targets = [
  Point<double>(3, 0),
  Point<double>(2, 2),
  Point<double>(0, 3),
  Point<double>(-2, 2),
  Point<double>(-3, 0),
  Point<double>(-2, -2),
  Point<double>(0, -3),
  Point<double>(2, -2),
];

LiteRun _scene(int sector, {int players = 1, double cooldown = 0}) {
  final run =
      LiteRun(
          seed: 13,
          biome: LiteBiome.dungeon,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: LiteDifficulty.moltoFacile,
          playerCount: players,
        )
        ..position = _at + _targets[sector]
        ..enemies.clear()
        ..obstacles.clear()
        ..fauna.clear();
  run.enemies.add(
    LiteEnemy(608, LiteEnemyKind.baghest, _at, 440)
      ..cooldown = cooldown
      ..combatCycle = 1,
  );
  return run;
}

void _advance(LiteRun run, double seconds) {
  for (var pending = seconds; pending > 1e-10;) {
    final delta = min(pending, .004);
    run.step(delta);
    pending -= delta;
  }
}

Map<String, dynamic> _wire(LiteRun run) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
        as Map<String, dynamic>;

const _viewport = Size(1280, 720);

double _cellError(ByteData atlas, int cell, ByteData arena, LiteRun run) {
  final scale = min(
    _viewport.width / run.width,
    _viewport.height / (run.height * .79),
  );
  final foot =
      _viewport.center(Offset.zero) +
      Offset(
        (_at.x - run.width / 2) * scale,
        (_at.y - run.height / 2) * scale * .79,
      );
  final pixels = scale * 1.40 * 3.40 / 256;
  var error = 0;
  var samples = 0;
  for (var y = 16; y < 246; y += 7) {
    for (var x = 16; x < 240; x += 7) {
      final source =
          (((cell ~/ 4) * 256 + y) * 1024 + (cell % 4) * 256 + x) * 4;
      if (atlas.getUint8(source + 3) < 247) continue;
      final targetX = (foot.dx + (x + .5 - 128) * pixels).floor();
      final targetY = (foot.dy + (y + .5 - 249) * pixels * .79).floor();
      final target = (targetY * _viewport.width.toInt() + targetX) * 4;
      for (var channel = 0; channel < 3; channel++) {
        error +=
            (atlas.getUint8(source + channel) -
                    arena.getUint8(target + channel))
                .abs();
        samples++;
      }
    }
  }
  return error / samples;
}

void main() {
  testWidgets('the signed directional atlas keeps its ink without the matte', (
    tester,
  ) async {
    Future<ByteData> pixels(String asset) async {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final image = (await codec.getNextFrame()).image;
      try {
        expect((image.width, image.height), (1024, 512));
        return (await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        ))!;
      } finally {
        image.dispose();
        codec.dispose();
      }
    }

    await tester.runAsync(() async {
      final source = await pixels('assets/oculum/lite/baghest-8-ink.png');
      final cleaned = await pixels(OculumLiteArena.baghestDirectionalArt.assetName);
      for (final heading in LiteActorFacing.values) {
        final x = heading.index % 4 * 256;
        final y = heading.index ~/ 4 * 256;
        var removed = 0;
        var alteredInk = 0;
        for (var row = y; row < y + 256; row++) {
          for (var col = x; col < x + 256; col++) {
            final at = (row * 1024 + col) * 4;
            final alpha = source.getUint8(at + 3);
            final current = cleaned.getUint8(at + 3);
            if (current == 0 && alpha > 0 && alpha <= 48) {
              removed++;
            } else if (source.getUint32(at) != cleaned.getUint32(at)) {
              alteredInk++;
            }
          }
        }
        expect(removed, greaterThan(1000), reason: heading.name);
        expect(alteredInk, 0, reason: heading.name);
      }
    });
  });

  for (final facing in LiteBossFacing.values) {
    test('Baghest commits ${facing.name} to the real fan until release', () {
      final offset = _targets[facing.index];
      final run = _scene(facing.index);
      _advance(run, .004);
      final boss = run.enemies.single;
      expect(boss.windup, closeTo(.68, 1e-9));
      expect(boss.attackTarget, _at + offset);
      expect(boss.bossFacing, facing);
      final checkpoint = _wire(run);
      final frame = (checkpoint['enemies'] as List).single as Map;
      expect(frame['bossFacing'], facing.name);
      final restored = LiteRun.fromJson(checkpoint);
      final resumed = restored.enemies.single;
      expect(resumed.bossFacing, facing);
      frame.remove('bossFacing');
      expect(LiteRun.fromJson(checkpoint).enemies.single.bossFacing, facing);

      restored.position = _at - offset;
      _advance(restored, .30);
      expect(resumed.bossFacing, facing);
      expect(resumed.attackTarget, _at + offset);
      _advance(restored, .385);
      final fan = restored.projectiles.where((shot) => shot.fromEnemy).toList();
      expect(fan, hasLength(5));
      expect(fan[2].direction.distanceTo(facing.direction), lessThan(1e-9));
      expect(
        fan[2].damage,
        closeTo(resumed.attackDamage * .72 * .65 * 1.05, 1e-9),
      );
      expect(fan[2].speed, 10.8);
      expect(resumed.bossFacing, facing);
      _advance(restored, .25);
      expect(resumed.bossFacing, LiteBossFacing.values[(facing.index + 4) % 8]);
    });
  }

  test(
    'the authoritative frame keeps the sector chosen for the closer guest',
    () {
      final run = _scene(4, players: 2);
      run.position = _at + const Point(-7, 0);
      expect(
        run.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      final mark = _at + const Point<double>(2, -2);
      run.coopFighters.single.position = mark;
      expect(
        run.setCoopControls('guest', const Point(0, 0), mark, attack: false),
        isTrue,
      );
      _advance(run, .004);
      final boss = run.enemies.single;
      expect(boss.attackTarget, mark);
      expect(boss.bossFacing, LiteBossFacing.northEast);
      final guest = OculumLiteCoop(
        runId: 'baghest-facing',
        localAccount: 'guest',
        send: (_) async => true,
      );
      addTearDown(guest.dispose);
      guest.receive(
        {
          'kind': 'playState',
          'runId': 'baghest-facing',
          'frame': 1,
          'world': _wire(run),
        },
        account: 'master',
        sessionId: 'master-transport',
        verifiedMaster: true,
      );
      final rendered = guest.run!.enemies.single;
      expect(rendered.bossFacing, LiteBossFacing.northEast);
      expect(rendered.attackTarget, mark);
    },
  );

  testWidgets(
    'the Baghest cel matches all eight directions in the arena painter',
    (tester) async {
      await tester.binding.setSurfaceSize(_viewport);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final atlas = (await tester.runAsync(() async {
        final provider = OculumLiteArena.baghestDirectionalArt;
        final png = await rootBundle.load(provider.assetName);
        final codec = await ui.instantiateImageCodec(png.buffer.asUint8List());
        final frame = (await codec.getNextFrame()).image;
        expect((frame.width, frame.height), (1024, 512));
        final pixels = await frame.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        frame.dispose();
        codec.dispose();
        return pixels;
      }))!;
      final key = GlobalKey();
      final captures = Platform.environment['OCULUM_BAGHEST_CAPTURE_DIR'];

      Future<ByteData> render(LiteRun run, String label) async {
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: key,
              child: OculumLiteArena(run: run, wholeArena: true),
            ),
          ),
        );
        await tester.pump();
        return (await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final frame = await boundary.toImage();
          final rgba = await frame.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          if (captures != null && label.isNotEmpty) {
            final png = (await frame.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File('$captures/Baghest-$label.png')
                .writeAsBytes(png.buffer.asUint8List());
          }
          frame.dispose();
          return rgba;
        }))!;
      }

      for (final facing in LiteBossFacing.values) {
        final run = _scene(facing.index, cooldown: 100);
        _advance(run, .004);
        if (facing == LiteBossFacing.east) {
          await render(run, '');
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 450)),
          );
        }
        final idle = await render(run, facing.name);
        final error = _cellError(atlas, facing.index, idle, run);
        expect(error, lessThan(26), reason: 'pose ${facing.name}');
        for (final other in LiteBossFacing.values.where((d) => d != facing)) {
          expect(error, lessThan(_cellError(atlas, other.index, idle, run)));
        }
        if (facing == LiteBossFacing.east || facing == LiteBossFacing.west) {
          run.enemies.single.cooldown = 0;
          _advance(run, .004);
          expect(run.enemies.single.attacking, isTrue);
          final windup = await render(run, '${facing.name}-profilo-attacco');
          expect(
            _cellError(atlas, facing.index, windup, run),
            greaterThan(error + 10),
          );
        }
      }
      expect(tester.takeException(), isNull);
    },
  );
}
