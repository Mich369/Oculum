part of 'oculum_lite_run.dart';

typedef LiteQuickSlots = ({
  List<LiteWeapon?> weapons,
  List<LiteWeapon> availableWeapons,
  LiteWeapon activeWeapon,
  LiteScroll? scroll,
  List<LiteScroll> availableScrolls,
  int scrollIndex,
});

class _LiteQuickLoadout {
  List<LiteWeapon?>? weapons;
  // A null selection can also be explicitly saved.
  bool scrollSelected = false;
  LiteScroll? scroll;

  Map<String, Object> get frame => {
    if (weapons case final slots?)
      'quickWeapons': [for (final item in slots) item?.name],
    if (scrollSelected) 'quickScroll': scroll?.name ?? '-',
  };

  void restore(Map<String, dynamic> data) {
    if (data['quickWeapons'] case final List stored
        when stored.length == LiteCampaignQuickSlots.weaponSlotCount) {
      weapons = [
        for (final entry in stored)
          LiteWeapon.values.where((item) => item.name == entry).firstOrNull,
      ];
    }
    if (data['quickScroll'] case final String name) {
      scroll = LiteScroll.values.where((item) => item.name == name).firstOrNull;
      scrollSelected = name == '-' || scroll != null;
    }
  }

  void selectScroll(LiteScroll? item) {
    scrollSelected = true;
    scroll = item;
  }
}

extension LiteCampaignQuickSlots on LiteRun {
  static const weaponSlotCount = 3;

  bool get campaignQuickSlots => tctMatch == null;

  _LiteQuickLoadout _quickFor(LiteCoopFighter? fighter) =>
      fighter?._quickLoadout ?? _quickLoadout;

  int quickScrollIndex([LiteCoopFighter? fighter]) =>
      switch (fighter?.hero ?? hero) {
        LiteHero.slimeBlu || LiteHero.reGoblin => 1,
        _ => 0,
      };

  List<LiteWeapon> _quickWeaponChoices(LiteCoopFighter? fighter) => [
    for (final item in {
      ...(fighter?.ownedWeapons ?? ownedWeapons),
      fighter?.weapon ?? weapon,
    })
      if (_assassinCanEquip(item, fighter)) item,
  ];

  List<LiteWeapon?> combatWeaponSlots([LiteCoopFighter? fighter]) {
    if (!campaignQuickSlots) {
      return (fighter?.ownedWeapons ?? ownedWeapons).toList();
    }

    final active = fighter?.weapon ?? weapon;
    final slots = _campaignWeaponBindings(fighter);
    if (!slots.contains(active)) {
      final empty = slots.indexOf(null);
      slots[empty < 0 ? slots.length - 1 : empty] = active;
    }
    return slots;
  }

  List<LiteWeapon?> _campaignWeaponBindings(LiteCoopFighter? fighter) {
    final owned = _quickWeaponChoices(fighter);
    final Iterable<LiteWeapon?> first =
        _quickFor(fighter).weapons ?? owned.take(weaponSlotCount);
    final slots = List<LiteWeapon?>.filled(weaponSlotCount, null);
    final seen = <LiteWeapon>{};
    var i = 0;
    for (final item in first) {
      if (item != null && owned.contains(item) && seen.add(item))
        slots[i] = item;
      i++;
    }
    return slots;
  }

  LiteScroll? quickCombatScroll([LiteCoopFighter? fighter]) {
    final loadout = _quickFor(fighter);
    if (loadout.scrollSelected) return loadout.scroll;
    if (grimoireConfigured(fighter)) return _legacyGrimoireScroll(fighter);
    // Old checkpoints list several bindings. Prefer the earliest one that
    // can still be cast, then retain it on the first successful quick cast.
    final legacy = fighter == null
        ? equippedScrolls.skip(quickScrollIndex())
        : LiteScroll.values;
    return legacy
            .where((item) => _inventoryScrollCount(item, fighter) > 0)
            .firstOrNull ??
        LiteScroll.values
            .where((item) => _inventoryScrollCount(item, fighter) > 0)
            .firstOrNull ??
        (fighter == null && hero == LiteHero.duplicatore
            ? legacy.where(learnedScrolls.contains).firstOrNull
            : null);
  }

  LiteScroll? _legacyGrimoireScroll(LiteCoopFighter? fighter) =>
      fighter == null
      ? equippedScrolls.firstOrNull
      : fighter.supply.scrolls.entries
            .where((entry) => entry.value > 0)
            .firstOrNull
            ?.key;

  int combatScrollCopies(LiteScroll item, [LiteCoopFighter? fighter]) =>
      _inventoryScrollCount(item, fighter);

  bool combatScrollUsesArt(int index, LiteScroll item) =>
      hero == LiteHero.duplicatore &&
      (index > 0 || scrolls[item.index] <= 0 && learnedScrolls.contains(item));

  LiteScroll? combatScrollAt(int index, [LiteCoopFighter? fighter]) {
    if (index < 0 ||
        index >= LiteScroll.ordinary.length ||
        (fighter?.hero ?? hero) == LiteHero.doppelganger ||
        index < quickScrollIndex(fighter)) {
      return null;
    }
    if (!campaignQuickSlots) {
      return fighter == null
          ? equippedScrolls[index]
          : LiteScroll.values
                .where((item) => combatScrollCopies(item, fighter) > 0)
                .skip(index - quickScrollIndex(fighter))
                .firstOrNull;
    }
    if (index == quickScrollIndex(fighter)) return quickCombatScroll(fighter);
    if (fighter == null && hero == LiteHero.duplicatore) {
      return equippedScrolls[index];
    }
    return null;
  }

  bool combatScrollAvailable(int index, [LiteCoopFighter? fighter]) {
    final item = combatScrollAt(index, fighter);
    if (item == null) return false;
    return fighter == null && combatScrollUsesArt(index, item)
        ? learnedScrolls.contains(item)
        : combatScrollCopies(item, fighter) > 0;
  }

  LiteQuickSlots? quickSlots([LiteCoopFighter? fighter]) {
    if (!campaignQuickSlots ||
        (fighter?.hero ?? hero) == LiteHero.doppelganger) {
      return null;
    }
    return (
      weapons: combatWeaponSlots(fighter),
      availableWeapons: _quickWeaponChoices(fighter),
      activeWeapon: fighter?.weapon ?? weapon,
      scroll: quickCombatScroll(fighter),
      availableScrolls: [
        for (final item in LiteScroll.values)
          if (combatScrollCopies(item, fighter) > 0) item,
      ],
      scrollIndex: grimoireConfigured(fighter) ? -1 : quickScrollIndex(fighter),
    );
  }

  bool _canEditQuickSlots(LiteCoopFighter? fighter) =>
      campaignQuickSlots &&
      !finished &&
      !soloOpenFrozen &&
      (fighter?.hero ?? hero) != LiteHero.doppelganger &&
      (fighter?.hp ?? hp) > 0 &&
      (fighter == null ||
          !fighter.hired &&
              fighter.connected &&
              coopFighters.contains(fighter));

  bool assignQuickWeapon(
    int slot,
    LiteWeapon? item, [
    LiteCoopFighter? fighter,
  ]) {
    if (!_canEditQuickSlots(fighter) ||
        slot < 0 ||
        slot >= weaponSlotCount ||
        item != null && !_quickWeaponChoices(fighter).contains(item)) {
      return false;
    }

    final slots = combatWeaponSlots(fighter);
    final oldItem = slots[slot];
    if (oldItem == item) return true;
    final source = slots.indexOf(item);
    if (item != null && source >= 0) slots[source] = oldItem;
    slots[slot] = item;
    final active = fighter?.weapon ?? weapon;
    if (!slots.contains(active)) {
      final replacement = item ?? slots.whereType<LiteWeapon>().firstOrNull;
      if (replacement == null || (fighter?._windup ?? _windup) > 0)
        return false;
      _applyQuickWeapon(replacement, fighter);
    }
    _quickFor(fighter).weapons = slots;
    return true;
  }

  bool assignQuickScroll(LiteScroll? item, [LiteCoopFighter? fighter]) {
    if (!_canEditQuickSlots(fighter) ||
        item != null && combatScrollCopies(item, fighter) <= 0) {
      return false;
    }
    _quickFor(fighter).selectScroll(item);
    return true;
  }

  void _forgetQuickWeapon(LiteWeapon item, LiteCoopFighter? fighter) {
    final slots = _quickFor(fighter).weapons;
    if (slots == null) return;
    final index = slots.indexOf(item);
    if (index >= 0) slots[index] = null;
  }

  bool canSwitchCombatWeapon([LiteCoopFighter? fighter]) =>
      (fighter == null || _canEditQuickSlots(fighter)) &&
      (fighter?.hero ?? hero) != LiteHero.doppelganger &&
      !finished &&
      (fighter?._windup ?? _windup) <= 0 &&
      combatWeaponSlots(fighter).whereType<LiteWeapon>().length > 1;

  void _applyQuickWeapon(LiteWeapon item, LiteCoopFighter? fighter) {
    if (fighter == null) {
      weapon = item;
      _weaponReleasedAt = _secondBladeReleasedAt = null;
    } else {
      fighter.weapon = item;
      fighter._weaponReleasedAt = null;
    }
  }

  bool switchCombatWeapon(int direction, [LiteCoopFighter? fighter]) {
    if (direction == 0 || !canSwitchCombatWeapon(fighter)) {
      return false;
    }
    final loadoutSlots = combatWeaponSlots(fighter);
    final slots = loadoutSlots.whereType<LiteWeapon>().toList();
    if (campaignQuickSlots) {
      final loadout = _quickFor(fighter);
      final bindings = loadout.weapons == null
          ? null
          : _campaignWeaponBindings(fighter);
      // The forge can equip an unslotted primary without replacing a binding.
      loadout.weapons = bindings != null && !bindings.contains(null)
          ? bindings
          : loadoutSlots;
    }
    final index = slots.indexOf(fighter?.weapon ?? weapon);
    _applyQuickWeapon(
      slots[(index + (direction < 0 ? -1 : 1)) % slots.length],
      fighter,
    );
    return true;
  }

  bool castCombatScroll(
    int index,
    Point<double> target, [
    LiteCoopFighter? fighter,
  ]) {
    if (fighter == null) return castScroll(index, target);
    final item = combatScrollAt(index, fighter);
    if (item == null || !castRestScroll(item, target, fighter)) return false;
    if (campaignQuickSlots) _quickFor(fighter).selectScroll(item);
    return true;
  }
}
