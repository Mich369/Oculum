import '../services/oculum_lite_progress.dart';
import 'oculum_lite_run.dart';
import 'oculum_lite_tct_match.dart';

enum LiteTctShop {
  classic,
  postea,
  tavern,
  forge,
  merchant,
  seer,
  art,
  bounty,
  rarePets;

  String get label => switch (this) {
    classic => 'Mercante',
    postea => 'Armaiola di Postea',
    tavern => LiteRestStation.tavern.label,
    forge => LiteRestStation.forge.label,
    merchant => LiteRestStation.merchant.label,
    seer => LiteRestStation.seer.label,
    art => LiteRestStation.art.label,
    bounty => LiteBountyContract.vendorLabel,
    rarePets => LiteRarePetVendor.label,
  };

  static LiteTctShop? read(String id) =>
      values.where((shop) => shop.name == id).firstOrNull;
}

enum LiteTctOfferKind {
  potion,
  dodgeUpgrade,
  classicWeapon,
  signatureWeapon,
  restItem,
  paidMarketRank,
  bountyContract,
  rarePet,
}

class LiteTctOffer {
  const LiteTctOffer._({
    required this.shop,
    required this.id,
    required this.kind,
    required this.label,
    this.weapon,
    this.restItem,
    this.contract,
    this.pet,
    this.rank,
  });

  final LiteTctShop shop;
  final String id, label;
  final LiteTctOfferKind kind;
  final LiteWeapon? weapon;
  final LiteRestItem? restItem;
  final LiteBountyContract? contract;
  final LiteCompanion? pet;
  final int? rank;

  String? get description => switch (kind) {
    LiteTctOfferKind.potion => 'Recuperi il 25% della Vita.',
    LiteTctOfferKind.dodgeUpgrade => '+1 carica di schivata.',
    LiteTctOfferKind.bountyContract => contract!.talent,
    LiteTctOfferKind.restItem when restItem == LiteRestItem.spiedino =>
      'Recuperi 18 Resistenza una volta per scontro, dopo averne spesa almeno 18.',
    LiteTctOfferKind.restItem ||
    LiteTctOfferKind.paidMarketRank => restItem!.effect,
    _ => null,
  };
}

class LiteTctCatalog {
  static final _stock = <LiteTctOffer>[
    const LiteTctOffer._(
      shop: LiteTctShop.classic,
      id: 'potion',
      kind: LiteTctOfferKind.potion,
      label: 'Foglia di Linfa Viva',
    ),
    const LiteTctOffer._(
      shop: LiteTctShop.classic,
      id: 'dodgeUpgrade',
      kind: LiteTctOfferKind.dodgeUpgrade,
      label: 'Schivata potenziata',
    ),
    for (final (shop, weapons) in [
      (LiteTctShop.classic, LiteWeapon.starters),
      (LiteTctShop.postea, LiteRun.shopWeaponsFor(LiteBiome.postea)),
      (LiteTctShop.forge, LiteForgeFusion.signatureStock),
    ])
      for (final weapon in weapons)
        LiteTctOffer._(
          shop: shop,
          id: 'weapon.${weapon.name}',
          kind: shop == LiteTctShop.forge
              ? LiteTctOfferKind.signatureWeapon
              : LiteTctOfferKind.classicWeapon,
          label: weapon.label,
          weapon: weapon,
        ),
    for (final item in LiteRestItem.values)
      // These offers only work in the campaign.
      if (item != LiteRestItem.perdonoMadreNatura &&
          item != LiteRestItem.radarSegreto &&
          item != LiteRestItem.occhioAnima &&
          item.station != LiteRestStation.relics)
        for (final rank
            in LitePaidMarket.containsBoost(item)
                ? const <int?>[1, 2, 3]
                : const <int?>[null])
          LiteTctOffer._(
            shop: LiteTctShop.read(item.station.name)!,
            id: rank == null ? item.name : '${item.name}.rank$rank',
            kind: rank == null
                ? LiteTctOfferKind.restItem
                : LiteTctOfferKind.paidMarketRank,
            label: rank == null ? item.label : '${item.label} · Rango $rank',
            restItem: item,
            rank: rank,
          ),
    for (final contract in LiteBountyContract.values)
      LiteTctOffer._(
        shop: LiteTctShop.bounty,
        id: contract.name,
        kind: LiteTctOfferKind.bountyContract,
        label: contract.label,
        contract: contract,
      ),
    for (final pet in LiteRarePetVendor.catalogPets)
      LiteTctOffer._(
        shop: LiteTctShop.rarePets,
        id: pet.name,
        kind: LiteTctOfferKind.rarePet,
        label: pet.label,
        pet: pet,
      ),
  ];

  static final _byShop = {
    for (final shop in LiteTctShop.values)
      shop: {
        for (final offer in _stock)
          if (offer.shop == shop) offer.id: offer,
      },
  };

  /// Call from the match authority after obtaining the admitted slot's profile.
  /// Optionally pass the fact that its authoritative campaign visit included
  /// Postea. Old profiles keep the item discoveries they can prove.
  static LiteTctAdmission admission(
    String slot,
    OculumLiteProgress progress, {
    String? profileAccount,
    bool hasConfirmedPosteaVisit = false,
  }) {
    final visited =
        progress.bestClearedFloor >= 0 ||
        progress.clearedFor(LiteDifficulty.moltoFacile) >= 1;
    final cleared = progress.clearedFor(LiteDifficulty.moltoFacile);
    final marketProgress = cleared > progress.bestClearedFloor + 1
        ? cleared
        : progress.bestClearedFloor + 1;
    final art = visited || progress.grimoire.learnedArts.isNotEmpty;
    final shops = {
      LiteTctShop.classic,
      if (visited) ...[
        LiteTctShop.tavern,
        LiteTctShop.forge,
        LiteTctShop.merchant,
        LiteTctShop.seer,
        LiteTctShop.bounty,
      ],
      if (art) LiteTctShop.art,
      if (hasConfirmedPosteaVisit ||
          progress.unlockedHeroes.contains(LiteHero.dronePostea))
        LiteTctShop.postea,
      if (LiteRarePetVendor.catalogPets.any(progress.discoveredPets.contains))
        LiteTctShop.rarePets,
    };
    return LiteTctAdmission(slot, {
      for (final shop in shops)
        shop.name: [
          for (final offer in _byShop[shop]!.values)
            if (_accessible(offer, progress, marketProgress)) offer.id,
        ],
    }, profileAccount: profileAccount);
  }

  static bool _accessible(
    LiteTctOffer offer,
    OculumLiteProgress progress,
    int marketProgress,
  ) => switch (offer.kind) {
    LiteTctOfferKind.paidMarketRank =>
      offer.rank! <=
          LitePaidMarket.rankLimitForProgress(offer.restItem!, marketProgress),
    LiteTctOfferKind.restItem =>
      offer.restItem != LiteRestItem.artCorruzione ||
          progress.grimoire.learnedArts.contains(LiteLearnedArt.corruzione),
    LiteTctOfferKind.signatureWeapon => _signatureUnlocked(
      offer.weapon!,
      progress,
    ),
    LiteTctOfferKind.bountyContract => progress.canPlay(offer.contract!.hero),
    LiteTctOfferKind.rarePet => progress.discoveredPets.contains(offer.pet),
    LiteTctOfferKind.classicWeapon =>
      offer.shop != LiteTctShop.postea ||
          _signatureUnlocked(offer.weapon!, progress),
    _ => true,
  };

  static bool _signatureUnlocked(
    LiteWeapon weapon,
    OculumLiteProgress progress,
  ) {
    final users = {
      for (final hero in LiteHero.values)
        if (!hero.bodyOnly && hero.fixedWeapon == weapon) hero,
      if (weapon == LiteWeapon.piccaVaitern) LiteHero.lupoDiVaitern,
      if (weapon == LiteWeapon.cheleRasvyr) LiteHero.rasvyr,
      if (weapon == LiteWeapon.vergaCorvina) LiteHero.curatorePeste,
    };
    // These are also ordinary stock, whatever the associated hero.
    if (LiteWeapon.starters.contains(weapon) ||
        LiteRestItem.values.any((item) => item.weapon == weapon)) {
      return true;
    }
    return users.isEmpty || users.any(progress.canPlay);
  }

  /// Validate a wire ID against the known registry. Profile gates are independent.
  static bool isCatalogOffer(String shop, String item) {
    final category = LiteTctShop.read(shop);
    return category != null && _byShop[category]!.containsKey(item);
  }

  static List<LiteTctShop> shopsOf(LiteTctMatch match) => [
    for (final shop in LiteTctShop.values)
      if (match.shopCatalog.containsKey(shop.name)) shop,
  ];

  static List<LiteTctOffer> offersOf(LiteTctMatch match, LiteTctShop shop) => [
    for (final entry in _byShop[shop]!.entries)
      if (match.shopCatalog[shop.name]?.contains(entry.key) ?? false)
        entry.value,
  ];

  static LiteTctOffer? resolve(
    LiteTctMatch match,
    LiteTctShop shop,
    String id,
  ) => match.shopCatalog[shop.name]?.contains(id) == true
      ? _byShop[shop]![id]
      : null;

  /// Read-only quotation. The scene and guest must belong to this match.
  /// The remainder of the purchase transaction belongs to the match authority.
  static int? quote({
    required LiteTctMatch match,
    required String slot,
    required LiteTctShop shop,
    required String item,
    required LiteRun matchScene,
    LiteCoopFighter? guest,
    bool permitsCompanions = false,
  }) {
    if (!match.canShop(slot, shop.name, item)) return null;
    final offer = resolve(match, shop, item);
    if (offer == null) return null;
    final scene = matchScene;
    final kit = guest?.supply ?? scene.supply;
    final hero = guest?.hero ?? scene.hero;
    final weapon = guest?.weapon ?? scene.weapon;
    final inventory = scene.forgeInventory(guest);
    final purchases = match.purchasesOf(slot);
    final canEquip = !hero.bodyOnly && hero != LiteHero.doppelganger;
    switch (offer.kind) {
      case LiteTctOfferKind.potion:
        final life = guest?.hp ?? scene.hp;
        return life < (guest?.maxHp ?? scene.maxHp)
            ? LiteRun.potionPrice
            : null;
      case LiteTctOfferKind.dodgeUpgrade:
        return hero == LiteHero.evasore ? LiteRun.dodgeUpgradePrice : null;
      case LiteTctOfferKind.classicWeapon:
        final blade = offer.weapon!;
        return canEquip && !inventory.contains(blade)
            ? LiteRun.standardWeaponPrice(blade)
            : null;
      case LiteTctOfferKind.signatureWeapon:
        final blade = offer.weapon!;
        return scene.hasWeaponArt(guest) &&
                canEquip &&
                !inventory.contains(blade)
            ? scene.signaturePrice(blade)
            : null;
      case LiteTctOfferKind.restItem:
        final supply = offer.restItem!;
        if (supply.art case final art?
            when kit.knowsArt(art) && kit.artTraining(art) >= 2) {
          return null;
        }
        final blade = supply.weapon;
        if (supply.meal && kit.receipts.contains(supply) ||
            supply.evolution && kit.rank(supply) >= 3 ||
            supply == LiteRestItem.token && kit.token ||
            supply == LiteRestItem.tempra &&
                (!scene.hasWeaponArt(guest) || kit.forgeRank(weapon) >= 12) ||
            blade != null && (!canEquip || inventory.contains(blade))) {
          return null;
        }
        if (supply == LiteRestItem.token) {
          final priorTokens = purchases
              .where((prior) => prior.shop == shop.name && prior.item == item)
              .length;
          return LiteRestItem.revivalTokenPrice(priorTokens);
        }
        return scene.restPrice(supply, fighter: guest);
      case LiteTctOfferKind.paidMarketRank:
        final supply = offer.restItem!;
        final next =
            purchases
                .where(
                  (prior) => _byShop[shop]![prior.item]?.restItem == supply,
                )
                .length +
            1;
        return offer.rank == next
            ? LitePaidMarket.priceForRank(supply, next - 1)
            : null;
      case LiteTctOfferKind.bountyContract:
        final upcoming = match.results.length + 1;
        final hasActiveContract = purchases.any(
          (prior) =>
              prior.shop == LiteTctShop.bounty.name &&
              upcoming <= prior.round + LiteBountyContract.duration,
        );
        return permitsCompanions && !hasActiveContract
            ? scene.bountyPrice(offer.contract!)
            : null;
      case LiteTctOfferKind.rarePet:
        final bought = purchases.any(
          (prior) => prior.shop == LiteTctShop.rarePets.name,
        );
        return permitsCompanions && !bought ? LiteRarePetVendor.price : null;
    }
  }
}
