import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_alert_dialogue.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _run() => LiteRun(
  seed: 251,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.spadaScudo,
)..position = const Point(16, 11);

void main() {
  for (final variant in LiteErrato.values) {
    test('The ${variant.label} defeat preserves its visual identity', () {
      final run = _run();
      run.obstacles.clear();
      final errato = LiteEnemy(
        581,
        LiteEnemyKind.scostubandito,
        const Point(17, 11),
        1,
      )..errato = variant;
      run.enemies
        ..clear()
        ..add(errato);

      expect(run.attack(errato.position), isTrue);
      expect(errato.hp, 0);
      expect(run.defeats.single.enemyKind, LiteEnemyKind.scostubandito);
      expect(run.defeats.single.fallenEnemy?.name, errato.name);

      final frame = run.toJson(includeEffects: true);
      final impact = (frame['impacts'] as List).cast<List>().singleWhere(
        (row) => row.first == LiteImpactTarget.defeat.index,
      );
      final traits = impact.last;
      expect(traits, isA<Map>());
      expect((traits as Map)['errato'], variant.name);

      final guest = LiteRun.fromJson(jsonDecode(jsonEncode(frame)));
      expect(guest.defeats.single.fallenEnemy?.name, errato.name);
      final roundTrip = (guest.toJson(includeEffects: true)['impacts'] as List)
          .cast<List>()
          .singleWhere((row) => row.first == LiteImpactTarget.defeat.index);
      expect((roundTrip.last as Map)['errato'], variant.name);

      impact.removeLast();
      final legacy = LiteRun.fromJson(jsonDecode(jsonEncode(frame)));
      expect(
        legacy.defeats.single.fallenEnemy?.name,
        LiteEnemyKind.scostubandito.label,
      );
    });
  }

  test('Goblin ranks use a goblin alert motif without a bandit recording', () {
    final run = _run()..time = 5;
    final snapshot = run.toJson(includeEffects: true);
    snapshot['alertSignals'] = {
      'room': run.inputArena,
      'cues': [
        [1, 4.0, LiteEnemyKind.goblinColla.name, null, false, null],
        [2, 4.0, LiteEnemyKind.reGoblin.name, null, false, null],
      ],
    };
    final lines = LiteRun.fromJson(snapshot).alertCalls.map(liteAlertDialogue);
    expect(lines.map((line) => line!.speaker), [
      LiteEnemyKind.goblinColla.label,
      LiteEnemyKind.reGoblin.label,
    ]);
    expect(lines.map((line) => line!.sound), [
      LiteAlertSound.goblin,
      LiteAlertSound.goblin,
    ]);
    expect(lines.map((line) => line!.voice), everyElement(isNull));
  });
}
