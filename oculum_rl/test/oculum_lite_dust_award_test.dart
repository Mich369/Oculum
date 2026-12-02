import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _aim = Point<double>(10, 11);

LiteRun _run({int players = 1}) => LiteRun(
  seed: 2,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  playerCount: players,
);

LiteEnemy _enemy(LiteEnemyKind kind, int id) =>
    LiteEnemy(id, kind, _aim, 2)..cooldown = 100;

LiteRun _withEnemies(LiteRun run, List<LiteEnemy> enemies) => LiteRun.fromJson(
  (run
        ..obstacles.clear()
        ..enemies.clear()
        ..enemies.addAll(enemies))
      .toJson()
    ..['eliteReleased'] = true,
);

void _strike(LiteRun run) {
  final target = run.enemies.first.position;
  run.projectiles.add(
    LiteProjectile(
      position: target - const Point<double>(.06, 0),
      direction: const Point(1, 0),
      speed: 6,
      remaining: .2,
      damage: 200,
      ownerCanHeal: true,
    ),
  );
  run.step(.05);
}

void _connect(LiteRun run, String account) {
  expect(
    run.setCoopControls(account, const Point(0, 0), _aim, attack: false),
    isTrue,
  );
}

void main() {
  test('two elite kills in one zone only pay on terminal completion', () {
    var run = _withEnemies(_run(), [
      _enemy(LiteEnemyKind.granScostumato, 117),
      _enemy(LiteEnemyKind.granScostumato, 118),
    ]);
    _strike(run);
    expect(run.enemies, hasLength(1));
    expect(run.stageClear, isFalse);
    expect(run.ascensionDustOf(), 0);

    run = LiteRun.fromJson(run.toJson());
    _strike(run);
    expect(run.stageClear, isTrue);
    expect(run.ascensionDustOf(), 1);
    expect(run.spentOculum, 6);
    final copy = LiteRun.fromJson(run.toJson());
    copy.step(.2);
    expect(copy.ascensionDustOf(), 1);
    expect(copy.toJson()['dustZones'], hasLength(1));
  });

  test('authored side effects and wallets survive a restored zone', () {
    final world = _run(players: 4);
    for (final account in ['live', 'down', 'away']) {
      expect(
        world.addCoopFighter(
          account,
          account,
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
    }
    final run = _withEnemies(world, [_enemy(LiteEnemyKind.slime, 190)]);
    final live = run.coopFighter('live')!;
    final down = run.coopFighter('down')!;
    final away = run.coopFighter('away')!;
    run.ascensionDust = 5;
    live.ascensionDust = 6;
    down.crystals = 4;
    for (var i = 0; i < 5; i++) {
      run.step(.25);
    }
    expect(away.connected, isFalse);
    _connect(run, 'live');
    _connect(run, 'down');
    down.hp = 0;
    _strike(run);
    expect(run.stageClear, isTrue);
    expect(run.ascensionDustOf(), 6);
    expect(run.ascensionDustOf(live), 7);
    expect(run.ascensionDustOf(down), 1);
    expect(run.ascensionDustOf(away), 0);
    expect(down.crystals, 4);

    final copy = LiteRun.fromJson(run.toJson(includeEffects: true));
    _connect(copy, 'away');
    copy.step(.2);
    expect(copy.ascensionDustOf(copy.coopFighter('live')), 7);
    expect(copy.ascensionDustOf(copy.coopFighter('down')), 1);
    expect(copy.ascensionDustOf(copy.coopFighter('away')), 0);
  });

  test(
    'legacy mid-encounter elite Dust is preserved without a second host award',
    () {
      final world = _run(players: 2);
      expect(
        world.addCoopFighter(
          'guest',
          'Guest',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      final run = _withEnemies(world, [_enemy(LiteEnemyKind.slime, 190)])
        ..ascensionDust = 7
        ..crystals = 5
        ..eliteDefeated = true;
      final old = LiteRun.fromJson(run.toJson()..remove('dustZones'));
      // Keep the reservation through a newer save before the last hit.
      final copy = LiteRun.fromJson(old.toJson());
      _connect(copy, 'guest');
      _strike(copy);
      expect(copy.stageClear, isTrue);
      expect(copy.ascensionDustOf(), 7);
      expect(copy.ascensionDustOf(copy.coopFighter('guest')), 1);
      expect(copy.crystals, greaterThanOrEqualTo(5));
      expect(copy.toJson(), isNot(contains('legacyHostDustZones')));
    },
  );
}
