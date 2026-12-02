import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _hostAt = Point<double>(9, 11);
const _bossAt = Point<double>(10.8, 11);

LiteRun _arena(int cycle, {bool coop = false, int floor = 0}) {
  final run = LiteRun(
    seed: 9,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.medio,
    biome: LiteBiome.campo,
    playerCount: coop ? 2 : 1,
  );
  if (coop) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighters.single
      ..position = const Point(9.3, 11)
      ..shield = 0;
  }
  run
    ..shield = 0
    ..position = _hostAt
    ..stage = floor
    ..stageClear = true
    ..enemies.clear()
    ..fauna.clear()
    ..obstacles.clear();
  if (coop) {
    run.setCoopControls('ospite', const Point(0, 0), _bossAt, attack: false);
  }
  run.enemies.add(
    LiteEnemy(880, LiteEnemyKind.fayrek, _bossAt, 118)
      ..combatCycle = cycle
      ..cooldown = 0,
  );
  return run;
}

void _advance(LiteRun run, double seconds) {
  for (var i = 0; i < (seconds * 120).round(); i++) {
    run.step(1 / 120);
  }
}

LiteRun _checkpoint(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson())) as Map<String, dynamic>,
);

Future<void> _until(bool Function() observed) async {
  for (var i = 0; i < 80; i++) {
    if (observed()) return;
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  fail('Il frame atteso non è arrivato');
}

void main() {
  test('Morso cremisi dà +2 fisici e il tronco resta una mossa distinta', () {
    final run = _arena(1, floor: 8);
    final boss = run.enemies.single;
    final oldHp = run.hp;
    expect(boss.fayrekOculum, 2);
    _advance(run, .02);
    expect(boss.fayrekOculum, 1);
    expect(boss.thirdGroundImpacts().single.radius, 1.14);
    _advance(run, .50);
    final expected =
        (boss.attackDamage + 2) *
        (1 + LiteRun.enemyDamageBonusAt(run.stage) / 100);
    expect(oldHp - run.hp, closeTo(expected, 1e-8));
    expect(boss.combatCycle, 2);
    expect(boss.fayrekOculum, 1);
  });

  test('Il bersaglio del morso può schivare senza trasferire il colpo', () {
    final run = _arena(1, coop: true);
    final guest = run.coopFighters.single;
    _advance(run, .02);
    final mark = run.enemies.single.thirdGroundImpacts().single.center;
    expect(guest.position.distanceTo(mark), lessThan(1.14));
    final guestHp = guest.hp;
    final hostHp = run.hp;
    guest.position += const Point(0, 3);
    run.position = mark;

    _advance(run, .50);
    expect(guest.hp, guestHp);
    expect(run.hp, hostHp);
    expect(run.enemies.single.combatCycle, 2);
  });

  test(
    'Il checkpoint mantiene il bersaglio e il costo del morso annunciato',
    () {
      final run = _arena(1, coop: true);
      _advance(run, .02);
      final loaded = _checkpoint(run);
      loaded.setCoopControls('ospite', const Point(0, 0), _bossAt, attack: false);
      final target = loaded.enemies.single.thirdGroundImpacts().single.center;
      final guest = loaded.coopFighters.single;
      final hostHp = loaded.hp;
      final guestHp = guest.hp;
      loaded.position = target;

      expect(loaded.enemies.single.fayrekOculum, 1);
      _advance(loaded, .55);
      expect(loaded.hp, hostHp);
      expect(guest.hp, lessThan(guestHp));
      expect(loaded.enemies.single.combatCycle, 2);
      expect(loaded.enemies.single.fayrekOculum, 1);
    },
  );

  test('Il checkpoint precedente senza bersaglio non cambia destinatario', () {
    final run = _arena(1, coop: true);
    _advance(run, .02);
    final frame = run.toJson();
    final savedBoss = (frame['enemies'] as List).single as Map;
    savedBoss.remove('fayrekBiteRecipient');
    final loaded = LiteRun.fromJson(frame);
    final hostHp = loaded.hp;
    final guest = loaded.coopFighters.single;
    final guestHp = guest.hp;

    _advance(loaded, .50);
    expect(loaded.hp, hostHp);
    expect(guest.hp, guestHp);
    expect(loaded.enemies.single.combatCycle, 2);
  });

  test('La tecnica interrotta conserva il costo al checkpoint', () {
    for (final (cycle, remaining) in [(1, 1), (2, 0)]) {
      final run = _arena(cycle);
      final hp = run.hp;
      final boss = run.enemies.single;
      _advance(run, .02);
      expect(boss.fayrekOculum, remaining);
      boss.stunned = .30;
      _advance(run, .04);
      expect(boss.windup, 0);
      expect(boss.fayrekOculum, remaining);

      final loaded = _checkpoint(run);
      final restored = loaded.enemies.single;
      expect(restored.fayrekOculum, remaining);
      _advance(loaded, .55);
      expect(restored.combatCycle, cycle + 1);
      expect(restored.fayrekOculum, remaining);
      expect(restored.attacking, isFalse);
      expect(loaded.hp, hp);
    }
  });

  test('Guardia ferina dà +2 Difesa per un solo intervallo di azione', () {
    final run = _arena(2);
    final boss = run.enemies.single;
    expect(boss.fayrekOculum, 1);
    _advance(run, .02);
    expect(boss.fayrekOculum, 0);
    expect(boss.fayrekGuarding, isTrue);
    expect(boss.thirdGroundImpacts(), isEmpty);
    _advance(run, 1.10);
    final guarded = _checkpoint(run);
    final guardedBoss = guarded.enemies.single;
    expect(guardedBoss.fayrekGuarding, isTrue);
    expect(guardedBoss.fayrekOculum, 0);
    final plain = _checkpoint(guarded);
    final plainBoss = plain.enemies.single
      ..windup = 0
      ..combatCycle = 3
      ..cooldown = 5;

    expect(plain.attack(_bossAt), isTrue);
    expect(guarded.attack(_bossAt), isTrue);
    _advance(plain, .55);
    _advance(guarded, .55);
    expect(plainBoss.hp, lessThan(plainBoss.maxHp));
    expect(guardedBoss.hp - plainBoss.hp, closeTo(2, 1e-8));
    expect(guardedBoss.fayrekGuarding, isTrue);
    final hp = guarded.hp;
    _advance(guarded, .16);
    expect(guardedBoss.fayrekGuarding, isFalse);
    expect(guardedBoss.fayrekOculum, 0);
    expect(guarded.hp, hp);
  });

  test('Host e ospite vedono il morso colpire il solo ospite scelto', () async {
    final world = _arena(1, coop: true);
    // Let the first playState confirm both clients before the windup.
    world.enemies.single.cooldown = .60;
    late OculumLiteCoop host;
    late OculumLiteCoop guest;
    host = OculumLiteCoop(
      runId: 'fayrek',
      localAccount: 'master',
      authority: world,
      send: (packet) async {
        guest.receive(
          packet,
          account: 'master',
          sessionId: 'master-1',
          verifiedMaster: true,
        );
        return true;
      },
    );
    guest = OculumLiteCoop(
      runId: 'fayrek',
      localAccount: 'ospite',
      localSessionId: 'ospite-1',
      send: (packet) async {
        host.receive(
          packet,
          account: 'ospite',
          sessionId: 'ospite-1',
          verifiedMaster: false,
        );
        return true;
      },
    );
    addTearDown(host.dispose);
    addTearDown(guest.dispose);
    final hostHp = world.hp;
    final guestHp = world.coopFighters.single.hp;
    host.start();
    guest.start();
    await _until(
      () =>
          guest.run?.enemies.single.windup != null &&
          guest.run!.enemies.single.windup > 0,
    );
    expect(guest.run!.enemies.single.fayrekOculum, 1);
    await _until(() => guest.run?.enemies.single.combatCycle == 2);
    expect(guest.run!.hp, hostHp);
    expect(guest.run!.coopFighters.single.hp, lessThan(guestHp));
    expect(guest.run!.coopFighters.single.hp, world.coopFighters.single.hp);
  });
}
