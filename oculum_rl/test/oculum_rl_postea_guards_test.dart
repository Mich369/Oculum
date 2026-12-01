import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _minor = LiteEnemyKind.guardiaMinorePostea;
const _elite = LiteEnemyKind.guardiaElitePostea;
const _dt = 1 / 120;

void main() {
  test('a true Mega Pollo defeat opens access to the three guards', () {
    final run =
        LiteRun(
            seed: 72241,
            biome: LiteBiome.postea,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            explorationRoutes: true,
            suspendedRoutes: true,
          )
          ..enemies.clear()
          ..projectiles.clear()
          ..position = const Point(108.8, 27);
    final mega =
        LiteEnemy(
            608,
            LiteEnemyKind.megaPolloBionico,
            const Point(111.8, 27),
            380,
          )
          ..hp = 6
          ..cooldown = 100;
    run.enemies.add(mega);
    run.stageClear = true;
    expect(run.posteaOrganizationEntrance, isNull);
    expect(run.attack(mega.position), isTrue);
    for (var tick = 0; tick < 160 && mega.hp > 0; tick++) {
      run.advanceFrame(_dt);
    }
    expect(mega.hp, 0);
    expect(run.achievements, contains(LiteMegaPolloCombat.defeatKey));
    expect(run.stageClear, isTrue);
    final restored = _reload(run);
    restored.position = restored.posteaOrganizationEntrance!;
    expect(restored.interactPosteaOrganization(), isTrue);
    expect(restored.enemies.where(restored.isPosteaGuard), hasLength(3));
  });

  test(
    'minor guards flank and take turns firing, with six separated shots',
    () {
      var run = _facility();
      final guards = _guards(run, _minor);
      final left = guards.first
        ..position = const Point(157.8, 15.8)
        ..cooldown = 0;
      final right = guards.last
        ..position = const Point(163.9, 15.5)
        ..cooldown = 0;
      final firstRightPosition = right.position;
      run.position = const Point(162.6, 18.5);
      final firedAt = <int>[];
      int? firstShot;
      for (var tick = 0; tick < 160; tick++) {
        run.advanceFrame(_dt);
        expect(
          _guards(
            run,
            _minor,
          ).where((guard) => run.posteaGuardWarning(guard) != null).length,
          lessThanOrEqualTo(1),
        );
        for (final shot in run.projectiles) {
          if (shot.fromEnemy && shot.sourceCloneId == left.id) {
            expect(shot.kind, LiteProjectileKind.rifleBullet);
            firedAt.add(tick);
            firstShot ??= tick;
          }
        }
        run.projectiles.clear();
        if (firedAt.length == 2) {
          expect(
            right.position.distanceTo(firstRightPosition),
            greaterThan(.8),
          );
          run = _reload(run);
          break;
        }
      }
      expect(firedAt, hasLength(2));
      for (var tick = firedAt.last + 1; tick < firstShot! + 87; tick++) {
        for (final shot in _stepShots(run, left.id)) {
          expect(shot.fromEnemy, isTrue);
          firedAt.add(tick);
        }
      }
      expect(firedAt, hasLength(6));
      for (var shot = 1; shot < firedAt.length; shot++) {
        expect(firedAt[shot] - firedAt[shot - 1], inInclusiveRange(9, 12));
      }
      expect(
        _guards(run, _minor).map((enemy) => enemy.id).toSet(),
        hasLength(2),
      );
    },
  );

  test('the elite tells and fires a five-shot fan on one tick', () {
    final run = _facility()..position = const Point(165.8, 38.2);
    final elite = _guards(run, _elite).single
      ..position = const Point(170, 38.2)
      ..cooldown = 0;
    String? cue;
    var cueTicks = 0;
    final groups = <List<LiteProjectile>>[];
    for (var tick = 0; tick < 165; tick++) {
      final warning = run.posteaGuardWarning(elite);
      if (warning != null) {
        cue = warning.label;
        cueTicks++;
      }
      final shots = _stepShots(run, elite.id);
      if (shots.isNotEmpty) groups.add(shots);
    }
    expect(cue, 'Ventaglio');
    expect(cueTicks, greaterThan(70));
    expect(groups, hasLength(1));
    expect(groups.single, hasLength(5));
    final angles = groups.single.map((shot) {
      return atan2(shot.direction.y, -shot.direction.x);
    }).toList()..sort();
    expect(angles.first, closeTo(-.33, .001));
    expect(angles[2], closeTo(0, .001));
    expect(angles.last, closeTo(.33, .001));
  });

  test('kick damages and stuns only the guest hit for 1.3 seconds', () {
    var run = _facility(coop: true);
    final host = run.position;
    var guest = run.coopFighters.single;
    final hpBefore = guest.hp;
    guest.position = const Point(168.4, 38.2);
    final elite = _guards(run, _elite).single
      ..position = const Point(170, 38.2)
      ..cooldown = 0;
    var tellSeen = false;
    for (var tick = 0; tick < 70 && guest.night.stun <= 0; tick++) {
      run.setCoopControls(
        'guest',
        const Point(0, 0),
        guest.position,
        attack: false,
      );
      run.advanceFrame(_dt);
      tellSeen |= run.posteaGuardWarning(elite)?.label == 'Calcio del fucile';
    }
    expect(tellSeen, isTrue);
    expect(guest.hp, lessThan(hpBefore));
    expect(guest.night.stun, closeTo(1.3, _dt));
    expect(run.night.stun, 0);
    final contact = guest.position;
    run = _reload(run);
    guest = run.coopFighters.single;
    expect(guest.night.stun, closeTo(1.3, _dt));
    for (var tick = 0; tick < 144; tick++) {
      run.setCoopControls(
        'guest',
        const Point(-1, 0),
        guest.position,
        attack: false,
      );
      run.advanceFrame(_dt);
    }
    expect(guest.position, contact);
    expect(guest.night.stun, closeTo(.1, _dt));
    for (var tick = 0; tick < 16; tick++) {
      run.setCoopControls(
        'guest',
        const Point(-1, 0),
        guest.position,
        attack: false,
      );
      run.advanceFrame(_dt);
    }
    expect(guest.night.stun, 0);
    expect(guest.position.x, lessThan(contact.x));
    expect(run.position, host);
    expect(_guards(run, _elite).single.cooldown, greaterThan(1.5));
  });

  test('real guard deaths unlock only the corresponding terminal', () {
    var run = _facility();
    const archive = LitePosteaOrganizationAction.archive;
    const pressure = LitePosteaOrganizationAction.pressure;
    final wallet = run.obser;
    final minor = _guards(run, _minor);
    run.position = _console(run, archive).position;
    expect(run.interactPosteaOrganization(), isFalse);
    _kill(run, minor.first);
    expect(_console(run, archive).guarded, isTrue);
    expect(run.interactPosteaOrganization(), isFalse);
    _kill(run, minor.last);
    expect(_console(run, archive).guarded, isFalse);
    expect(_console(run, pressure).guarded, isTrue);
    expect(run.interactPosteaOrganization(), isTrue);
    expect(run.posteaOrganizationBossSite, isNull);
    run = _reload(run);
    expect(_guards(run, _minor), isEmpty);
    run.position = _console(run, pressure).position;
    expect(run.interactPosteaOrganization(), isFalse);
    _kill(run, _guards(run, _elite).single);
    expect(run.interactPosteaOrganization(), isTrue);
    expect(run.posteaOrganizationBossSite, const Point(192, 25.75));
    expect(run.obser, wallet);
    final resumed = _reload(run);
    expect(_guards(resumed, _elite), isEmpty);
    expect(resumed.posteaOrganizationGateOpen, isTrue);
  });

  test('a legacy geometry checkpoint adds only the unfinished guards', () {
    final run = _facility();
    final old = run.toJson(includeEffects: true);
    old['posteaOrganization'] = [run.inputArena, 1];
    old['enemies'] = <Object>[];
    final first = LiteRun.fromJson(old);
    expect(_guards(first, _minor), isEmpty);
    final id = _guards(first, _elite).single.id;
    expect(id, greaterThanOrEqualTo(old['nextId'] as int));
    expect(first.toJson()['nextId'], greaterThan(id));
    expect(_reload(first).enemies.map((enemy) => enemy.id), [id]);
    expect(first.posteaOrganizationTerminals.first.active, isTrue);
  });
}

LiteRun _facility({bool coop = false}) {
  final run =
      LiteRun(
          seed: 72241,
          biome: LiteBiome.postea,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          explorationRoutes: true,
          suspendedRoutes: true,
          playerCount: coop ? 2 : 1,
        )
        ..stageClear = true
        ..enemies.clear()
        ..projectiles.clear();
  run.achievements.add(LiteMegaPolloCombat.defeatKey);
  if (coop) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighters.single.position = run.posteaOrganizationEntrance!;
    expect(run.interactPosteaOrganization(run.coopFighters.single), isTrue);
  } else {
    run.position = run.posteaOrganizationEntrance!;
    expect(run.interactPosteaOrganization(), isTrue);
  }
  return run;
}

List<LiteEnemy> _guards(LiteRun run, LiteEnemyKind kind) =>
    run.enemies.where((enemy) => enemy.kind == kind && enemy.hp > 0).toList();

List<LiteProjectile> _stepShots(LiteRun run, int id) {
  run.advanceFrame(_dt);
  final shots = run.projectiles
      .where(
        (projectile) => projectile.fromEnemy && projectile.sourceCloneId == id,
      )
      .toList();
  run.projectiles.clear();
  return shots;
}

LitePosteaTerminal _console(LiteRun run, LitePosteaOrganizationAction action) =>
    run.posteaOrganizationTerminals.singleWhere(
      (term) => term.action == action,
    );

LiteRun _reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void _kill(LiteRun run, LiteEnemy enemy) {
  run.projectiles.add(
    LiteProjectile(
      position: enemy.position - const Point(.7, 0),
      direction: const Point(1, 0),
      speed: 25,
      remaining: 1.5,
      damage: 10000,
    ),
  );
  for (var tick = 0; tick < 6 && enemy.hp > 0; tick++) {
    run.advanceFrame(_dt);
  }
  expect(enemy.hp, lessThanOrEqualTo(0));
  expect(run.isPosteaGuard(enemy), isFalse);
}
