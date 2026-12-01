import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _MissingScientistAtlasBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) {
    if (key == OculumLiteArena.scientistDirectionalArt.assetName) {
      return Future.error(FlutterError('Scientist atlas unavailable'));
    }
    return rootBundle.load(key);
  }
}

const _bossPosition = Point<double>(17, 11);
const _directions = {
  LitePosteaBossFacing.east: Point<double>(2, 0),
  LitePosteaBossFacing.southEast: Point<double>(1.4, 1.4),
  LitePosteaBossFacing.south: Point<double>(0, 2),
  LitePosteaBossFacing.southWest: Point<double>(-1.4, 1.4),
  LitePosteaBossFacing.west: Point<double>(-2, 0),
  LitePosteaBossFacing.northWest: Point<double>(-1.4, -1.4),
  LitePosteaBossFacing.north: Point<double>(0, -2),
  LitePosteaBossFacing.northEast: Point<double>(1.4, -1.4),
};

LiteRun _scene(LiteEnemyKind kind, Point<double> offset, {int players = 1}) {
  final run =
      LiteRun(
          seed: 13,
          biome: LiteBiome.postea,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: LiteDifficulty.moltoFacile,
          playerCount: players,
        )
        ..position = _bossPosition + offset
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
  run.enemies.add(LiteEnemy(608, kind, _bossPosition, 380)..cooldown = 0);
  return run;
}

void _advance(LiteRun run, double seconds) {
  for (var pending = seconds; pending > 1e-10;) {
    final delta = min(pending, .005);
    run.step(delta);
    pending -= delta;
  }
}

Map<String, dynamic> _wire(LiteRun run) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
        as Map<String, dynamic>;

Map<String, dynamic> _enemyFrame(Map<String, dynamic> frame) =>
    (frame['enemies'] as List).single as Map<String, dynamic>;

void main() {
  for (final kind in [
    LiteEnemyKind.megaPolloBionico,
    LiteEnemyKind.scienziatoPazzo,
  ]) {
    for (final MapEntry(key: facing, value: offset) in _directions.entries) {
      test(
        '${kind.name} acquires ${facing.name} and preserves it on release',
        () {
          final run = _scene(kind, offset);
          final boss = run.enemies.single;
          _advance(run, .005);
          expect(boss.attacking, isTrue);
          expect(boss.attackTarget, _bossPosition + offset);
          expect(boss.posteaBossFacing, facing);

          final checkpoint = _wire(run);
          expect(_enemyFrame(checkpoint)['bossFacing'], facing.name);
          expect(_enemyFrame(checkpoint)['posteaBossFacing'], facing.name);
          final restored = LiteRun.fromJson(checkpoint);
          final resumed = restored.enemies.single;
          expect(resumed.posteaBossFacing, facing);
          final legacy = _wire(run);
          _enemyFrame(legacy).remove('bossFacing');
          expect(
            LiteRun.fromJson(legacy).enemies.single.posteaBossFacing,
            facing,
          );

          final windup = resumed.windup;
          restored.position = _bossPosition - offset;
          _advance(restored, windup * .5);
          expect(resumed.posteaBossFacing, facing);
          expect(resumed.attackTarget, _bossPosition + offset);
          _advance(restored, windup * .5 + .005);
          expect(resumed.attacking, isFalse);
          expect(resumed.posteaBossFacing, facing);
          expect(resumed.strikePose, greaterThan(0));
          if (kind == LiteEnemyKind.megaPolloBionico) {
            final shots = restored.projectiles.where((shot) => shot.fromEnemy);
            expect(shots, hasLength(9));
            expect(
              shots.elementAt(4).direction.distanceTo(facing.direction),
              lessThan(1e-6),
            );
          } else {
            expect(restored.hp, restored.maxHp);
            _advance(run, boss.windup + .005);
            expect(run.hp, lessThan(run.maxHp));
          }

          _advance(restored, .25);
          final opposite = LitePosteaBossFacing.values[(facing.index + 4) % 8];
          expect(resumed.posteaBossFacing, opposite);
          final idle = _wire(restored);
          expect(
            LiteRun.fromJson(idle).enemies.single.posteaBossFacing,
            opposite,
          );
        },
      );
    }
  }

  test(
    'the legacy Scientist frame recovers the direction during a real leap',
    () {
      final run = _scene(LiteEnemyKind.scienziatoPazzo, const Point(-3, -2.5));
      final boss = run.enemies.single..combatCycle = 1;
      _advance(run, .005);
      final cue = boss.scientistCue!;
      expect(cue.attack, LitePosteaScientistAttack.schianto);
      final before = boss.posteaBossFacing;
      expect(before, LitePosteaBossFacing.northWest);
      _advance(run, .88);
      expect(boss.scientistLeapHeight, greaterThan(0));
      expect(boss.position, isNot(cue.origin));
      final legacy = _wire(run);
      _enemyFrame(legacy)
        ..remove('bossFacing')
        ..remove('posteaBossFacing');
      final recovered = LiteRun.fromJson(legacy).enemies.single;
      expect(recovered.posteaBossFacing, before);
      expect(recovered.scientistCue?.mark, cue.mark);
    },
  );

  test(
    'a valid Master frame carries the idle direction to an observing client',
    () {
      final run = _scene(
        LiteEnemyKind.megaPolloBionico,
        const Point(0, -2),
        players: 2,
      );
      expect(
        run.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      run.coopFighters.single.position = const Point(4, 9);
      final boss = run.enemies.single..cooldown = 1;
      _advance(run, .01);
      expect(boss.attacking, isFalse);
      expect(boss.posteaBossFacing, LitePosteaBossFacing.north);
      final oldCheckpoint = _wire(run);
      final oldEnemy = _enemyFrame(oldCheckpoint);
      oldEnemy['posteaBossFacing'] = oldEnemy.remove('bossFacing');
      expect(oldEnemy['attackTarget'], isNull);
      expect(
        LiteRun.fromJson(oldCheckpoint).enemies.single.bossFacing,
        LiteBossFacing.north,
      );
      final guest = OculumLiteCoop(
        runId: 'postea-facing',
        localAccount: 'guest',
        send: (_) async => true,
      );
      addTearDown(guest.dispose);
      guest.receive(
        {
          'kind': 'playState',
          'runId': 'postea-facing',
          'frame': 1,
          'world': _wire(run),
        },
        account: 'master',
        sessionId: 'master-transport',
        verifiedMaster: true,
      );
      expect(
        guest.run?.enemies.single.posteaBossFacing,
        LitePosteaBossFacing.north,
      );
    },
  );

  testWidgets(
    'the Scientist technical renderer projects north and a diagonal',
    (tester) async {
      const surface = Size(1280, 720);
      await tester.binding.setSurfaceSize(surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final (kind, facing) in [
        (LiteEnemyKind.scienziatoPazzo, LitePosteaBossFacing.north),
        (LiteEnemyKind.scienziatoPazzo, LitePosteaBossFacing.southWest),
      ]) {
        final key = GlobalKey();
        final run = _scene(kind, _directions[facing]!);
        _advance(run, .005);
        expect(run.enemies.single.posteaBossFacing, facing);
        await tester.pumpWidget(
          DefaultAssetBundle(
            bundle: _MissingScientistAtlasBundle(),
            child: MaterialApp(
              home: RepaintBoundary(
                key: key,
                child: OculumLiteArena(run: run, wholeArena: true),
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 350)),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final markedPixels = await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final rgba = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final scale = min(
            surface.width / run.width,
            surface.height / (run.height * .79),
          );
          final centre = Offset(
            surface.width / 2 + (_bossPosition.x - run.width / 2) * scale,
            surface.height / 2 +
                (_bossPosition.y - run.height / 2) * scale * .79,
          );
          var matches = 0;
          final reach = (3 * scale).ceil();
          for (
            var y = centre.dy.round() - reach;
            y <= centre.dy.round() + reach;
            y++
          ) {
            for (
              var x = centre.dx.round() - reach;
              x <= centre.dx.round() + reach;
              x++
            ) {
              final offset = Point(
                (x - centre.dx) / scale,
                (y - centre.dy) / (scale * .79),
              );
              final length = offset.magnitude;
              if (length < .5 || length > 3) continue;
              final direction = facing.direction;
              if ((offset.x * direction.x + offset.y * direction.y) / length <
                  .88)
                continue;
              final pixel = (y * image.width + x) * 4;
              if ((rgba.getUint8(pixel) - 190).abs() <= 9 &&
                  (rgba.getUint8(pixel + 1) - 153).abs() <= 9 &&
                  (rgba.getUint8(pixel + 2) - 109).abs() <= 9) {
                matches++;
              }
            }
          }
          image.dispose();
          return matches;
        });
        expect(
          markedPixels,
          greaterThan(0),
          reason: '${kind.name} ${facing.name}',
        );
      }
    },
  );
}
