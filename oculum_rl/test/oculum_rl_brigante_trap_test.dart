import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  test(
    'la Brigante schiva una sola trappola per stanza e salva il consumo',
    () {
      final baseline = LiteRun(
        seed: 251,
        hero: LiteHero.brigantePet,
        weapon: LiteWeapon.spadoneBrigante,
        difficulty: LiteDifficulty.difficile,
        explorationRoutes: true,
        suspendedRoutes: true,
      );
      final run = LiteRun.fromJson(
        baseline.toJson()
          ..['stage'] = LiteRun.finalStage
          ..['thirdRoom'] = LiteThirdAct.rooms.length
          ..['thirdRoute'] = 2
          ..['stageClear'] = true
          ..['victorious'] = true
          ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
      );
      expect(run.enterSecretAct(), isTrue);
      final trap = run.floorTraps.firstWhere(
        (trap) => run.floorSectorAt(trap.position) != null,
      );
      final sector = run.floorSectorAt(trap.position);
      final other = run.floorTraps.firstWhere(
        (other) =>
            run.floorSectorAt(other.position) != null &&
            run.floorSectorAt(other.position) != sector,
      );
      run.enemies.clear();
      run.obstacles.clear();
      run.position = trap.position;
      run.aim = const Point(1, 0);
      final initial = run.hp;
      run.step(.01);
      expect(run.hp, initial);
      expect(run.invulnerable, isTrue);
      final save = run.toJson(includeEffects: true);
      expect(save['briganteTrapRooms'], [
        [0, sector!.name],
      ]);
      expect(save['invulnerability'], closeTo(2, .02));

      final loaded = LiteRun.fromJson({
        ...save,
        'floorContactTraps': [],
        'invulnerability': 0,
        'burstTime': 0,
      });
      loaded.obstacles.clear();
      loaded.enemies.clear();
      loaded.position = trap.position;
      loaded.step(.01);
      expect(loaded.hp, lessThan(initial));

      final reloaded = LiteRun.fromJson({
        ...save,
        'floorContactTraps': [],
        'invulnerability': 0,
        'burstTime': 0,
      });
      reloaded.obstacles.clear();
      reloaded.enemies.clear();
      reloaded.position = other.position;
      reloaded.step(.01);
      expect(reloaded.hp, initial);
      expect(reloaded.invulnerable, isTrue);
      expect(reloaded.toJson()['briganteTrapRooms'], hasLength(2));
    },
  );
}
