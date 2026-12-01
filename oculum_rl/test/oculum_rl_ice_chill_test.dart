import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _arrive({LiteHero hero = LiteHero.duplicatore, LiteHero? companion}) {
  final base = LiteRun(
    seed: 251,
    hero: hero,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.difficile,
    playerCount: companion == null ? 1 : 2,
  );
  final run = LiteRun.fromJson(
    base.toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
  );
  if (companion != null) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', companion, LiteWeapon.arco),
      isTrue,
    );
  }
  expect(run.enterSecretAct(), isTrue);
  while (!run.inFrozenBiome) {
    while (!run.stageClear) {
      for (final enemy in run.enemies) {
        enemy.hp = 0;
      }
      run.step(.065);
    }
    run.position = run.portalPosition;
    expect(run.advance(), isTrue);
  }
  run.enemies.clear();
  run.fauna.clear();
  run.obstacles.clear();
  return run;
}

void _idle(LiteRun run, int ticks) {
  for (var tick = 0; tick < ticks; tick++) {
    if (tick % 10 == 0 && run.coopFighters.isNotEmpty) {
      run.setCoopControls(
        'ospite',
        const Point(0, 0),
        run.coopFighter('ospite')!.position + const Point(1, 0),
        attack: false,
        dodge: false,
      );
    }
    run.step(.05);
  }
}

void main() {
  test(
    'Gelo dopo la scenetta, distanza ridotta e sblocco dopo tre secondi',
    () {
      final run = _arrive();
      _idle(run, 114);
      expect(run.iceMovementScale(), 1);
      _idle(run, 8);
      expect(run.iceChillRemaining(), 3);
      final before = run.position;
      run.step(.05, move: const Point(1, 0), walk: true);
      expect(run.position.distanceTo(before), closeTo(.12, .01));
      for (var tick = 0; tick < 60; tick++) {
        run.step(.05, move: const Point(1, 0), walk: true);
      }
      expect(run.iceMovementScale(), 1);
    },
  );

  test('Pyrel, Brigante e meccanici mantengono il passo; vale per ospite', () {
    for (final hero in [
      LiteHero.pyrel,
      LiteHero.brigantePet,
      LiteHero.polloMeccanico,
      LiteHero.dronePostea,
      LiteHero.ragnoSaldatore,
    ]) {
      final run = _arrive(hero: hero, companion: LiteHero.duplicatore);
      _idle(run, 122);
      expect(run.iceMovementScale(), 1, reason: hero.name);
      final guest = run.coopFighter('ospite')!;
      expect(run.iceMovementScale(guest), .75, reason: hero.name);
    }
  });

  test('Checkpoint conserva la durata residua e i salvataggi vecchi partono puliti', () {
    final run = _arrive(companion: LiteHero.evasore);
    _idle(run, 122);
    run.step(.05, move: const Point(1, 0));
    final frame = run.toJson(includeEffects: true);
    final restored = LiteRun.fromJson(frame);
    expect(
      restored.iceChillRemaining(),
      closeTo(run.iceChillRemaining(), 1e-8),
    );
    final guest = restored.coopFighter('ospite')!;
    expect(restored.iceChillRemaining(guest), 3);
    final legacy = LiteRun.fromJson({...frame}..remove('iceChill'));
    expect(legacy.iceChillRemaining(), 0);
  });
}
