import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _approach = [
  Point<double>(31.25, 21.9),
  Point<double>(38, 21.9),
  Point<double>(38, 21.48),
  Point<double>(42.1, 21.48),
  Point<double>(44.65, 27),
  Point<double>(47.66, 33.8),
  Point<double>(46.7, 36.55),
  Point<double>(46.7, 40.45),
  Point<double>(45.2, 41.22),
  Point<double>(45.2, 43.20),
  Point<double>(45.2, 45.63),
];

void _walk(LiteRun run, Iterable<Point<double>> route) {
  for (final waypoint in route) {
    for (var tick = 0; tick < 650; tick++) {
      final delta = waypoint - run.position;
      if (delta.magnitude <= .12) break;
      run.step(.026, move: delta * (1 / delta.magnitude), walk: true);
    }
    expect(
      run.position.distanceTo(waypoint),
      lessThanOrEqualTo(.12),
      reason: 'verso $waypoint da ${run.position}, Vita ${run.hp}',
    );
  }
}

void _fight(LiteRun run, LiteEnemy enemy) {
  final initialHp = enemy.hp;
  final start = run.position;
  Object? lastWarning;
  Point<double>? sidestep;
  for (var tick = 0; tick < 4800 && enemy.hp > 0 && !run.hostDown; tick++) {
    if (tick % 6 == 0) {
      if (run.arrows > 0) {
        run.attack(enemy.position);
      } else if (!run.reloading) {
        run.beginReload();
      }
    }
    final warning = enemy.megaPolloCue ?? enemy.scientistCue;
    if (warning != lastWarning) {
      switch (warning) {
        case LiteMegaPolloCue(attack: LiteMegaPolloAttack.segugio):
          // Keep the side-step on the approach platform.
          final x = run.position.x <= start.x ? start.x + 2.8 : start.x - 2.8;
          sidestep = Point(x, run.position.y);
        case LitePosteaScientistCue(
          attack: LitePosteaScientistAttack.schianto ||
              LitePosteaScientistAttack.macerie,
        ):
          // The laboratory allows a north/south dodge without leaving the room.
          final y = run.position.y <= start.y ? start.y + 2.8 : start.y - 2.8;
          sidestep = Point(run.position.x, y);
        default:
          break;
      }
    }
    lastWarning = warning;
    final delta = (sidestep ?? run.position) - run.position;
    run.step(
      .016,
      move: delta.magnitude < .08
          ? const Point(0, 0)
          : delta * (1 / delta.magnitude),
    );
  }
  expect(
    enemy.hp,
    0,
    reason:
        '${enemy.kind.name} iniziale $initialHp a ${enemy.position} '
        'contro ${run.position}, Vita ${run.hp}',
  );
}

LiteRun _roundTrip(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void main() {
  testWidgets(
    'Postea from spawn through a sale and restoration in whole-arena view',
    (tester) async {
      const viewport = Size(1600, 900);
      await tester.binding.setSurfaceSize(viewport);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var run = LiteRun(
        seed: 12,
        biome: LiteBiome.postea,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        difficulty: LiteDifficulty.moltoFacile,
        explorationRoutes: true,
        suspendedRoutes: true,
      );
      expect(run.posteaOrganizationEntrance, isNull);
      expect(run.width, 132);
      _walk(run, _approach);
      final mega = run.enemies.singleWhere(run.isMegaPolloInDen);
      _fight(run, mega);
      expect(mega.megaPolloPhase, 2);
      expect(run.achievements, contains(LiteMegaPolloCombat.defeatKey));
      _walk(run, [LiteHiddenTreasureRoute.officina.chest]);
      expect(run.openFloorChest(), isTrue);
      expect(run.secretRelics(), hasLength(1));
      _walk(run, _approach.skip(4).toList().reversed);

      _walk(run, [const Point(54, 27)]);
      for (var wave = 0; wave < 12 && !run.stageClear; wave++) {
        final enemy = run.enemies
            .where((enemy) => enemy.hp > 0 && !run.isFloorWingEnemy(enemy))
            .firstOrNull;
        if (enemy == null) {
          run.step(.026);
        } else {
          _fight(run, enemy);
        }
      }
      expect(run.stageClear, isTrue, reason: run.message);
      if (run.powerOffers.isNotEmpty) {
        expect(run.choosePowerUp(run.powerOffers.first), isTrue);
      }
      final entrance = run.posteaOrganizationEntrance!;
      final courtyard = <Point<double>>[
        const Point(54, 27),
        const Point(64.8, 27),
        const Point(64.8, 18.1),
        const Point(74.4, 18.1),
        const Point(74.4, 24),
        const Point(76, 27),
        const Point(87.9, 27),
        entrance,
      ];
      _walk(run, courtyard.skip(1));
      expect(run.interactPosteaOrganization(), isTrue);
      expect(run.width, 201);

      final archive = run.posteaOrganizationTerminals.first.position;
      final pressure = run.posteaOrganizationTerminals.last.position;
      _walk(run, [const Point(160.55, 27), const Point(160.55, 17.6), archive]);
      for (final guard
          in run.enemies
              .where((enemy) => enemy.kind == LiteEnemyKind.guardiaMinorePostea)
              .toList()) {
        _fight(run, guard);
      }
      expect(run.interactPosteaOrganization(), isTrue);
      _walk(run, [
        const Point(160.55, 17.6),
        const Point(160.55, 27),
        const Point(170.2, 27),
        const Point(170.2, 36),
        pressure,
      ]);
      _fight(
        run,
        run.enemies.singleWhere(
          (enemy) => enemy.kind == LiteEnemyKind.guardiaElitePostea,
        ),
      );
      expect(run.interactPosteaOrganization(), isTrue);
      _walk(run, [
        const Point(170.2, 36),
        const Point(170.2, 27),
        const Point(178.9, 27),
        const Point(186, 27),
      ]);

      final scientist = run.enemies.singleWhere(
        (enemy) => enemy.kind == LiteEnemyKind.scienziatoPazzo,
      );
      final id = scientist.id;
      final balance = run.obser;
      final crystals = run.crystals;
      final inside = run.position;
      run = _roundTrip(run);
      expect(run.position, inside);
      expect(run.obser, balance);
      expect(run.crystals, crystals);
      expect(run.posteaOrganizationGateOpen, isTrue);
      expect(run.width, 201);
      final restored = run.enemies.singleWhere((enemy) => enemy.id == id);
      expect(restored.kind, LiteEnemyKind.scienziatoPazzo);

      Point<double>? attack;
      await tester.pumpWidget(
        MaterialApp(
          home: OculumLiteArena(
            run: run,
            wholeArena: true,
            onAttack: (point) {
              attack = point;
              run.attack(point);
            },
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 350)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final scale = viewport.width / run.width;
      final canvas = tester.getRect(find.byType(OculumLiteArena));
      final world = restored.position;
      final at =
          canvas.center +
          Offset(
            (world.x - run.width / 2) * scale,
            (world.y - run.height / 2) * scale * .79,
          );
      await tester.tapAt(at);
      expect(attack?.x, closeTo(world.x, .05));
      expect(attack?.y, closeTo(world.y, .05));
      _fight(run, restored);
      expect(run.crystals, crystals + 1);
      expect(run.raysertchPrice(), 42);
      _walk(run, [const Point(196, 30.75)]);
      expect(run.interactPosteaOrganization(), isTrue);
      expect(run.inPosteaOrganization(), isFalse);
      expect(run.posteaScientistDefeated, isTrue);

      _walk(run, [
        ...courtyard.reversed,
        ..._approach.take(5).toList().reversed,
        const Point(24, 21.9),
        const Point(22.5, 23.5),
        run.reysercthPosition!,
      ]);
      final beforePurchase = run.obser;
      expect(beforePurchase, greaterThanOrEqualTo(42));
      expect(run.acceptReysercthMod(LiteReysercthMod.acceleratore), isTrue);
      expect(run.obser, beforePurchase - 42);
      run = _roundTrip(run);
      expect(run.obser, beforePurchase - 42);
      expect(run.crystals, crystals + 1);
      expect(run.posteaScientistDefeated, isTrue);
      expect(run.supply.reysercthMod, LiteReysercthMod.acceleratore);
      expect(run.acceptReysercthMod(LiteReysercthMod.estensore), isFalse);
      expect(run.obser, beforePurchase - 42);
      final profile = const OculumLiteProgress().recordRun(run);
      final recovered = OculumLiteProgress.decode(profile.encode());
      expect(recovered.megaPolloDefeated, isTrue);
      expect(recovered.raysertchScientistVictory, isTrue);
    },
  );
}
