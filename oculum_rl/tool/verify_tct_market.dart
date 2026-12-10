import 'dart:convert';
import 'dart:math';

import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/game/oculum_lite_tct_catalog.dart';
import 'package:oculum_rl/game/oculum_lite_tct_match.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';

void check(bool value, String reason) {
  if (!value) throw StateError(reason);
}

const master = '1';
const guestSlot = '2';

void main() {
  var now = DateTime.utc(2026, 12, 1, 13);
  const campaignProgress = OculumLiteProgress(bestClearedFloor: 20);
  final profileBefore = campaignProgress.encode();
  final campaign = LiteRun(
    seed: 319,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.spadaScudo,
  )..obser = 619;
  final campaignBefore = jsonEncode(campaign.toJson());
  var run = LiteTctCombat.open(
    LiteTctMatch.start(
      id: 'real-market',
      hostSlot: master,
      mode: LiteTctMode.local,
      now: now,
      admitted: [
        LiteTctCatalog.admission(master, campaignProgress),
        LiteTctCatalog.admission(guestSlot, const OculumLiteProgress()),
      ],
    ),
    const {
      master: (
        name: 'Primo',
        hero: LiteHero.duplicatore,
        weapon: LiteWeapon.spadaScudo,
      ),
      guestSlot: (
        name: 'Secondo',
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
      ),
    },
    seed: 319,
  );

  LiteCoopFighter guest() => run.coopFighter(guestSlot)!;
  LiteTctMatch match() => run.tctMatch!;
  var sawSpiral = false;
  void step(double duration) {
    final frames = (duration * 60).ceil();
    for (var i = 0; i < frames; i++) {
      now = now.add(const Duration(milliseconds: 17));
      run.advanceTct(now, seconds: 1 / 60);
      sawSpiral |= run.projectiles.any(
        (shot) =>
            shot.kind == LiteProjectileKind.spiral &&
            shot.sourceCloneId == null,
      );
    }
  }

  LiteTctPurchase? buy(
    String shop,
    String item,
    String nonce, {
    String slot = guestSlot,
  }) => run.buyTctOffer(slot, shop, item, nonce, now);

  void reload() {
    run = LiteRun.fromJson(
      jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
          as Map<String, dynamic>,
    );
  }

  void hitGuest() {
    run.position = const Point(8, 10);
    guest()
      ..position = const Point(9, 10)
      ..hp = 1
      ..shield = 0;
    check(run.attack(guest().position), 'Real melee input rejected');
    step(.9);
  }

  check(
    buy('classic', 'potion', 'fight-phase') == null,
    'Purchase allowed during first fight',
  );
  hitGuest();
  check(
    match().phase == LiteTctPhase.shopping && guest().hp == 0,
    'Live combat did not reach first market for an eliminated guest',
  );
  check(match().balanceOf(guestSlot) == 300, 'Defeat reward did not arrive');
  check(
    run.tctOfferPrice(guestSlot, 'classic', 'potion') == 12,
    'A defeated participant could not buy a potion for later',
  );
  check(
    buy('classic', 'potion', 'potion-1')?.price == 12,
    'Could not stock the potion',
  );
  check(
    buy('merchant', 'token', 'token-1')?.price == 180 && guest().supply.token,
    'Could not buy the guest’s native revival token',
  );
  check(
    run.tctOfferPrice(guestSlot, 'merchant', 'token') == null &&
        run.tctOfferPrice(master, 'merchant', 'token') == 180,
    'A held token must block a second copy, and a rival keeps the base price',
  );
  check(
    buy('forge', 'tempra', 'forge-1')?.price == 17 &&
        guest().supply.forgeRank(LiteWeapon.arco) == 1,
    'Tempra did not improve the equipped bow',
  );
  check(
    buy('art', 'artLinfa', 'art-1')?.price ==
        run.restPrice(LiteRestItem.artLinfa),
    'Could not buy the guest Art',
  );
  check(
    guest().supply.hasGrimoire &&
        guest().supply.knowsArt(LiteLearnedArt.linfa) &&
        run.activeArt(guest()) == LiteLearnedArt.linfa,
    'Art was not learned/equipped',
  );
  check(
    run.supply.forgeRank(LiteWeapon.arco) == 0 &&
        !run.supply.token &&
        !run.supply.knowsArt(LiteLearnedArt.linfa) &&
        run.tctPotionCount(master) == 0,
    'Guest effects leaked into the host',
  );
  check(
    match().balanceOf(guestSlot) == 11 && match().balanceOf(master) == 200,
    'Buyer and opponent Obser are not independent',
  );
  check(
    !run.useTctPotion(guestSlot) && run.tctPotionCount(guestSlot) == 1,
    'A potion was consumed before the round reset',
  );
  check(
    buy('classic', 'potion', 'potion-1') == null &&
        buy('merchant', 'spirale', 'poor') == null &&
        buy('merchant', 'irideAttrazione.rank1', 'no-team-buff', slot: master) ==
            null &&
        buy('classic', 'unregistered-item', 'unknown') == null &&
        buy('classic', 'potion', 'intruder', slot: 'outside') == null,
    'Duplicate, effectless, unwalleted or non-admitted order was accepted',
  );
  check(
    LiteTctCatalog.isCatalogOffer('forge', 'lenteGittata.rank1') &&
        !LiteTctCatalog.isCatalogOffer('merchant', 'lenteGittata.rank1'),
    'Network registry validation mismatched the catalog',
  );
  final hostReach = run.weaponReach(LiteWeapon.arco);
  final guestReach = run.weaponReach(LiteWeapon.arco, guest());
  check(
    buy('forge', 'lenteGittata.rank2', 'skip-rank', slot: master) == null &&
        buy('forge', 'lenteGittata.rank1', 'lens', slot: master)?.price == 43 &&
        (run.weaponReach(LiteWeapon.arco) / hostReach - 1.04).abs() < .0001 &&
        run.weaponReach(LiteWeapon.arco, guest()) == guestReach,
    'Paid lens bonus must apply to the buyer only',
  );
  check(
    buy('tavern', 'tisana', 'tea', slot: master) != null &&
        buy('merchant', 'spirale', 'spiral', slot: master) != null,
    'Common buyer-local passives were not available',
  );

  reload();
  check(
    run.tctPotionCount(guestSlot) == 1 &&
        guest().supply.token &&
        guest().supply.knowsArt(LiteLearnedArt.linfa) &&
        guest().supply.forgeRank(LiteWeapon.arco) == 1,
    'Market checkpoint lost buyer effects',
  );
  now = now.add(const Duration(minutes: 10));
  step(1 / 60);
  check(
    match().currentFight?.round == 2 && guest().hp == guest().maxHp,
    'Second round failed to reset life',
  );
  check(
    !run.useTctPotion(guestSlot) && run.tctPotionCount(guestSlot) == 1,
    'A full-health user consumed an item by mistake',
  );
  guest().hp = guest().maxHp * .5;
  final oldHostLife = run.hp;
  check(
    run.useTctPotion(guestSlot) &&
        (guest().hp - guest().maxHp * .75).abs() < .001 &&
        run.hp == oldHostLife &&
        run.tctPotionCount(guestSlot) == 0,
    'Combat potion did not add precisely 25% of buyer maximum',
  );
  reload();
  check(
    run.tctPotionCount(guestSlot) == 0 && !run.useTctPotion(guestSlot),
    'Used potion was duplicated after reconnect',
  );

  run.oculum = 0;
  step(.20);
  check(
    run.oculum >= .09999 && !guest().supply.fed(LiteRestItem.tisana, run.stage),
    'Tea did not regenerate buyer Oculum during TCT',
  );
  hitGuest();
  check(
    match().currentFight?.round == 2 &&
        !guest().supply.token &&
        (guest().hp - guest().maxHp * .35).abs() < .01,
    'Token did not revive buyer at 35% before elimination',
  );
  run.position = const Point(4, 3);
  guest().position = const Point(31, 19);
  step(6.05);
  check(sawSpiral, 'Bought spiral was not active in a fight');
  hitGuest();
  check(
    match().phase == LiteTctPhase.shopping && guest().hp == 0,
    'Guest was not eliminated after token was consumed',
  );
  check(
    buy('classic', 'potion', 'potion-1') == null,
    'Stale first-round purchase was replayed in the second market',
  );
  check(
    buy('classic', 'potion', 'potion-2')?.price == 12 &&
        run.tctPotionCount(guestSlot) == 1,
    'Valid second-market order was rejected',
  );
  check(
    buy('merchant', 'sigilloDelRiflusso.rank1', 'sigil', slot: master)?.price ==
        72,
    'Riflusso was unavailable to the qualifying buyer',
  );
  reload();
  check(
    (run.weaponReach(LiteWeapon.arco) / hostReach - 1.04).abs() < .0001 &&
        run.weaponReach(LiteWeapon.arco, guest()) == guestReach,
    'Reload lost isolated paid rank',
  );
  check(
    run.tctOfferPrice(guestSlot, 'merchant', 'token') == 225 &&
        run.tctOfferPrice(master, 'merchant', 'token') == 180,
    'Reopened market must restore the buyer’s own price and leave rivals at base price',
  );
  final guestBalance = match().balanceOf(guestSlot);
  final masterBalance = match().balanceOf(master);
  check(
    buy('merchant', 'token', 'token-1') == null &&
        buy('merchant', 'token', 'token-2')?.price == 225 &&
        run.tctOfferPrice(master, 'merchant', 'token') == 180 &&
        buy('merchant', 'token', 'first-master-token', slot: master)?.price ==
            180,
    'A new order must settle at the owner’s quote while a replay is rejected',
  );
  reload();
  check(
    buy('merchant', 'token', 'token-2') == null &&
        match().balanceOf(guestSlot) == guestBalance - 225 &&
        match().balanceOf(master) == masterBalance - 180 &&
        guest().supply.token &&
        run.supply.token,
    'Repeat orders must leave both wallets and token ownership consistent',
  );
  now = now.add(const Duration(minutes: 10));
  step(1 / 60);
  final beforeOpen = run.shield;
  final otherShield = guest().shield;
  check(
    run.useOpen(guest().position) &&
        run.shield == beforeOpen + 3 &&
        guest().shield == otherShield,
    'Riflusso shield leaked to opponent',
  );
  check(
    jsonEncode(campaign.toJson()) == campaignBefore &&
        campaignProgress.encode() == profileBefore,
    'Match market changed campaign save or profile',
  );

  print(
    const JsonEncoder.withIndent('  ').convert({
      'eliminatedBuyer': true,
      'potion': {
        'storedAtFullReset': true,
        'healingFraction': .25,
        'restoredAfterUse': true,
      },
      'token': {
        'healthOnRevive': .35,
        'beforeElimination': true,
        'sameBuyerSecondPrice': 225,
        'rivalFirstPrice': 180,
        'replayRejectedAfterRestore': true,
      },
      'forging': {'weapon': 'arco', 'rank': 1},
      'art': {'learned': 'linfa', 'activeOnBuyer': true},
      'privatePaidBonuses': {'lens': .04, 'riflusso': 3},
      'teaRegenerates': true,
      'spiralActive': true,
      'duplicateOrdersAndUnsupportedRejected': true,
      'campaignUnchanged': true,
    }),
  );
}

