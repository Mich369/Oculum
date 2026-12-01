import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const home = Point<double>(14, 10);

LiteRun watchRun({bool watch = true, bool guests = false}) {
  final base = LiteRun(
    seed: 251,
    hero: LiteHero.brigantePet,
    weapon: LiteWeapon.spadoneBrigante,
    explorationRoutes: false,
    playerCount: guests ? 2 : 1,
  )
    ..position = home
    ..obstacles.clear()
    ..enemies.clear()
    ..fauna.clear();
  if (guests) {
    base.addCoopFighter('watch', 'Ospite', LiteHero.brigantePet, LiteWeapon.spadoneBrigante);
  }
  final frame = base.toJson(includeEffects: true);
  if (watch) {
    frame['secretRelics'] = {guests ? 'watch' : '': ['pocketWatch']};
  }
  return LiteRun.fromJson(frame);
}

void proceed(LiteRun run, double time) {
  final frames = (time * 120).ceil();
  for (var i = 0; i < frames; i++) run.step(time / frames);
}

void main() {
  test('l’Open arresta un boss e accoda i colpi anche al ripristino', () {
    final run = watchRun();
    final boss = LiteEnemy(801, LiteEnemyKind.granScostumato, const Point(17, 10), 4000)
      ..stunned = 110
      ..cooldown = 74;
    run.enemies.add(boss);
    expect(run.useOpen(boss.position), isTrue);
    expect(run.pocketWatchRemaining, 3);
    expect(boss.hp, 4000);
    final origin = boss.position;
    run.projectiles.add(LiteProjectile(position: const Point(15, 10),
      direction: const Point(1, 0), speed: 22, remaining: 5,
      damage: 50, ownerCanHeal: false, sourceCloneId: 1901));
    proceed(run, 2.75);
    expect(boss.hp, 4000);
    expect(boss.position, origin);
    expect(boss.cooldown, 74);
    final recovered = LiteRun.fromJson(run.toJson(includeEffects: true));
    final copy = recovered.enemies.single;
    expect(copy.hp, 4000);
    proceed(run, .30);
    proceed(recovered, .30);
    expect(run.pocketWatchActive, isFalse);
    expect(recovered.pocketWatchActive, isFalse);
    expect(boss.hp, lessThan(3910));
    expect(copy.hp, closeTo(boss.hp, .01));
    expect(copy.position.distanceTo(boss.position), lessThan(.01));
    expect(boss.position, isNot(origin));
  });

  test('solo un colpo nemico in arrivo a due metri viene rallentato', () {
    double distance({required bool watch, required bool towards, bool hostile = true}) {
      final run = watchRun(watch: watch);
      run.enemies.add(
        LiteEnemy(802, LiteEnemyKind.costrutto, const Point(25, 17), 500)
          ..stunned = 45,
      );
      const start = Point<double>(12.4, 10);
      final shot = LiteProjectile(position: start,
        direction: Point<double>(towards ? 1 : -1, 0),
        speed: 10, remaining: 6, damage: 12, fromEnemy: hostile);
      run.projectiles.add(shot);
      proceed(run, .08);
      return shot.position.distanceTo(start);
    }
    final normal = distance(watch: false, towards: true);
    expect(distance(watch: true, towards: true), closeTo(normal * .42, .01));
    expect(distance(watch: true, towards: false), closeTo(normal, .01));
    expect(distance(watch: true, towards: true, hostile: false), closeTo(normal, .01));
  });

  test('un detentore ospite attiva una sola stasi con il suo Open', () {
    final run = watchRun(guests: true);
    final guest = run.coopFighter('watch')!;
    run.enemies.add(
      LiteEnemy(803, LiteEnemyKind.costrutto, const Point(23, 17), 500)
        ..stunned = 45,
    );
    expect(run.hasSecretRelic(LiteSecretRelic.pocketWatch), isFalse);
    expect(run.hasSecretRelic(LiteSecretRelic.pocketWatch, guest), isTrue);
    expect(run.setCoopControls('watch', const Point(0, 0), const Point(23, 17),
      attack: false, open: true), isTrue);
    expect(run.pocketWatchRemaining, 3);
    proceed(run, .50);
    run.setCoopControls('watch', const Point(0, 0), const Point(23, 17),
      attack: false, open: true);
    expect(run.pocketWatchRemaining, closeTo(2.5, .02));
  });
}
