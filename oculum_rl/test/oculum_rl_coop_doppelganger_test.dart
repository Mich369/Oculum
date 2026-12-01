import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _masked({required LiteHero host, bool targetGuest = false}) {
  final run = LiteRun(
    seed: 196,
    hero: host,
    weapon: LiteWeapon.guanti,
    biome: LiteBiome.campo,
    explorationRoutes: true,
    suspendedRoutes: false,
    playerCount: 3,
  );
  run.addCoopFighter('near', 'Vicino', LiteHero.lithra, LiteWeapon.guanti);
  run.addCoopFighter(
    'original',
    'Originale',
    LiteHero.ashley,
    LiteWeapon.guanti,
  );
  run
    ..position = const Point(8.3, 11)
    ..aim = const Point(1, 0);
  run.coopFighter('near')!.position = const Point(19, 11);
  final source = run.coopFighter('original')!..position = const Point(28, 18);
  run.obstacles.clear();
  run.fauna.clear();
  run.enemies
    ..clear()
    ..add(
      LiteEnemy(9120, LiteEnemyKind.ombra, const Point(6.3, 11), 140)
        ..mirror = LiteMirrorBuild(
          hero: source.hero,
          weapon: source.weapon,
          slots: [],
          quantities: [],
          learned: {},
          oculum: 10,
          damage: 6,
          shield: 0,
          playerId: source.id,
        ),
    );
  final frame = run.toJson(includeEffects: true);
  (frame['enemies'] as List).single['coopImpostor'] = {
    'target': targetGuest ? run.coopFighter('near')!.id : 0,
  };
  final loaded = LiteRun.fromJson(frame);
  loaded.obstacles.clear();
  return loaded;
}

void _frames(LiteRun run, int frames) {
  for (var i = 0; i < frames; i++) {
    run.step(.016);
  }
}

void main() {
  test('la Brigante rende rossa la barra ai compagni entro 15 m', () {
    final run = _masked(host: LiteHero.brigantePet, targetGuest: true);
    final mimic = run.enemies.single;
    final near = run.coopFighter('near')!;
    final far = run.coopFighter('original')!;
    expect(run.coopImpostorUndercover(mimic), isTrue);
    expect(run.coopImpostorFools(mimic, far.id), isTrue);
    expect(run.coopImpostorHint(), isNull);
    _frames(run, 1);
    expect(run.coopImpostorHint(), 'Sento puzza di menzogne viventi.');
    expect(run.coopImpostorHint(near), isNull);
    expect(run.coopImpostorFools(mimic, 0), isFalse);
    expect(run.coopImpostorFools(mimic, near.id), isFalse);
    expect(run.coopImpostorFools(mimic, far.id), isTrue);
    final guestFrame = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(
      guestFrame.coopImpostorFools(
        guestFrame.enemies.firstWhere(guestFrame.isCoopImpostor),
        near.id,
      ),
      isFalse,
    );
    expect(
      guestFrame.coopImpostorFools(
        guestFrame.enemies.firstWhere(guestFrame.isCoopImpostor),
        far.id,
      ),
      isTrue,
    );
  });

  test(
    'guardarlo annulla l’opportunità; il colpo alle spalle scopre la copia',
    () {
      final run = _masked(host: LiteHero.evasore);
      final enemy = run.enemies.single;
      run.aim = const Point(-1, 0);
      final initialLife = run.hp;
      _frames(run, 26);
      expect(run.hp, initialLife);
      expect(run.coopImpostorUndercover(enemy), isTrue);
      run.aim = const Point(1, 0);
      _frames(run, 25);
      expect(run.coopImpostorUndercover(enemy), isFalse);
      expect(initialLife - run.hp, closeTo(36, 1e-8));
      final fresh = LiteRun.fromJson(run.toJson());
      expect(
        fresh.coopImpostorUndercover(
          fresh.enemies.firstWhere(fresh.isCoopImpostor),
        ),
        isFalse,
      );
      expect(
        fresh.enemies.firstWhere(fresh.isCoopImpostor).mirror!.hero,
        LiteHero.ashley,
      );
    },
  );
}
