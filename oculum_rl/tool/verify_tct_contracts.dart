import 'dart:math';

import 'package:oculum_rl/game/oculum_lite_run.dart';

import 'verify_tct_companions.dart' show Fixture, check;

void main() {
  final results = <String, (int, double, bool, bool)>{};
  for (final contract in LiteBountyContract.values) {
    final arena = Fixture(extraHeroes: {contract.hero});
    final quote = arena.buy('guest', 'bounty', contract.name);
    check(
      quote?.price == contract.basePrice,
      'Canonical match price for ${contract.name}',
    );
    arena.nextRound();
    final actor = arena.bounty('guest');
    arena.run.position = const Point(3, 3);
    arena.guest.position = const Point(18, 12);
    actor
      ..position = const Point(23, 12)
      ..cooldown = 0;
    arena.rival
      ..position = Point(23 + min(3.0, actor.weapon.range * .67), 12)
      ..shield = 0;
    final before = arena.rival.hp;
    final owner = arena.guest.hp;
    var sawRelease = false;
    var sawWindup = false;
    for (var i = 0; i < 360; i++) {
      arena.steps(1, control: 'guest');
      sawRelease |= actor.weaponReleaseAge(arena.run.time) != null;
      sawWindup |= actor.weaponWindup > 0;
      if (sawRelease && arena.rival.hp < before) break;
    }
    check(
      arena.rival.hp < before && sawRelease && arena.guest.hp == owner,
      'Active weapon hit by ${contract.name} targeted another slot',
    );
    results[contract.name] = (
      quote!.price,
      before - arena.rival.hp,
      sawRelease,
      sawWindup,
    );
  }
  final cav = Fixture(extraHeroes: {LiteHero.cavaliereLunare});
  check(cav.buy('guest', 'bounty', 'cavaliere')?.price == 137, 'Hire knight');
  cav.nextRound();
  cav.run.position = const Point(3, 3);
  cav.guest.position = const Point(19, 13);
  cav.rival.position = const Point(24, 13);
  cav.bounty('guest').position = const Point(21, 13);
  cav.rival.shield = 0;
  Iterable<LiteClone> guards() => cav
      .companions('guest')
      .where((a) => a.companion == LiteCompanion.guardiaLunare);
  for (var i = 0; i < 80 && guards().length < 2; i++) {
    cav.steps(1);
  }
  check(guards().length == 2, 'The hireâ€™s native talent summons two guards');
  final ids = guards().map((guard) => guard.id).toSet();
  cav.reload();
  check(
    guards().map((guard) => guard.id).toSet().containsAll(ids) &&
        cav.companions('host').isEmpty &&
        guards().every((guard) => guard.ownerId == cav.bounty('guest').id),
    'The guards resume once under their buyer and contractor',
  );
  cav.bounty('guest')
    ..position = const Point(23, 12.5)
    ..cooldown = 10;
  cav.rival.position = const Point(24, 13);
  final guard = guards().first
    ..position = const Point(23, 13)
    ..cooldown = 0;
  guards().last.cooldown = 10;
  final life = cav.rival.hp;
  final sameSide = cav.guest.hp;
  cav.steps(1);
  check(
    guard.swing > 0 && cav.rival.hp < life && cav.guest.hp == sameSide,
    'The summoned guard swings and damages an opponent exactly like a real actor',
  );
  cav.bounty('guest').hp = 0;
  cav.steps(1);
  check(
    guards().every((guard) => guard.hp <= 0) && cav.guest.hp == sameSide,
    'The knightâ€™s KO stops both subordinate guards',
  );

  final bat = Fixture(extraHeroes: {LiteHero.vampiro});
  check(bat.buy('guest', 'bounty', 'vampiro')?.price == 124, 'Hire vampire');
  bat.nextRound();
  bat.run.position = const Point(3, 3);
  bat.guest.position = const Point(19, 12);
  bat.rival
    ..position = const Point(24, 12)
    ..weapon = LiteWeapon.guanti;
  bat.bounty('guest').position = const Point(22, 12);
  bat.run.setCoopControls(
    'rival',
    const Point(0, 0),
    bat.bounty('guest').position,
    attack: true,
  );
  for (var i = 0; i < 40 && bat.bounty('guest').night.bat == 0; i++) {
    bat.steps(1);
  }
  check(
    bat.bounty('guest').protected && bat.bounty('guest').night.bat > 0,
    'The vampire uses its native intangibility in response to a rival wind-up',
  );
  bat.reload();
  check(
    bat.bounty('guest').protected && bat.bounty('guest').night.bat > 0,
    'The bat form survives checkpoint',
  );

  print('Contract, canonical price, actual rival life lost, release, wind-up');
  for (final entry in results.entries) {
    print('${entry.key} ${entry.value}');
  }
  print(
    'Knight summons attack, resume and stop at KO. Bat responds to rival wind-up.',
  );
}
