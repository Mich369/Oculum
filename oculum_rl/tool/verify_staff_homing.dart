// Run with the stand-alone Dart SDK on a source-only checkout.
// ignore_for_file: avoid_relative_lib_imports

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../lib/game/oculum_lite_run.dart';

const origin = Point<double>(14, 11);
const aim = Point<double>(23, 11);
const pulse = .01;

void check(bool value, String evidence) {
  if (!value) throw StateError(evidence);
}

LiteRun fight({
  required int grade,
  LiteHero hero = LiteHero.duplicatore,
  LiteWeapon weapon = LiteWeapon.scettro,
  int seed = 251,
  int players = 1,
  LiteDifficulty difficulty = LiteDifficulty.moltoFacile,
}) {
  final run =
      LiteRun(
          seed: seed,
          hero: hero,
          weapon: weapon,
          playerCount: players,
          difficulty: difficulty,
          explorationRoutes: false,
        )
        ..position = origin
        ..weapon = weapon
        ..ownedWeapons.add(weapon)
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
  return LiteRun.fromJson(
    run.toJson()
      ..['supplies'] = {
        'forge': {weapon.name: grade},
      },
  );
}

LiteEnemy enemyAt(LiteRun run, Point<double> at, {bool canDash = false}) {
  final enemy =
      LiteEnemy(
          4060,
          canDash ? LiteEnemyKind.goblinColtello : LiteEnemyKind.slime,
          at,
          500,
        )
        ..cooldown = 10
        ..stunned = canDash ? 0 : .8;
  run.enemies.add(enemy);
  return enemy;
}

LiteProjectile launch(LiteRun run) {
  check(run.attack(aim), 'The host can use the normal attack');
  stepUntilShot(run);
  return run.projectiles.single;
}

void stepUntilShot(LiteRun run) {
  for (var i = 0; i < 32 && run.projectiles.isEmpty; i++) {
    run.step(pulse);
  }
  check(run.projectiles.isNotEmpty, 'The charge emits the projectile');
}

Map<String, dynamic> shotFrame(LiteRun run, int index) =>
    (run.toJson()['projectiles'] as List)[index] as Map<String, dynamic>;

Map<String, dynamic> saveRoundTrip(LiteRun run, {bool effects = false}) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
        as Map<String, dynamic>;

void ranksCurveProgressively() {
  var lastAngle = 0.0;
  for (var grade = 6; grade <= 12; grade++) {
    final run = fight(grade: grade);
    enemyAt(run, const Point(20, 12.35));
    final shot = launch(run);
    final age = shot.age;
    if (age <= 0) run.step(pulse);
    final actualAngle = atan2(shot.direction.y, shot.direction.x);
    final frame = shotFrame(run, 0);
    check(shot.speed == 15 && shot.remaining <= 12, 'Existing flight bounds');
    if (grade == 6) {
      check(
        shot.direction == const Point<double>(1, 0),
        'Grade 6 stays straight',
      );
      check(
        !frame.containsKey('staffSeek'),
        'Grade 6 keeps the original schema',
      );
    } else {
      check(actualAngle > lastAngle, 'Grade $grade turns faster');
      check(frame['staffSeek']['grade'] == grade, 'Grade $grade persists');
    }
    lastAngle = actualAngle;
  }
}

void preservesTheProjectileFamily() {
  for (final (hero, weapon, kind) in [
    (
      LiteHero.curatorePeste,
      LiteWeapon.scettro,
      LiteProjectileKind.plagueAcidDart,
    ),
    (LiteHero.pyrel, LiteWeapon.scettro, LiteProjectileKind.fireball),
    (
      LiteHero.duplicatore,
      LiteWeapon.vergaCorvina,
      LiteProjectileKind.inkEmber,
    ),
    (LiteHero.duplicatore, LiteWeapon.bobinaPostea, LiteProjectileKind.normal),
  ]) {
    final run = fight(grade: 12, hero: hero, weapon: weapon);
    final foe = enemyAt(run, const Point(20, 11.6));
    final shot = launch(run);
    check(
      shot.kind == kind && shot.magic,
      '${weapon.label} retains ${kind.name}',
    );
    check(
      shotFrame(run, 0)['staffSeek']['grade'] == 12,
      '${weapon.label} eligible',
    );
    for (var i = 0; i < 65 && run.projectiles.isNotEmpty; i++) {
      run.step(pulse);
    }
    check(foe.hp < foe.maxHp, '${weapon.label} follows to an ordinary hit');
    if (hero == LiteHero.curatorePeste) {
      check(
        foe.conditions.grade(LiteCondition.avvelenato) == 1,
        'Poison survives',
      );
      check(
        foe.conditions.grade(LiteCondition.corrosione) == 1,
        'The acid dart also applies corrosion',
      );
    }
  }
}

void keepsPyrelBurnRoll() {
  int? chosenSeed;
  for (var seed = 0; seed < 80; seed++) {
    final before = fight(grade: 6, hero: LiteHero.pyrel, seed: seed);
    enemyAt(before, const Point(20, 11.65));
    launch(before);
    if (shotFrame(before, 0)['ignites'] == true) {
      chosenSeed = seed;
      break;
    }
  }
  check(chosenSeed != null, 'A deterministic seed produces a burning shot');
  final run = fight(grade: 12, hero: LiteHero.pyrel, seed: chosenSeed!);
  final foe = enemyAt(run, const Point(20, 11.65));
  launch(run);
  check(shotFrame(run, 0)['ignites'] == true, 'Guide does not reroll ignites');
  for (var i = 0; i < 65 && run.projectiles.isNotEmpty; i++) {
    run.step(pulse);
  }
  check(foe.conditions.grade(LiteCondition.ustione) == 1, 'Hits retain burn');
}

void roomCoverStopsAStaffShot() {
  final run = fight(grade: 12);
  final foe = enemyAt(run, const Point(20, 12.1));
  run.obstacles.add(LiteObstacle(16, 9.5, .42, 4));
  final shot = launch(run);
  check(shot.direction == const Point<double>(1, 0), 'No lock through cover');
  for (var i = 0; i < 60 && run.projectiles.isNotEmpty; i++) {
    run.step(pulse);
  }
  check(run.projectiles.isEmpty, 'Real wall collision still consumes the shot');
  check(foe.hp == foe.maxHp, 'No damage behind a wall');
}

void actualTacticalDashEscapes() {
  final run = fight(grade: 12, difficulty: LiteDifficulty.oculum);
  final foe = enemyAt(run, const Point(19.5, 11.14), canDash: true);
  launch(run);
  var evaded = false;
  for (var i = 0; i < 86 && run.projectiles.isNotEmpty; i++) {
    run.step(pulse);
    evaded |= foe.tacticallyDashing;
  }
  check(evaded, 'The actual enemy AI chooses a lateral dash');
  check(foe.hp == foe.maxHp, 'The enemy escapes even grade 12');
}

void savesAndFramesKeepSteeringProgress() {
  final run = fight(grade: 11, hero: LiteHero.curatorePeste);
  enemyAt(run, const Point(21, 12.7));
  launch(run);
  for (var i = 0; i < 5; i++) {
    run.step(pulse);
  }
  final savedFrame = saveRoundTrip(run);
  final guestFrame = saveRoundTrip(run, effects: true);
  final restored = LiteRun.fromJson(savedFrame);
  final guestView = LiteRun.fromJson(guestFrame);
  final guidance = shotFrame(run, 0)['staffSeek'];
  check(
    guidance['target'] == 4060 && guidance['turned'] > 0,
    'Live lock and turn budget',
  );
  for (final clone in [restored, guestView]) {
    check(
      jsonEncode(shotFrame(clone, 0)) == jsonEncode(shotFrame(run, 0)),
      'Projectile frame round-trips',
    );
  }
  for (var i = 0; i < 8; i++) {
    restored.step(pulse);
    run.step(pulse);
  }
  check(
    restored.projectiles.single.position.distanceTo(
          run.projectiles.single.position,
        ) <
        1e-8,
    'Mid-flight survival across save',
  );

  final oldShot = (savedFrame['projectiles'] as List).single as Map;
  oldShot.remove('staffSeek');
  final legacy = LiteRun.fromJson(savedFrame);
  final heading = legacy.projectiles.single.direction;
  legacy.step(pulse);
  check(
    legacy.projectiles.single.direction == heading,
    'Old shots have no retroactive guide',
  );
}

void hostAndGuestFusionsUseOnlyTheStaffsOwnGrade() {
  final original = fight(grade: 6, players: 2);
  check(
    original.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.spadaScudo,
    ),
    'Adds guest',
  );
  final actor = original.coopFighter('guest')!
    ..position = origin + const Point(0, 3)
    ..ownedWeapons.add(LiteWeapon.bobinaPostea);
  final frame = saveRoundTrip(original);
  final guest = (frame['fighters'] as List).single as Map;
  guest['supplies'] = {
    'forge': {LiteWeapon.spadaScudo.name: 8, LiteWeapon.bobinaPostea.name: 12},
    'fusion': [LiteWeapon.spadaScudo.name, LiteWeapon.bobinaPostea.name],
  };
  final run = LiteRun.fromJson(frame);
  final fighter = run.coopFighter('guest')!..cooldown = 0;
  enemyAt(run, const Point(20, 14.8));
  check(
    run.fusedWeapon(fighter) == LiteWeapon.bobinaPostea,
    'Fusion remains in inventory',
  );
  check(run.attack(aim), 'Host launches grade 6 staff');
  check(
    run.setCoopControls(
      'guest',
      const Point(0, 0),
      aim + const Point(0, 3),
      attack: true,
    ),
    'Accepts guest controls',
  );
  for (var i = 0; i < 17 && run.projectiles.length < 2; i++) {
    run.step(pulse);
  }
  final shots = run.toJson()['projectiles'] as List;
  check(shots.length == 2, 'The fused staff casts once with the host shot');
  final guestShot = shots.singleWhere(
    (shot) => shot['sourceCloneId'] == actor.id,
  );
  final hostShot = shots.singleWhere((shot) => shot['sourceCloneId'] == null);
  check(
    guestShot['staffSeek']['grade'] == 12 && guestShot['magic'] == true,
    'Guest secondary uses the secondary grade',
  );
  check(
    !hostShot.containsKey('staffSeek'),
    'Guest grade does not leak to host',
  );
}

void artProjectilesKeepTheirKind() {
  final run = fight(grade: 9)..oculum = 12;
  check(run.useWeaponArt(aim), 'The staff art is available');
  check(run.projectiles.length == 3, 'The attack retains its original fan');
  check(
    run.projectiles.every((shot) => shot.kind == LiteProjectileKind.frostBolt),
    'The art retains Frost Bolt',
  );
  final shots = run.toJson()['projectiles'] as List;
  check(
    shots.every((shot) => shot['staffSeek']['grade'] == 9),
    'All three emitted staff projectiles inherit the rank',
  );
}

void noGuideOnUnrelatedWeapons() {
  final run = fight(grade: 12, weapon: LiteWeapon.balestraRunica);
  enemyAt(run, const Point(20, 12));
  final shot = launch(run);
  check(shot.kind == LiteProjectileKind.frostBolt, 'Frost bolt from crossbow');
  check(!shotFrame(run, 0).containsKey('staffSeek'), 'Crossbow has no guide');
  check(shot.direction == const Point<double>(1, 0), 'Crossbow stays straight');
}

void predictsMovingTargetsFromGrade10() {
  (double, double) angle(int grade, {bool leadBlocked = false}) {
    final base = fight(grade: 0);
    const launchPoint = Point<double>(9, 11);
    if (leadBlocked) {
      base.obstacles.add(LiteObstacle(12, 11.39, .3, .35));
    }
    base.projectiles.add(
      LiteProjectile(
        position: launchPoint,
        direction: const Point(1, 0),
        speed: 15,
        remaining: 12,
        damage: 8,
        magic: true,
        fromEnemy: true,
      ),
    );
    final frame = saveRoundTrip(base);
    final shot = (frame['projectiles'] as List).single as Map;
    shot['staffSeek'] = {'grade': grade};
    final run = LiteRun.fromJson(frame);
    run.step(pulse, move: const Point(0, 1));
    final vector = run.projectiles.single.direction;
    final delta = run.position - launchPoint;
    return (atan2(vector.y, vector.x), atan2(delta.y, delta.x));
  }

  final (grade9, direct9) = angle(9);
  final (grade10, direct10) = angle(10);
  final (behindCover, coveredDirect) = angle(10, leadBlocked: true);
  check(
    grade9 > 0 && (grade9 - direct9).abs() < .0002 && grade10 > direct10 + .005,
    'Grade 10 leads the observed actor ($grade10 vs $direct10), while grade '
    '9 follows its current body ($grade9 vs $direct9)',
  );
  check(
    (behindCover - coveredDirect).abs() < .0002,
    'Predicted motion behind cover falls back to the currently visible body '
    '($behindCover vs $coveredDirect)',
  );
}

void main() {
  final checks = {
    'Progressione ai gradi 6–12': ranksCurveProgressively,
    'Famiglia di scettri e Veleno': preservesTheProjectileFamily,
    'Ustione di Pyrel': keepsPyrelBurnRoll,
    'Ostacoli e collisioni': roomCoverStopsAStaffShot,
    'Schivata laterale dell’IA': actualTacticalDashEscapes,
    'Checkpoint, formato precedente e frame co-op':
        savesAndFramesKeepSteeringProgress,
    'Fusione dell’ospite e grado del Master':
        hostAndGuestFusionsUseOnlyTheStaffsOwnGrade,
    'Ventaglio della tecnica dello scettro': artProjectilesKeepTheirKind,
    'Balestra esclusa a parità di proiettile': noGuideOnUnrelatedWeapons,
    'Previsione dal grado 10 e copertura': predictsMovingTargetsFromGrade10,
  };
  for (final check in checks.entries) {
    check.value();
    stdout.writeln('PASS ${check.key}');
  }
}
