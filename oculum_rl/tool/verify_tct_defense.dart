import 'dart:convert';
import 'dart:math';

import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/game/oculum_lite_tct_catalog.dart';
import 'package:oculum_rl/game/oculum_lite_tct_match.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';

void check(bool value, String reason) {
  if (!value) throw StateError(reason);
}

class Layer {
  Layer({required LiteHero hostHero, required bool upgradeBuyer}) {
    const profile = OculumLiteProgress(
      bestClearedFloor: 30,
      unlockedHeroes: {LiteHero.dronePostea},
    );
    final match = LiteTctMatch.start(
      id: 'private-$hostHero-$upgradeBuyer',
      hostSlot: 'host',
      mode: LiteTctMode.local,
      now: now,
      admitted: [
        LiteTctCatalog.admission('host', profile),
        LiteTctCatalog.admission('guest', const OculumLiteProgress()),
      ],
    );
    run = LiteTctCombat.open(match, {
      'host': (name: 'Primo', hero: hostHero, weapon: LiteWeapon.arco),
      'guest': (
        name: 'Secondo',
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
      ),
    }, seed: 319);
    guest.hp = 0;
    steps(.02);
    check(mode.phase == LiteTctPhase.shopping, 'First market did not open');
  }

  var now = DateTime.utc(2026, 12, 1, 13);
  late LiteRun run;
  LiteCoopFighter get guest => run.coopFighter('guest')!;
  LiteTctMatch get mode => run.tctMatch!;

  int? buy(String slot, String shop, String item) =>
      run.buyTctOffer(slot, shop, item, '$slot-$item', now)?.price;

  void steps(double seconds) {
    final frames = (seconds * 120).ceil();
    for (var i = 0; i < frames; i++) {
      final dt = seconds / frames;
      now = now.add(
        Duration(microseconds: (1000000 * dt).round().clamp(1, 1000000)),
      );
      run.advanceTct(now, seconds: dt);
    }
  }

  void nextRound() {
    now = now.add(const Duration(minutes: 10));
    steps(.02);
    check(mode.currentFight?.round == 2, 'Expected second round');
  }

  void reload() {
    run = LiteRun.fromJson(
      jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
          as Map<String, dynamic>,
    );
  }

  void prepareGuard() {
    run.position = const Point(8, 10);
    guest.position = const Point(9, 10);
    final ready = run.setCoopControls(
      'guest',
      const Point(0, 0),
      run.position,
      attack: false,
      block: true,
    );
    check(ready && guest.blocking, 'Guest’s real block input was not accepted');
  }

  void hitPoint(
    Point<double> target, {
    required double damage,
    bool fromGuest = false,
  }) {
    run.projectiles.add(
      LiteProjectile(
        position: target - const Point(.10, 0),
        direction: const Point(1, 0),
        speed: 10,
        remaining: 1.5,
        damage: damage,
        fromEnemy: false,
        ownerCanHeal: !fromGuest,
        sourceCloneId: fromGuest ? guest.id : null,
      ),
    );
    steps(.02);
  }

  void breakCover({required bool fromGuest}) {
    final cover = run.obstacles.first;
    final center = cover.center;
    run.position = center + Point(fromGuest ? 1.7 : -2.0, .35);
    guest.position = center + Point(fromGuest ? -2.0 : 1.7, .35);
    hitPoint(center, damage: 22, fromGuest: fromGuest);
    check(
      !run.obstacles.contains(cover),
      'Projectile did not break actual round cover',
    );
  }
}

void main() {
  final guarded = Layer(hostHero: LiteHero.dronePostea, upgradeBuyer: true);
  check(
    guarded.buy('guest', 'forge', 'impugnaturaDifensiva.rank1') == 67,
    'Personal grip purchase and price',
  );
  guarded.nextRound();
  guarded.prepareGuard();
  check(
    guarded.guest.maxBlockResistance == 108 &&
        guarded.run.maxBlockResistance == 100,
    'Guard bonus leaked into the rival',
  );
  guarded.hitPoint(guarded.guest.position, damage: 105);
  check(
    (guarded.guest.blockResistance - 3).abs() < .0001,
    'Expanded guard did not absorb 105',
  );
  guarded.reload();
  check(
    (guarded.guest.blockResistance - 3).abs() < .0001,
    'Restoring the 105 wear clipped it to a smaller campaign capacity',
  );

  final hostGuard = Layer(hostHero: LiteHero.evasore, upgradeBuyer: true);
  check(
    hostGuard.buy('host', 'forge', 'impugnaturaDifensiva.rank1') == 67,
    'Host could not buy Impugnatura',
  );
  hostGuard.nextRound();
  hostGuard.run.position = const Point(8, 10);
  hostGuard.guest.position = const Point(9, 10);
  hostGuard.run.setBlocking(true);
  hostGuard.hitPoint(hostGuard.run.position, damage: 105, fromGuest: true);
  check(
    (hostGuard.run.blockResistance - 3).abs() < .0001 &&
        hostGuard.guest.maxBlockResistance == 100,
    'Host grip affected the guest or host guard capacity is wrong',
  );
  hostGuard.reload();
  check(
    (hostGuard.run.blockResistance - 3).abs() < .0001,
    'Reload lost host guard wear above 100',
  );

  final outcomes = <String, Object>{};
  for (final gear in [false, true]) {
    final layer = Layer(hostHero: LiteHero.dronePostea, upgradeBuyer: gear);
    if (gear)
      check(
        layer.buy('guest', 'forge', 'impugnaturaDifensiva.rank1') == 67,
        'Cannot buy Impugnatura with a defeated slot',
      );
    layer.nextRound();
    layer.prepareGuard();
    final initialLife = layer.guest.hp;
    layer.hitPoint(layer.guest.position, damage: 10);
    check(layer.guest.hp == initialLife, 'Guard wear leaked to life');
    check(layer.run.useOpen(layer.guest.position), 'Drone Open input failed');
    if (gear) {
      check(
        layer.guest.hp == initialLife && layer.guest.night.stun == 0,
        'Expanded guard failed to prevent damage/stagger',
      );
    } else {
      check(
        layer.guest.hp == initialLife - 3 && layer.guest.night.stun > .7,
        'Base guard did not rupture and receive real Open stagger',
      );
    }
    outcomes[gear ? 'reinforced' : 'base'] = {
      'remainingLife': layer.guest.hp,
      'stun': layer.guest.night.stun,
      'remainingGuard': layer.guest.blockResistance,
    };
  }

  final defense = Layer(hostHero: LiteHero.evasore, upgradeBuyer: true);
  check(
    defense.buy('host', 'forge', 'sigilloDelloScudo.rank1') == 60 &&
        defense.buy('host', 'forge', 'sigilloDelloScudo.rank2') == 86 &&
        defense.buy('host', 'forge', 'bastione') == 45,
    'Opening shield quotes changed',
  );
  check(
    defense.buy('guest', 'forge', 'incisoDelleSchegge.rank1') == 79,
    'Shard quote changed',
  );
  check(
    defense.buy('guest', 'merchant', 'irideAttrazione.rank1') == null &&
        defense.buy('guest', 'tavern', 'spiedino') == null,
    'An offer with no match effect took money',
  );
  defense.reload();
  defense.nextRound();
  check(
    defense.run.shield == 19 && defense.guest.shield == 0,
    'Opening shield did not apply only to the buyer after reconnect',
  );
  final initialHost = defense.run.hp;
  final initialGuest = defense.guest.hp;
  defense.breakCover(fromGuest: false);
  check(
    defense.run.hp == initialHost &&
        defense.guest.hp == initialGuest &&
        defense.run.loot.isEmpty,
    'Regular cover leaked a reward or bought shards',
  );
  defense.run.position = const Point(8, 10);
  defense.guest.position = const Point(9, 10);
  defense.hitPoint(defense.run.position, damage: 23, fromGuest: true);
  check(
    defense.run.shield == 0 && defense.run.hp == initialHost - 4,
    'Real hit did not consume only buyer’s purchased shield',
  );
  check(
    defense.run.hitProtectionRemaining > .9,
    'Base life hit protection is missing',
  );
  final protectedLife = defense.run.hp;
  defense.breakCover(fromGuest: true);
  check(
    defense.run.hp == protectedLife && defense.guest.hp == initialGuest,
    'Shard attack bypassed temporary protection or hit owner',
  );
  defense.steps(LiteRun.lifeHitProtection + .1);
  defense.reload();
  check(
    defense.run.obstacles.length == 1,
    'Broken cover regenerated on checkpoint',
  );
  defense.breakCover(fromGuest: true);
  check(
    defense.run.hp == protectedLife - 5 &&
        defense.guest.hp == initialGuest &&
        defense.run.loot.isEmpty &&
        defense.run.obser == 0 &&
        defense.guest.obser == 0,
    'Buyer shards did not deal exactly 5 via the shared hit pipeline',
  );

  print(
    const JsonEncoder.withIndent('  ').convert({
      'guard': {
        'guestBonus': 8,
        'hostBonus': 0,
        'restoredWear': 105,
        'hostBuyerRestoredWear': 105,
        'outcomes': outcomes,
      },
      'openingShield': {'personal': 19, 'opponent': 0, 'soakedFromRealHit': 19},
      'cover': {
        'brokenByFixtureProjectile': 3,
        'privateDamage': 5,
        'ownerProtection': true,
        'hitProtection': true,
        'noCampaignLoot': true,
      },
      'noChargeForUnsupportedEffects': true,
    }),
  );
}
