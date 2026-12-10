part of 'oculum_lite_run.dart';

class LiteHiddenTreasurePlate {
  const LiteHiddenTreasurePlate(this.position, this.order, this.pressed);

  final Point<double> position;
  final int order;
  final bool pressed;
}

class _LiteHiddenChallenge {
  final guards = <int>{};
  final occupied = <int>{};
  int puzzleStep = 0;

  Map<String, Object> get frame => {
    if (guards.isNotEmpty) 'guards': guards.toList(),
    if (puzzleStep > 0) 'puzzle': puzzleStep,
    if (occupied.isNotEmpty) 'occupied': occupied.toList(),
  };

  void restore(Object? data) {
    guards.clear();
    occupied.clear();
    puzzleStep = 0;
    if (data is! Map) return;
    guards.addAll(
      _list(data['guards']).whereType<int>().where((id) => id > 0).take(6),
    );
    occupied.addAll(
      _list(data['occupied'])
          .whereType<int>()
          .where((index) => index >= 0 && index < 3)
          .take(3),
    );
    puzzleStep = _int(data['puzzle']).clamp(0, 3);
  }
}

extension LiteHiddenCombat on LiteRun {
  static const _challengePrefix = 'sfida-stanza-segreta:';
  static const _puzzlePrefix = 'piastre-stanza-segreta:';

  bool get hiddenTreasureCombat =>
      hiddenTreasureRoute != null && (_hiddenTreasure?.$3 ?? false);

  int get hiddenTreasureChallenges => achievements
      .where((record) => record.startsWith(_challengePrefix))
      .length;

  bool get hiddenTreasureGuarded =>
      hiddenTreasureCombat &&
      enemies.any(
        (enemy) => _hiddenChallenge.guards.contains(enemy.id) && enemy.hp > 0,
      );

  bool get _allowHiddenChest => secretRoomRevealed && !hiddenTreasureGuarded;

  bool isMegaPolloInDen(LiteEnemy enemy) =>
      hiddenTreasureRoute == LiteHiddenTreasureRoute.officina &&
      enemy.kind == LiteEnemyKind.megaPolloBionico &&
      _hiddenChallenge.guards.contains(enemy.id);

  void _beginHiddenChallenge(
    LiteHiddenTreasureRoute route,
    Point<double> witness,
  ) {
    _hiddenChallenge.restore(null);
    if (!achievements.add('$_challengePrefix$inputArena')) return;
    if (route == LiteHiddenTreasureRoute.officina) {
      final boss = _spawnEnemy(
        LiteEnemyKind.megaPolloBionico,
        const Point<double>(48.65, 50.55),
        alternateLivery: false,
      );
      boss.cooldown = .88;
      _hiddenChallenge.guards.add(boss.id);
      message = '${route.label} · Sconfiggi il Mega Pollo Bionico per aprire il baule.';
      return;
    }
    final (elite, escort, boss) = switch (secretEnvironmentBiome ?? biome) {
      LiteBiome.campo => (
        LiteEnemyKind.granScostumato,
        LiteEnemyKind.scostubandito,
        LiteEnemyKind.reGoblin,
      ),
      LiteBiome.foresta => (
        LiteEnemyKind.forestDemon,
        LiteEnemyKind.babyForestDemon,
        LiteEnemyKind.custodeLunare,
      ),
      LiteBiome.dungeon => (
        LiteEnemyKind.golemCarne,
        LiteEnemyKind.funerys,
        LiteEnemyKind.baghest,
      ),
      LiteBiome.postea => (
        LiteEnemyKind.costrutto,
        LiteEnemyKind.ragnoSaldatore,
        LiteEnemyKind.guardianoSolare,
      ),
      LiteBiome.deserto => (
        LiteEnemyKind.miruscyrus,
        LiteEnemyKind.rasvyr,
        LiteEnemyKind.thalvyr,
      ),
      LiteBiome.orea => (
        LiteEnemyKind.vegliante,
        LiteEnemyKind.orbryx,
        LiteEnemyKind.vesanybel,
      ),
    };
    final room = _treasureChamber(route);
    final centre = _treasureChest(route);
    final halfW = (room.right - room.left) * .27;
    final halfH = (room.bottom - room.top) * .24;
    // The encounter forms opposite whichever lip the first visitor crossed.
    final opposite = witness.y >= centre.y ? -1.0 : 1.0;
    final formation = [
      (elite, centre + Point(-halfW, opposite * halfH)),
      (escort, centre + Point(halfW, opposite * halfH)),
      (escort, centre + Point(halfW, -opposite * halfH)),
      if (hiddenTreasureChallenges % 3 == 0)
        (boss, centre + Point<double>(-.15, opposite * (halfH - .85))),
    ];
    for (final (kind, point) in formation) {
      final guard = _spawnEnemy(kind, point, alternateLivery: false);
      if (kind.elite) {
        guard._maxHp *= 1.5;
        guard.hp = guard.maxHp;
      }
      _hiddenChallenge.guards.add(guard.id);
      _rallyGuard(guard, witness, LiteGuardMode.allerta);
    }
    message = 'Custodi di ${route.label} · Sconfiggili per aprire il baule.';
  }

  LiteSecretRelic _rewardHiddenChallenge(LiteCoopFighter? fighter) {
    final rng = _LiteRandom(
      seed ^
          (stage * 27799) ^
          (actRoom * 16307) ^
          (thirdRoom * 8191) ^
          ((realm?.index ?? 0) * 2753) ^
          (secretDepth * 16397) ^
          0x8bdcf,
    )..nextDouble();
    final prize =
        LiteSecretRelic.values[rng.nextInt(LiteSecretRelic.values.length)];
    _secretRelics.putIfAbsent(fighter?.account ?? '', () => {}).add(prize);
    return prize;
  }

  List<LiteHiddenTreasurePlate> get hiddenTreasurePlates {
    final route = hiddenTreasureRoute;
    if (route == null || !hiddenTreasureCombat || !_allowHiddenChest) {
      return const [];
    }
    final room = _treasureChamber(route);
    final middle = _treasureChest(route);
    final w = (room.right - room.left) * .395;
    final h = (room.bottom - room.top) * .345;
    final points = [
      middle + Point(-w, -h),
      middle + Point(w, -h),
      middle + Point(-w, h),
    ];
    final permute = (seed ^ stage ^ (actRoom << 3) ^ thirdRoom ^ secretDepth) % 6;
    final start = permute % 3;
    final direction = permute < 3 ? 1 : -1;
    return [
      for (var i = 0; i < 3; i++)
        LiteHiddenTreasurePlate(
          points[(start + i * direction) % 3],
          i + 1,
          _hiddenChallenge.puzzleStep > i,
        ),
    ];
  }

  void _tickHiddenTreasurePlates() {
    if (!hiddenTreasureCombat ||
        achievements.contains('$_puzzlePrefix$inputArena'))
      return;
    final plates = hiddenTreasurePlates;
    if (plates.isEmpty) return;
    final actors = [
      if (canActAsFighter()) (position, null),
      for (final guest in coopFighters)
        if (guest.connected && canActAsFighter(guest)) (guest.position, guest),
    ];
    final occupied = <int>{};
    for (final (at, guest) in actors) {
      if (_dashLandings.containsKey(guest?.id ?? 0)) continue;
      for (final (index, plate) in plates.indexed) {
        if (at.distanceTo(plate.position) > .42 ||
            !occupied.add(index) ||
            _hiddenChallenge.occupied.contains(index))
          continue;
        if (index == _hiddenChallenge.puzzleStep) {
          _hiddenChallenge.puzzleStep++;
        } else {
          _hiddenChallenge.puzzleStep = index == 0 ? 1 : 0;
        }
        if (_hiddenChallenge.puzzleStep == plates.length &&
            achievements.add('$_puzzlePrefix$inputArena')) {
          _applyRareFloorBuff(LiteRareFloorBuff.scudo, guest);
          message = 'Sigilli collegati · Scudo normale.';
          return;
        }
      }
    }
    _hiddenChallenge.occupied
      ..clear()
      ..addAll(occupied);
  }
}
