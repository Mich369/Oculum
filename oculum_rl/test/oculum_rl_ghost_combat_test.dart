import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _origin = Point<double>(15, 15);
const _aim = Point<double>(18, 15);
const _guestAccount = 'ospite';

LiteRun _hostGhost(LiteHero hero, {double damageTaken = 0}) {
  final source =
      LiteRun(
        seed: 52337,
        hero: hero,
        weapon: LiteWeapon.guanti,
        playerCount: 2,
      )..addCoopFighter(
        _guestAccount,
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.guanti,
      );
  return LiteRun.fromJson({
      ...source.toJson(),
      'hp': 0,
      'ghosts': [
        [0, damageTaken, 0, 0, 0, 0, 0],
      ],
    })
    ..position = _origin
    ..enemies.clear()
    ..obstacles.clear();
}

LiteEnemy _intangible(int id, double x, double y) =>
    LiteEnemy(id, LiteEnemyKind.slime, Point(x, y), 100)..clashRemaining = 9;

void main() {
  test('host ghost punch hits an intangible enemy for two via left click', () {
    final run = _hostGhost(LiteHero.evasore);
    final front = _intangible(800, 16, 15);
    final back = _intangible(801, 14, 15);
    run.enemies.addAll([back, front]);

    expect(run.attack(_aim), isTrue);
    expect(front.hp, 98);
    expect(back.hp, 100);
    expect(run.ghostStatus()!.punchRemaining, 1);
    expect(run.ghostStatus()!.punchPose, 1);
    expect(run.attack(_aim), isFalse);
    expect(front.hp, 98);
  });

  test(
    'right click ghost talent has distinct geometry and hits intact phases',
    () {
      final run = _hostGhost(LiteHero.evasore);
      final hit = _intangible(800, 19, 15);
      final outside = _intangible(801, 19, 18);
      run.enemies.addAll([hit, outside]);

      expect(run.ghostTalentName(), 'Varco spettrale');
      expect(run.special(_aim), isTrue);
      expect(hit.hp, 68);
      expect(outside.hp, 100);
      expect(run.ghostStatus()!.talentRemaining, 16);
      expect(run.ghostStatus()!.talentPose, 1);
      expect(run.special(_aim), isFalse);
      expect(hit.hp, 68);

      final artillery = _hostGhost(LiteHero.granScostumato);
      final center = _intangible(802, 20, 15);
      final flank = _intangible(803, 20, 17);
      final beforeBlast = _intangible(804, 16, 15);
      artillery.enemies.addAll([center, flank, beforeBlast]);

      expect(artillery.ghostTalentName(), 'Cannonata del trapasso');
      expect(artillery.special(center.position), isTrue);
      expect(center.hp, 57);
      expect(flank.hp, 57);
      expect(beforeBlast.hp, 100);
      expect(flank.stunned, greaterThan(0));
      expect(artillery.ghostStatus()!.talentRemaining, 24);
    },
  );

  test('guest ghost attacks use guest hero, cooldown and network input', () {
    final source =
        LiteRun(
          seed: 52337,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.guanti,
          playerCount: 2,
        )..addCoopFighter(
          _guestAccount,
          'Ospite',
          LiteHero.ashley,
          LiteWeapon.guanti,
        );
    final oldGuest = source.coopFighters.single..hp = 0;
    final run = LiteRun.fromJson({
      ...source.toJson(),
      'ghosts': [
        [oldGuest.id, 100.5, 0, 0, 0, 0, 0],
      ],
    });
    final guest = run.coopFighters.single..position = _origin;
    final foe = _intangible(800, 16, 15);
    run.enemies
      ..clear()
      ..add(foe);
    run.obstacles.clear();

    expect(run.ghostTalentName(guest), 'Molla dell’aldilà');
    expect(run.ghostPunch(_aim), isFalse);
    expect(run.ghostTalent(_aim), isFalse);
    run.setCoopControls(
      _guestAccount,
      const Point(0, 0),
      _aim,
      attack: true,
      dodge: true,
    );

    expect(foe.hp, 51);
    expect(run.ghostStatus(guest)!.punchRemaining, 2);
    expect(run.ghostStatus(guest)!.talentRemaining, 36);
    expect(guest.hp, 0);
    expect(run.ghostStatus(), isNull);

    final restored = LiteRun.fromJson(run.toJson());
    final saved = restored.ghostStatus(restored.coopFighters.single)!;
    expect(saved.damageTaken, 100.5);
    expect(saved.punchRemaining, 2);
    expect(saved.talentRemaining, 36);
  });

  test('every hero has a spectral talent that damages intangible enemies', () {
    const hiresTalent = 'Esplosione del trapasso';
    final names = <String>{};
    for (final hero in LiteHero.values) {
      final run = _hostGhost(hero);
      final foe = _intangible(800, 16, 15);
      run.enemies.add(foe);
      final name = run.ghostTalentName();
      expect(name == hiresTalent, hero == LiteHero.hires, reason: hero.name);
      names.add(name);
      expect(run.ghostTalent(foe.position), isTrue, reason: hero.name);
      expect(foe.hp, lessThan(100), reason: hero.name);
      expect(
        run.ghostStatus()!.talentRemaining,
        inInclusiveRange(16, 28),
        reason: hero.name,
      );
    }
    expect(names, hasLength(23));
    expect(names, contains('Taglio dietro il velo'));
    expect(names, contains('Tela del sepolcro'));
  });

  test('Hires detonates the spectral talent at the marked point', () {
    final run = _hostGhost(LiteHero.hires);
    final alongsideMark = _intangible(800, 21, 16);
    final nextToCaster = _intangible(801, 16, 15);
    final outsideMark = _intangible(802, 21, 19);
    run.enemies.addAll([alongsideMark, nextToCaster, outsideMark]);

    expect(run.ghostTalent(const Point(21, 15)), isTrue);
    expect(alongsideMark.hp, 61);
    expect(nextToCaster.hp, 100);
    expect(outsideMark.hp, 100);
    expect(run.ghostStatus()!.talentRemaining, 21);
  });

  test(
    'invalid input is ignored and solid stone blocks the punch and talent',
    () {
      final run = _hostGhost(LiteHero.ashley);
      final enemy = _intangible(800, 16.7, 15);
      run.enemies.add(enemy);
      run.obstacles.add(LiteObstacle(15.85, 14, .35, 2));

      expect(run.ghostPunch(const Point(double.nan, 15)), isFalse);
      expect(run.ghostTalent(const Point(15, double.infinity)), isFalse);
      expect(run.ghostStatus()!.punchRemaining, 0);
      expect(run.ghostStatus()!.talentRemaining, 0);
      expect(run.ghostPunch(_aim), isTrue);
      expect(run.ghostTalent(_aim), isTrue);
      expect(enemy.hp, 100);
    },
  );

  for (final guestAttacks in [false, true]) {
    for (final age in [2.99, 3.0]) {
      test(
        'double punch and talent switch off at 3 s (guest: $guestAttacks, age: $age)',
        () {
          final original = _hostGhost(LiteHero.evasore);
          final source = original.coopFighters.single;
          final frame = original.toJson();
          if (guestAttacks) {
            frame['hp'] = original.maxHp;
            ((frame['fighters'] as List).single as Map)['hp'] = 0;
          }
          frame['ghosts'] = [
            [guestAttacks ? source.id : 0, 0, 0, 0, 0, 0, 0, false, age],
          ];
          final run = LiteRun.fromJson(frame)
            ..obstacles.clear()
            ..enemies.clear()
            ..position = _origin;
          final actor = guestAttacks ? run.coopFighter(_guestAccount)! : null;
          if (actor != null) {
            actor.position = _origin;
            run.setCoopControls(
              _guestAccount,
              const Point(0, 0),
              _aim,
              attack: false,
            );
          }
          final target = LiteEnemy(
            801,
            LiteEnemyKind.slime,
            const Point(16, 15),
            150,
          )..clashRemaining = 9;
          run.enemies.add(target);
          final multiplier = age < 3 ? 2 : 1;
          expect(run.ghostPunch(_aim, actor), isTrue);
          expect(target.hp, 150 - 2 * multiplier);
          expect(run.ghostTalent(_aim, actor), isTrue);
          expect(target.hp, 150 - (32 + 2) * multiplier);
        },
      );
    }
  }
}
