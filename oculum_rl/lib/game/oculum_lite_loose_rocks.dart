part of 'oculum_lite_run.dart';

enum LiteLoosePropKind {
  rock('Sasso', 1, 1),
  candy('Bastoncino di caramella', 3, 1.35),
  desertShard('Scheggia azzurra', 1, 1.4),
  forestThorn('Spina di rovo', 2, 1.15),
  runeInsulator('Isolatore runico', 2, 1.2),
  oreaStem('Stelo di Orea', 2, 1.15);

  const LiteLoosePropKind(this.label, this.charges, this.damageScale);

  final String label;
  final int charges;
  final double damageScale;
}

class LiteLooseProp {
  const LiteLooseProp(this.position, this.kind);

  final Point<double> position;
  final LiteLoosePropKind kind;
}

typedef _LiteHeldProp = ({LiteLoosePropKind kind, int charges});

extension LiteWeaponAnatomy on LiteHero {
  /// Whether the standard held weapon is visible in the hero's base form.
  bool get displaysEquippedWeapon => switch (this) {
    LiteHero.evasore ||
    LiteHero.duplicatore ||
    LiteHero.ashley ||
    LiteHero.scostubandito ||
    LiteHero.granScostumato ||
    LiteHero.curatorePeste ||
    LiteHero.pyrel ||
    LiteHero.lithra ||
    LiteHero.luce ||
    LiteHero.ombra ||
    LiteHero.cavaliereLunare ||
    LiteHero.reGoblin ||
    LiteHero.guardiaSolare ||
    LiteHero.eliteSolare ||
    LiteHero.guardianoSolare ||
    LiteHero.demoneMaggiore ||
    LiteHero.diavolo ||
    LiteHero.vedettaEiva ||
    LiteHero.pysciwarden ||
    LiteHero.lusierTre ||
    LiteHero.fabbro ||
    LiteHero.gablyn ||
    LiteHero.funerys ||
    LiteHero.vampiro => true,
    _ => false,
  };

  // Humanoid silhouettes with unarmed attacks or weapons drawn into the sprite.
  bool get _hasHumanoidHands => switch (this) {
    LiteHero.doppelganger ||
    LiteHero.assassino ||
    LiteHero.scostubanditoErrato ||
    LiteHero.scostubanditoVeteranoErrato ||
    LiteHero.aberrazioneSolare ||
    LiteHero.demoneMinore ||
    LiteHero.demoneIntermedio => true,
    _ => false,
  };
}

extension _LiteCopiedAnatomy on LiteEnemyKind {
  bool get _canGraspObject => switch (this) {
    LiteEnemyKind.scostubandito ||
    LiteEnemyKind.granScostumato ||
    LiteEnemyKind.gablyn ||
    LiteEnemyKind.guardiaLunare ||
    LiteEnemyKind.eliteLunare ||
    LiteEnemyKind.guardiaSolare ||
    LiteEnemyKind.eliteSolare ||
    LiteEnemyKind.aberrazioneSolare ||
    LiteEnemyKind.goblinColtello ||
    LiteEnemyKind.goblinFango ||
    LiteEnemyKind.goblinColla ||
    LiteEnemyKind.demoneMinore ||
    LiteEnemyKind.demoneIntermedio ||
    LiteEnemyKind.demoneMaggiore ||
    LiteEnemyKind.funerys ||
    LiteEnemyKind.corrottoRosso => true,
    _ => false,
  };
}

extension LiteLooseRocks on LiteRun {
  Iterable<LiteLooseProp> get looseProps sync* {
    for (final (_, prop) in _availableLooseProps) {
      yield prop;
    }
  }

  Iterable<Point<double>> get looseRockPositions =>
      looseProps.map((prop) => prop.position);

  bool canWieldLooseProps([LiteCoopFighter? fighter]) {
    if (isGhost(fighter) || (fighter?._night ?? _night).bat > 0) return false;
    final copied = (fighter == null ? mimic : fighter.mimic)?.kind;
    if (copied != null) return copied._canGraspObject;
    final character = fighter?.hero ?? hero;
    return character.displaysEquippedWeapon || character._hasHumanoidHands;
  }

  LiteLoosePropKind? heldProp([LiteCoopFighter? fighter]) =>
      canWieldLooseProps(fighter)
      ? _heldLooseProps[fighter?.id ?? 0]?.kind
      : null;

  int heldPropCharges([LiteCoopFighter? fighter]) => canWieldLooseProps(fighter)
      ? (_heldLooseProps[fighter?.id ?? 0]?.charges ?? 0)
      : 0;

  bool hasLooseRock([LiteCoopFighter? fighter]) => heldPropCharges(fighter) > 0;

  bool nearLooseRock([LiteCoopFighter? fighter]) =>
      _nearLooseProp(fighter) != null;

  bool pickUpLooseRock([LiteCoopFighter? fighter]) {
    final nearby = _nearLooseProp(fighter);
    if (nearby == null) return false;
    final (index, prop) = nearby;
    final arena = inputArena;
    _takenLooseProps[arena] = (_takenLooseProps[arena] ?? 0) | (1 << index);
    _heldLooseProps[fighter?.id ?? 0] = (
      kind: prop.kind,
      charges: prop.kind.charges,
    );
    if (fighter == null) {
      _attackHeld = false;
    } else {
      fighter
        ..firing = false
        .._attackHeld = false;
    }
    final name = prop.kind.label;
    message = '$name in mano · Clic sinistro per lanciare.';
    return true;
  }

  bool throwLooseRock(Point<double> target, [LiteCoopFighter? fighter]) {
    final id = fighter?.id ?? 0;
    final prop = _heldLooseProps[id];
    if (prop == null ||
        !target.x.isFinite ||
        !target.y.isFinite ||
        !_canHandleLooseProp(fighter)) {
      return false;
    }
    if (fighter == null
        ? _attackCooldown > 0 || _windup > 0 || clashDashing
        : fighter.cooldown > 0 || fighter._windup > 0) {
      return false;
    }

    final from = fighter?.position ?? position;
    final towards = LiteRun._unit(target - from);
    final direction = towards.magnitude > 0 ? towards : fighter?.aim ?? aim;
    final item = prop.kind;
    final damage = fighter == null
        ? weaponDamage
        : _guestWeaponDamage(fighter, fighter.weapon);
    _openAssassinBox(fighter);
    if (fighter == null) {
      wakeIdleScene();
      lookAt(target);
      _attackCooldown = .32 / attributeAttackSpeed();
    } else {
      wakeIdleScene(fighter.id);
      fighter
        ..firing = false
        ..aim = direction
        ..cooldown = .32 / attributeAttackSpeed(fighter);
    }
    projectiles.add(
      LiteProjectile(
        position: from,
        direction: direction,
        speed: 17,
        remaining: 8.5,
        damage: damage * item.damageScale,
        ownerCanHeal: fighter == null,
        sourceCloneId: fighter?.id,
        kind: LiteProjectileKind.looseRock,
        loosePropKind: item,
      ),
    );
    if (prop.charges == 1) {
      _heldLooseProps.remove(id);
    } else {
      _heldLooseProps[id] = (kind: item, charges: prop.charges - 1);
    }
    return true;
  }

  bool _canHandleLooseProp(LiteCoopFighter? fighter) =>
      !finished &&
      !shopOpen &&
      (fighter?.hp ?? hp) > 0 &&
      fighter?.connected != false &&
      canWieldLooseProps(fighter) &&
      (fighter?._night ?? _night).stun <= 0 &&
      !(fighter?.blocking ?? blocking) &&
      (fighter == null ? !rescuing : fighter._rescue == null) &&
      banditRopes(fighter) <= 0 &&
      gripRemaining(fighter) <= 0;

  (int, LiteLooseProp)? _nearLooseProp(LiteCoopFighter? fighter) {
    if (!_canHandleLooseProp(fighter) || hasLooseRock(fighter)) return null;
    final from = fighter?.position ?? position;
    (int, LiteLooseProp)? nearest;
    var bestDistance = 1.4;
    for (final candidate in _availableLooseProps) {
      final at = candidate.$2.position;
      final distance = from.distanceTo(at);
      if (distance <= bestDistance &&
          inExplorationAtrium(from) == inExplorationAtrium(at) &&
          _floorTrapSightClear(from, at)) {
        nearest = candidate;
        bestDistance = distance;
      }
    }
    return nearest;
  }

  Iterable<(int, LiteLooseProp)> get _availableLooseProps sync* {
    final arena = inputArena;
    final cacheKey = '$arena:${usesSuspendedFloor ? 1 : 0}:${biome.name}';
    if (_loosePropLayoutKey != cacheKey) {
      _loosePropLayout = _buildLoosePropLayout(arena);
      _loosePropLayoutKey = cacheKey;
    }
    final taken = _takenLooseProps[arena] ?? 0;
    for (final (index, prop) in _loosePropLayout.indexed) {
      final at = prop.position;
      if (taken & (1 << index) == 0 && !_blockedAt(at.x, at.y, .24)) {
        yield (index, prop);
      }
    }
  }

  List<LiteLooseProp> _buildLoosePropLayout(String arena) {
    final prop = realm == LiteRealm.caramella
        ? LiteLoosePropKind.candy
        : switch (biome) {
            LiteBiome.campo || LiteBiome.dungeon => LiteLoosePropKind.rock,
            LiteBiome.foresta => LiteLoosePropKind.forestThorn,
            LiteBiome.postea => LiteLoosePropKind.runeInsulator,
            LiteBiome.deserto => LiteLoosePropKind.desertShard,
            LiteBiome.orea => LiteLoosePropKind.oreaStem,
          };
    final layoutSeed = arena.codeUnits.fold(
      seed ^ 175343,
      (value, code) => ((value * 31) ^ code) & 0x7fffffff,
    );
    final random = _LiteRandom(layoutSeed);
    // Mix adjacent seeds before rolling the quantity, without moving the anchors.
    final countRng = _LiteRandom(layoutSeed ^ 315631)
      ..nextDouble()
      ..nextDouble();
    final count = 4 + countRng.nextInt(3);
    final anchors = usesSuspendedFloor
        ? [
            const Point<double>(29.35, 25.2),
            const Point<double>(16.8, 29.45),
            const Point<double>(42.65, 23.5),
            const Point<double>(47.2, 34.2),
            const Point<double>(8.95, 29.1),
            Point<double>(35.3, _northParkour ? 5.8 : 48.2),
          ]
        : const [
            Point<double>(12.5, 5.6),
            Point<double>(9.8, 13.1),
            Point<double>(22.3, 8.5),
            Point<double>(23, 18.4),
            Point<double>(28.6, 13.8),
            Point<double>(6.6, 17.3),
          ];
    return [
      for (final (index, anchor) in anchors.take(count).indexed)
        LiteLooseProp(
          anchor +
              Point(
                (random.nextDouble() - .5) * 1.18,
                (random.nextDouble() - .5) * 1.18,
              ),
          prop == LiteLoosePropKind.candy || index.isEven
              ? prop
              : LiteLoosePropKind.rock,
        ),
    ];
  }

  List<List<Object?>> get _heldLoosePropFrames => [
    for (final entry in _heldLooseProps.entries)
      [entry.key, entry.value.kind.name, entry.value.charges],
  ];

  void _restoreLooseProps(Map<String, dynamic> json) {
    if (json['takenLooseProps'] case final Map items) {
      for (final entry in items.entries.take(160)) {
        if (entry.key case final String arena when arena.length <= 60) {
          final mask = _int(entry.value) & 63;
          if (mask != 0) _takenLooseProps[arena] = mask;
        }
      }
    }
    for (final raw in _list(
      json['heldLooseProps'],
    ).take(LiteRun.maxCoopPlayers)) {
      if (raw is! List || raw.length != 3) continue;
      final id = _int(raw[0], -1);
      if (id != 0 && _coopFighterById(id) == null) continue;
      final kind = _enum(
        LiteLoosePropKind.values,
        raw[1],
        LiteLoosePropKind.rock,
      );
      final charges = _int(raw[2]).clamp(0, kind.charges);
      if (charges > 0) _heldLooseProps[id] = (kind: kind, charges: charges);
    }
  }
}
