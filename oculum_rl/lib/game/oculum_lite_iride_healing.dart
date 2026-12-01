part of 'oculum_lite_run.dart';

extension LiteIrideHealing on LiteRun {
  static const maximumBeneficiaries = 6;
  static const healsPerFloor = 3;

  String get _irideFloor =>
      _tctMatch != null ? 'tct:$_tctRound' : 'campagna:$visibleCampaignFloor';

  void _updateIrideFloor() {
    final floor = _irideFloor;
    if (_irideLedgerFloor == floor) return;
    _irideLedgerFloor = floor;
    _irideReceipts.clear();
    _irideCompanionSlots.clear();
  }

  int irideHealsRemaining([LiteClone? fighter]) {
    if (_irideLedgerFloor != _irideFloor) return healsPerFloor;
    final key = _knownIrideBeneficiary(fighter);
    if (_irideReceipts[key] case final receipts?) {
      return healsPerFloor - receipts.length;
    }
    return _irideReceipts.length < maximumBeneficiaries ? healsPerFloor : 0;
  }

  bool irideHealingVisible([LiteCoopFighter? fighter]) {
    if (_tctMatch != null) {
      return (fighter?.supply ?? supply).rank(LiteRestItem.spirale) >= 3;
    }
    return supply.rank(LiteRestItem.spirale) >= 3 ||
        coopFighters.any(
          (ally) =>
              ally.connected && ally.supply.rank(LiteRestItem.spirale) >= 3,
        );
  }

  String? _knownIrideBeneficiary(LiteClone? fighter) => switch (fighter) {
    null => 'master',
    LiteCoopFighter(:final account, hired: false) => 'ospite:$account',
    _ => _irideCompanionSlots[fighter.id],
  };

  String _irideBeneficiary(LiteClone? fighter) {
    if (_knownIrideBeneficiary(fighter) case final known?) return known;
    final ally = fighter!;
    final belongsTo =
        tctCompanionOwner(ally.id) ??
        _coopFighterById(ally.ownerId)?.account ??
        'master';
    final prefix = 'compagno:$belongsTo:';
    final current = _irideCompanionSlots.values.toSet();
    var index = 0;
    while (current.contains('$prefix$index')) {
      index++;
    }
    return _irideCompanionSlots[ally.id] = '$prefix$index';
  }

  void _irideProjectileContact(LiteProjectile projectile, Point<double> next) {
    final stamp = projectile._irideCast;
    if (stamp == null || projectile.fromEnemy) return;
    final owner = _coopFighterById(projectile.sourceCloneId);
    if (projectile.sourceCloneId != null && owner == null) return;
    _updateIrideFloor();
    final aliveClones = clones.map((clone) => clone.id).toSet();
    _irideCompanionSlots.removeWhere((id, _) => !aliveClones.contains(id));
    final pvp = _tctMatch;
    final ownerSlot = owner?.account ?? pvp?.hostSlot;
    final allies = <LiteClone?>[
      if (pvp == null) ...[
        if (owner != null && hp > 0) null,
        ...coopFighters.where(
          (fighter) =>
              !identical(fighter, owner) && fighter.connected && fighter.hp > 0,
        ),
      ],
      for (final clone in clones)
        if (clone.hp > 0 &&
            !clone.corrupted &&
            !clone.assassinDecoy &&
            !clone.forgedWeapon &&
            (pvp == null ||
                (tctCompanionOwner(clone.id) ??
                        _coopFighterById(clone.ownerId)?.account ??
                        pvp.hostSlot) ==
                    ownerSlot))
          clone,
    ];
    for (final target in allies) {
      _healFromIride(target, next, stamp, threshold: .85);
    }
    if (allies.length < maximumBeneficiaries) {
      _healFromIride(owner, next, stamp, threshold: .50, strict: true);
    }
  }

  void _healFromIride(
    LiteClone? target,
    Point<double> shot,
    int stamp, {
    required double threshold,
    bool strict = false,
  }) {
    final life = target?.hp ?? hp;
    final limit = target?.maxHp ?? maxHp;
    final at = target?.position ?? position;
    if (life <= 0 ||
        (strict ? life >= limit * threshold : life > limit * threshold) ||
        shot.distanceTo(at) > .58 ||
        _lineBlocked(shot, at)) {
      return;
    }
    if (irideHealsRemaining(target) == 0) return;
    final key = _irideBeneficiary(target);
    final used = _irideReceipts[key];
    if (used != null &&
            (used.length >= healsPerFloor || used.contains(stamp)) ||
        used == null && _irideReceipts.length >= maximumBeneficiaries) {
      return;
    }
    final next = min(
      limit,
      life + LiteRun.normalLifeAtFloor(visibleCampaignFloor) * .25,
    );
    if (next <= life) return;
    if (target == null) {
      hp = next;
    } else {
      target.hp = next;
    }
    (_irideReceipts[key] ??= <int>{}).add(stamp);
    if (_combatImpacts.length >= 32) _combatImpacts.removeAt(0);
    _combatImpacts.add(
      LiteCombatImpact(
        LiteImpactTarget.irideHeal,
        target?.id ?? 0,
        at,
        time,
        life: next - life,
        end: shot,
      ),
    );
  }

  Map<String, Object>? _irideHealingFrame() {
    if (_irideLedgerFloor != _irideFloor || _irideReceipts.isEmpty) return null;
    return {
      'floor': _irideLedgerFloor!,
      'cure': {
        for (final entry in _irideReceipts.entries)
          entry.key: entry.value.toList(),
      },
      'slots': {
        for (final entry in _irideCompanionSlots.entries)
          '${entry.key}': entry.value,
      },
    };
  }

  void _restoreIrideHealing(Object? frame) {
    if (frame is! Map || frame['floor'] != _irideFloor) return;
    _updateIrideFloor();
    if (frame['cure'] case final Map cures) {
      for (final record in cures.entries.take(maximumBeneficiaries)) {
        if (record.key case final String id when id.length <= 160) {
          final stamps = _list(record.value)
              .whereType<int>()
              .where((stamp) => stamp > 0)
              .take(healsPerFloor)
              .toSet();
          if (stamps.isNotEmpty) _irideReceipts[id] = stamps;
        }
      }
    }
    if (frame['slots'] case final Map slots) {
      for (final ally in clones) {
        if (slots['${ally.id}'] case final String key
            when key.startsWith('compagno:')) {
          if (!_irideCompanionSlots.containsValue(key))
            _irideCompanionSlots[ally.id] = key;
        }
      }
    }
  }
}
