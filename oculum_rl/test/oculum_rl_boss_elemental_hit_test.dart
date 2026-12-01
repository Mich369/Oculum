import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _start = Point<double>(19.4, 11);
const _out = Point<double>(26, 17);
const _frostFlight = Point<double>(23, 11);
const _bossAt = Point<double>(15, 11);
const _guest = 'ospite';

enum _Attack {
  raggio(LiteEnemyKind.guardianoSolare, LiteCondition.ustione),
  impatto(LiteEnemyKind.thalvyr, LiteCondition.rallentamentoGelido),
  dardi(LiteEnemyKind.thalvyr, LiteCondition.rallentamentoGelido);

  const _Attack(this.kind, this.effect);
  final LiteEnemyKind kind;
  final LiteCondition effect;
}

enum _Defense { none, shield, partial, protected }

LiteRun _scene(_Attack attack, {required bool guest, int? cycle}) {
  final world =
      LiteRun(
          seed: 13,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: LiteDifficulty.moltoFacile,
          playerCount: guest ? 2 : 1,
        )
        ..enemies.clear()
        ..obstacles.clear()
        ..fauna.clear();
  if (guest) {
    expect(
      world.addCoopFighter(_guest, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    world.coopFighters.single.position = _start;
  }
  world.position = guest ? _out : _start;
  world.enemies.add(
    LiteEnemy(908, attack.kind, _bossAt, 240)
      ..cooldown = 0
      ..combatCycle = cycle ?? (attack == _Attack.raggio ? 1 : 0),
  );
  return world;
}

Map<String, dynamic> _wire(LiteRun world) =>
    jsonDecode(jsonEncode(world.toJson(includeEffects: true)))
        as Map<String, dynamic>;

void _tick(LiteRun world, double seconds) {
  for (var step = 0; step < (seconds / .005).round(); step++) {
    if (world.coopFighters.isNotEmpty) {
      expect(
        world.setCoopControls(
          _guest,
          const Point(0, 0),
          _bossAt,
          attack: false,
        ),
        isTrue,
      );
    }
    world.step(.005);
  }
}

void _telegraph(LiteRun world, _Attack attack) {
  final boss = world.enemies.single;
  for (var step = 0; step < 40 && !boss.attacking; step++) {
    _tick(world, .005);
  }
  expect(boss.attacking, isTrue);
  expect(boss.attackTarget, isNotNull);
  if (attack == _Attack.raggio) {
    expect(boss.solarRayBurns, isTrue);
  } else {
    expect(boss.thirdGroundConditions, contains(attack.effect));
    expect(boss.thirdGroundImpacts(), hasLength(1));
  }
}

void _release(LiteRun world) {
  final boss = world.enemies.single;
  for (var step = 0; step < 300 && boss.attacking; step++) {
    _tick(world, .005);
  }
  expect(boss.attacking, isFalse);
  boss.cooldown = 30;
}

void main() {
  for (final attack in _Attack.values) {
    for (final guest in [false, true]) {
      for (final defense in _Defense.values) {
        test(
          '${attack.name} reaches only real Life ($defense, guest: $guest)',
          () {
            var world = _scene(attack, guest: guest);
            var fighter = world.coopFighters.firstOrNull;
            final startShield = switch (defense) {
              _Defense.shield => 200.0,
              _Defense.partial => 2.0,
              _ => 0.0,
            };
            if (fighter == null) {
              world.shield = startShield;
            } else {
              fighter.shield = startShield;
            }
            if (defense == _Defense.protected) {
              final json = _wire(world);
              if (guest) {
                (json['fighters'] as List).single['protection'] = 5;
              } else {
                json['invulnerability'] = 5;
              }
              world = LiteRun.fromJson(json);
              fighter = world.coopFighters.firstOrNull;
              expect(fighter?.protected ?? world.invulnerable, isTrue);
            }
            final lifeBefore = fighter?.hp ?? world.hp;
            _telegraph(world, attack);
            if (attack == _Attack.dardi) {
              if (fighter == null) {
                world.position = _frostFlight;
              } else {
                fighter.position = _frostFlight;
              }
            }
            _release(world);
            if (attack != _Attack.impatto) {
              final shots = (_wire(world)['projectiles'] as List)
                  .cast<Map<String, dynamic>>();
              switch (attack) {
                case _Attack.raggio:
                  expect(shots, hasLength(1));
                  expect(
                    shots.single['kind'],
                    LiteProjectileKind.solarRay.name,
                  );
                  expect(shots.single['ignites'], isTrue);
                case _Attack.dardi:
                  expect(shots, hasLength(3));
                  expect(
                    shots.every(
                      (shot) =>
                          shot['kind'] == LiteProjectileKind.frostBolt.name &&
                          shot['carriesChill'] == true,
                    ),
                    isTrue,
                  );
                case _Attack.impatto:
                  fail('Unreachable non-projectile attack');
              }
              expect(
                (fighter?.conditions ?? world.conditions).grade(attack.effect),
                0,
              );
              world = LiteRun.fromJson(_wire(world));
              fighter = world.coopFighters.firstOrNull;
              _tick(world, .75);
            }
            final hp = fighter?.hp ?? world.hp;
            final shield = fighter?.shield ?? world.shield;
            final conditions = fighter?.conditions ?? world.conditions;
            if (defense == _Defense.none || defense == _Defense.partial) {
              expect(hp, lessThan(lifeBefore));
              expect(shield, 0);
              expect(conditions.grade(attack.effect), 1);
            } else {
              expect(hp, lifeBefore);
              expect(conditions.grade(attack.effect), 0);
              if (defense == _Defense.shield)
                expect(shield, lessThan(startShield));
            }
            if (guest) expect(world.conditions.grade(attack.effect), 0);
            final restored = LiteRun.fromJson(_wire(world));
            final restoredTimers =
                restored.coopFighters.firstOrNull?.conditions ??
                restored.conditions;
            expect(
              restoredTimers.remaining(attack.effect),
              closeTo(conditions.remaining(attack.effect), 1e-8),
            );
          },
        );
      }
    }
  }

  for (final cycle in [0, 2]) {
    test('the other Solar Guardian patterns do not burn (cycle $cycle)', () {
      final world = _scene(_Attack.raggio, guest: false, cycle: cycle);
      world.position = const Point(17.3, 11);
      _tick(world, .07);
      expect(world.enemies.single.attacking, isTrue);
      expect(world.enemies.single.solarRayBurns, isFalse);
      _release(world);
      _tick(world, .6);
      expect(world.hp, lessThan(world.maxHp));
      expect(world.conditions.grade(LiteCondition.ustione), 0);
    });
  }
}
