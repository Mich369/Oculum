part of 'oculum_lite_run.dart';

typedef _LiteTctOrder = ({int price, void Function() apply});

extension LiteTctMarket on LiteRun {
  /// References admitted actors even after defeat. Their market permissions
  /// follow the match phase, independently of combat life points.
  int? tctOfferPrice(String slot, String shop, String item) =>
      _prepareTctOrder(slot, shop, item)?.price;

  /// Use exclusively on the match authority and authenticate the slot first.
  /// Prepare the effect before settlement and run it only for an accepted order.
  LiteTctPurchase? buyTctOffer(
    String slot,
    String shop,
    String item,
    String order,
    DateTime now,
  ) {
    final match = _tctMatch;
    if (match == null || !match.slots.contains(slot)) return null;
    match.advanceClock(authoritySlot: match.hostSlot, now: now);
    if (match.purchasesOf(slot).any((receipt) => receipt.order == order)) {
      return null;
    }
    final prepared = _prepareTctOrder(slot, shop, item);
    if (prepared == null) return null;
    final receipt = match.buy(
      authoritySlot: match.hostSlot,
      afterFight: match.results.last.fight,
      slot: slot,
      order: order,
      shop: shop,
      item: item,
      authoritativePrice: prepared.price,
      now: now,
    );
    if (receipt != null) prepared.apply();
    return receipt;
  }

  _LiteTctOrder? _prepareTctOrder(String slot, String shop, String item) {
    final match = _tctMatch;
    final category = LiteTctShop.read(shop);
    if (match == null || category == null || !match.canShop(slot, shop, item)) {
      return null;
    }
    final buyer = coopFighter(slot);
    if (slot != match.hostSlot && buyer == null) return null;
    final offer = LiteTctCatalog.resolve(match, category, item);
    if (offer == null) return null;

    // The full-life reset would erase healing bought in the market. A potion
    // stays in this match's inventory until the fighter actively uses it.
    if (offer.kind == LiteTctOfferKind.potion) {
      return (price: LiteRun.potionPrice, apply: _applyReceiptEffect);
    }
    final kit = buyer?.supply ?? supply;
    final effect = _tctShopEffect(offer, kit, buyer);
    if (effect == null) return null;
    final price = LiteTctCatalog.quote(
      match: match,
      slot: slot,
      shop: category,
      item: item,
      matchScene: this,
      guest: buyer,
      permitsCompanions: true,
    );
    return price == null ? null : (price: price, apply: effect);
  }

  // Potions and private bonuses are derived from accepted receipts.
  static void _applyReceiptEffect() {}

  void Function()? _tctShopEffect(
    LiteTctOffer offer,
    LiteRestLoadout kit,
    LiteCoopFighter? buyer,
  ) {
    switch (offer.kind) {
      case LiteTctOfferKind.potion:
        return null;
      case LiteTctOfferKind.dodgeUpgrade:
        if (buyer != null || dodgeLevel >= 3) return null;
        return () {
          dodgeLevel++;
          maxDodgeCharges++;
          dodgeCharges = maxDodgeCharges;
        };
      case LiteTctOfferKind.classicWeapon:
      case LiteTctOfferKind.signatureWeapon:
        final blade = offer.weapon!;
        return () {
          if (buyer == null) {
            ownedWeapons.add(blade);
          } else {
            buyer.ownedWeapons.add(blade);
          }
        };
      case LiteTctOfferKind.restItem:
        return _tctRestEffect(offer.restItem!, kit, buyer);
      case LiteTctOfferKind.paidMarketRank:
        return switch (offer.restItem) {
          LiteRestItem.impugnaturaDifensiva => () => _updateTctBlockBonus(
            buyer,
          ),
          LiteRestItem.lenteGittata ||
          LiteRestItem.sigilloDelRiflusso ||
          LiteRestItem.sigilloDelloScudo ||
          LiteRestItem.richiamoDellaSquadra ||
          LiteRestItem.incisoDelleSchegge => _applyReceiptEffect,
          _ => null,
        };
      case LiteTctOfferKind.bountyContract:
      case LiteTctOfferKind.rarePet:
        return _applyReceiptEffect;
    }
  }

  void Function()? _tctRestEffect(
    LiteRestItem item,
    LiteRestLoadout kit,
    LiteCoopFighter? buyer,
  ) {
    if (item.art case final art?) {
      return () {
        if (kit.knowsArt(art)) {
          kit._artTraining[art] = kit.artTraining(art) + 1;
        } else {
          kit
            ..hasGrimoire = true
            .._learnedArts.add(art)
            ..art = art;
        }
      };
    }
    if (item == LiteRestItem.tempra) {
      final blade = buyer?.weapon ?? weapon;
      // Capture the equipped weapon at commitment; a later equip does not
      // move the rank. The regular campaign unlock hook is never called.
      return () => kit._forgeRanks[blade] = kit.forgeRank(blade) + 1;
    }
    if (item.weapon != null ||
        item.scroll != null ||
        item == LiteRestItem.token ||
        item == LiteRestItem.stufato ||
        item == LiteRestItem.crosta ||
        item == LiteRestItem.spiedino ||
        item == LiteRestItem.tisana ||
        item == LiteRestItem.spirale ||
        item == LiteRestItem.bastione) {
      return () {
        final rank = item.evolution ? kit.rank(item) + 1 : 1;
        _grantRestItem(item, rank, kit, buyer, stage + 3);
        kit._receipts[item] = rank;
      };
    }
    return null;
  }

  void _recoverTctFoodGuard([LiteCoopFighter? buyer]) {
    final match = _tctMatch;
    if (match?.phase != LiteTctPhase.fighting) return;
    final slot = buyer?.account ?? match!.hostSlot;
    final kit = buyer?.supply ?? supply;
    if (!kit.fed(LiteRestItem.spiedino, stage)) return;
    final block = buyer?._block ?? _block;
    final blade = buyer?.weapon ?? weapon;
    if (block.capacity(blade) - block.remaining(blade) < 18 ||
        !_tctFoodGuardSpent.add(slot)) {
      return;
    }
    block.recover(blade, 18);
  }

  double _tctPaidBonus(LiteRestItem item, [LiteCoopFighter? buyer]) {
    final match = _tctMatch;
    if (match == null) return 0;
    final slot = buyer?.account ?? match.hostSlot;
    final rank = match
        .purchasesOf(slot)
        .where(
          (receipt) =>
              receipt.shop == item.station.name &&
              receipt.item.startsWith('${item.name}.rank'),
        )
        .length;
    return (_marketBoosts[item]?.perRank ?? 0) * rank;
  }

  void _updateTctBlockBonus(LiteCoopFighter? buyer) {
    if (buyer != null) {
      buyer._tctBlockBonus = _tctPaidBonus(
        LiteRestItem.impugnaturaDifensiva,
        buyer,
      ).round();
    }
  }

  double _tctOpeningShield([LiteCoopFighter? buyer]) =>
      LiteRun._startingShield(buyer?.hero ?? hero, buyer?.weapon ?? weapon) +
      (buyer?.supply ?? supply).rank(LiteRestItem.bastione) * 9 +
      _tctPaidBonus(LiteRestItem.sigilloDelloScudo, buyer);

  void _tctCoverShards(Point<double> origin, int? sourceId) {
    final match = _tctMatch!;
    final fight = match.currentFight;
    final slot = _tctAttackSlot(sourceId);
    if (fight == null || slot == null || !_tctCanAttack(sourceId)) return;
    final buyer = coopFighter(slot);
    final damage = _tctPaidBonus(LiteRestItem.incisoDelleSchegge, buyer);
    if (damage <= 0) return;
    _recordImpact(LiteImpactTarget.explosion, _nextId++, origin);
    for (final target in _tctTargets(sourceId)) {
      final at = target?.position ?? position;
      if (at.distanceTo(origin) <= 2.6 && !_lineBlocked(origin, at)) {
        _tctHit(target, damage);
      }
    }
  }

  int _tctPotionPurchases(String slot) =>
      _tctMatch
          ?.purchasesOf(slot)
          .where(
            (receipt) =>
                receipt.shop == LiteTctShop.classic.name &&
                receipt.item == 'potion',
          )
          .length ??
      0;

  int tctPotionCount(String slot) =>
      max(0, _tctPotionPurchases(slot) - (_tctPotionsUsed[slot] ?? 0));

  /// Uses the stock only during that slot's live fight and only when injured.
  bool useTctPotion(String slot) {
    final match = _tctMatch;
    final fight = match?.currentFight;
    if (match == null ||
        fight == null ||
        _tctRound != fight.round ||
        !match.canFight(fight, slot) ||
        tctPotionCount(slot) == 0) {
      return false;
    }
    final buyer = coopFighter(slot);
    if (slot != match.hostSlot && buyer == null) return false;
    final life = buyer?.hp ?? hp;
    final maximum = buyer?.maxHp ?? maxHp;
    if (life <= 0 || life >= maximum) return false;
    final healed = min(maximum, life + maximum * .25);
    if (buyer == null) {
      hp = healed;
    } else {
      buyer.hp = healed;
    }
    _tctPotionsUsed.update(slot, (used) => used + 1, ifAbsent: () => 1);
    message = 'Foglia di Linfa Viva · Vita recuperata.';
    return true;
  }

  void _restoreTctMarket(
    Object? value, {
    required Object? hostBlock,
    required Object? fighterFrames,
  }) {
    final match = _tctMatch;
    if (match == null) return;

    // Campaign readers decode guard wear before the match receipts are known.
    // Restore it again with the correct personal capacity to avoid losing wear.
    if (hostBlock is List) _block.restore(hostBlock);
    final byAccount = {
      for (final frame in _list(fighterFrames))
        if (frame is Map && frame['account'] is String)
          frame['account'] as String: frame['blockWear'],
    };
    for (final buyer in coopFighters) {
      _updateTctBlockBonus(buyer);
      if (byAccount[buyer.account] case final List wear) {
        buyer._block.restore(wear);
      }
    }

    if (value is! Map) return;
    for (final slot in match.slots) {
      final used = value[slot];
      if (used is int && used > 0) {
        final total = _tctPotionPurchases(slot);
        if (total > 0) _tctPotionsUsed[slot] = min(used, total);
      }
    }
  }
}
