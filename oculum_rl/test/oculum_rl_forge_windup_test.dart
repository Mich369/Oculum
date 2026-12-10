import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  for (final remote in [false, true]) {
    final seat = remote ? 'guest' : 'host';
    for (final order in ['equip', 'fuse', 'split', 'buy']) {
      test('forge $order does not transfer a pending attack ($seat)', () {
        const account = 'ospite-armi';
        const start = LiteWeapon.guanti;
        const bow = LiteWeapon.arco;
        const sword = LiteWeapon.spadaScudo;
        final run =
            LiteRun(
                seed: 251,
                hero: LiteHero.evasore,
                weapon: start,
                playerCount: remote ? 2 : 1,
                explorationRoutes: true,
              )
              ..obser = 500
              ..enemies.clear()
              ..obstacles.clear();
        run.position = run.restStationPoint(LiteRestStation.forge);
        if (remote) {
          expect(
            run.addCoopFighter(account, 'Ospite', LiteHero.evasore, start),
            isTrue,
          );
        }
        final guest = run.coopFighter(account);
        if (guest != null) {
          guest.position = run.position;
          guest.obser = 500;
        }
        if (order != 'buy') {
          if (guest == null) {
            run.ownedWeapons.addAll([bow, sword]);
          } else {
            guest.ownedWeapons.addAll([bow, sword]);
          }
        }
        if (order == 'split')
          expect(run.fuseWeapons(start, bow, guest), isTrue);
        final aim = run.position + const Point<double>(7, 0);
        double windup() => guest?.weaponWindup ?? run.weaponWindup;
        int arrows() => guest?.arrows ?? run.arrows;
        int balance() => guest?.obser ?? run.obser;
        bool startAttack() => remote
            ? run.setCoopControls(account, const Point(0, 0), aim, attack: true)
            : run.attack(aim);
        bool hasArrow() => run.projectiles.any(
          (shot) => !shot.fromEnemy && shot.sourceCloneId == guest?.id,
        );

        final before = balance();
        final cost = switch (order) {
          'fuse' => LiteForgeFusion.fusionPrice,
          'buy' => run.restPrice(LiteRestItem.lame, fighter: guest),
          _ => 0,
        };
        final initialArrows = arrows();
        expect(startAttack(), isTrue);
        for (var i = 0; i < 80 && windup() == 0; i++) {
          run.step(1 / 120);
        }
        expect(windup(), greaterThan(0));
        expect(run.switchCombatWeapon(1, guest), isFalse);

        final changed = switch (order) {
          'equip' => run.equipFromForge(bow, guest),
          'fuse' => run.fuseWeapons(bow, sword, guest),
          'buy' => run.buyRestItem(LiteRestItem.lame, fighter: guest),
          _ => run.splitWeapons(guest),
        };
        expect(changed, isTrue);
        expect(windup(), 0);
        expect(balance(), before - cost);
        for (var i = 0; i < 118; i++) {
          run.step(1 / 120);
          expect(hasArrow(), isFalse);
        }
        expect(arrows(), initialArrows);
        if (order == 'split' || order == 'buy') {
          if (order == 'buy') {
            if (guest == null) {
              run.ownedWeapons.add(bow);
            } else {
              guest.ownedWeapons.add(bow);
            }
          }
          if (remote) {
            run.setCoopControls(account, const Point(0, 0), aim, attack: false);
          }
          expect(run.equipFromForge(bow, guest), isTrue);
        }
        expect(startAttack(), isTrue);
        run.step(1 / 120);
        expect(arrows(), initialArrows - 1);
        expect(hasArrow(), isTrue);
      });
    }
  }
}
