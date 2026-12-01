import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/game/oculum_lite_tct_match.dart';

const center = Point<double>(10, 10);

void check(bool value, String message) {
  expect(value, isTrue, reason: message);
}

LiteRun room([int players = 1]) {
  final run = LiteRun(
    seed: 1419,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.spadaScudo,
    biome: LiteBiome.campo,
    playerCount: players,
  );
  run
    ..obstacles.clear()
    ..fauna.clear()
    ..enemies.clear()
    ..position = center;
  for (var i = 1; i < players; i++) {
    check(
      run.addCoopFighter(
        'ospite-$i',
        'Ospite $i',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      'Guest $i must join',
    );
    run.coopFighters.last.position = center;
  }
  run.enemies.add(
    LiteEnemy(99999, LiteEnemyKind.slime, const Point(28, 17), 10000)
      ..cooldown = 100
      ..stunned = 100,
  );
  return run;
}

void volley(LiteRun run, [int rank = 3]) {
  run.supply.restore({
    'evolutions': {'spirale': rank},
    'spiral': [5.98, 0],
  });
  for (final actor in run.coopFighters) {
    run.setCoopControls(
      actor.account,
      const Point(0, 0),
      actor.position,
      attack: false,
    );
  }
  run.step(.14);
}

LiteRun checkpoint(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void main() {
  test(
    'Rank III gives up to three contacts per floor and preserves checkpoints',
    () {
      var solo = room()..hp = 20;
      final expected =
          20 + LiteRun.normalLifeAtFloor(solo.visibleCampaignFloor) * .25;
      volley(solo, 2);
      check(
        solo.hp == 20 && solo.irideHealsRemaining() == 3,
        'Rank II must not heal',
      );
      for (var remaining = 2; remaining >= 0; remaining--) {
        solo.hp = 20;
        volley(solo);
        check(
          solo.hp == expected,
          'One volley must heal exactly once, got ${solo.hp}',
        );
        check(
          solo.irideHealsRemaining() == remaining,
          'One per volley recipient',
        );
        solo = checkpoint(solo);
        check(
          solo.irideHealsRemaining() == remaining,
          'Checkpoint loses identity or last hits',
        );
      }
      solo.hp = 20;
      volley(solo);
      check(solo.hp == 20, 'Fourth heal must be exhausted');
      solo.stage++;
      check(
        solo.irideHealsRemaining() == 3,
        'Different floor resets the budget',
      );
    },
  );

  test(
    'Only wounded allied contacts spend healing, including replacing summons',
    () {
      final pair = room(2)..hp = 100;
      final guest = pair.coopFighters.single..hp = 90;
      final tooFar = LiteClone(
        const Point(13, 16),
        20,
        LiteWeapon.guanti,
        id: 700,
        maxHp: 100,
        summoned: true,
      );
      pair.clones.add(tooFar);
      volley(pair);
      check(
        guest.hp == 90 && pair.irideHealsRemaining(guest) == 3,
        'Above 85% must keep the heal',
      );
      check(tooFar.hp == 20, 'No healing without contact');
      guest.hp = 20;
      volley(pair);
      check(
        guest.hp == 45 && pair.irideHealsRemaining(guest) == 2,
        'Guest receives one cure',
      );
      pair.clones.clear();
      final first = LiteClone(
        center,
        20,
        LiteWeapon.guanti,
        id: 701,
        maxHp: 100,
        summoned: true,
      );
      pair.clones.add(first);
      volley(pair);
      check(
        first.hp > 20 && pair.irideHealsRemaining(first) == 2,
        'First summon uses one heal',
      );
      pair.clones.clear();
      final replacement = LiteClone(
        center,
        20,
        LiteWeapon.guanti,
        id: 702,
        maxHp: 100,
        summoned: true,
      );
      pair.clones.add(replacement);
      volley(pair);
      check(
        pair.irideHealsRemaining(replacement) == 1,
        'Replacement inherits its slot budget',
      );
    },
  );

  test('Six allies occupy the beneficiary slots before the owner', () {
    final fullParty = room(6)..hp = 20;
    for (final fighter in fullParty.coopFighters) {
      fighter.hp = 20;
    }
    final extra = LiteClone(
      center,
      20,
      LiteWeapon.guanti,
      id: 800,
      maxHp: 100,
      summoned: true,
    );
    fullParty.clones.add(extra);
    volley(fullParty);
    check(fullParty.hp == 20, 'Owner cannot take the seventh slot');
    check(
      fullParty.coopFighters.every((fighter) => fighter.hp == 45),
      'All six allies can receive a separate heal',
    );
    check(extra.hp == 45, 'The sixth friendly seat is the pet');
  });

  test('Free-for-all opponent takes damage and cannot use the owner cure', () {
    final time = DateTime.utc(2026, 12, 1);
    final battle =
        LiteTctCombat.open(
            LiteTctMatch.start(
              id: 'iride-pvp',
              hostSlot: 'host',
              mode: LiteTctMode.online,
              admitted: [
                LiteTctAdmission(
                  'host',
                  const {},
                  profileAccount: 'profile-host',
                ),
                LiteTctAdmission(
                  'guest',
                  const {},
                  profileAccount: 'profile-guest',
                ),
              ],
              now: time,
            ),
            const {
              'host': (
                name: 'Mastro',
                hero: LiteHero.duplicatore,
                weapon: LiteWeapon.spadaScudo,
              ),
              'guest': (
                name: 'Ospite',
                hero: LiteHero.evasore,
                weapon: LiteWeapon.arco,
              ),
            },
            seed: 126,
          )
          ..position = center
          ..hp = 20;
    battle.obstacles.clear();
    final rival = battle.coopFighters.single
      ..position = const Point(11, 10)
      ..hp = 50;
    battle.supply.restore({
      'evolutions': {'spirale': 3},
      'spiral': [5.98, 0],
    });
    battle.advanceTct(
      time.add(const Duration(milliseconds: 140)),
      seconds: .14,
    );
    check(battle.hp == 45, 'Iride can heal the owner in TCT');
    check(rival.hp < 50, 'A TCT opponent in the spiral is damaged');
    check(
      battle.irideHealsRemaining(rival) == 3,
      'A TCT opponent cannot be healed',
    );
    check(
      checkpoint(battle).irideHealsRemaining() == 2,
      'TCT budget survives its checkpoint',
    );
  });
}
