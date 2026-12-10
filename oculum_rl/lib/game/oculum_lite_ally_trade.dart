part of 'oculum_lite_run.dart';

enum LiteTradeKind { obser, weapon, art }

class LiteTradeItem {
  const LiteTradeItem.obser(int amount)
    : kind = LiteTradeKind.obser,
      value = amount;
  const LiteTradeItem.weapon(LiteWeapon weapon)
    : kind = LiteTradeKind.weapon,
      value = weapon;
  const LiteTradeItem.art(LiteLearnedArt art)
    : kind = LiteTradeKind.art,
      value = art;

  final LiteTradeKind kind;
  final Object value;

  String get label => switch (kind) {
    LiteTradeKind.obser => '$value Obser',
    LiteTradeKind.weapon => (value as LiteWeapon).label,
    LiteTradeKind.art => (value as LiteLearnedArt).label,
  };

  String get key =>
      '${kind.name}:${switch (value) {
        final Enum entry => entry.name,
        _ => value,
      }}';

  static LiteTradeItem? read(Object? data) {
    if (data is! String || data.length > 72) return null;
    final fields = data.split(':');
    if (fields.length != 2) return null;
    return switch ((fields.first, fields.last)) {
      ('obser', final value) => switch (int.tryParse(value)) {
        final int amount when amount > 0 && amount <= 1000000 =>
          LiteTradeItem.obser(amount),
        _ => null,
      },
      ('weapon', final value) => switch (LiteWeapon.values
          .where((entry) => entry.name == value)
          .firstOrNull) {
        final weapon? => LiteTradeItem.weapon(weapon),
        _ => null,
      },
      ('art', final value) => switch (_grimoireArtByName(value)) {
        final art? => LiteTradeItem.art(art),
        _ => null,
      },
      _ => null,
    };
  }
}

class LiteAllyTrade {
  const LiteAllyTrade(this.id, this.sender, this.receiver, this.give, this.ask);

  final int id, sender, receiver;
  final LiteTradeItem give;
  final LiteTradeItem? ask;

  List<Object?> get _frame => [id, sender, receiver, give.key, ask?.key];

  static LiteAllyTrade? _read(Object? data) {
    if (data is! List || data.length != 5) return null;
    final id = data[0], from = data[1], to = data[2];
    final give = LiteTradeItem.read(data[3]);
    final ask = LiteTradeItem.read(data[4]);
    if (id is! int ||
        id <= 0 ||
        from is! int ||
        to is! int ||
        from < 0 ||
        to < 0 ||
        from == to ||
        give == null ||
        (data[4] != null && ask == null))
      return null;
    return LiteAllyTrade(id, from, to, give, ask);
  }
}

extension LiteAllyTrades on LiteRun {
  int get allyTradeRevision => _allyTradeRevision;
  List<LiteAllyTrade> get allyTrades => List.unmodifiable(_allyTrades);

  bool _canTradeWith(LiteCoopFighter? fighter) =>
      !finished &&
      !inBanditEscape &&
      !bossRushActive &&
      (fighter == null ? !hostDown : fighter.connected && fighter.hp > 0);

  bool canTradeBetween(int sender, int receiver) {
    if (playerCount <= 1 || sender < 0 || receiver < 0 || sender == receiver) {
      return false;
    }
    final from = _coopFighterById(sender);
    final to = _coopFighterById(receiver);
    if ((sender != 0 && from == null) ||
        (receiver != 0 && to == null) ||
        !_canTradeWith(from) ||
        !_canTradeWith(to))
      return false;
    final a = from?.position ?? position, b = to?.position ?? position;
    return a.distanceTo(b) <= 3.15 &&
        !_lineBlocked(a, b) &&
        (restHub ||
            stageClear ||
            (inExplorationAtrium(a) && inExplorationAtrium(b)));
  }

  String allyTradeName(int id) => _coopFighterById(id)?.name ?? 'Master';

  List<LiteTradeItem> allyTradeInventory(int id) {
    final fighter = _coopFighterById(id);
    final kit = fighter?.supply ?? supply;
    return [
      for (final weapon in forgeInventory(fighter))
        if (_canGive(LiteTradeItem.weapon(weapon), fighter))
          LiteTradeItem.weapon(weapon),
      for (final art in kit.knownArts)
        if (_canGive(LiteTradeItem.art(art), fighter)) LiteTradeItem.art(art),
    ];
  }

  bool _canGive(LiteTradeItem item, LiteCoopFighter? fighter) {
    final kit = fighter?.supply ?? supply;
    return switch (item.kind) {
      LiteTradeKind.obser =>
        (item.value as int) > 0 &&
            (item.value as int) <= min(1000000, fighter?.obser ?? obser),
      LiteTradeKind.weapon => _canGiveWeapon(
        item.value as LiteWeapon,
        fighter,
        kit,
      ),
      LiteTradeKind.art =>
        kit.knowsArt(item.value as LiteLearnedArt) &&
            LiteLearnedArt.fixedFor(fighter?.hero ?? hero) != item.value,
    };
  }

  bool _canGiveWeapon(
    LiteWeapon item,
    LiteCoopFighter? fighter,
    LiteRestLoadout kit,
  ) =>
      item != (fighter?.weapon ?? weapon) &&
      item != (fighter?.hero ?? hero).fixedWeapon &&
      item != kit._fusion?.primary &&
      item != kit._fusion?.secondary &&
      forgeInventory(fighter).contains(item);

  bool _canReceive(LiteTradeItem item, LiteCoopFighter? fighter) {
    final kit = fighter?.supply ?? supply;
    return switch (item.kind) {
      LiteTradeKind.obser => true,
      LiteTradeKind.weapon => !forgeInventory(fighter).contains(item.value),
      LiteTradeKind.art =>
        kit.hasGrimoire && !grimoireArts(fighter).contains(item.value),
    };
  }

  bool _tradePossible(
    int sender,
    int receiver,
    LiteTradeItem give,
    LiteTradeItem? ask,
  ) {
    if (!canTradeBetween(sender, receiver)) return false;
    final from = _coopFighterById(sender);
    final to = _coopFighterById(receiver);
    return _canGive(give, from) &&
        _canReceive(give, to) &&
        (ask == null || (_canGive(ask, to) && _canReceive(ask, from)));
  }

  _LiteInventoryArrival? _tradeArrival(
    LiteTradeItem? incoming,
    LiteTradeItem? outgoing,
    LiteCoopFighter? receiver,
  ) => incoming?.kind != LiteTradeKind.weapon || tctMatch != null
      ? null
      : _inventoryWeaponArrival(
          incoming!.value as LiteWeapon,
          receiver,
          releasing: outgoing?.kind == LiteTradeKind.weapon
              ? outgoing!.value as LiteWeapon
              : null,
        );

  bool _fitsTrade(
    LiteTradeItem give,
    LiteTradeItem? ask,
    _LiteInventoryArrival? to,
    _LiteInventoryArrival? from,
  ) => tctMatch != null ||
      (give.kind != LiteTradeKind.weapon || to != null) &&
          (ask?.kind != LiteTradeKind.weapon || from != null);

  bool proposeAllyTrade(
    int sender,
    int receiver,
    LiteTradeItem give, [
    LiteTradeItem? ask,
  ]) {
    if (!_tradePossible(sender, receiver, give, ask)) {
      message = 'Scambio non disponibile. Avvicinati all’alleato e controlla gli oggetti.';
      return false;
    }
    if (!_fitsTrade(
      give, ask,
      _tradeArrival(give, ask, _coopFighterById(receiver)),
      _tradeArrival(ask, give, _coopFighterById(sender)),
    )) {
      message = 'Scambio non disponibile. Manca spazio nella griglia.';
      return false;
    }
    _allyTrades.removeWhere((offer) => offer.sender == sender);
    _allyTrades.add(LiteAllyTrade(_nextId++, sender, receiver, give, ask));
    message = 'Offerta inviata a ${allyTradeName(receiver)}.';
    return true;
  }

  bool respondAllyTrade(int actor, int id, {required bool accept}) {
    final at = _allyTrades.indexWhere((offer) => offer.id == id);
    if (at < 0) return false;
    final offer = _allyTrades[at];
    if (accept
        ? offer.receiver != actor
        : offer.sender != actor && offer.receiver != actor)
      return false;
    _allyTrades.removeAt(at);
    if (!accept) return true;
    if (!_tradePossible(offer.sender, offer.receiver, offer.give, offer.ask)) {
      message = 'Scambio scaduto. Verifica distanza e inventario.';
      return false;
    }
    final from = _coopFighterById(offer.sender);
    final to = _coopFighterById(offer.receiver);
    final incoming = _tradeArrival(offer.give, offer.ask, to);
    final returned = _tradeArrival(offer.ask, offer.give, from);
    if (!_fitsTrade(offer.give, offer.ask, incoming, returned)) {
      message = 'Scambio scaduto. Manca spazio nella griglia.';
      return false;
    }
    if (incoming != null) _rememberInventoryArrival(incoming);
    if (returned != null) _rememberInventoryArrival(returned);
    _moveTradeItem(offer.give, from, to);
    _allyTradeRevision++;
    if (offer.ask case final ask?) _moveTradeItem(ask, to, from);
    message =
        'Scambio completato fra ${allyTradeName(offer.sender)} e ${allyTradeName(offer.receiver)}.';
    return true;
  }

  void _moveTradeItem(
    LiteTradeItem item,
    LiteCoopFighter? from,
    LiteCoopFighter? to,
  ) {
    final give = from?.supply ?? supply;
    final take = to?.supply ?? supply;
    switch (item.kind) {
      case LiteTradeKind.obser:
        final amount = item.value as int;
        if (from == null) {
          obser -= amount;
        } else {
          from.obser -= amount;
        }
        if (to == null) {
          obser += amount;
        } else {
          to.obser += amount;
        }
      case LiteTradeKind.weapon:
        final weapon = item.value as LiteWeapon;
        if (from == null) {
          ownedWeapons.remove(weapon);
        } else {
          from.ownedWeapons.remove(weapon);
        }
        _forgetQuickWeapon(weapon, from);
        if (to == null) {
          ownedWeapons.add(weapon);
        } else {
          to.ownedWeapons.add(weapon);
        }
        if (give._forgeRanks.remove(weapon) case final rank?)
          take._forgeRanks[weapon] = rank;
        if (weapon == LiteWeapon.stareyes) {
          take._stareyesSwings = give._stareyesSwings;
          give._stareyesSwings = 0;
        }
      case LiteTradeKind.art:
        final art = item.value as LiteLearnedArt;
        give._learnedArts.remove(art);
        if (give.art == art) give.art = null;
        final slots = give._grimoireSlots;
        if (slots != null) {
          for (var index = 0; index < slots.length; index++) {
            if (slots[index]?.art == art) slots[index] = null;
          }
        }
        take._learnedArts.add(art);
        if (give._artTraining.remove(art) case final rank?)
          take._artTraining[art] = rank;
        take.artCooldown = max(
          take.artCooldown,
          max(give.artCooldown, give.extraArtCooldown),
        );
        take.extraArtCooldown = max(
          take.extraArtCooldown,
          max(give.artCooldown, give.extraArtCooldown),
        );
    }
  }
}
