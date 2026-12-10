import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _hostAt = Point<double>(9, 11);
const _bossAt = Point<double>(10.8, 11);

LiteEnemy _generatedFayrek() {
  final campaign = LiteRun(
    seed: 5,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.medio,
    biome: LiteBiome.campo,
    explorationRoutes: true,
    suspendedRoutes: true,
  )..enemies.clear();
  campaign.step(.02);
  return campaign.enemies.singleWhere(
    (enemy) => enemy.kind == LiteEnemyKind.fayrek,
  );
}

LiteRun _arena(
  int cycle, {
  bool coop = false,
  int floor = 0,
  bool freshBoss = false,
}) {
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
    (freshBoss
          ? _generatedFayrek()
          : LiteEnemy(880, LiteEnemyKind.fayrek, _bossAt, 118))
      ..position = _bossAt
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

Map<String, dynamic> _fayrekFrame(LiteRun run, {bool effects = false}) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
        as Map<String, dynamic>;

Map<String, dynamic> _fayrekEntry(Map<String, dynamic> frame) =>
    (frame['enemies'] as List).single as Map<String, dynamic>;

void _finishWindup(LiteRun run) {
  final boss = run.enemies.single;
  for (var tick = 0; tick < 240 && boss.attacking; tick++) {
    run.step(1 / 120);
  }
  expect(boss.attacking, isFalse);
  expect(boss.strikePose, isPositive);
}

void main() {
  const releasedAttacks = [(0, 'trunk'), (1, 'bite'), (3, 'sweep')];
  for (final (cycle, attack) in releasedAttacks) {
    for (final facing in LiteActorFacing.values) {
      test('Fayrek conserva $attack verso ${facing.name} dopo il rilascio', () {
        final run = _arena(cycle, freshBoss: true)
          ..position = _bossAt + facing.direction * 1.8;
        final boss = run.enemies.single;
        _advance(run, .02);
        expect(boss.attacking, isTrue);
        expect(boss.poseFacing, facing);
        expect(
          _fayrekEntry(_fayrekFrame(run)),
          isNot(contains('fayrekReleasedAttack')),
        );

        // A pre-existing windup without af still has its committed target.
        final oldWindup = _fayrekFrame(run);
        _fayrekEntry(oldWindup).remove('af');
        final resumed = LiteRun.fromJson(oldWindup);
        for (final world in [run, resumed]) {
          world.position = _bossAt - facing.direction * 2.4;
          _finishWindup(world);
          final fighter = world.enemies.single;
          expect(fighter.poseFacing, facing);
          expect(fighter.attackTarget, isNull);
          expect(fighter.combatCycle, cycle + 1);

          for (final effects in [false, true]) {
            final frame = _fayrekFrame(world, effects: effects);
            final wire = _fayrekEntry(frame);
            expect(wire['fayrekReleasedAttack'], attack);
            expect(wire['af'], facing.index);
            final restored = LiteRun.fromJson(frame, fromCoopFrame: effects);
            expect(restored.enemies.single.poseFacing, facing);
            expect(restored.enemies.single.strikePose, fighter.strikePose);
            expect(
              _fayrekEntry(_fayrekFrame(restored))['fayrekReleasedAttack'],
              attack,
            );
          }

          _advance(world, .43);
          expect(fighter.strikePose, 0);
          expect(
            _fayrekEntry(_fayrekFrame(world)),
            isNot(contains('fayrekReleasedAttack')),
          );
        }
      });
    }
  }

  test('Fayrek ignora release assenti o estranee durante guardia e clash', () {
    final attackingRun = _arena(0, freshBoss: true);
    _advance(attackingRun, .02);
    _finishWindup(attackingRun);
    final frame = _fayrekFrame(attackingRun);
    final entry = _fayrekEntry(frame);
    expect(entry['fayrekReleasedAttack'], 'trunk');

    for (final invalid in [null, 'unknown', 0]) {
      entry['fayrekReleasedAttack'] = invalid;
      final restored = LiteRun.fromJson(frame);
      expect(restored.enemies.single.strikePose, isPositive);
      expect(
        _fayrekEntry(_fayrekFrame(restored)),
        isNot(contains('fayrekReleasedAttack')),
      );
    }
    entry
      ..['fayrekReleasedAttack'] = 'trunk'
      ..['clashRemaining'] = .18;
    final clash = LiteRun.fromJson(frame);
    expect(clash.enemies.single.clashRemaining, isPositive);
    expect(
      _fayrekEntry(_fayrekFrame(clash)),
      isNot(contains('fayrekReleasedAttack')),
    );
    _advance(clash, .24);
    expect(
      _fayrekEntry(_fayrekFrame(clash)),
      isNot(contains('fayrekReleasedAttack')),
    );

    final guarding = _arena(2, freshBoss: true);
    _advance(guarding, .02);
    final guarded = _fayrekFrame(guarding);
    _fayrekEntry(guarded)['fayrekReleasedAttack'] = 'bite';
    final restoredGuard = LiteRun.fromJson(guarded);
    expect(restoredGuard.enemies.single.fayrekGuarding, isTrue);
    _finishWindup(restoredGuard);
    expect(
      _fayrekEntry(_fayrekFrame(restoredGuard)),
      isNot(contains('fayrekReleasedAttack')),
    );
  });

  test('Nuovo Fayrek: Vita, peso del tronco e recupero dopo il colpo', () {
    final old = _arena(0);
    final current = _arena(0, freshBoss: true);
    final boss = current.enemies.single;
    expect(boss.maxHp, greaterThan(118 * 1.35));
    final initial = current.hp;
    _advance(current, .02);
    expect(boss.thirdGroundImpacts().single.radius, 2.05);
    _advance(current, .78);
    expect(current.hp, initial);

    final saved = _checkpoint(current);
    final replica = LiteRun.fromJson(
      current.toJson(includeEffects: true),
      fromCoopFrame: true,
    );
    expect(
      replica.enemies.single.thirdGroundImpacts(),
      boss.thirdGroundImpacts(),
    );
    expect(saved.enemies.single.maxHp, boss.maxHp);
    _advance(saved, .12);
    _advance(current, .12);
    expect(saved.hp, current.hp);
    expect(initial - current.hp, closeTo(boss.attackDamage * 1.45 + 2, 1e-8));
    expect(boss.cooldown, closeTo(1.15, .02));
    _advance(old, .92);
    expect(old.hp, 79);
    expect(old.enemies.single.cooldown, closeTo(1.75, .02));
  });

  test('Nuovo Fayrek lascia libero chi esce dal segno del tronco', () {
    final run = _arena(4, freshBoss: true);
    _advance(run, .02);
    final boss = run.enemies.single;
    final hit = boss.thirdGroundImpacts().single;
    run.position = hit.center + Point(0, hit.radius + .9);
    final health = run.hp;
    _advance(run, .92);
    expect(boss.combatCycle, 5);
    expect(run.hp, health);
  });

  test('Nuovo Fayrek aggira il riparo senza colpire prima del segnale', () {
    final run = _arena(3, freshBoss: true)
      ..position = const Point(8, 11)
      ..obstacles.add(LiteObstacle(9.50, 10.20, .12, 1.60, fixedMap: true));
    final boss = run.enemies.single;
    final health = run.hp;
    for (var tick = 0; tick < 360 && !boss.attacking; tick++) {
      run.step(1 / 120);
    }
    expect((boss.position.y - _bossAt.y).abs(), greaterThan(.8));
    expect(boss.attacking, isTrue);
    expect(run.hp, health);
  });

  test(
    'La spazzata ha tre aree ma colpisce e scaraventa ogni vittima una volta',
    () {
      final run = _arena(3, coop: true, freshBoss: true);
      final boss = run.enemies.single;
      final guest = run.coopFighters.single;
      final guestStart = guest.position;
      final hostLife = run.hp;
      final guestLife = guest.hp;
      _advance(run, .02);
      final impacts = boss.thirdGroundImpacts();
      expect(impacts, hasLength(3));
      final hostStart = (impacts[0].center + impacts[1].center) * .5;
      run.position = hostStart;
      expect(
        impacts
            .where((hit) => run.position.distanceTo(hit.center) < hit.radius)
            .length,
        greaterThan(1),
      );
      expect(_checkpoint(run).enemies.single.thirdGroundImpacts(), impacts);
      _advance(run, .55);
      expect(run.hp, hostLife);
      expect(guest.hp, guestLife);
      _advance(run, .40);
      final damage = boss.attackDamage * 1.13 + 2;
      expect(hostLife - run.hp, closeTo(damage, 1e-8));
      expect(guestLife - guest.hp, closeTo(damage, 1e-8));
      expect(run.position.distanceTo(hostStart), closeTo(3.6, 1e-8));
      expect(guest.position.distanceTo(guestStart), closeTo(3.6, 1e-8));
    },
  );

  test(
    'Lo schianto scaglia contro il riparo e l’impatto viene contato una volta',
    () {
      final run = _arena(0, freshBoss: true)
        ..obstacles.add(LiteObstacle(7.50, 9.5, .16, 3, fixedMap: true));
      final boss = run.enemies.single;
      final health = run.hp;
      _advance(run, .91);
      final landed = boss.attackDamage * 1.45 + 2;
      expect(health - run.hp, closeTo(landed, 1e-8));
      expect(run.position.x, lessThan(_hostAt.x));
      expect(run.toJson()['fayrekFlights'], hasLength(1));

      final frame = LiteRun.fromJson(
        run.toJson(includeEffects: true),
        fromCoopFrame: true,
      );
      final restored = _checkpoint(run);
      expect(frame.position, run.position);
      _advance(run, .50);
      _advance(restored, .50);
      expect(run.position.x, inInclusiveRange(8.04, 8.25));
      expect(run.hp, closeTo(health - landed - 7, 1e-8));
      expect(restored.hp, run.hp);
      expect(restored.position, run.position);
      expect(restored.toJson().containsKey('fayrekFlights'), isFalse);
      _advance(restored, .50);
      expect(restored.hp, run.hp);
    },
  );

  test(
    'Vita persa innesca lo scatto laterale di Fayrek, poi entra in recupero',
    () {
      final run = _arena(4, freshBoss: true);
      final boss = run.enemies.single..cooldown = 5;
      final health = boss.hp;
      expect(run.attack(boss.position), isTrue);
      for (var tick = 0; tick < 120 && !boss.tacticallyDashing; tick++) {
        run.step(1 / 120);
      }
      expect(boss.hp, lessThan(health));
      expect(boss.position, _bossAt);
      expect(boss.tacticallyDashing, isTrue);
      final resumed = _checkpoint(run);
      expect(resumed.enemies.single.tacticallyDashing, isTrue);
      _advance(run, .23);
      _advance(resumed, .23);
      expect(boss.position.x, closeTo(_bossAt.x, .15));
      expect((boss.position.y - _bossAt.y).abs(), closeTo(2.65, .15));
      expect(
        resumed.enemies.single.position.distanceTo(boss.position),
        lessThan(.04),
      );
      expect(boss.tacticallyDashing, isFalse);
      _advance(run, .54);
      expect(run.attack(boss.position), isTrue);
      final afterFirst = boss.hp;
      _advance(run, .75);
      expect(boss.hp, lessThan(afterFirst));
      expect(boss.tacticallyDashing, isFalse);
    },
  );

  test('Boss Rush conserva la forma di Fayrek affrontata in campagna', () {
    for (final fresh in [false, true]) {
      final original = _arena(0, freshBoss: fresh);
      final recorded = original.enemies.single
        ..hp = 1
        ..cooldown = 10;
      expect(original.attack(recorded.position), isTrue);
      _advance(original, .65);
      expect(recorded.hp, 0);
      final gate =
          LiteRun(
              seed: 13,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.arco,
              difficulty: LiteDifficulty.medio,
              explorationRoutes: true,
            )
            ..stage = 13
            ..stageClear = true
            ..enemies.clear()
            ..fauna.clear()
            ..obstacles.clear();
      final rush = LiteRun.fromJson(
        gate.toJson()..['bossDefeats'] = original.toJson()['bossDefeats'],
      );
      rush.position = rush.bossRushGate;
      expect(rush.enterBossRush(), isTrue);
      final replayed = rush.enemies.single
        ..position = _bossAt
        ..cooldown = 0;
      expect(replayed.maxHp, recorded.maxHp);
      rush
        ..position = _hostAt
        ..shield = 0;
      _advance(rush, .02);
      expect(replayed.thirdGroundImpacts().single.radius, fresh ? 2.05 : 1.75);
      final initial = rush.hp;
      final resumed = _checkpoint(rush);
      _advance(resumed, .9);
      if (fresh) {
        expect(
          initial - resumed.hp,
          closeTo(recorded.attackDamage * 1.45 + 2, 1e-8),
        );
      } else {
        expect(initial - resumed.hp, isPositive);
      }
    }
  });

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
      loaded.setCoopControls(
        'ospite',
        const Point(0, 0),
        _bossAt,
        attack: false,
      );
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
    final world = _arena(1, coop: true, freshBoss: true);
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
    expect(
      guestHp - guest.run!.coopFighters.single.hp,
      closeTo(world.enemies.single.attackDamage * 1.60 + 2, 1e-8),
    );
    expect(guest.run!.coopFighters.single.hp, world.coopFighters.single.hp);
  });
}
