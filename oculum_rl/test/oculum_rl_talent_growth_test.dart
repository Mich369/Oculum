import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const origin = Point<double>(12, 11);
const facing = Point<double>(14, 11);

LiteRun _practice(LiteHero hero, {int players = 1}) =>
    LiteRun(
        seed: 241,
        hero: hero,
        weapon: LiteWeapon.guanti,
        playerCount: players,
      )
      ..position = origin
      ..obstacles.clear()
      ..enemies.clear()
      ..fauna.clear();

void main() {
  test('solar glare grows at levels 3 and 6 and preserves the base effect', () {
    final hp = <double>[];
    final stun = <double>[];
    for (final level in [1, 3, 6]) {
      final run = _practice(LiteHero.guardiaSolare)..level = level;
      final target = LiteEnemy(56, LiteEnemyKind.costrutto, facing, 900);
      run.enemies.add(target);
      expect(run.special(facing), isTrue);
      hp.add(target.hp);
      stun.add(target.stunned);
    }
    expect(hp[0], greaterThan(hp[1]));
    expect(hp[1], greaterThan(hp[2]));
    expect(stun, [closeTo(.65, 1e-6), closeTo(.73, 1e-6), closeTo(.81, 1e-6)]);
  });

  test('guest mantle uses the level of its caster instead of the host', () {
    final run = _practice(LiteHero.evasore, players: 2);
    expect(
      run.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.aberrazioneSolare,
        LiteWeapon.guanti,
      ),
      isTrue,
    );
    final guest = run.coopFighter('guest')!
      ..position = origin
      ..experience = 675;
    expect(guest.level, 6);
    expect(run.level, 1);
    final priorShield = guest.shield;
    expect(
      run.setCoopControls(
        'guest',
        Point<double>(0, 0),
        facing,
        attack: false,
        dodge: true,
      ),
      isTrue,
    );
    expect(guest.shield - priorShield, closeTo(18, 1e-6));
    expect(guest.night.solarMantle, closeTo(3.25, 1e-6));
  });
}
