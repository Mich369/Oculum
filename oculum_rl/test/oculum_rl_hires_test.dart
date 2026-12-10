import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/game/oculum_lite_run.dart';
import '../lib/services/oculum_lite_progress.dart';
import '../lib/widgets/oculum_lite_arena.dart';
import '../tool/verify_annex_arena_gate.dart' as annex;

const _guest = 'ospite';
const _hiresArt = AssetImage('assets/oculum/lite/hires-oculum.png');

LiteRun _field(LiteHero hero, {int players = 1}) => LiteRun(
  seed: 251,
  hero: hero,
  weapon: LiteWeapon.arco,
  biome: LiteBiome.campo,
  playerCount: players,
)..obstacles.clear();

class _RecordingCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

void main() {
  test('la luce guarda in ogni direzione e si ferma davanti alle pareti', () {
    final world = _field(LiteHero.hires)..position = const Point(14, 11);
    final gate = LiteObstacle(8.7, 10.7, .6, .6, secretGate: true);
    world.obstacles.add(gate);
    world.obstacles.add(LiteObstacle(10.2, 10.5, .6, 1));
    var sight = world.hiresSightFor(0)!;
    for (final point in const <Point<double>>[
      Point(19.9, 11),
      Point(14, 5.1),
      Point(14, 16.9),
    ]) {
      expect(sight.illuminates(point), isTrue);
    }
    expect(sight.illuminates(const Point(20.1, 11)), isFalse);
    expect(sight.hiddenDetails, isEmpty);
    world.obstacles.removeLast();
    sight = world.hiresSightFor(0)!;
    expect(sight.hiddenDetails, [gate]);
    world.obstacles.add(LiteObstacle(10.2, 10.5, .6, 1, dashGap: true));
    expect(sight.hiddenDetails, [gate]);
    expect(world.secretRoomRevealed, isFalse);
    world.hp = 0;
    expect(world.hiresSightFor(0), isNull);
  });

  test('zolle e trappole sono personali e non aprono la camera', () {
    final world = LiteRun(
      seed: 33,
      biome: LiteBiome.postea,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      explorationRoutes: true,
      suspendedRoutes: true,
      playerCount: 2,
    );
    expect(
      world.addCoopFighter(_guest, 'Ospite', LiteHero.hires, LiteWeapon.arco),
      isTrue,
    );
    final actor = world.coopFighter(_guest)!;
    final position = const Point<double>(46.7, 40.45);
    actor.position = world.position = position;
    expect(world.hiresSightFor(0), isNull);
    expect(world.hiresSightFor(actor.id)!.hiddenSupports, isNotEmpty);
    expect(world.hiddenTreasureSupportUnder(actor.id), isNull);
    expect(world.secretRoomRevealed, isFalse);
    expect(
      world.visibleSuspendedPlatforms,
      isNot(contains(world.secretRoomChamber)),
    );
    final trap = world.suspendedTrapSites.first;
    actor.position = world.position = trap + const Point(1, 0);
    actor.aim = world.aim = const Point(1, 0);
    world.obstacles.clear();
    expect(
      world.floorTraps.map((item) => item.position),
      isNot(contains(trap)),
    );
    expect(
      world.hiresSightFor(actor.id)!.traps.map((item) => item.position),
      contains(trap),
    );
    actor.position = world.portalPosition;
    expect(
      world.hiresSightFor(actor.id)!.traps.map((item) => item.position),
      isNot(contains(trap)),
    );
    final restored = LiteRun.fromJson(world.toJson());
    final guest = restored.coopFighter(_guest)!;
    expect(guest.hero, LiteHero.hires);
    expect(guest.weapon, LiteWeapon.spadoneHires);
    expect(restored.hiresSightFor(0), isNull);
    expect(restored.hiresSightFor(guest.id)?.origin, guest.position);
    expect(restored.secretRoomRevealed, isFalse);
  });

  test('comandi normali per spadone, esplosione mirata e Open', () {
    const source = Point<double>(14, 11);
    const target = Point<double>(19, 11);
    final world = _field(LiteHero.hires)
      ..position = source
      ..oculum = 20;
    expect(world.weapon, LiteWeapon.spadoneHires);
    expect(world.attack(source + const Point(2, 0)), isTrue);
    expect(world.projectiles, isEmpty);
    world.obstacles.add(LiteObstacle(17, 10.3, .50, 1.4));
    expect(world.special(target), isFalse);
    world.obstacles.removeLast();
    expect(world.special(target), isTrue);
    expect(
      world.combatImpacts
          .where((cue) => cue.target == LiteImpactTarget.explosion)
          .single
          .position,
      target,
    );
    expect(world.special(target), isFalse);
    expect(world.useOpen(target), isTrue);
    expect(world.oculum, 20 - LiteRun.granSummonCost);
    expect(
      world.combatImpacts.where(
        (cue) => cue.target == LiteImpactTarget.fissure,
      ),
      isNotEmpty,
    );

    final coop = _field(LiteHero.evasore, players: 2);
    expect(
      coop.addCoopFighter(_guest, 'Ospite', LiteHero.hires, LiteWeapon.arco),
      isTrue,
    );
    final actor = coop.coopFighter(_guest)!
      ..position = source
      ..oculum = 20;
    expect(
      coop.setCoopControls(
        _guest,
        const Point(0, 0),
        target,
        attack: false,
        dodge: true,
      ),
      isTrue,
    );
    expect(
      coop.combatImpacts
          .where((cue) => cue.target == LiteImpactTarget.explosion)
          .single
          .position,
      target,
    );
    expect(
      coop.setCoopControls(
        _guest,
        const Point(0, 0),
        target,
        attack: false,
        open: true,
      ),
      isTrue,
    );
    expect(actor.oculum, 20 - LiteRun.granSummonCost);
  });

  test(
    'l’arena sblocca Hires solo per chi ha vinto, anche al ricaricamento',
    () {
      final world = annex.ready(players: 2);
      final door = world.annexArena!;
      final guest = world.coopFighter(_guest)!..position = door.exit;
      expect(
        world.setCoopControls(
          _guest,
          const Point(0, 0),
          door.entry,
          attack: false,
          rest: true,
        ),
        isTrue,
      );
      expect(world.annexArenaPhase, LiteAnnexArenaPhase.fighting);
      expect(
        world.unlockedHeroesFor(guest.hero, guestAccount: _guest),
        isNot(contains(LiteHero.hires)),
      );
      for (
        var tick = 0;
        tick < 300 && world.annexArenaPhase != LiteAnnexArenaPhase.cleared;
        tick++
      ) {
        expect(
          world.setCoopControls(
            _guest,
            const Point(0, 0),
            door.entry,
            attack: false,
          ),
          isTrue,
        );
        for (final enemy in annex.gateEnemies(world, 'fighters')) {
          annex.fireAt(world, enemy.position, allyId: guest.id);
        }
        world.step(.064);
      }
      expect(world.annexArenaPhase, LiteAnnexArenaPhase.cleared);
      final restored = LiteRun.fromJson(world.toJson());
      final unlocked = restored.unlockedHeroesFor(
        guest.hero,
        guestAccount: _guest,
      );
      expect(unlocked, contains(LiteHero.hires));
      expect(
        OculumLiteProgress(unlockedHeroes: unlocked).canPlay(LiteHero.hires),
        isTrue,
      );
      expect(
        restored.unlockedHeroesFor(restored.hero),
        isNot(contains(LiteHero.hires)),
      );
      expect(
        restored.unlockedHeroesFor(restored.hero, guestAccount: 'altro'),
        isNot(contains(LiteHero.hires)),
      );
    },
  );

  testWidgets(
    'sprite canonico in menu e partita, segno solo al giocatore Hires',
    (tester) async {
      final world = _field(LiteHero.hires, players: 2)
        ..position = const Point(14, 11);
      world.obstacles.add(LiteObstacle(11, 10.7, .6, .6, secretGate: true));
      expect(
        world.addCoopFighter(
          _guest,
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      world.coopFighter(_guest)!.position = const Point(15, 11);
      expect(world.hiresSightFor(0)!.hiddenDetails, hasLength(1));
      const args = Size(800, 600);

      Future<_RecordingCanvas> draw(Widget child, Finder finder) async {
        await tester.pumpWidget(MaterialApp(home: child));
        await tester.runAsync(
          () => precacheImage(_hiresArt, tester.element(finder)),
        );
        await tester.pumpAndSettle();
        final painter = tester
            .widget<CustomPaint>(
              find
                  .descendant(of: finder, matching: find.byType(CustomPaint))
                  .first,
            )
            .painter!;
        final canvas = _RecordingCanvas();
        painter.paint(canvas, args);
        return canvas;
      }

      bool hasSprite(_RecordingCanvas canvas) => canvas.invocations.any((call) {
        if (call.invocation.memberName != #drawImageRect) return false;
        final bitmap = call.invocation.positionalArguments[0] as ui.Image;
        final rect = call.invocation.positionalArguments[2] as Rect;
        return bitmap.width == 256 &&
            bitmap.height == 256 &&
            rect.width == 2.46;
      });

      bool hasHiresMark(_RecordingCanvas canvas) =>
          canvas.invocations.any((call) {
            if (call.invocation.memberName != #drawPath) return false;
            final paint = call.invocation.positionalArguments[1] as Paint;
            return paint.style == PaintingStyle.stroke &&
                paint.color.toARGB32() == 0xfff8d3a2 &&
                (paint.strokeWidth - .064).abs() < .000001;
          });

      expect(
        hasSprite(
          await draw(
            const OculumLiteHeroPreview(
              hero: LiteHero.hires,
              weapon: LiteWeapon.spadoneHires,
            ),
            find.byType(OculumLiteHeroPreview),
          ),
        ),
        isTrue,
      );
      final host = await draw(
        OculumLiteArena(run: world),
        find.byType(OculumLiteArena),
      );
      expect(hasSprite(host), isTrue, reason: 'host actor bitmap');
      expect(hasHiresMark(host), isTrue, reason: 'host private border mark');
      final guest = await draw(
        OculumLiteArena(run: world, focusAccount: _guest),
        find.byType(OculumLiteArena),
      );
      expect(
        hasSprite(guest),
        isTrue,
        reason: 'host actor bitmap through guest camera',
      );
      expect(hasHiresMark(guest), isFalse);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
