import 'dart:convert';
import 'dart:math';

import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/game/oculum_lite_tct_catalog.dart';
import 'package:oculum_rl/game/oculum_lite_tct_match.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';

void check(bool value, String reason) {
  if (!value) throw StateError(reason);
}

class Fixture {
  Fixture({
    LiteCompanion pet = LiteCompanion.armadilloCompagno,
    LiteTctMode mode = LiteTctMode.local,
    Set<LiteHero> extraHeroes = const {},
  }) {
    final catalog = OculumLiteProgress(
      bestClearedFloor: 30,
      unlockedHeroes: {LiteHero.pyrel, LiteHero.ashley, ...extraHeroes},
      discoveredPets: {pet, LiteCompanion.lumin},
    );
    final match = LiteTctMatch.start(
      id: 'companions-${pet.name}-${mode.name}',
      hostSlot: 'host',
      mode: mode,
      admitted: [
        LiteTctCatalog.admission('host', catalog, profileAccount: 'profile1'),
        LiteTctCatalog.admission(
          'guest',
          const OculumLiteProgress(),
          profileAccount: 'profile2',
        ),
        LiteTctCatalog.admission(
          'rival',
          const OculumLiteProgress(),
          profileAccount: 'profile3',
        ),
      ],
      now: now,
    );
    run = LiteTctCombat.open(match, {
      'host': (
        name: 'Primo',
        hero: LiteHero.duplicatore,
        weapon: LiteWeapon.arco,
      ),
      'guest': (
        name: 'Secondo',
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
      ),
      'rival': (name: 'Terzo', hero: LiteHero.evasore, weapon: LiteWeapon.arco),
    }, seed: 319);
    guest.hp = rival.hp = 0;
    steps(1);
    check(match.phase == LiteTctPhase.shopping, 'First market is protected');
  }

  late LiteRun run;
  var now = DateTime.utc(2026, 12, 1, 13);
  LiteTctMatch get mode => run.tctMatch!;
  LiteCoopFighter get guest => run.coopFighter('guest')!;
  LiteCoopFighter get rival => run.coopFighter('rival')!;

  LiteTctPurchase? buy(String owner, String shop, String item, [String? id]) =>
      run.buyTctOffer(owner, shop, item, id ?? '$owner-$item', now);

  Iterable<LiteClone> companions(String owner) =>
      run.clones.where((clone) => run.tctCompanionOwner(clone.id) == owner);

  LiteClone pet(String owner) =>
      companions(owner).singleWhere((clone) => clone.companion != null);

  LiteCoopFighter bounty(String owner) =>
      companions(owner).whereType<LiteCoopFighter>().single;

  void steps(int count, {String? control}) {
    for (var i = 0; i < count; i++) {
      if (control != null) {
        final buyer = run.coopFighter(control)!;
        run.setCoopControls(
          control,
          const Point(0, 0),
          buyer.position + const Point(1, 0),
          attack: false,
        );
      }
      now = now.add(const Duration(microseconds: 8333));
      run.advanceTct(now, seconds: 1 / 120);
    }
  }

  void nextRound() {
    now = now.add(mode.shoppingRemaining!);
    steps(1);
    check(mode.currentFight?.round == mode.results.length + 1, 'Round starts');
  }

  void reload({bool withEffects = true}) {
    run = LiteRun.fromJson(
      jsonDecode(jsonEncode(run.toJson(includeEffects: withEffects)))
          as Map<String, dynamic>,
    );
  }

  void shot(
    Point<double> target, {
    required int source,
    required double damage,
  }) {
    run.projectiles.add(
      LiteProjectile(
        position: target - const Point(.10, 0),
        direction: const Point(1, 0),
        speed: 10,
        remaining: 1.5,
        damage: damage,
        fromEnemy: false,
        ownerCanHeal: source == 0,
        sourceCloneId: source,
      ),
    );
  }
}

void main() {
  final f = Fixture(mode: LiteTctMode.online);
  const petName = 'armadilloCompagno';
  check(f.buy('host', 'rarePets', petName)?.price == 180, 'Host pet costs 180');
  check(
    f.buy('guest', 'rarePets', petName)?.price == 180 &&
        f.buy('guest', 'bounty', 'pyrel')?.price == 103,
    'Eliminated guest can buy both offers unlocked by another online profile',
  );
  check(
    f.buy('guest', 'rarePets', petName) == null &&
        f.buy('guest', 'rarePets', 'lumin') == null &&
        f.buy('guest', 'bounty', 'ashley') == null &&
        f.buy('guest', 'bounty', 'pyrel', 'alternate') == null &&
        f.mode.balanceOf('guest') == 17 &&
        f.run.clones.isEmpty,
    'No second companion from the same vendor or spawn in the market',
  );
  f.reload();
  final deadline = f.now.add(f.mode.shoppingRemaining!);
  check(
    f.run.buyTctOffer('rival', 'rarePets', petName, 'late', deadline) == null,
    'An order exactly at the market deadline is unavailable',
  );
  f.reload(withEffects: false);
  f.now = deadline;
  f.steps(1, control: 'guest');
  check(
    f.pet('host').ownerId == 0 &&
        f.pet('guest').ownerId == f.guest.id &&
        f.bounty('guest').ownerId == f.guest.id &&
        f.companions('rival').isEmpty &&
        f.run.clones.length == 3,
    'Same species and simultaneous contract keep separate owners',
  );
  final hostId = f.pet('host').id;
  final guestId = f.pet('guest').id;
  final bountyId = f.bounty('guest').id;
  f.reload();
  check(
    f.pet('host').id == hostId &&
        f.pet('guest').id == guestId &&
        f.bounty('guest').id == bountyId &&
        f.run.clones.length == 3,
    'Three purchase bindings survive without duplicating actors',
  );
  final bad = jsonDecode(jsonEncode(f.run.toJson())) as Map<String, dynamic>;
  for (final entry in bad['tctCompanions'] as List) {
    if ((entry as List)[0] == hostId) entry[0] = guestId;
  }
  var rejected = false;
  try {
    LiteRun.fromJson(bad);
  } on FormatException {
    rejected = true;
  }
  check(rejected, 'A duplicate or cross-owned actor binding is rejected');

  f.run.position = const Point(2, 2);
  f.guest.position = const Point(19, 9);
  f.rival.position = const Point(23, 9);
  f.guest.shield = f.rival.shield = 0;
  f.pet('host').position = const Point(3, 2);
  f.pet('guest').position = const Point(18, 8);
  f.bounty('guest').position = const Point(19, 9.5);
  final rivalLife = f.rival.hp;
  final ownerLife = f.guest.hp;
  var sawProjectile = false;
  var sawRelease = false;
  for (var i = 0; i < 220 && (!sawRelease || f.rival.hp == rivalLife); i++) {
    f.steps(1, control: 'guest');
    sawProjectile |= f.run.projectiles.any(
      (shot) => shot.sourceCloneId == bountyId,
    );
    sawRelease |= f.bounty('guest').weaponReleaseAge(f.run.time) != null;
  }
  check(
    sawProjectile &&
        sawRelease &&
        f.rival.hp < rivalLife &&
        f.guest.hp == ownerLife,
    'Pyrel aims, releases a real weapon projectile and hurts a rival only',
  );

  f.bounty('guest').position = const Point(3, 5);
  f.guest.position = const Point(20, 12);
  f.pet('guest').position = const Point(22, 12);
  f.rival.position = const Point(23, 12);
  f.pet('guest').cooldown = 10;
  f.run.projectiles.clear();
  for (var i = 0; i < 600 && f.rival.protected; i++) {
    f.steps(1, control: 'guest');
  }
  check(!f.rival.protected, 'Normal post-hit invulnerability elapsed');
  final beforeRoll = f.rival.hp;
  f.pet('guest').position = const Point(22, 12);
  f.rival.position = const Point(23, 12);
  f.pet('guest').cooldown = 0;
  f.steps(1, control: 'guest');
  check(
    f.pet('guest').swing > 0 &&
        f.rival.hp < beforeRoll &&
        f.guest.hp == ownerLife &&
        f.run.combatImpacts.any(
          (impact) =>
              impact.target == LiteImpactTarget.bestiaryCast &&
              impact.subjectId == guestId,
        ),
    'Armadillo uses its native roll cue and lands damage on the opponent',
  );

  f.pet('guest').position = const Point(18, 13);
  f.pet('guest').cooldown = 1;
  f.rival.position = const Point(22, 13);
  final petBefore = f.pet('guest').hp;
  f.shot(f.pet('guest').position, source: f.guest.id, damage: 700);
  f.steps(1, control: 'guest');
  check(f.pet('guest').hp == petBefore, 'Own attacks cannot hit owned pet');
  f.shot(f.pet('guest').position, source: f.rival.id, damage: 700);
  f.steps(1, control: 'guest');
  check(
    f
            .companions('guest')
            .where((clone) => clone.id == guestId)
            .every((p) => p.hp == 0) &&
        f.mode.currentFight?.round == 2,
    'Rival attacks can knock out the pet without ending the human fight',
  );
  f.reload(withEffects: false);
  check(
    !f
            .companions('guest')
            .any((clone) => clone.id == guestId && clone.hp > 0) &&
        f.run.tctCompanionOwner(guestId) == 'guest',
    'Fainted pet stays down and its saved attribution stays valid',
  );

  f.guest.hp = 0;
  final lifeBeforeOrphan = f.rival.hp;
  f.shot(f.rival.position, source: bountyId, damage: 700);
  f.steps(1);
  check(
    f.mode.currentFight?.round == 2 &&
        f.rival.hp == lifeBeforeOrphan &&
        f.companions('guest').isEmpty &&
        f.companions('host').length == 1,
    'Guest KO immediately dismisses the guest companions and stops their shots',
  );
  f.reload();
  check(
    f.companions('guest').isEmpty,
    'Eliminated owner cannot respawn an ally',
  );
  f.rival.hp = 0;
  f.steps(1);
  check(
    f.run.clones.isEmpty &&
        f.mode.phase == LiteTctPhase.shopping &&
        f.buy('guest', 'bounty', 'ashley') == null,
    'Intermission clears fighters and an active contract cannot be stacked',
  );
  check(
    f.buy('guest', 'merchant', 'richiamoDellaSquadra.rank1')?.price != null,
    'Owner can buy the personal escort boost',
  );
  f.reload();
  f.nextRound();
  check(
    f.pet('host').id != hostId &&
        f.pet('guest').id != guestId &&
        f.bounty('guest').id != bountyId &&
        f.run.clones.length == 3,
    'Final round reactivates each receipt once with fresh health',
  );
  f.guest.hp = 0;
  f.rival.hp = 0;
  f.steps(1);
  check(
    f.mode.phase == LiteTctPhase.completed &&
        f.run.clones.isEmpty &&
        f.mode.results.every((result) => result.winner == 'host') &&
        f.run.exp == 0 &&
        f.run.obser == 0 &&
        f.guest.obser == 0 &&
        f.run.achievements.isEmpty,
    'Only human slots settle rewards and the campaign stays unchanged',
  );
  f.reload();
  check(f.run.clones.isEmpty, 'No companion after match completion');
  print(
    'Actual online-mode authority simulation: same species, purchase prices, '
    'AI projectile/weapon release and pet roll damage, hostile versus friendly fire, '
    'owner and companion KOs, three checkpoints, intermission. No network used.',
  );
}
