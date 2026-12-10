import 'dart:convert';
import 'dart:math';

import '../lib/game/oculum_lite_run.dart';

void expect(bool value, String detail) {
  if (!value) throw StateError(detail);
}

LiteRun victory(LiteDifficulty difficulty, [int seats = 1]) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: difficulty,
    playerCount: seats,
  );
  final save = run.toJson();
  save
    ..['stage'] = LiteRun.finalStage
    ..['thirdRoom'] = LiteThirdAct.rooms.length
    ..['thirdRoute'] = 2
    ..['stageClear'] = true
    ..['victorious'] = true
    ..['achievements'] = ['campagna-completata', 'atto-iii-completato'];
  return LiteRun.fromJson(save);
}

LiteRun reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void clearCurrent(LiteRun run) {
  final depth = run.secretDepth;
  final waves = run.secretFloor!.waves.length;
  for (var wave = 0; wave < waves; wave++) {
    expect(run.enemies.isNotEmpty, 'Missing wave $wave on floor $depth');
    for (final enemy in run.enemies) {
      enemy.hp = 0;
    }
    run.step(.065);
  }
  expect(run.stageClear, 'Floor $depth did not clear');
}

void walkTo(LiteRun run, Point<double> target) {
  for (var steps = 0; steps < 450; steps++) {
    final heading = target - run.position;
    if (heading.magnitude <= .06) return;
    run.step(.023, move: heading * min(1 / heading.magnitude, 2));
  }
  throw StateError('Could not walk to $target from ${run.position}');
}

void validateTerrain() {
  var run = victory(LiteDifficulty.difficile);
  expect(run.enterSecretAct(), 'Could not enter terrain test');
  // This low side point of the first ring sits beyond the inner safe radius.
  run.position = const Point(48, 36.5);
  for (final enemy in run.enemies) {
    enemy.cooldown = 1000;
  }
  for (var cycle = 0; cycle < 100 && run.secretTerrainCue == null; cycle++) {
    run.step(.03);
  }
  final cue = run.secretTerrainCue;
  expect(
    cue != null && cue.shape == 'ring' && cue.covers(run.position),
    'First terrain warning absent or misplaced',
  );
  final life = run.hp;
  run = reload(run);
  expect(run.secretTerrainCue?.id == cue!.id, 'Resume changed hazard pulse');
  for (var cycle = 0; cycle < 130 && run.hp == life; cycle++) {
    run.step(.015);
  }
  expect(run.hp < life, 'Telegraphed pulse did not strike');
  run = reload(run);
  final after = run.hp;
  run.step(.05);
  expect(run.hp == after, 'Terrain damage repeated after restore');
}

void main() {
  validateTerrain();
  for (final level in LiteDifficulty.values) {
    final run = victory(level);
    expect(
      run.enterSecretAct() == (level.index >= LiteDifficulty.difficile.index),
      'Incorrect gate at ${level.label}',
    );
  }
  var run = victory(LiteDifficulty.difficile);
  expect(run.enterSecretAct(), 'Difficult clear cannot enter');
  expect(run.position == run.secretFloorArrival, 'Incorrect arrival');
  expect(
    run.usesExpandedSecretFloor && run.width == 84 && run.height == 84,
    'Missing map',
  );
  expect(!run.advance(), 'Room skip before clearing');
  final visited = <String>{};
  final bosses = <String>{};
  var midpointProof = false;
  for (var depth = 1; depth <= LiteSecretAct.stageCount; depth++) {
    expect(run.secretDepth == depth, 'Incorrect floor number');
    expect(visited.add(run.inputArena), 'Duplicate input scope');
    expect(!run.victorious && !run.canEnterSecretAct, 'Repeated entry');
    final enemy = run.enemies.singleOrNull;
    if (run.secretFloor!.encounter != null && enemy != null) {
      bosses.add(run.secretEnemyName(enemy));
      if (depth == 33) {
        expect(
          run.secretEnemyName(enemy).startsWith('Iridefice'),
          'Wrong boss identity in final arena',
        );
        run.position = const Point(73, 28);
        enemy.cooldown = 0;
        run.step(.04);
        expect(run.secretBossCue(enemy)?.id == 'orlo', 'Final phase 1 missing');
        enemy
          ..windup = 0
          ..cooldown = 0
          ..hp = enemy.maxHp * .62;
        run.step(.04);
        expect(
          run.secretBossCue(enemy)?.id == 'catene',
          'Final anchors missing',
        );
        expect(
          run.obstacles.where((obstacle) => obstacle.breakable).length == 4,
          'Final anchors absent',
        );
        final activeAnchors = run.secretBossAnchorMarkers(enemy);
        expect(activeAnchors.length == 2, 'Wrong number of linked anchors');
        run.obstacles
                .singleWhere(
                  (obstacle) => obstacle.center == activeAnchors.first,
                )
                .hp =
            0;
        run.position = const Point(69, 27);
        for (var cycle = 0; cycle < 155 && enemy.windup > 0; cycle++) {
          run.step(.015);
        }
        expect(
          enemy.cooldown >= 2.60,
          'Breaking an active anchor did not expose the core',
        );
        enemy
          ..windup = 0
          ..cooldown = 0
          ..combatCycle = 0
          ..hp = enemy.maxHp * .25;
        run.position = const Point(73, 28);
        run.step(.04);
        expect(
          run.secretBossCue(enemy)?.id == 'chiusura',
          'Final phase 3 missing',
        );
        run = reload(run);
        expect(
          run.secretBossCue(run.enemies.single)?.id == 'chiusura',
          'Final phase 3 lost on save',
        );
        final finalBoss = run.enemies.single;
        final warning = run.secretBossCue(finalBoss)!;
        expect(!warning.covers(warning.origin), 'No safe zone at final heart');
        expect(
          warning.covers(warning.target),
          'Final warning does not hit target',
        );
        run.position = warning.origin;
        for (var cycle = 0; cycle < 155; cycle++) {
          run.step(.015);
          if (run.secretBossCue(finalBoss)?.target != warning.target) break;
        }
        final inverted = run.secretBossCue(finalBoss);
        expect(
          inverted?.id == 'chiusura' && inverted!.target != warning.target,
          'The second marked sector did not rotate',
        );
        run = reload(run);
        expect(
          run.secretBossCue(run.enemies.single)?.target == inverted?.target,
          'The second warning went back to the first angle after reload',
        );
      }
    }
    if (depth == 3 && enemy != null) {
      run.position = const Point(73, 28);
      enemy.cooldown = 0;
      run.step(.04);
      final cue = run.secretBossCue(enemy);
      expect(cue != null && cue.id == 'traccia', 'Missing first attack');
      expect(cue!.remaining > .8, 'Windup went straight to damage');
      run = reload(run);
      final restored = run.secretBossCue(run.enemies.single);
      expect(
        restored != null &&
            restored.id == cue.id &&
            restored.target == cue.target &&
            restored.shape == cue.shape,
        'Boss warning changed after resume',
      );
      midpointProof = true;
      run.position = LiteSecretAct.arrival;
    }
    clearCurrent(run);
    expect(
      run.achievements.contains('secret:$depth:clear'),
      'Missing clear proof',
    );
    final reward = run.obser;
    run = reload(run);
    run.step(.065);
    expect(run.obser == reward, 'Reward repeated after resume on $depth');
    if (depth < LiteSecretAct.stageCount) {
      // Traverse actual platform collision from the atrium on every floor.
      run.position = run.secretFloorArrival;
      for (final point in const <Point<double>>[
        Point(5.2, 54),
        Point(5.2, 30),
        LiteSecretAct.arrival,
        Point(26, 27),
        Point(35.25, 22.5),
        Point(55.5, 22.5),
        Point(56, 27),
        Point(79, 27),
      ]) {
        walkTo(run, point);
      }
      expect(
        run.hasPortalNearby,
        'Movement reached exit without detecting portal',
      );
      expect(run.advance(), 'Portal failed on $depth');
    } else {
      expect(
        run.victorious && !run.advance(),
        'Final state permits more floors',
      );
      expect(
        run.achievements.contains(LiteSecretAct.completionKey),
        'Missing finale',
      );
    }
  }
  expect(bosses.length == 12 && midpointProof, 'Incomplete bosses/cue tests');
  final coop = victory(LiteDifficulty.oculum, 2);
  expect(
    coop.addCoopFighter('guest', 'Guest', LiteHero.evasore, LiteWeapon.arco),
    'Could not reserve co-op seat',
  );
  expect(coop.enterSecretAct(), 'Co-op cannot enter');
  expect(
    coop.coopFighters.single.position.distanceTo(coop.position) < 2,
    'Guest not moved to entry',
  );
  clearCurrent(coop);
  final key = coop.inputArena;
  expect(
    coop.advanceCoop(coop.biome) && coop.secretDepth == 2,
    'Authoritative advance denied',
  );
  expect(key != coop.inputArena, 'Co-op arena identity reused');
  expect(
    reload(coop).inputArena == coop.inputArena,
    'Co-op snapshot moved arena',
  );
  print(
    'PROVA DART: 33 avanzamenti, 12 boss, soglia Difficile/Oculum, '
    'attraversamento fisico dei varchi, tre fasi di Iridefice, ripresa degli avvisi, '
    'pericoli regionali, premio unico, cambio sala e snapshot co-op.',
  );
}
