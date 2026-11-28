import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _hostStart = Point<double>(12, 10);
const _aim = Point<double>(14.5, 10);

LiteRun _arena(LiteHero hero, {int party = 1}) =>
    LiteRun(
        seed: 13531,
        hero: hero,
        weapon: LiteWeapon.arco,
        playerCount: party,
        explorationRoutes: false,
      )
      ..position = _hostStart
      ..enemies.clear()
      ..obstacles.clear()
      ..fauna.clear();

void _tick(LiteRun run, double seconds) {
  for (var i = 0; i < (seconds * 120).round(); i++) {
    run.step(1 / 120);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Solrel fields a bundled 4-by-3 expressive body atlas', () async {
    final art = OculumLiteArena.bestiaryBodies[LiteEnemyKind.solrel]!;
    final content = await rootBundle.load(art.assetName);
    expect(content.lengthInBytes, greaterThan(10000));
  });

  test('three actual hits persist across reload and produce a gold seal', () {
    var run = _arena(LiteHero.solrel);
    run.enemies.add(
      LiteEnemy(2201, LiteEnemyKind.slime, _aim, 650)..cooldown = 10,
    );
    expect(run.weapon, LiteWeapon.armamentoNaturale);
    expect(run.attack(_aim), isTrue);
    _tick(run, .70);
    expect(run.enemies.single.hp, lessThan(650));
    expect(run.enemies.single.stunned, 0);
    expect(run.attack(_aim), isTrue);
    _tick(run, .70);
    expect(run.enemies.single.stunned, 0);

    run = LiteRun.fromJson(run.toJson());
    expect(run.weapon, LiteWeapon.armamentoNaturale);
    expect(run.attack(_aim), isTrue);
    _tick(run, .27);
    expect(run.enemies.single.stunned, greaterThan(.65));
    expect(
      run.combatImpacts.any(
        (impact) =>
            impact.target == LiteImpactTarget.bestiaryCast &&
            impact.life == LiteBestiaryCue.gold.index + 1,
      ),
      isTrue,
    );
  });

  test('only the guest that lands the kill receives Solrel', () {
    final run = _arena(LiteHero.evasore, party: 2);
    run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.guanti);
    final guest = run.coopFighter('ospite')!
      ..position = const Point(13.45, 10)
      ..cooldown = 0;
    run.enemies.add(
      LiteEnemy(2202, LiteEnemyKind.solrel, _aim, 1)..cooldown = 10,
    );
    expect(
      run.setCoopControls('ospite', const Point(0, 0), _aim, attack: true),
      isTrue,
    );
    _tick(run, .40);
    expect(
      run.unlockedHeroesFor(guest.hero, guestAccount: 'ospite'),
      contains(LiteHero.solrel),
    );
    expect(run.unlockedHeroesFor(run.hero), isNot(contains(LiteHero.solrel)));
  });
}
