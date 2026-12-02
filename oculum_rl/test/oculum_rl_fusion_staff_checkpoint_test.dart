import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'ospite';
const _staff = LiteWeapon.scettro;
const _primary = LiteWeapon.guanti;

LiteRun _atForge(bool guest) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: guest ? _primary : _staff,
    playerCount: guest ? 2 : 1,
    explorationRoutes: false,
  );
  if (guest) {
    expect(
      run.addCoopFighter(_account, 'Ospite', LiteHero.evasore, _staff),
      isTrue,
    );
    run.coopFighter(_account)!
      ..obser = 500
      ..ascensionDust = 1
      ..ownedWeapons.add(_primary);
  } else {
    run
      ..obser = 500
      ..ascensionDust = 1
      ..ownedWeapons.add(_primary);
  }
  return run
    ..enemies.clear()
    ..obstacles.clear()
    ..restHub = true
    ..stageClear = true;
}

LiteRun _reloadLegacyFusion(LiteRun run, bool guest) {
  final frame = jsonDecode(jsonEncode(run.toJson())) as Map<String, dynamic>;
  final owner = guest ? (frame['fighters'] as List).single as Map : frame;
  final kit = owner['supplies'] as Map;
  expect(kit.remove('fusionRevision'), 1);
  expect(kit['fusion'], [_primary.name, _staff.name]);
  expect(kit['forge'], {_staff.name: 1});
  return LiteRun.fromJson(frame);
}

void _completeFloor(LiteRun run) {
  run
    ..stageClear = true
    ..enemies.clear()
    ..fauna.clear()
    ..obstacles.clear()
    ..position = run.portalPosition;
}

LiteEnemy _placeTarget(LiteRun run, LiteCoopFighter? guest) {
  const at = Point<double>(10, 11);
  const foeAt = Point<double>(12, 11);
  run
    ..stageClear = false
    ..enemies.clear()
    ..fauna.clear()
    ..obstacles.clear()
    ..position = guest == null ? at : const Point(6, 11);
  if (guest != null) {
    guest.position = at;
    expect(
      run.setCoopControls(_account, const Point(0, 0), foeAt, attack: false),
      isTrue,
    );
  }
  final target = LiteEnemy(880, LiteEnemyKind.goblinColtello, foeAt, 150)
    ..cooldown = 30;
  run.enemies.add(target);
  return target;
}

void main() {
  for (final isGuest in [false, true]) {
    final actor = isGuest ? 'Ospite' : 'Host';
    test(
      '$actor mantiene tempra e scarica dello scettro fuso dopo i portali',
      () {
        var run = _atForge(isGuest);
        LiteCoopFighter? fighter() => run.coopFighter(_account);
        int obser() => fighter()?.obser ?? run.obser;
        final startObser = obser();
        final temper = run.weaponTemperOffer(fighter())!;
        expect(temper.members.single.weapon, _staff);
        expect(run.buyWeaponTemper(temper.stamp, fighter()), isTrue);
        expect(run.fuseWeapons(_primary, _staff, fighter()), isTrue);
        final charged = startObser - temper.price - LiteForgeFusion.fusionPrice;
        expect(obser(), charged);

        for (var stage = 1; stage <= 5; stage++) {
          _completeFloor(run);
          expect(
            isGuest
                ? run.advanceCoop(LiteBiome.campo)
                : run.advance(LiteBiome.campo),
            isTrue,
          );
          expect(run.stage, stage);
          if (stage == 2) run = _reloadLegacyFusion(run, isGuest);
          expect(run.fusedWeapon(fighter()), _staff);
          expect(run.effectiveForgeRank(_staff, fighter()), 1);
          expect(obser(), charged);
          // Crossing rooms keeps the original per-fighter staff cooldown.
          run
            ..enemies.clear()
            ..fauna.clear()
            ..stageClear = true;
          for (var i = 0; i < 36; i++) {
            run.step(.025);
          }
          final foe = _placeTarget(run, fighter());
          run.step(.02);
          expect(foe.shockRemaining, greaterThan(0), reason: 'Piano $stage');
          expect(foe.hp, lessThan(foe.maxHp));
        }

        _completeFloor(run);
        expect(run.enterRestHub(), isTrue);
        expect(run.splitWeapons(fighter()), isTrue);
        expect(run.fusedWeapon(fighter()), isNull);
        expect(run.effectiveForgeRank(_staff, fighter()), 1);
        expect(run.forgeInventory(fighter()).toSet(), {_primary, _staff});
        expect(obser(), charged);
        _completeFloor(run);
        expect(
          isGuest
              ? run.advanceCoop(LiteBiome.campo)
              : run.advance(LiteBiome.campo),
          isTrue,
        );
        final foe = _placeTarget(run, fighter());
        run.step(.02);
        expect(foe.shockRemaining, 0);
        expect(foe.hp, foe.maxHp);
      },
    );
  }
}
