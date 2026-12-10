import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _peer = 'party-member';
const _bodyId = 18000;

void main() {
  for (final guestControlsBody in [false, true]) {
    test('a controlled fighter can reveal the secret room '
        '(guest: $guestControlsBody)', () {
      final fresh = Iterable<int>.generate(64)
          .map(
            (index) => LiteRun(
              seed: index + 1,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.spadaScudo,
              biome: LiteBiome.campo,
              explorationRoutes: true,
              suspendedRoutes: true,
              compassChambers: true,
              playerCount: 2,
            ),
          )
          .firstWhere(
            (run) =>
                run.hiddenTreasureRoute != null && !run.hiddenTreasureCombat,
          );
      expect(
        fresh.addCoopFighter(
          _peer,
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      final guest = fresh.coopFighter(_peer)!;
      final at = fresh.secretCachePosition;
      if (guestControlsBody) {
        guest
          ..position = at
          ..hp = 0;
      } else {
        fresh
          ..position = at
          ..hp = 0;
      }
      final snapshot = fresh.toJson(includeEffects: true)
        ..['ghostVictories'] = <String>['slime:normal']
        ..['ghosts'] = [
          [guestControlsBody ? guest.id : 0, 12, 0, 0, 0, 0, 0, false, 9],
        ];
      final run = LiteRun.fromJson(snapshot)..enemies.clear();
      final actor = guestControlsBody ? run.coopFighter(_peer)! : null;
      if (actor != null) {
        expect(
          run.setCoopControls(_peer, const Point(0, 0), at, attack: false),
          isTrue,
        );
      }
      run.step(1 / 60);
      expect(run.secretRoomRevealed, isFalse);
      run.enemies.add(LiteEnemy(_bodyId, LiteEnemyKind.slime, at, 85));
      for (var i = 0; i < 6; i++) {
        expect(run.tapGhostPossession(actor), isTrue);
      }
      run.step(1 / 60);
      expect(run.secretRoomRevealed, isTrue);
      expect(run.canOpenFloorChest(actor), isTrue);
      final collected = guestControlsBody
          ? run.setCoopControls(
              _peer,
              const Point(0, 0),
              at,
              attack: false,
              rest: true,
            )
          : run.useRest();
      expect(collected, isTrue);
      expect(run.canOpenFloorChest(actor), isFalse);
      expect(run.hasControlledGhostBody(actor), isTrue);
      final saved = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(saved.secretRoomRevealed, isTrue);
      expect(
        saved.canOpenFloorChest(
          guestControlsBody ? saved.coopFighter(_peer) : null,
        ),
        isFalse,
      );
    });
  }
  for (final (seed, guestControlsBody) in [
    (25, false),
    (25, true),
    (67, true),
  ]) {
    test('a fighter in a possessed body opens the boss chamber on seed $seed '
        '(guest: $guestControlsBody)', () {
      final specialMap = seed == 67;
      final start = specialMap
          ? const Point<double>(67.5, 31.5)
          : const Point<double>(51.8, 27);
      final exitApproach = specialMap
          ? const Point<double>(71, 31.5)
          : const Point<double>(54, 27);
      final fresh = LiteRun(
        seed: seed,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.spadaScudo,
        biome: LiteBiome.postea,
        explorationRoutes: true,
        suspendedRoutes: true,
        enableSeed67Map: specialMap,
        playerCount: 2,
      );
      expect(
        fresh.addCoopFighter(
          _peer,
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      fresh.enemies.clear();
      fresh.step(1 / 60);
      final defenderId = fresh.enemies
          .singleWhere((enemy) => enemy.chamberSeat != null)
          .id;
      final guest = fresh.coopFighter(_peer)!;
      if (guestControlsBody) {
        guest
          ..position = start
          ..hp = 0;
      } else {
        fresh
          ..position = start
          ..hp = 0;
      }
      final snapshot = fresh.toJson(includeEffects: true)
        ..['ghostVictories'] = <String>['slime:normal']
        ..['ghosts'] = [
          [guestControlsBody ? guest.id : 0, 12, 0, 0, 0, 0, 0, false, 9],
        ];
      final run = LiteRun.fromJson(snapshot)..obstacles.clear();
      final actor = guestControlsBody ? run.coopFighter(_peer)! : null;
      if (actor != null) {
        expect(
          run.setCoopControls(_peer, const Point(0, 0), start, attack: false),
          isTrue,
        );
      }
      final body = LiteEnemy(_bodyId, LiteEnemyKind.slime, start, 85)
        ..cooldown = 30;
      run.enemies.add(body);
      expect(run.isGhost(actor), isTrue);
      for (var i = 0; i < 6; i++) {
        expect(run.tapGhostPossession(actor), isTrue);
      }
      expect(run.hasControlledGhostBody(actor), isTrue);
      expect(run.toJson()['reachedChamber'], isNot(true));

      for (var frame = 0; frame < 360; frame++) {
        final at = actor?.position ?? run.position;
        final delta = exitApproach - at;
        if (delta.magnitude <= .08) break;
        final heading = delta * (1 / delta.magnitude);
        if (guestControlsBody) {
          expect(
            run.setCoopControls(_peer, heading, at + heading, attack: false),
            isTrue,
          );
          run.step(1 / 60);
        } else {
          run.step(1 / 60, move: heading);
        }
      }
      expect(
        (actor?.position ?? run.position).distanceTo(exitApproach),
        lessThan(.12),
      );
      expect(run.toJson()['reachedChamber'], isTrue);
      expect(run.hasMapped(LiteMapSector.uscita), isTrue);
      final saved = LiteRun.fromJson(
        jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
            as Map<String, dynamic>,
      );
      expect(saved.toJson()['reachedChamber'], isTrue);
      expect(
        saved.hasControlledGhostBody(
          guestControlsBody ? saved.coopFighter(_peer) : null,
        ),
        isTrue,
      );
      expect(
        saved.enemies.any((enemy) => enemy.id == defenderId && enemy.hp > 0),
        isTrue,
      );
    });
  }
}
