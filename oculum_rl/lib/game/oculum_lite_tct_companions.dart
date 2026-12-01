part of 'oculum_lite_run.dart';

typedef _LiteCompanionTarget = ({
  LiteClone? actor,
  Point<double> position,
  double maxHp,
  bool attacking,
});

extension LiteTctCompanions on LiteRun {
  /// Purchased allies are identified by their persistent owner slot, even
  /// while a projectile is still moving after its companion has fainted.
  String? tctCompanionOwner(int actorId) {
    final receipt = _tctCompanions[actorId];
    if (receipt != null) return receipt.slot;
    final actor = clones.where((clone) => clone.id == actorId).firstOrNull;
    return actor == null ? null : _tctGuardReceipt(actor)?.slot;
  }

  LiteTctPurchase? _tctGuardReceipt(LiteClone clone) {
    if (clone.companion != LiteCompanion.guardiaLunare ||
        !clone.summoned ||
        clone.expiresAfter == null ||
        clone.id <= clone.ownerId) {
      return null;
    }
    final receipt = _tctCompanions[clone.ownerId];
    return receipt?.shop == LiteTctShop.bounty.name &&
            receipt?.item == LiteBountyContract.cavaliere.name
        ? receipt
        : null;
  }

  LiteTctPurchase? _tctOwnedReceipt(LiteClone clone) =>
      _tctCompanions[clone.id] ?? _tctGuardReceipt(clone);

  bool _tctGuardLacksContractor(LiteClone clone) =>
      _tctGuardReceipt(clone) != null &&
      (_contractFighterById(clone.ownerId)?.hp ?? 0) <= 0;

  void _restoreTctMercenaryGuards() {
    final occupied = <int, int>{};
    final acceptedIds = {
      ..._tctCompanions.keys,
      ...coopFighters.map((f) => f.id),
    };
    clones.removeWhere((clone) {
      if (_tctGuardReceipt(clone) == null) return false;
      if (clone.corrupted ||
          _tctGuardLacksContractor(clone) ||
          clone.id >= _nextId ||
          !acceptedIds.add(clone.id)) {
        return true;
      }
      final count = occupied.update(
        clone.ownerId,
        (n) => n + 1,
        ifAbsent: () => 1,
      );
      return count > 2;
    });
  }

  Iterable<(LiteTctPurchase, LiteTctOffer)> _tctCompanionOrders(
    int round,
  ) sync* {
    final match = _tctMatch!;
    for (final slot in match.slots) {
      final occupied = <LiteTctShop>{};
      for (final receipt in match.purchasesOf(slot)) {
        if (receipt.round >= round) continue;
        final shop = LiteTctShop.read(receipt.shop);
        if (shop == null) continue;
        if (shop != LiteTctShop.rarePets &&
            (shop != LiteTctShop.bounty ||
                round > receipt.round + LiteBountyContract.duration)) {
          continue;
        }
        final offer = LiteTctCatalog.resolve(match, shop, receipt.item);
        if (offer != null && occupied.add(shop)) yield (receipt, offer);
      }
    }
  }

  void _spawnTctCompanions(int round) {
    for (final (receipt, offer) in _tctCompanionOrders(round)) {
      final buyer = coopFighter(receipt.slot);
      final pet = offer.pet;
      final ally = pet != null
          ? _bringPet(pet, fighter: buyer, rare: true)
          : _spawnBountyActor(
              offer.contract!,
              buyer,
              untilRoom: receipt.round + LiteBountyContract.duration,
            );
      _tctCompanions[ally.id] = receipt;
    }
  }

  void _restoreTctCompanions(Object? raw) {
    final fight = _tctMatch?.currentFight;
    final active = fight != null && fight.round == _tctRound;
    final orders = {
      if (active)
        for (final (receipt, offer) in _tctCompanionOrders(_tctRound))
          (receipt.slot, receipt.order): (receipt, offer),
    };
    if (raw == null && orders.isEmpty) return;
    if (raw is! List || raw.length != orders.length) {
      throw const FormatException('Free-for-all companion receipts disagree');
    }
    for (final entry in raw) {
      if (entry case [final int id, final String slot, final String order]
          when id > 0 &&
              id < _nextId &&
              !_tctCompanions.containsKey(id) &&
              _coopFighterById(id) == null) {
        final accepted = orders.remove((slot, order));
        if (accepted != null) {
          final (receipt, offer) = accepted;
          final actors = clones.where((clone) => clone.id == id).take(2);
          if (actors.length > 1) {
            throw const FormatException(
              'Duplicate free-for-all companion actor',
            );
          }
          final actor = actors.firstOrNull;
          final owner = coopFighter(slot)?.id ?? 0;
          // A knockout may already have removed the actor. Preserve its
          // origin for in-flight projectiles without recreating the actor.
          if (actor == null ||
              actor.ownerId == owner &&
                  !actor.corrupted &&
                  (offer.pet != null
                      ? actor.companion == offer.pet &&
                            actor.rarePetAttributes != null
                      : actor is LiteCoopFighter &&
                            actor.hired &&
                            actor.hero == offer.contract!.hero &&
                            actor._hiredUntilRoom ==
                                receipt.round + LiteBountyContract.duration)) {
            _tctCompanions[id] = receipt;
            continue;
          }
        }
      }
      throw const FormatException('Invalid free-for-all companion owner');
    }
  }

  void _restoreTctCompanionFields() {
    final match = _tctMatch;
    _divoramituFields.removeWhere((field) {
      final source = field._tctSource;
      if (match == null) return source != null;
      final receipt = _tctCompanions[source];
      return receipt == null ||
          receipt.shop != LiteTctShop.rarePets.name ||
          receipt.item != LiteCompanion.divoramituMini.name ||
          !_tctCanAttack(source);
    });
  }

  void _tctRemoveEliminatedCompanions(Iterable<String> slots) {
    final removed = {
      for (final clone in clones)
        if (slots.contains(_tctAttackSlot(clone.id))) clone,
    };
    for (final shot in projectiles) {
      if (!shot.fromEnemy &&
          slots.contains(_tctAttackSlot(shot.sourceCloneId))) {
        shot.remaining = 0;
      }
    }
    for (final actor in removed) {
      _tctShock.remove(actor.id);
      _tctPetStun.remove(actor.id);
    }
    clones.removeWhere(removed.contains);
    _divoramituFields.removeWhere(
      (field) => slots.contains(tctCompanionOwner(field._tctSource ?? -1)),
    );
  }

  void _tickTctCompanionConditions(double elapsed) {
    for (final effects in [_tctShock, _tctPetStun]) {
      if (effects.isEmpty) continue;
      effects.updateAll((_, time) => time - elapsed);
      effects.removeWhere((_, time) => time <= 0);
    }
  }

  double _tctShockMoveScale(int actor) =>
      _tctShock.containsKey(actor) ? .70 : 1;

  void _restoreTctCompanionConditions(Object? raw) {
    final fight = _tctMatch?.currentFight;
    if (raw is! List || fight == null || fight.round != _tctRound) return;
    final alive = {
      if (hp > 0) 0,
      for (final fighter in coopFighters)
        if (fighter.hp > 0) fighter.id,
      for (final clone in clones)
        if (clone.hp > 0 && _tctOwnedReceipt(clone) != null) clone.id,
    };
    for (final entry in raw.take(alive.length)) {
      if (entry case [final int id, final num shock, final num stun]
          when shock.isFinite &&
              stun.isFinite &&
              alive.contains(id) &&
              _tctCanAttack(id)) {
        if (shock > 0) {
          _tctShock[id] = shock.toDouble().clamp(0, LiteRun.staffShockSlow);
        }
        if (stun > 0 && tctCompanionOwner(id) != null) {
          _tctPetStun[id] = stun.toDouble().clamp(0, 3.2);
        }
      }
    }
  }

  double _tctCompanionPace(LiteClone clone) {
    final receipt = _tctOwnedReceipt(clone);
    if (receipt == null) return 1;
    return 1 +
        _tctPaidBonus(
          LiteRestItem.richiamoDellaSquadra,
          coopFighter(receipt.slot),
        );
  }

  _LiteCompanionTarget? _tctCompanionTarget(
    LiteClone clone,
    Point<double> owner, {
    Set<LiteClone?> except = const {},
    Point<double>? source,
    double limit = 12,
    bool requireSight = false,
  }) {
    _LiteCompanionTarget? best;
    var score = double.infinity;
    final from = source ?? clone.position;
    final ranged = clone.weapon.range > 5;
    for (final target in _tctTargets(clone.id)) {
      if (except.contains(target)) continue;
      final at = target?.position ?? position;
      final distance = from.distanceTo(at);
      if (distance > limit) continue;
      final blocked = _lineBlocked(from, at);
      if (blocked && requireSight) continue;
      final threatensOwner = at.distanceTo(owner) < 3;
      final life = target?.hp ?? hp;
      final maximum = target?.maxHp ?? maxHp;
      final rank =
          distance +
          (blocked ? (ranged ? 5 : 2) : 0) +
          life / maximum * 1.8 -
          (threatensOwner ? 2.8 : 0);
      if (rank < score) {
        best = (
          actor: target,
          position: at,
          maxHp: maximum,
          attacking: switch (target) {
            null => preparingAttack,
            LiteCoopFighter() => target.preparingAttack,
            _ => target.swing > 0,
          },
        );
        score = rank;
      }
    }
    return best;
  }

  void _tickTctCompanion(LiteClone clone, double elapsed) {
    if (!_tctCanAttack(clone.id)) return;
    if (_tctGuardLacksContractor(clone)) {
      clone.hp = 0;
      return;
    }
    final receipt = _tctOwnedReceipt(clone)!;
    final buyer = coopFighter(receipt.slot);
    if (_tctMatch?.mode == LiteTctMode.online &&
        receipt.slot != _tctMatch!.hostSlot &&
        buyer?.connected != true) {
      return;
    }
    final owner = _escortOwnerById(clone.ownerId);
    if (clone is LiteCoopFighter) {
      _tickBountyFighter(clone, elapsed);
      return;
    }
    if (_tctPetStun.containsKey(clone.id)) {
      clone._preparingPose = 0;
      return;
    }
    final pet = clone.companion!;
    final from = owner?.position ?? position;
    final speed = _tctCompanionPace(clone) * clone.conditions._pace;
    final attackTempo =
        1 +
        max(0, (clone.rarePetAttributes?.materia ?? 0) - 10).clamp(0, 60) *
            .004;
    clone.cooldown = max(
      0,
      clone.cooldown -
          elapsed *
              speed *
              attackTempo *
              _divoramituAllyAttack(clone.position, actorId: clone.id),
    );
    clone._burrowCooldown = max(0, clone._burrowCooldown - elapsed);
    clone._preparingPose = 0;
    final target = clone.position.distanceTo(from) < 12
        ? _tctCompanionTarget(clone, from)
        : null;
    if (pet == LiteCompanion.divoramituMini &&
        _tickTctDivoramitu(clone, target, elapsed)) {
      return;
    }
    final reach = switch (pet) {
      LiteCompanion.moscaCompagna => 2.2,
      LiteCompanion.saldino => 8.0,
      _ => clone.weapon.range * .8,
    };
    final at = target?.position ?? from + const Point(.75, -.95);
    final gap = clone.position.distanceTo(at);
    final direction = LiteRun._unit(at - clone.position);
    final close =
        target != null && gap <= reach && !_lineBlocked(clone.position, at);
    if (!close) {
      if (target != null || gap > .65) {
        final pace =
            _alliedMovementTime(elapsed) *
            4.7 *
            speed *
            _divoramituAllyPace(clone.position, actorId: clone.id) *
            _divoramituRivalPace(clone.position, clone.id) *
            _tctShockMoveScale(clone.id);
        clone.position = _chooseLane(
          clone.position,
          direction,
          pace,
          .35,
          rightFirst: clone.id.isEven,
        );
      }
      return;
    }
    clone._poseAim = direction;
    if (clone.cooldown > 0) {
      clone._preparingPose = (1 - clone.cooldown / .20).clamp(0.0, 1.0);
      return;
    }
    final training = (clone.level - 1).clamp(0, 12) * .04;
    final damage = pet.damage * clone.damageScale * (1 + training);
    _tctPetStrike(clone, target, direction, damage);
  }

  void _tctPetStrike(
    LiteClone clone,
    _LiteCompanionTarget target,
    Point<double> direction,
    double damage,
  ) {
    final at = clone.position;
    final foe = target.actor;
    clone._swing = .23;
    switch (clone.companion) {
      case LiteCompanion.armadilloCompagno:
        clone
          ..cooldown = 1.45
          .._swing = .40;
        _bestiaryCue(LiteBestiaryCue.roll, at, direction, 1.65, clone.id);
        _tctCompanionImpact(foe, damage, at, push: 1);
      case LiteCompanion.moscaCompagna:
        clone
          ..cooldown = 2
          .._swing = .45;
        const reach = 2.2;
        const arc = -.30;
        _bestiaryCue(
          LiteBestiaryCue.bell,
          at,
          direction * acos(arc),
          reach,
          clone.id,
        );
        for (final rival in _tctTargets(clone.id)) {
          final point = rival?.position ?? position;
          if (!_lineBlocked(at, point) &&
              LiteRun._inArc(at, direction, point, reach + .35, minDot: arc)) {
            _tctCompanionImpact(rival, damage, at, shock: .38);
          }
        }
      case LiteCompanion.lumin:
        clone.cooldown = 1.35;
        _frontierCue(
          LiteFrontierEffect.coil,
          clone.id,
          at,
          target.position,
          .63,
        );
        _tctCompanionImpact(
          foe,
          damage * (target.attacking ? 1.45 : 1.12),
          at,
          slow: LiteRun.staffShockSlow,
        );
      case LiteCompanion.saldino:
        clone
          ..cooldown = 1.50
          .._swing = .24;
        _frontierCue(
          LiteFrontierEffect.solder,
          clone.id,
          at,
          target.position,
          1,
        );
        _tctCompanionImpact(foe, damage, at, slow: .40);
        final second = _tctCompanionTarget(
          clone,
          target.position,
          except: {foe},
          source: target.position,
          limit: 3.5,
          requireSight: true,
        );
        if (second != null) {
          _frontierCue(
            LiteFrontierEffect.solder,
            clone.id,
            target.position,
            second.position,
            1,
          );
          _tctCompanionImpact(
            second.actor,
            damage * .74,
            target.position,
            slow: .40,
          );
        }
      default:
        clone.cooldown = clone.weapon.cooldown * 1.22;
        _weaponAction(
          at,
          direction,
          clone.weapon,
          damage,
          ownerCanHeal: false,
          sourceCloneId: clone.id,
        );
    }
  }

  void _tctCompanionImpact(
    LiteClone? foe,
    double damage,
    Point<double> origin, {
    double push = 0,
    double slow = 0,
    double shock = 0,
  }) {
    final before = foe?.hp ?? hp;
    _tctHit(foe, damage);
    final after = foe?.hp ?? hp;
    if (after <= 0 || after >= before) return;
    if (shock > 0) _tctStagger(foe, shock);
    if (slow > 0) {
      final id = foe?.id ?? 0;
      _tctShock.update(id, (time) => max(time, slow), ifAbsent: () => slow);
    }
    if (push <= 0) return;
    final at = foe?.position ?? position;
    final next = _move(at, LiteRun._unit(at - origin) * push, .35);
    if (foe == null) {
      position = next;
    } else {
      foe.position = next;
    }
  }

  bool _tickTctDivoramitu(
    LiteClone clone,
    _LiteCompanionTarget? target,
    double elapsed,
  ) {
    if (clone._burrowDestination case final destination?) {
      final movementTime = _alliedMovementTime(elapsed);
      final step = min(
        1.0,
        movementTime / max(movementTime, clone._burrowTime),
      );
      clone.position += (destination - clone.position) * step;
      clone._burrowTime = max(0, clone._burrowTime - movementTime);
      if (clone._burrowTime > 0) return true;
      clone._burrowDestination = null;
      clone._swing = .23;
      final training = (clone.level - 1).clamp(0, 12) * .04;
      _divoramituFields.add(
        LiteDivoramituField(
          destination,
          5 * (1 + training),
          tctSource: clone.id,
        ),
      );
      _recordImpact(LiteImpactTarget.explosion, _nextId++, destination);
      _tctBurst(destination, 1.35, 17 * (1 + training), clone.id, 0, 0);
      return true;
    }
    if (clone._burrowCooldown > 0 ||
        target == null ||
        clone.position.distanceTo(target.position) > 7.5 ||
        _lineBlocked(clone.position, target.position)) {
      return false;
    }
    clone
      .._burrowDestination = _safePoint(target.position, .35, clone.position)
      .._burrowTime = .62
      .._burrowCooldown = 10;
    return true;
  }
}
