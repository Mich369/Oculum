import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _kind = LiteEnemyKind.scienziatoPazzo;
const _fighter = Point<double>(20, 12);
const _punch = Point<double>(18, 12);
const _ranged = Point<double>(15, 12);

LiteRun _scene({bool lab = false, int party = 1, int terminals = 3}) {
  final run =
      LiteRun(
          seed: 72241,
          biome: LiteBiome.postea,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          playerCount: party,
          explorationRoutes: lab,
          suspendedRoutes: lab,
        )
        ..position = _fighter
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
  if (!lab) return run;
  run.stageClear = true;
  run.achievements.add(LitePosteaOrganization.megaPolloDefeatKey);
  return LiteRun.fromJson(
    run.toJson()
      ..['position'] = [182.75, 27.0]
      ..['posteaOrganization'] = [run.inputArena, terminals],
  );
}

LiteEnemy _bring(LiteRun run, Point<double> at, {int pattern = 0}) {
  final scientist = LiteEnemy(709, _kind, at, 440)
    ..cooldown = 0
    ..combatCycle = pattern;
  run.enemies.add(scientist);
  return scientist;
}

void _advance(
  LiteRun run,
  double seconds, {
  Point<double> move = const Point(0, 0),
  bool walk = false,
}) {
  for (var pending = seconds; pending > 1e-10;) {
    final delta = min(pending, .005);
    run.step(delta, move: move, walk: walk);
    pending -= delta;
  }
}

LiteRun _roundTrip(LiteRun run, {bool replica = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: replica)))
      as Map<String, dynamic>,
);
void main() {
  test(
    'the Scientist closes distance 30 percent faster without changing warnings',
    () {
      final run = _scene();
      final boss = _bring(run, _ranged)..cooldown = 1;
      _advance(run, .2);
      expect(
        boss.position.distanceTo(_ranged),
        closeTo(_kind.speed * 1.30 * .2, 1e-8),
      );
      expect(LitePosteaScientistAttack.macerie.windup, .9);
    },
  );

  test('the Scientist recovers exactly a quarter twice across save and co-op frames', () {
    var run = _scene(party: 2);
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighters.single.position = const Point(25, 12);
    var boss = _bring(run, _ranged)..hp = 264;
    _advance(run, .005);
    expect(boss.scientistHealRemaining, LitePosteaScientist.healWindup);
    expect(run.bossStatus, contains('Rigenerazione'));
    _advance(run, .4);
    run = _roundTrip(run);
    boss = run.enemies.single;
    expect(boss.scientistHealRemaining, closeTo(.65, 1e-8));
    _advance(run, .649);
    expect(boss.hp, 264);
    _advance(run, .001);
    expect(boss.hp, 374);
    expect(boss.scientistHealsUsed, 1);

    run = _roundTrip(run, replica: true);
    boss = run.enemies.single
      ..hp = 150
      ..cooldown = 0;
    _advance(run, .005);
    expect(boss.scientistHealRemaining, LitePosteaScientist.healWindup);
    _advance(run, LitePosteaScientist.healWindup);
    expect(boss.hp, 260);
    expect(boss.scientistHealsUsed, 2);

    run = _roundTrip(run)..position = const Point(20, 13);
    boss = run.enemies.single
      ..hp = 120
      ..cooldown = 0;
    _advance(run, .005);
    expect(boss.scientistHealRemaining, 0);
    expect(boss.scientistHealsUsed, 2);
  });

  test('an interrupt cancels the Scientist charge without consuming it', () {
    final run = _scene();
    final boss = _bring(run, _ranged)..hp = 240;
    _advance(run, .005);
    expect(boss.scientistHealRemaining, greaterThan(0));
    boss.stunned = .12;
    _advance(run, .005);
    expect(boss.scientistHealRemaining, 0);
    expect(boss.scientistHealsUsed, 0);
    expect(boss.hp, 240);
    run.position = boss.position + const Point(2, 0);
    boss.stunned = 0;
    boss.cooldown = 0;
    _advance(run, .005);
    expect(boss.scientistCue?.attack, LitePosteaScientistAttack.pugno);
    expect(boss.scientistHealRemaining, 0);
  });

  test('the live laboratory gate spawns a unique boss and a real arrow earns the reward', () {
    final locked = _scene(lab: true, terminals: 1);
    expect(locked.posteaOrganizationBossSite, isNull);
    _advance(locked, .5, move: const Point(1, 0));
    expect(locked.enemies.where((e) => e.kind == _kind), isEmpty);

    var run = _scene(lab: true);
    final site = run.posteaOrganizationBossSite!;
    _advance(run, .005);
    expect(run.enemies.where((e) => e.kind == _kind), isEmpty);
    for (
      var tick = 0;
      run.enemies.every((e) => e.kind != _kind) && tick < 100;
      tick++
    ) {
      _advance(run, .005, move: const Point(1, 0));
    }
    final original = run.enemies.singleWhere((e) => e.kind == _kind);
    expect(original.position.distanceTo(site), lessThan(.02));
    expect(original.kind.boss, isTrue);
    run = _roundTrip(run, replica: true);
    final enemy = run.enemies.singleWhere((e) => e.kind == _kind)..hp = 6;
    expect(enemy.id, original.id);
    final crystals = run.crystals;
    expect(run.attack(enemy.position), isTrue);
    _advance(run, .62);
    expect(enemy.hp, 0);
    expect(run.crystals, crystals + 1);
    expect(run.posteaScientistDefeated, isTrue);
    expect(run.achievements, contains(LitePosteaScientist.defeatKey));
    run = _roundTrip(run);
    _advance(run, 1.2);
    expect(run.posteaScientistDefeated, isTrue);
    expect(run.enemies.where((e) => e.kind == _kind), isEmpty);
    expect(run.crystals, crystals + 1);
  });

  test('the punch moves a hit fighter exactly one metre and can miss', () {
    final run = _scene();
    final scientist = _bring(run, _punch);
    _advance(run, .005);
    expect(scientist.scientistCue?.attack, LitePosteaScientistAttack.pugno);
    expect(run.bossStatus, contains('Scienziato Pazzo · Pugno'));
    final dodged = _roundTrip(run);
    final originalHealth = run.hp;
    _advance(run, .629);
    expect(run.hp, originalHealth);
    expect(run.position, _fighter);
    _advance(run, .001);
    expect(run.hp, lessThan(originalHealth));
    expect(run.position, _fighter + const Point(1, 0));

    _advance(dodged, .631, move: const Point(0, 1));
    expect(dodged.hp, originalHealth);
  });

  test(
    'knockback stops at a wall and at the edge of a real Postea platform',
    () {
      final wall = _scene();
      _bring(wall, _punch);
      wall.obstacles.add(LiteObstacle(20.70, 10.1, .32, 3.8, fixedMap: true));
      final health = wall.hp;
      _advance(wall, .64);
      expect(wall.hp, lessThan(health));
      expect(wall.position.x, greaterThan(_fighter.x));
      expect(wall.position.x, lessThan(20.70));

      final ledge = _scene(lab: true)..position = const Point(198.35, 25.75);
      _bring(ledge, const Point(196.25, 25.75));
      final before = ledge.position;
      _advance(ledge, .64);
      expect(ledge.hp, lessThan(health));
      expect(ledge.position.x, inInclusiveRange(before.x, 198.45));
      expect(
        ledge.suspendedPlatforms.any(
          (platform) => platform.contains(ledge.position),
        ),
        isTrue,
      );
    },
  );

  test('a guest also suffers the announced real punch and the one-metre displacement', () {
    final run = _scene(party: 2)..position = const Point(11, 12);
    _bring(run, _punch);
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final guest = run.coopFighters.single..position = _fighter;
    expect(
      run.setCoopControls(
        'ospite',
        const Point(0, 0),
        guest.position,
        attack: false,
      ),
      isTrue,
    );
    final health = guest.hp;
    _advance(run, .64);
    expect(guest.hp, lessThan(health));
    expect(guest.position, _fighter + const Point(1, 0));
    expect(run.hp, run.maxHp);
  });

  test('the leap has a grounded preparation, real flight, saved trajectory and dodge', () {
    final run = _scene();
    final boss = _bring(run, _ranged, pattern: 1);
    _advance(run, .005);
    final cue = boss.scientistCue!;
    expect(cue.attack, LitePosteaScientistAttack.schianto);
    expect(cue.mark, _fighter);
    _advance(run, .68);
    expect(boss.position, _ranged);
    expect(boss.scientistLeapHeight, 0);
    final dodged = _roundTrip(run);
    _advance(dodged, .51, move: const Point(0, -1));
    expect(dodged.hp, dodged.maxHp);

    _advance(run, .2);
    expect(boss.position.x, inExclusiveRange(_ranged.x, _fighter.x));
    expect(boss.scientistLeapHeight, greaterThan(0));
    final saved = _roundTrip(run, replica: true);
    final copy = saved.enemies.single;
    expect(copy.position, boss.position);
    expect(copy.scientistLeapHeight, boss.scientistLeapHeight);
    _advance(saved, .30);
    expect(saved.hp, lessThan(saved.maxHp));
    expect(copy.position, cue.mark);
    expect(
      saved.combatImpacts.where(
        (hit) => hit.target == LiteImpactTarget.scientistShock,
      ),
      hasLength(1),
    );
  });

  test(
    'the rubble falls exactly 0.9 seconds after warning including after reload',
    () {
      final run = _scene();
      final scientist = _bring(run, _ranged, pattern: 2);
      _advance(run, .005);
      final cue = scientist.scientistCue!;
      expect(cue.attack, LitePosteaScientistAttack.macerie);
      expect(cue.mark, _fighter);
      expect(scientist.windup, .9);
      final walkingAway = _roundTrip(run);
      _advance(walkingAway, .9, move: const Point(0, 1), walk: true);
      expect(walkingAway.hp, walkingAway.maxHp);

      _advance(run, .31);
      final restored = _roundTrip(run, replica: true);
      restored.enemies.single.stunned = .9;
      expect(restored.enemies.single.scientistCue?.mark, _fighter);
      _advance(restored, .589);
      expect(restored.hp, restored.maxHp);
      expect(
        restored.combatImpacts.where(
          (hit) => hit.target == LiteImpactTarget.scientistShock,
        ),
        isEmpty,
      );
      _advance(restored, .001);
      expect(restored.hp, lessThan(restored.maxHp));
      final shock = restored.combatImpacts.singleWhere(
        (hit) => hit.target == LiteImpactTarget.scientistShock,
      );
      expect(shock.position, cue.mark);
      expect(
        shock.position.distanceTo(shock.end!),
        closeTo(LitePosteaScientist.rubbleRadius, 1e-8),
      );
      _advance(restored, .15);
      expect(
        restored.combatImpacts.where(
          (hit) => hit.target == LiteImpactTarget.scientistShock,
        ),
        hasLength(1),
      );
    },
  );

  test('the scream skips a target in cover with no navigable escape', () {
    final run = _scene();
    final scientist = _bring(run, _ranged, pattern: 2);
    run.obstacles.addAll([
      LiteObstacle(19.12, 11.1, .14, .72),
      LiteObstacle(19.12, 12.18, .14, .72),
      LiteObstacle(19.12, 11.1, 1.78, .14),
      LiteObstacle(19.12, 12.76, 1.78, .14),
      LiteObstacle(20.76, 11.1, .14, 1.8),
    ]);
    _advance(run, .005);
    expect(scientist.combatCycle, 3);
    expect(scientist.scientistCue, isNull);
    expect(run.hp, run.maxHp);
  });
}
