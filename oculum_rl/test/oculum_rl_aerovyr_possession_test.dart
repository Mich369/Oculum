import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void check(bool condition, String reason) {
  expect(condition, isTrue, reason: reason);
}

LiteEnemy boss(LiteRun run) =>
    run.enemies.singleWhere((enemy) => enemy.kind == LiteEnemyKind.aerovyr);

LiteRun finale({required bool guestGhost}) {
  final initial = LiteRun(
    seed: 72241,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    playerCount: 2,
    explorationRoutes: false,
  );
  check(
    initial.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.arco,
    ),
    'could not join',
  );
  final run = LiteRun.fromJson({
    ...initial.toJson(),
    'stage': LiteRun.finalStage,
    'stageClear': true,
    'victorious': true,
    'achievements': ['campagna-completata'],
  });
  check(run.enterThirdAct(), 'could not open Act III');
  while (run.thirdRoom < LiteThirdAct.rooms.length) {
    run.stageClear = true;
    run.position = run.portalPosition;
    check(run.advanceThirdAct(), 'could not open next room');
  }
  return stagePossession(run, guestGhost: guestGhost);
}

LiteRun stagePossession(LiteRun run, {required bool guestGhost}) {
  final aerovyr = boss(run)..hp = boss(run).maxHp * .20;
  run.enemies.retainWhere((enemy) => enemy == aerovyr);
  run.obstacles.clear();
  aerovyr
    ..position = const Point(14, 11)
    ..cooldown = 30
    ..stunned = .9;
  run.position = const Point(13.5, 11);
  run.coopFighter('guest')!.position = const Point(13.7, 11);
  final guest = run.coopFighter('guest')!;
  if (guestGhost) {
    guest.hp = 0;
  } else {
    run.hp = 0;
  }
  return LiteRun.fromJson({
    ...run.toJson(),
    'ghosts': [
      [guestGhost ? guest.id : 0, 0, 0, 0, 0, 0, 0, false, 0],
    ],
  });
}

void wait(LiteRun run, double seconds) {
  for (var elapsed = 0.0; elapsed < seconds - 1e-8; elapsed += .03) {
    final guest = run.coopFighter('guest')!;
    run.setCoopControls(
      'guest',
      const Point(0, 0),
      guest.position,
      attack: false,
    );
    run.step(.03);
  }
}

void completeTaps(LiteRun run, LiteCoopFighter? ghost) {
  for (var tap = 1; tap < LiteGhostPossession.requiredTapCount; tap++) {
    wait(run, .36);
    check(run.tapGhostPossession(ghost), 'could not tap $tap');
  }
  run.step(.03);
}

void strike(LiteRun run, LiteCoopFighter? fighter, double damage) {
  final enemy = boss(run);
  run.projectiles.add(
    LiteProjectile(
      position: enemy.position - const Point<double>(.5, 0),
      direction: const Point(1, 0),
      speed: 60,
      remaining: 3,
      damage: damage,
      ownerCanHeal: fighter == null,
      sourceCloneId: fighter?.id,
    ),
  );
  run.step(1 / 120);
}

LiteRun roundTrip(LiteRun run, {bool includeEffects = false}) =>
    LiteRun.fromJson(
      jsonDecode(jsonEncode(run.toJson(includeEffects: includeEffects)))
          as Map<String, Object?>,
    );

void testFinale({
  required bool guestGhost,
  required bool checkpoint,
  required bool finishByPossession,
}) {
  var run = finale(guestGhost: guestGhost);
  if (checkpoint) run = roundTrip(run);
  LiteCoopFighter? ghost() => guestGhost ? run.coopFighter('guest')! : null;
  LiteCoopFighter? survivor() => guestGhost ? null : run.coopFighter('guest')!;
  void unlockPossession() => run.restoreProfileGhostVictories([
    'aerovyr:${run.threatRankFor(boss(run)).name}',
  ], ghost());

  unlockPossession();
  final actor = guestGhost ? 'guest' : 'host';
  check(run.isGhost(ghost()), 'fixture did not load ghost $actor');
  check(run.aerovyrPhase(boss(run)) == 2, 'expected phase 2');
  check(
    !run.tapGhostPossession(ghost()),
    '$actor could possess Aerovyr in phase two',
  );
  check(!run.victorious, 'phase two incorrectly completed the run');
  check(
    run.ghostPossessionBlockedReason(ghost())?.contains('terza fase') == true,
    'missing phase lock feedback',
  );

  final original = boss(run);
  final firstExp = run.exp;
  strike(run, survivor(), original.maxHp * 10);
  check(
    boss(run).id == original.id && run.aerovyrPhase(boss(run)) == 3,
    'real first defeat did not trigger phase 3',
  );
  check(boss(run).hp == original.maxHp * .5, 'rebirth Life differs from 50%');
  check(
    !run.victorious && !run.stageClear && run.exp == firstExp,
    'first defeat granted rewards or progression',
  );
  final guestView = roundTrip(run, includeEffects: true);
  check(
    guestView.aerovyrPhase(boss(guestView)) == 3,
    'co-op frame lost the rebirth flag',
  );
  check(
    guestView.combatImpacts
            .where((impact) => impact.target == LiteImpactTarget.stormRebirth)
            .length ==
        1,
    'co-op frame lost or duplicated the effect',
  );
  if (checkpoint) {
    run = roundTrip(run);
    unlockPossession();
  }
  if (finishByPossession) {
    strike(run, survivor(), original.maxHp * .35);
    check(boss(run).hp < original.maxHp * .25, 'could not lower phase 3 Life');
    check(
      run.tapGhostPossession(ghost()),
      'phase 3 possession should remain available',
    );
    completeTaps(run, ghost());
  } else {
    strike(run, survivor(), original.maxHp * 10);
  }
  check(run.victorious && run.stageClear, 'phase 3 did not complete');
  check(
    run.achievements.contains('atto-iii-completato'),
    'missing Act III completion',
  );
  final reward = run.obser;
  final guestReward = run.coopFighter('guest')!.obser;
  run = roundTrip(run);
  wait(run, .24);
  check(
    run.victorious &&
        run.obser == reward &&
        run.coopFighter('guest')!.obser == guestReward,
    'checkpoint lost completion or paid twice',
  );
}

void verifyPrematureTakeover({required bool guestGhost}) {
  final before = finale(guestGhost: guestGhost);
  final bossId = boss(before).id;
  final checkpoint = before.toJson();
  final savedBoss = (checkpoint['enemies'] as List).single;
  final actor = guestGhost ? before.coopFighter('guest')!.id : 0;
  // Older saves put the living enemy in the ghost body slot on the last tap,
  // before the next simulation step could award victory.
  checkpoint['enemies'] = [];
  checkpoint['ghostPossessions'] = [
    [
      actor,
      before.inputArena,
      bossId,
      true,
      LiteGhostPossession.requiredTapCount,
      0,
      0,
      0,
      0,
      false,
      savedBoss,
      'Aerovyr',
      '',
    ],
  ];
  final restored = LiteRun.fromJson(
    jsonDecode(jsonEncode(checkpoint)) as Map<String, Object?>,
  );
  final ghost = guestGhost ? restored.coopFighter('guest')! : null;
  expect(restored.isGhost(ghost), isTrue);
  expect(restored.hasControlledGhostBody(ghost), isFalse);
  expect(boss(restored).id, bossId);
  expect(restored.aerovyrPhase(boss(restored)), 2);
  restored.step(.03);
  expect(restored.victorious, isFalse);
  strike(
    restored,
    guestGhost ? null : restored.coopFighter('guest')!,
    boss(restored).maxHp * 10,
  );
  expect(restored.aerovyrPhase(boss(restored)), 3);
  expect(restored.victorious, isFalse);
}

LiteRun bossRushWithAerovyr() {
  final initial = LiteRun(
    seed: 13,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    playerCount: 2,
    explorationRoutes: true,
  );
  expect(
    initial.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.arco,
    ),
    isTrue,
  );
  initial
    ..stage = 13
    ..stageClear = true
    ..enemies.clear()
    ..obstacles.clear();
  final run = LiteRun.fromJson({
    ...initial.toJson(),
    'bossDefeats': [
      ['aerovyr', 36, 1000, null, false],
    ],
  });
  run.position = run.bossRushGate;
  expect(run.enterBossRush(), isTrue);
  return stagePossession(run, guestGhost: true);
}

void main() {
  test('Boss Rush also requires the third phase before Aerovyr possession', () {
    final run = bossRushWithAerovyr();
    final guest = run.coopFighter('guest')!;
    run.restoreProfileGhostVictories([
      'aerovyr:${run.threatRankFor(boss(run)).name}',
    ], guest);
    expect(run.aerovyrPhase(boss(run)), 2);
    expect(run.tapGhostPossession(guest), isFalse);
    strike(run, null, boss(run).maxHp * 10);
    expect(run.bossRushActive, isTrue);
    expect(run.aerovyrPhase(boss(run)), 3);
    strike(run, null, boss(run).maxHp * .35);
    expect(run.tapGhostPossession(guest), isTrue);
    completeTaps(run, guest);
    expect(run.bossRushActive, isFalse);
    expect(run.stageClear, isTrue);
  });

  for (final (label, guestGhost) in [('host', false), ('guest', true)]) {
    test('restores Aerovyr from a premature $label takeover', () {
      verifyPrematureTakeover(guestGhost: guestGhost);
    });
    for (final checkpoint in [false, true]) {
      final load = checkpoint ? 'from a checkpoint' : 'in memory';
      for (final finishByPossession in [false, true]) {
        final finish = finishByPossession ? 'possession' : 'damage';
        test('$label must reach phase three before $finish $load', () {
          testFinale(
            guestGhost: guestGhost,
            checkpoint: checkpoint,
            finishByPossession: finishByPossession,
          );
        });
      }
    }
  }
}
