import 'dart:math';

import 'package:oculum_rl/game/oculum_lite_run.dart';

import 'verify_tct_companions.dart' show Fixture, check;

bool near(double left, double right) => (left - right).abs() < .001;

Fixture onlyPet(LiteCompanion pet) {
  final layer = Fixture(pet: pet);
  check(
    layer.buy('guest', 'rarePets', pet.name)?.price == 180,
    'The canonical pet ${pet.name} is available at 180',
  );
  layer.nextRound();
  layer.run.position = const Point(3, 3);
  layer.guest.position = const Point(20, 13);
  layer.rival.position = const Point(25, 13);
  layer.guest.shield = layer.rival.shield = layer.run.shield = 0;
  layer.pet('guest')
    ..position = const Point(22, 13)
    ..cooldown = 0;
  return layer;
}

void moveGuest(Fixture layer) {
  final ok = layer.run.setCoopControls(
    'guest',
    const Point(1, 0),
    layer.guest.position + const Point(1, 0),
    attack: false,
  );
  check(ok, 'Owner can act');
}

void moveRival(Fixture layer) {
  final ok = layer.run.setCoopControls(
    'rival',
    const Point(1, 0),
    layer.rival.position + const Point(1, 0),
    attack: false,
  );
  check(ok, 'Rival can act');
}

void main() {
  ({double host, double guest, double guestTempo}) runPace(bool upgrade) {
    final layer = Fixture();
    for (final slot in ['host', 'guest']) {
      check(
        layer.buy(slot, 'rarePets', 'armadilloCompagno')?.price == 180,
        'Both players have one pet',
      );
    }
    if (upgrade) {
      check(
        layer.buy('guest', 'merchant', 'richiamoDellaSquadra.rank1')?.price ==
            52,
        'Rank 1 costs 52',
      );
    }
    layer.reload();
    layer.nextRound();
    layer.run.position = const Point(4, 4);
    layer.guest.position = const Point(25, 4);
    layer.rival.position = const Point(17, 15);
    final protected = layer.pet('host')
      ..position = const Point(3, 4)
      ..cooldown = 2;
    final improved = layer.pet('guest')
      ..position = const Point(24, 4)
      ..cooldown = 2;
    final a = protected.position;
    final b = improved.position;
    layer.steps(12);
    return (
      host: protected.position.distanceTo(a),
      guest: improved.position.distanceTo(b),
      guestTempo: 2 - improved.cooldown,
    );
  }

  final base = runPace(false);
  final boost = runPace(true);
  check(
    base.guest > 0 &&
        near(boost.host / base.host, 1) &&
        near(boost.guest / base.guest, 1.06) &&
        near(boost.guestTempo / base.guestTempo, 1.06),
    'Richiamo increases movement and damage recovery by 6% only for the buyer',
  );

  final lumin = onlyPet(LiteCompanion.lumin);
  final luminRival = lumin.rival.hp;
  final luminBuyer = lumin.guest.hp;
  lumin.steps(1);
  check(
    lumin.rival.hp < luminRival &&
        lumin.guest.hp == luminBuyer &&
        lumin.run.combatImpacts.any(
          (entry) =>
              entry.target == LiteImpactTarget.frontierCast &&
              entry.subjectId == lumin.pet('guest').id,
        ),
    'Lumin coil cue and damage',
  );
  lumin.reload(withEffects: false);
  lumin.pet('guest').cooldown = 10;
  final luminFrom = lumin.rival.position;
  moveRival(lumin);
  lumin.steps(1);
  final shockedDistance = lumin.rival.position.distanceTo(luminFrom);
  lumin.steps(120);
  final free = lumin.rival.position;
  moveRival(lumin);
  lumin.steps(1);
  final unshocked = lumin.rival.position.distanceTo(free);
  check(
    near(shockedDistance / unshocked, .70),
    'Electrical slow reduces real movement to 70%, including after checkpoint',
  );

  final mosca = onlyPet(LiteCompanion.moscaCompagna);
  mosca.rival.position = const Point(23, 13);
  final moscaLife = mosca.rival.hp;
  mosca.steps(1);
  check(
    mosca.rival.hp < moscaLife &&
        mosca.rival.night.stun >= .37 &&
        mosca.run.combatImpacts.any(
          (entry) =>
              entry.target == LiteImpactTarget.bestiaryCast &&
              entry.subjectId == mosca.pet('guest').id,
        ),
    'Mosca rings and actually stuns its opponent',
  );

  final saldino = onlyPet(LiteCompanion.saldino);
  saldino.run.position = const Point(26, 13.5);
  final saldinoHost = saldino.run.hp;
  final saldinoGuest = saldino.guest.hp;
  final saldinoRival = saldino.rival.hp;
  saldino.steps(1);
  check(
    saldino.rival.hp < saldinoRival &&
        saldino.run.hp < saldinoHost &&
        saldino.guest.hp == saldinoGuest,
    'Saldino arcs into two opponents without hitting its buyer',
  );

  final diva = onlyPet(LiteCompanion.divoramituMini);
  diva.steps(1);
  check(diva.pet('guest').burrowing, 'Divoramitù uses the real burrow pose');
  final planned = diva.pet('guest').burrowDestination!;
  diva.rival.position = const Point(24, 8);
  diva.reload();
  for (var i = 0; i < 180 && diva.run.divoramituFields.isEmpty; i++) {
    diva.steps(1);
  }
  check(
    diva.run.divoramituFields.length == 1 &&
        diva.run.divoramituFields.single.center.distanceTo(planned) < .001,
    'Divoramitù completes burrowing to the same point after reload',
  );
  final center = diva.run.divoramituFields.single.center;
  final ownerLife = diva.guest.hp;
  final rivalLife = diva.rival.hp;
  diva.pet('guest').cooldown = 10;
  diva.guest.position = diva.rival.position = center;
  diva.reload(withEffects: false);
  check(diva.run.divoramituFields.length == 1, 'One field after restore');
  final ownerFrom = diva.guest.position;
  final rivalFrom = diva.rival.position;
  moveGuest(diva);
  moveRival(diva);
  diva.steps(1);
  final ownerSpeed = diva.guest.position.distanceTo(ownerFrom);
  final rivalSpeed = diva.rival.position.distanceTo(rivalFrom);
  check(
    near(ownerSpeed / rivalSpeed, 1.40),
    'Only the purchaser gets +40% movement in their field',
  );
  final rim = center - const Point(1.7, 0);
  diva.rival.position = rim;
  moveRival(diva);
  diva.steps(1);
  check(
    near(diva.rival.position.distanceTo(rim) / rivalSpeed, .60),
    'The rival moves at 60% on the field rim',
  );
  diva.guest.position = diva.rival.position = center;
  diva.run.setCoopControls('guest', const Point(0, 0), center, attack: false);
  diva.run.setCoopControls('rival', const Point(0, 0), center, attack: false);
  for (var i = 0; i < 150 && diva.rival.hp == rivalLife; i++) {
    diva.steps(1);
  }
  check(
    diva.rival.hp < rivalLife && diva.guest.hp == ownerLife,
    'Field pulse damages the rival and never the buyer',
  );
  diva.guest.hp = 0;
  diva.steps(1);
  check(
    diva.run.divoramituFields.isEmpty &&
        diva.mode.currentFight?.round == 2 &&
        diva.companions('guest').isEmpty,
    'Owner KO immediately removes the field and the buyer’s pet',
  );

  print(
    'All five rare species exercised across the two harnesses. '
    'Richiamo buyer-only pace/attack ×1.06, Lumin real slowdown ×.70, '
    'Mosca stun, Saldino two rival links, '
    'Divoramitù field buyer ×1.40 / rival rim ×.60, rival-only pulse '
    'and checkpoint-based field lifetime.',
  );
}
