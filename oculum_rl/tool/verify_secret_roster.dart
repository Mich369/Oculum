import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../lib/game/oculum_lite_run.dart';

void check(bool valid, String detail) {
  if (!valid) throw StateError(detail);
}

LiteRun reload(LiteRun run) => LiteRun.fromJson(
  (jsonDecode(jsonEncode(run.toJson(includeEffects: true))) as Map)
      .cast<String, dynamic>(),
);

LiteRun start() {
  final initial = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.difficile,
  );
  final frame = initial.toJson()
    ..['stage'] = LiteRun.finalStage
    ..['thirdRoom'] = LiteThirdAct.rooms.length
    ..['thirdRoute'] = 2
    ..['stageClear'] = true
    ..['victorious'] = true
    ..['achievements'] = ['campagna-completata', 'atto-iii-completato'];
  final result = LiteRun.fromJson(frame);
  check(result.enterSecretAct(), 'Secret gate did not open');
  return result;
}

void verifyAction(
  LiteRun source,
  int id,
  int index,
  Map<String, dynamic> move,
) {
  var run = reload(source);
  run.enemies.removeWhere((other) => other.id != id);
  run.clones.clear();
  run.obstacles.clear();
  run.projectiles.clear();
  var caster = run.enemies.single;
  final mode = move['action'] as String;
  final expected = move['id'] as String;
  final origin = const Point<double>(64, 27);
  final host = origin + Point<double>(mode == 'cover' ? 4 : 2.25, 0);
  run.position = host;
  caster
    ..position = origin
    ..hp = caster.maxHp * .80
    ..combatCycle = index
    ..cooldown = 0
    ..windup = 0
    ..attackTarget = null;
  const patientId = 690002;
  if (mode == 'heal') {
    run.enemies.add(
      LiteEnemy(patientId, LiteEnemyKind.gablyn, const Point(65.7, 28), 100)
        ..hp = 55
        ..cooldown = 500,
    );
  }
  final life = run.hp;
  final enemyLife = caster.hp;
  run.step(.04);
  final announced = run.secretRosterCue(caster);
  check(
    announced?.id == expected,
    '$expected never armed (floor ${run.secretDepth}, actual ${announced?.id} at ${run.position})',
  );
  check(
    announced?.label == move['name'] && announced?.element == move['element'],
    '$expected lost source name or element',
  );
  run = reload(run);
  caster = run.enemies.singleWhere((actor) => actor.id == id);
  final restored = run.secretRosterCue(caster);
  check(
    restored?.id == expected &&
        restored?.target == announced?.target &&
        restored?.shape == announced?.shape,
    '$expected warning changed at checkpoint',
  );
  for (var step = 0; step < 160 && caster.attacking; step++) {
    run.step(.012);
  }
  check(
    caster.strikePose > 0 && !caster.attacking,
    '$expected did not resolve',
  );
  final useful = switch (mode) {
    'heal' =>
      run.enemies.singleWhere((ally) => ally.id == patientId).hp > 55 &&
          caster.hp == enemyLife &&
          run.hp == life,
    'cover' => run.obstacles.any(
      (cover) =>
          cover.secretRosterCoverOwner == id && cover.breakable && cover.hp > 0,
    ),
    'ward' => caster.erratoWard > 0 && run.hp == life,
    'sidestep' =>
      caster.position.distanceTo(origin) > .2 &&
          run.hp == life &&
          ((move['guard'] as num) == 0 || caster.erratoWard > 0),
    'spike' => run.projectiles.any((shot) => shot.fromEnemy) || run.hp < life,
    'leech' => run.hp < life && caster.hp > enemyLife,
    'grapple' =>
      run.hp < life &&
          run.position.distanceTo(origin) < host.distanceTo(origin),
    _ => run.hp < life,
  };
  check(useful, '$expected did not apply the expected $mode effect');
}

void main(List<String> arguments) {
  check(
    arguments.length == 1,
    'Pass the verified CATALOGO-42-ORDINARI-RL.json',
  );
  final expected =
      (jsonDecode(File(arguments.single).readAsStringSync()) as Map)
          .cast<String, dynamic>();
  final visitedProfiles = <String>{};
  final checkedMoves = <String>{};
  final allOrdinaries = <String>{};
  final run = start();
  for (var depth = 1; depth <= LiteSecretAct.stageCount; depth++) {
    check(run.secretDepth == depth, 'Lost floor $depth');
    var waves = 0;
    while (!run.stageClear && waves++ < 6) {
      for (final enemy in run.enemies) {
        final identity = run.secretEnemyId(enemy);
        check(identity != null, 'Missing identity on floor $depth');
        if (run.secretFloor!.encounter == identity) continue;
        allOrdinaries.add(identity!);
        final visual = run.secretRosterVisual(enemy);
        check(visual != null, '$identity uses generic AI');
        final row = expected[identity] as Map?;
        if (row == null || !visitedProfiles.add(identity)) continue;
        check(
          (row['floors'] as List).contains(depth),
          '$identity moved outside its floor',
        );
        check(
          (enemy.radius - (row['radiusMetres'] as num)).abs() < .00006,
          '$identity body radius is not attached to the real actor',
        );
        check(
          visual!.body == row['bodyType'] &&
              visual.holdsWeapon == row['holdsWeapon'],
          '$identity lost body or gear metadata',
        );
        final moves = (row['adaptedMoves'] as List).cast<Map>();
        check(
          run.secretRosterMoves(enemy).length == moves.length,
          '$identity technique count changed',
        );
        for (var index = 0; index < moves.length; index++) {
          final move = moves[index].cast<String, dynamic>();
          check(
            run.secretRosterMoves(enemy)[index].sourceId == move['sourceId'],
            '$identity lost exact Bestiary link',
          );
          verifyAction(run, enemy.id, index, move);
          checkedMoves.add(move['sourceId'] as String);
        }
      }
      for (final enemy in run.enemies) {
        enemy.hp = 0;
      }
      run.step(.065);
    }
    check(run.stageClear, 'Could not clear $depth');
    if (depth < LiteSecretAct.stageCount) {
      run.position = LiteSecretAct.exit;
      check(run.advance(), 'Could not leave $depth');
    }
  }
  check(run.victorious, 'No finale');
  check(allOrdinaries.length == 54, 'Missing ordinary monster');
  check(visitedProfiles.length == expected.length, 'Missing generated profile');
  check(
    checkedMoves.length == 84,
    'Missing canonical move in the active gameplay',
  );
  print(
    'ROSTER QA: ${allOrdinaries.length} ordinary species found, '
    '${visitedProfiles.length} new profiles, ${checkedMoves.length} exact '
    'Bestiary moves announced, restored and resolved in combat.',
  );
}
