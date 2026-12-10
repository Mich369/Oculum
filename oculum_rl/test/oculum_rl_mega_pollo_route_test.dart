import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';

const _seed = 12;
const _approach = [
  Point<double>(31.25, 21.9),
  Point<double>(38, 21.9),
  Point<double>(38, 21.48),
  Point<double>(42.1, 21.48),
  Point<double>(44.65, 27),
  Point<double>(47.66, 33.8),
  Point<double>(46.7, 36.55),
  Point<double>(46.7, 40.45),
  Point<double>(45.2, 41.22),
  Point<double>(45.2, 43.20),
];
const _entry = Point<double>(45.2, 45.63);

LiteRun _newRun(int seed, {int players = 1}) => LiteRun(
  seed: seed,
  biome: LiteBiome.postea,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  difficulty: LiteDifficulty.moltoFacile,
  explorationRoutes: true,
  suspendedRoutes: true,
  playerCount: players,
);

LiteRun _saveAndRestore(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

Iterable<LiteEnemy> _denBosses(LiteRun run) =>
    run.enemies.where(run.isMegaPolloInDen);

void _walkTo(LiteRun run, Point<double> waypoint, {LiteCoopFighter? guest}) {
  for (var tick = 0; tick < 360; tick++) {
    final delta = waypoint - (guest?.position ?? run.position);
    if (delta.magnitude <= .12) {
      if (guest != null) {
        run.setCoopControls(
          guest.account,
          const Point(0, 0),
          waypoint,
          attack: false,
        );
      }
      return;
    }
    final direction = delta * (1 / delta.magnitude);
    if (guest == null) {
      run.step(.026, move: direction, walk: true);
    } else {
      expect(
        run.setCoopControls(
          guest.account,
          direction,
          waypoint,
          attack: false,
          slow: true,
        ),
        isTrue,
      );
      run.step(.026);
    }
  }
  fail('Cammino verso $waypoint da ${guest?.position ?? run.position}');
}

void _shoot(LiteRun run, LiteEnemy boss) {
  if (run.arrows == 0) {
    if (!run.reloading) run.beginReload();
    return;
  }
  run.attack(boss.position);
}

void main() {
  test(
    'Postea ordinary combat slots contain the den and retain 9% rare roll',
    () {
      var secretRooms = 0;
      var rareRooms = 0;
      var combatRooms = 0;
      var dens = 0;
      for (var seed = 1; seed <= 4096; seed++) {
        final world = _newRun(seed);
        if (world.hiddenTreasureRoute != null) secretRooms++;
        if (world.hiddenTreasureRare) rareRooms++;
        if (world.hiddenTreasureCombat) combatRooms++;
        if (world.hiddenTreasureRoute == LiteHiddenTreasureRoute.officina) {
          dens++;
          expect(world.hiddenTreasureCombat, isTrue);
          expect(world.hiddenTreasureRare, isFalse);
        }
      }
      expect(secretRooms, 4096);
      expect(dens, lessThan(combatRooms));
      expect(combatRooms / secretRooms, inInclusiveRange(.42, .50));
      expect(dens / 4096, inInclusiveRange(.06, .095));
      expect(rareRooms / secretRooms, inInclusiveRange(.075, .105));
    },
  );

  test('discovers and defeats the Mega Pollo from a natural Postea spawn', () {
    var run = _newRun(_seed);
    final spawn = run.position;
    final den = LiteHiddenTreasureRoute.officina;
    expect(run.hiddenTreasureRoute, den);
    expect(run.visibleSuspendedPlatforms, isNot(contains(den.chamber)));
    expect(run.visibleSuspendedPlatforms.any(den.bridge.contains), isFalse);
    expect(_denBosses(run), isEmpty);
    expect(run.achievements, isNot(contains(LiteMegaPolloCombat.defeatKey)));
    for (final waypoint in _approach) {
      _walkTo(run, waypoint);
    }
    expect(run.secretRoomRevealed, isFalse);
    expect(run.hiddenTreasureSupportUnder(0), isNotNull);
    expect(run.visibleSuspendedPlatforms, isNot(contains(den.chamber)));
    expect(_denBosses(run), isEmpty);

    _walkTo(run, _entry);
    expect(run.secretRoomRevealed, isTrue);
    expect(run.visibleSuspendedPlatforms, contains(den.chamber));
    var boss = _denBosses(run).single;
    final bossId = boss.id;
    expect(run.hiddenTreasureGuarded, isTrue);
    expect(
      run.floorChests.any((chest) => chest.position == den.chest),
      isFalse,
    );

    _walkTo(run, _approach.last);
    run = _saveAndRestore(run);
    expect(run.hiddenTreasureGuarded, isTrue);
    expect(_denBosses(run).single.id, bossId);
    _walkTo(run, _entry);
    boss = _denBosses(run).single;
    expect(boss.id, bossId);

    final attacks = <LiteMegaPolloAttack>{};
    var shot = false;
    var fractureRestored = false;
    for (var tick = 0; boss.hp > 0 && !run.hostDown && tick < 4800; tick++) {
      if (tick % 6 == 0) _shoot(run, boss);
      run.step(.016);
      if (boss.megaPolloCue case final cue?) attacks.add(cue.attack);
      shot |= run.projectiles.any((projectile) => !projectile.fromEnemy);
      if (boss.megaPolloPhase == 2 && !fractureRestored) {
        final fragments = run.megaPolloFragments(boss).toList();
        expect(fragments, hasLength(LiteMegaPolloCombat.shellFragmentCount));
        run = _saveAndRestore(run);
        boss = _denBosses(run).single;
        expect(boss.id, bossId);
        expect(boss.megaPolloPhase, 2);
        expect(run.megaPolloFragments(boss), orderedEquals(fragments));
        fractureRestored = true;
      }
    }
    expect(shot, isTrue);
    expect(attacks, isNotEmpty);
    expect(fractureRestored, isTrue);
    expect(
      boss.hp,
      0,
      reason: 'Vita rimasta giocatore ${run.hp}, boss ${boss.hp}',
    );
    expect(run.achievements, contains(LiteMegaPolloCombat.defeatKey));
    expect(run.hiddenTreasureGuarded, isFalse);
    _walkTo(run, den.chest);
    expect(run.openFloorChest(), isTrue);
    expect(run.secretRelics(), hasLength(1));
    expect(run.openFloorChest(), isFalse);

    _walkTo(run, _entry);
    for (final waypoint in _approach.reversed) {
      _walkTo(run, waypoint);
    }
    _walkTo(run, spawn);
    run = _saveAndRestore(run);
    expect(run.position.distanceTo(spawn), lessThanOrEqualTo(.12));
    expect(run.achievements, contains(LiteMegaPolloCombat.defeatKey));
    expect(run.hiddenTreasureGuarded, isFalse);
    expect(run.secretRelics(), hasLength(1));
    final progress = const OculumLiteProgress().recordRun(run);
    expect(
      OculumLiteProgress.decode(progress.encode()).megaPolloDefeated,
      isTrue,
    );
  });

  test('the Officina traps and Segugio stay on the playable side of its threshold', () {
    final run = _newRun(_seed, players: 2)..shield = 300;
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final guest = run.coopFighters.single;
    for (final waypoint in [..._approach, _entry]) {
      _walkTo(run, waypoint);
    }
    final den = LiteHiddenTreasureRoute.officina;
    final boss = _denBosses(run).single;
    run.position = const Point(45.2, 46.05);
    boss.position = const Point(45.3, 49.0);
    guest.position = const Point(45.2, 43.8);
    final nearby = guest.hp;
    void tickWithGuest(double elapsed) {
      expect(
        run.setCoopControls(
          guest.account,
          const Point(0, 0),
          boss.position,
          attack: false,
        ),
        isTrue,
      );
      run.step(elapsed);
    }

    boss
      ..hp = boss.maxHp / 2
      ..windup = 0
      ..cooldown = 0
      ..combatCycle = 4;
    for (var tick = 0; tick < 90 && boss.megaPolloCue == null; tick++) {
      tickWithGuest(.02);
    }
    final cue = boss.megaPolloCue;
    expect(
      cue?.attack,
      LiteMegaPolloAttack.uova,
      reason:
          'Mega ${boss.position} · Host ${run.position} · Guest ${guest.position}',
    );
    expect(cue, isNotNull);
    expect(cue!.eggMarks.length, inInclusiveRange(1, 4));
    expect(cue.eggMarks.every(den.chamber.contains), isTrue);
    var sawEgg = false;
    for (var tick = 0; tick < 140; tick++) {
      tickWithGuest(.016);
      final eggs = run.projectiles.where((shot) => shot.isMegaPolloEgg);
      sawEgg |= eggs.isNotEmpty;
      expect(eggs.every((egg) => den.chamber.contains(egg.position)), isTrue);
    }
    expect(sawEgg, isTrue);
    expect(guest.hp, nearby);

    boss
      ..windup = 0
      ..cooldown = 0
      ..combatCycle = 2;
    tickWithGuest(.02);
    expect(boss.megaPolloCue?.attack, LiteMegaPolloAttack.segugio);
    // The guest is the closest visible actor once the host leaves the locked aim,
    // yet lives on the approach platform outside the Officina.
    run.position = const Point(47.7, 49.0);
    var fired = false;
    for (var tick = 0; tick < 80; tick++) {
      tickWithGuest(.02);
      final projectiles = (run.toJson()['projectiles'] as List)
          .cast<Map<String, dynamic>>()
          .where(
            (shot) => shot['kind'] == LiteProjectileKind.megaPolloSegugio.name,
          );
      fired |= projectiles.isNotEmpty;
      expect(
        projectiles.every(
          (shot) => (shot['staffSeek'] as Map)['target'] != -guest.id - 2,
        ),
        isTrue,
      );
    }
    expect(fired, isTrue);
    expect(guest.hp, nearby);
  });

  test(
    'a guest discovers the southern den in a seed with southern parkour',
    () {
      final run = _newRun(33, players: 2);
      expect(
        run.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      final guest = run.coopFighter('guest')!;
      final spawn = guest.position;
      expect(run.hiddenTreasureRoute, LiteHiddenTreasureRoute.officina);
      for (final waypoint in _approach) {
        _walkTo(run, waypoint, guest: guest);
      }
      expect(run.secretRoomRevealed, isFalse);
      expect(run.hiddenTreasureSupportUnder(0), isNull);
      expect(run.hiddenTreasureSupportUnder(guest.id), isNotNull);
      _walkTo(run, _entry, guest: guest);
      final boss = _denBosses(run).single;
      expect(run.secretRoomRevealed, isTrue);
      expect(run.position.distanceTo(_entry), greaterThan(10));
      _walkTo(run, LiteHiddenTreasureRoute.officina.chest, guest: guest);
      for (var tick = 0; tick < 180 && boss.megaPolloCue == null; tick++) {
        run.step(.02);
      }
      expect(
        boss.megaPolloCue,
        isNotNull,
        reason: 'Mega ${boss.position} · Ospite ${guest.position}',
      );
      expect(boss.attackTarget!.distanceTo(guest.position), lessThan(1));
      _walkTo(run, _entry, guest: guest);
      for (final waypoint in _approach.reversed) {
        _walkTo(run, waypoint, guest: guest);
      }
      _walkTo(run, spawn, guest: guest);
      final restored = _saveAndRestore(run);
      expect(_denBosses(restored).single.id, boss.id);
      expect(
        restored.coopFighter('guest')!.position.distanceTo(spawn),
        lessThan(.12),
      );
    },
  );
}
