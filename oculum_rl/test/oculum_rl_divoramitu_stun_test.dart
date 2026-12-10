import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _slice = 1 / 120;
const _player = Point<double>(8, 11);
const _approach = Point<double>(10, 11);
const _startingShield = 500.0;

void _wait(LiteRun run, int frames) {
  for (var frame = 0; frame < frames; frame++) {
    run.step(_slice);
  }
}

double _shield(LiteRun run, bool guest) =>
    guest ? run.coopFighters.single.shield : run.shield;

LiteRun _arena(LiteEnemyKind kind, {bool guest = false}) {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.reGoblin,
          weapon: LiteWeapon.spadaScudo,
          difficulty: LiteDifficulty.facile,
          playerCount: guest ? 2 : 1,
          explorationRoutes: false,
        )
        ..stage = 8
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear()
        ..position = _player
        ..shield = _startingShield;
  if (guest) {
    run.stageClear = true;
    expect(
      run.addCoopFighter(
        'ospite',
        'Ospite',
        LiteHero.reGoblin,
        LiteWeapon.spadaScudo,
      ),
      isTrue,
    );
    run.stageClear = false;
    run.coopFighters.single
      ..position = _player
      ..shield = _startingShield;
  }
  final foe = LiteEnemy(1220, kind, _approach, 1000);
  foe.burrow!.delay = 0;
  run.enemies.add(foe);
  return run;
}

void _awaitExposure(LiteRun run) {
  final burrow = run.enemies.single.burrow!;
  for (var frame = 0; frame < 360 && !burrow.exposed; frame++) {
    run.step(_slice);
  }
  expect(burrow.exposed, isTrue);
}

bool _guestCombo(LiteRun run, LiteEnemy foe) => run.setCoopControls(
  'ospite',
  const Point(0, 0),
  foe.position,
  attack: false,
  dodge: true,
);

void main() {
  test('a projectile explains a burrow defense until the real emergence', () {
    final run = _arena(LiteEnemyKind.divoramitu);
    final target = run.enemies.single;
    void shoot() {
      run.projectiles.add(
        LiteProjectile(
          position: target.position - const Point<double>(.5, 0),
          direction: const Point(1, 0),
          speed: 60,
          remaining: 3,
          damage: 30,
          magic: true,
        ),
      );
      run.step(_slice);
      run.projectiles.clear();
    }

    expect(target.burrow!.exposed, isFalse);
    final life = target.hp;
    shoot();
    expect(target.hp, life);
    expect(
      run.combatImpacts.singleWhere((hit) => hit.intangible).intangibility,
      LiteEnemyIntangibility.burrow,
    );

    _awaitExposure(run);
    shoot();
    expect(target.hp, lessThan(life));
    expect(
      run.combatImpacts
          .lastWhere((hit) => hit.subjectId == target.id)
          .intangible,
      isFalse,
    );
  });

  for (final (kind, duration) in const [
    (LiteEnemyKind.divoramitu, .6),
    (LiteEnemyKind.divoramituBoss, .3),
  ]) {
    for (final guest in [false, true]) {
      test(
        '${kind.name} pauses its leap after ${guest ? 'guest' : 'host'} stun',
        () {
          final run = _arena(kind, guest: guest);
          if (guest) run.position = const Point(3, 11);
          final foe = run.enemies.single;
          final burrow = foe.burrow!;
          _awaitExposure(run);

          final started = guest
              ? _guestCombo(run, foe)
              : run.special(foe.position);
          expect(started, isTrue);
          expect(foe.stunned, duration);
          final stunPosition = foe.position;
          final stunProgress = burrow.progress;
          _wait(run, 12);
          expect(foe.stunned, closeTo(duration - .1, 1e-8));
          expect(foe.position, stunPosition);
          expect(burrow.progress, stunProgress);
          expect(_shield(run, guest), _startingShield);

          for (final world in [
            run,
            for (final effects in [false, true])
              LiteRun.fromJson(
                jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
                    as Map<String, dynamic>,
              ),
          ]) {
            final enemy = world.enemies.single;
            final strike = enemy.burrow!;
            expect(strike.exposed, isTrue);
            expect(strike.progress, stunProgress);
            final pausedFrames = (duration * 120).round() - 13;
            _wait(world, pausedFrames);
            expect(enemy.stunned, greaterThan(0));
            expect(strike.progress, stunProgress);
            expect(_shield(world, guest), _startingShield);

            _wait(world, 4);
            expect(enemy.stunned, 0);
            expect(strike.progress, greaterThan(stunProgress));
            _wait(world, 88);
            expect(strike.exposed, isFalse);
            expect(_shield(world, guest), lessThan(_startingShield));
          }
        },
      );
    }

    test('${kind.name} warns underground despite residual stun', () {
      final run = _arena(kind);
      final foe = run.enemies.single..stunned = .9;
      final burrow = foe.burrow!;
      final hiddenLife = foe.hp;
      expect(run.special(foe.position), isTrue);
      expect(foe.hp, hiddenLife);

      _wait(run, 12);
      expect(burrow.exposed, isFalse);
      expect(burrow.warning, greaterThan(0));
      expect(foe.stunned, closeTo(.8, 1e-8));
      expect(foe.position, isNot(_approach));
      expect(run.shield, _startingShield);

      _awaitExposure(run);
      expect(foe.stunned, greaterThan(0));
      final exposure = burrow.progress;
      _wait(run, 4);
      expect(burrow.progress, exposure);
      _wait(run, 12);
      expect(foe.stunned, 0);
      expect(burrow.progress, greaterThan(exposure));
    });

    test('${kind.name} recovers from two consecutive team stuns', () {
      final run = _arena(kind, guest: true);
      _awaitExposure(run);
      final foe = run.enemies.single;
      final burrow = foe.burrow!;
      final initialProgress = burrow.progress;

      expect(run.special(foe.position), isTrue);
      _wait(run, 12);
      expect(foe.stunned, closeTo(duration - .1, 1e-8));
      expect(_guestCombo(run, foe), isTrue);
      expect(foe.stunned, duration);
      _wait(run, (duration * 120).round() - 1);
      expect(foe.stunned, greaterThan(0));
      expect(burrow.progress, initialProgress);
      expect(run.shield + _shield(run, true), _startingShield * 2);

      _wait(run, 4);
      expect(foe.stunned, 0);
      expect(burrow.progress, greaterThan(initialProgress));
      _wait(run, 100);
      expect(burrow.exposed, isFalse);
      expect(run.shield + _shield(run, true), lessThan(_startingShield * 2));
      _awaitExposure(run);
      expect(foe.stunned, 0);
    });
  }
}
