import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';

const _dt = 1 / 120;
const _accelerator = LiteReysercthMod.acceleratore;
const _extender = LiteReysercthMod.estensore;

void main() {
  test('the original Raysertch workshop is reachable by walking', () {
    final run = _scene();
    final station = run.reysercthPosition!;
    for (final target in <Point<double>>[
      const Point(31.25, 32.15),
      const Point(24, 32.15),
      const Point(22.5, 30.5),
      station,
    ]) {
      for (
        var step = 0;
        step < 460 && run.position.distanceTo(target) > .12;
        step++
      ) {
        run.advanceFrame(_dt, move: target - run.position, walk: true);
      }
      expect(
        run.position.distanceTo(target),
        lessThanOrEqualTo(.12),
        reason: 'Seed 72241: $target da ${run.position}',
      );
    }
    expect(run.canSpeakToReysercth(), isTrue);
  });

  test(
    'the two paid offers use the actual buyer wallet and stay exclusive',
    () {
      final run = _scene(party: 2);
      expect(LiteReysercthMod.forSale, [_accelerator, _extender]);
      final station = run.reysercthPosition!;
      final guest = run.coopFighters.single;
      run.position = guest.position = station;
      _keepConnected(run, guest);
      run.obser = 59;
      guest.obser = 75;
      expect(run.raysertchPrice(), 60);
      expect(run.acceptReysercthMod(_accelerator, null), isFalse);
      expect(run.obser, 59);
      expect(
        run.acceptReysercthMod(LiteReysercthMod.propulsore, guest),
        isFalse,
      );
      expect(run.acceptReysercthMod(_extender, guest), isTrue);
      expect(guest.obser, 15);
      expect(run.obser, 59);
      expect(run.supply.reysercthMod, isNull);
      expect(run.acceptReysercthMod(_accelerator, guest), isFalse);
      final copied = _reload(run);
      expect(copied.coopFighters.single.supply.reysercthMod, _extender);
      expect(copied.coopFighters.single.obser, 15);
    },
  );

  test(
    'Acceleratore speeds up the firing cadence and extends a normal dash',
    () {
      final plain = _scene();
      final upgraded = _scene()..obser = 60;
      upgraded.position = upgraded.reysercthPosition!;
      expect(upgraded.acceptReysercthMod(_accelerator, null), isTrue);
      for (final run in [plain, upgraded]) {
        run.position = const Point(93, 26.5);
        expect(run.attack(const Point(108, 26.5)), isTrue);
      }
      final normalFrame = _nextShot(plain);
      final quickerFrame = _nextShot(upgraded);
      expect(quickerFrame, lessThan(normalFrame));
      expect(upgraded.attributeAttackSpeed(), closeTo(1.15, .001));
      for (final run in [plain, upgraded]) {
        run.projectiles.clear();
        expect(run.dash(const Point(107, 26.5)), isTrue);
        _advance(run, 38);
      }
      final normalDistance = plain.position.x - 93;
      final longerDistance = upgraded.position.x - 93;
      expect(longerDistance, closeTo(normalDistance * 1.20, .04));
      expect(upgraded.dash(const Point(108, 26.5)), isFalse);
      expect(_reload(upgraded).supply.reysercthMod, _accelerator);
    },
  );

  test(
    'Estensore extends weapon reach and the actual projectile by 20 percent',
    () {
      final plain = _scene();
      final upgraded = _scene()..obser = 60;
      upgraded.position = upgraded.reysercthPosition!;
      expect(upgraded.acceptReysercthMod(_extender, null), isTrue);
      for (final run in [plain, upgraded]) {
        run.position = const Point(93, 26.5);
        expect(run.attack(const Point(108, 26.5)), isTrue);
        _firstShot(run);
      }
      expect(
        upgraded.weaponReach(LiteWeapon.spadaScudo),
        closeTo(plain.weaponReach(LiteWeapon.spadaScudo) * 1.20, .001),
      );
      expect(
        upgraded.projectiles.single.remaining -
            plain.projectiles.single.remaining,
        closeTo(LiteWeapon.arco.range * .20, .001),
      );
      expect(upgraded.attributeAttackSpeed(), plain.attributeAttackSpeed());
    },
  );

  test(
    'a true Scientist defeat discounts present fighters once across reload',
    () {
      var run = _scene(party: 3);
      run.stageClear = true;
      run.achievements.add(LiteMegaPolloCombat.defeatKey);
      run = LiteRun.fromJson(
        run.toJson(includeEffects: true)
          ..['position'] = [186.0, 27.0]
          ..['posteaOrganization'] = [run.inputArena, 3],
      );
      final inside = run.coopFighter('guest-1')!
        ..position = const Point(186, 26);
      final outside = run.coopFighter('guest-2')!
        ..position = const Point(108, 27);
      _keepConnected(run, inside);
      _keepConnected(run, outside);
      expect(run.raysertchPrice(), 60);
      run.advanceFrame(_dt);
      final scientist =
          run.enemies.singleWhere(
              (enemy) => enemy.kind == LiteEnemyKind.scienziatoPazzo,
            )
            ..hp = 6
            ..cooldown = 100;
      expect(run.attack(scientist.position), isTrue);
      _advance(run, 105);
      expect(scientist.hp, 0);
      expect(run.posteaScientistDefeated, isTrue);
      expect(run.raysertchPrice(), 42);
      expect(run.raysertchPrice(inside), 42);
      expect(run.raysertchPrice(outside), 60);
      final profile = OculumLiteProgress.decode(
        const OculumLiteProgress().recordRun(run).encode(),
      ).record(-1, {});
      expect(profile.raysertchScientistVictory, isTrue);
      final next = _scene(party: 2);
      next.carryRaysertchVictory(profile.raysertchScientistVictory);
      expect(next.posteaScientistDefeated, isFalse);
      expect(next.raysertchPrice(), 42);
      expect(next.raysertchPrice(next.coopFighters.single), 60);
      expect(next.supply.reysercthMod, isNull);
      run = _reload(run);
      final station = run.reysercthPosition!;
      final returning = run.coopFighter('guest-1')!;
      returning
        ..position = station
        ..obser = 75;
      run
        ..position = station
        ..obser = 42;
      _keepConnected(run, returning);
      expect(run.raysertchPrice(returning), 42);
      for (var read = 0; read < 5; read++) {
        expect(run.raysertchPrice(), 42);
      }
      expect(run.acceptReysercthMod(_accelerator, null), isTrue);
      expect(run.obser, 0);
      expect(run.acceptReysercthMod(_extender, returning), isTrue);
      expect(returning.obser, 33);
      expect(run.acceptReysercthMod(_accelerator, returning), isFalse);
      expect(run.raysertchPrice(run.coopFighter('guest-2')), 60);
    },
  );

  test('legacy free implants retain their own effects without a new sale', () {
    final baseline = _scene();
    final checkpoint = baseline.toJson()
      ..['supplies'] = {'reysercthMod': 'propulsore'};
    final legacy = LiteRun.fromJson(checkpoint);
    legacy
      ..position = legacy.reysercthPosition!
      ..obser = 100;
    expect(legacy.supply.reysercthMod, LiteReysercthMod.propulsore);
    expect(legacy.maxHp, closeTo(baseline.maxHp * 1.08, .001));
    expect(legacy.weaponDamage, closeTo(baseline.weaponDamage * 1.08, .001));
    expect(legacy.acceptReysercthMod(_extender, null), isFalse);
    expect(legacy.obser, 100);
  });
}

LiteRun _scene({int party = 1}) {
  final run =
      LiteRun(
          seed: 72241,
          biome: LiteBiome.postea,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          explorationRoutes: true,
          suspendedRoutes: true,
          playerCount: party,
        )
        ..enemies.clear()
        ..projectiles.clear();
  for (var i = 1; i < party; i++) {
    expect(
      run.addCoopFighter(
        'guest-$i',
        'Ospite $i',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
  }
  return run;
}

void _keepConnected(LiteRun run, LiteCoopFighter guest) => run.setCoopControls(
  guest.account,
  const Point(0, 0),
  guest.position,
  attack: false,
);

LiteRun _reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

int _firstShot(LiteRun run) {
  for (var frame = 1; frame < 140; frame++) {
    run.advanceFrame(_dt);
    if (run.projectiles.isNotEmpty) return frame;
  }
  throw StateError('Nessuna freccia emessa');
}

void _advance(LiteRun run, int frames) {
  for (var frame = 0; frame < frames; frame++) {
    run.advanceFrame(_dt);
  }
}

int _nextShot(LiteRun run) {
  for (var frame = 1; frame < 140; frame++) {
    run.advanceFrame(_dt);
    if (run.attack(const Point(108, 26.5))) return frame;
  }
  throw StateError('Il recupero del colpo non termina');
}
