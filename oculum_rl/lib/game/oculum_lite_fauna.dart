part of 'oculum_lite_run.dart';

enum LiteAnimal {
  pollo(LiteHero.pollo, LiteEnemyKind.pollo),
  raganella(LiteHero.raganella, LiteEnemyKind.raganella),
  pipistrello(LiteHero.pipistrello, LiteEnemyKind.pipistrello);

  const LiteAnimal(this.hero, this.creature);
  final LiteHero hero;
  final LiteEnemyKind creature;

  static LiteAnimal? forHero(LiteHero hero) =>
      values.where((animal) => animal.hero == hero).firstOrNull;
  static LiteAnimal? forCreature(LiteEnemyKind kind) =>
      values.where((animal) => animal.creature == kind).firstOrNull;
}

extension LiteFauna on LiteRun {
  bool get faunaAggressive => faunaAggressiveFor();

  bool faunaAggressiveFor([LiteCoopFighter? fighter]) {
    final history = _faunaHistory(fighter);
    return history.length -
            (history.contains(visibleCampaignFloor) ? 1 : 0) >=
        6;
  }
  int get provokedFaunaRooms => _provokedRooms.length;
  int get sparedFaunaRooms => _sparedRooms.length;
  Iterable<LiteEnemy> get _attackableCreatures => enemies.followedBy(fauna);
  bool _isFaunaCreature(LiteEnemy creature) =>
      LiteAnimal.forCreature(creature.kind) != null || fauna.contains(creature);

  void _populateFauna() {
    final habitat = switch (biome) {
      LiteBiome.campo || LiteBiome.deserto => LiteAnimal.pollo,
      LiteBiome.foresta || LiteBiome.orea => LiteAnimal.raganella,
      LiteBiome.dungeon || LiteBiome.postea => LiteAnimal.pipistrello,
    };
    final species = <LiteAnimal>{habitat};
    if (stage % 3 == 0) species.add(LiteAnimal.pollo);
    if (biome == LiteBiome.foresta || biome == LiteBiome.orea)
      species.add(LiteAnimal.pollo);
    if (biome == LiteBiome.foresta && stage.isEven && !solarCampaign) {
      const wolf = LiteEnemyKind.lupoLunare;
      for (final offset in const [
        Point<double>(15, 5),
        Point<double>(18, 6.4),
      ]) {
        fauna.add(
          LiteEnemy(
            _nextId++,
            wolf,
            _safePoint(floorPoint(offset), wolf.radius, _spawnForFauna),
            LiteCompanion.lupoAlleato.life,
          ),
        );
      }
    }
    if (biome == LiteBiome.foresta && stage % 3 != 1) {
      const armadillo = LiteEnemyKind.armadilloCorazzato;
      const clearing = Point<double>(9.7, 16.6);
      fauna.add(
        LiteEnemy(
          _nextId++,
          armadillo,
          _safePoint(floorPoint(clearing), armadillo.radius, _spawnForFauna),
          armadillo.health.toDouble(),
        ),
      );
    }
    if (biome == LiteBiome.orea) {
      const kind = LiteEnemyKind.gambio;
      final colors = _LiteRandom(seed ^ stage * 5521 ^ 0xa54f);
      final palette = colors.nextInt(100) < 24
          ? kind.canonicalLiveries[colors.nextInt(2)]
          : null;
      fauna.add(
        LiteEnemy(
          _nextId++,
          kind,
          _safePoint(
            floorPoint(const Point<double>(12.7, 15.4)),
            kind.radius,
            _spawnForFauna,
          ),
          kind.health * (palette?.lifeScale ?? 1),
        )..livery = palette,
      );
    }
    if (biome == LiteBiome.orea && stage.isOdd) {
      const orb = LiteEnemyKind.orbryx;
      const point = Point<double>(19, 15.3);
      fauna.add(
        LiteEnemy(
          _nextId++,
          orb,
          _safePoint(floorPoint(point), orb.radius, _spawnForFauna),
          orb.health.toDouble(),
        ),
      );
    }
    _addFordFauna();
    final rng = _LiteRandom(seed ^ (stage + 1) * 7889);
    var lane = 0;
    for (final animal in species) {
      final candidate = Point(
        11.5 + rng.nextDouble() * 8,
        lane++ == 0 ? 4.5 : 17.5,
      );
      final point = _safePoint(
        floorPoint(candidate),
        animal.creature.radius,
        _spawnForFauna,
      );
      fauna.add(
        LiteEnemy(
          20000 + stage * 4 + animal.index,
          animal.creature,
          point,
          animal.creature.health.toDouble(),
        ),
      );
    }
    _ensureChickenFlock();
  }

  static String _mechanicalChickenGuestKey(String account) =>
      'pollo-meccanico-ospite-$account';

  bool get _hasChickenTrialParticipant =>
      allowMechanicalChicken && _provokedRooms.isEmpty ||
      coopFighters.any(
        (fighter) =>
            fighter.allowMechanicalChicken && _faunaHistory(fighter).isEmpty,
      );

  void _ensureChickenFlock() {
    if (!_hasChickenTrialParticipant ||
        restHub ||
        goblinCamp ||
        inActTwo ||
        inSolarDungeon) {
      return;
    }
    final chickens = fauna
        .where((animal) => animal.kind == LiteEnemyKind.pollo)
        .toList();
    if (chickens.length != 1) return;
    final first = chickens.single;
    final center = first.position;
    const edges = [Point<double>(-1.15, .92), Point<double>(1.15, .92)];
    for (var i = 0; i < edges.length; i++) {
      fauna.add(
        LiteEnemy(
          21000 + stage * 2 + i,
          first.kind,
          _safePoint(center + edges[i], first.kind.radius, center),
          first.kind.health.toDouble(),
        ),
      );
    }
  }

  void _tickMechanicalChickenTrial(double seconds, Point<double> movement) {
    if (!_hasChickenTrialParticipant ||
        restHub ||
        goblinCamp ||
        inSolarDungeon ||
        inActTwo) {
      _chickenTrial.clear();
      return;
    }
    final chickens = fauna
        .where((animal) => animal.kind == LiteEnemyKind.pollo && animal.hp > 0)
        .toList();
    if (chickens.length < 3) {
      _chickenTrial.clear();
      return;
    }
    final center =
        chickens.fold(
          const Point<double>(0, 0),
          (sum, animal) => sum + animal.position,
        ) *
        (1 / chickens.length);
    void count(int id, Point<double> at, bool still, String unlock) {
      if (achievements.contains(unlock)) return;
      if (!still ||
          LiteRun._distance(at, center) > 1.4 ||
          chickens
                  .where(
                    (animal) => LiteRun._distance(at, animal.position) <= 3,
                  )
                  .length <
              3) {
        _chickenTrial.remove(id);
        return;
      }
      final elapsed = (_chickenTrial[id] ?? 0) + seconds;
      if (elapsed >= 10 - 1e-8) {
        achievements.add(unlock);
        _chickenTrial.remove(id);
        message = 'Circuito del pollaio · Pollo Meccanico giocabile.';
      } else {
        _chickenTrial[id] = elapsed;
      }
    }

    if (allowMechanicalChicken && _provokedRooms.isEmpty) {
      count(
        0,
        position,
        movement.magnitude == 0 &&
            !hostDown &&
            !clashDashing &&
            _burstTime <= 0,
        LiteRun.heroUnlockKey(LiteHero.polloMeccanico),
      );
    }
    for (final fighter in coopFighters) {
      if (fighter.allowMechanicalChicken &&
          _faunaHistory(fighter).isEmpty &&
          fighter.connected &&
          fighter.hp > 0) {
        count(
          fighter.id,
          fighter.position,
          fighter.stride.speed <= .05 && fighter._dashRemaining <= 0,
          _mechanicalChickenGuestKey(fighter.account),
        );
      } else {
        _chickenTrial.remove(fighter.id);
      }
    }
  }

  Point<double> get _spawnForFauna => floorPoint(const Point(8, 11));

  void _tickFauna(double elapsed) {
    if (restHub || goblinCamp) return;
    _ensureChickenFlock();
    final hated = _hatedNaturePlayers;
    for (final animal in fauna) {
      if (animal.hp <= 0) continue;
      _tickEnemyConditions(animal, elapsed);
      if (animal.hp <= 0) continue;
      final pace = elapsed * animal.conditions._pace *
          animal.frozenTearPace(time);
      final previous = animal.position;
      animal._strikePose = max(0, animal._strikePose - elapsed);
      final wild =
          animal.kind == LiteEnemyKind.lupoLunare ||
          animal.kind == LiteEnemyKind.orbryx ||
          animal.kind == LiteEnemyKind.gambio;
      if (wild) {
        animal.shockRemaining = max(0, animal.shockRemaining - elapsed);
        if (animal.shockRemaining <= 0) {
          animal.shockSource = null;
          animal._gambioThreat = null;
        }
      }
      if (_tickEnemyGuard(animal, elapsed) || animal.conditions.frozen) {
        animal.hitFlash = max(0, animal.hitFlash - elapsed);
        animal.stride._track(previous, previous, elapsed);
        continue;
      }
      final fleeing = wild && animal.shockSource != null;
      if (fleeing && _nature.faunaTargets.containsKey(animal.id)) {
        _cancelFaunaStrike(animal);
      }
      if (fleeing && animal.kind == LiteEnemyKind.gambio) {
        _fleeGambio(animal, pace);
      } else if (animal.kind.fordBoar && animal.windup > 0) {
        _tickFordBoar(animal, pace);
      } else if (!fleeing && _tickVengefulFauna(animal, pace, hated)) {
        animal.hitFlash = max(0, animal.hitFlash - elapsed);
      } else if (animal.kind.fordBoar) {
        _tickFordBoar(animal, pace);
      } else if (animal.kind.armoredArmadillo) {
        _tickTerritorialArmadillo(animal, pace);
      } else {
        animal.hitFlash = max(0, animal.hitFlash - elapsed);
        if (_hasChickenTrialParticipant &&
            animal.kind == LiteEnemyKind.pollo &&
            (stageClear || _chickenTrial.isNotEmpty)) {
          animal.stride._track(previous, animal.position, elapsed);
          continue;
        }
        final source = animal.shockSource;
        final phase = time * .58 + animal.id * 1.47;
        final curious =
            animal.kind == LiteEnemyKind.gambio &&
            source == null &&
            !hostDown &&
            !isGhost() &&
            animal.position.distanceTo(position) < 4.1;
        final direction = source != null
            ? LiteRun._unit(animal.position - source)
            : curious
            ? LiteRun._unit(position - animal.position)
            : Point(cos(phase), sin(phase));
        final someoneNearby =
            curious && animal.position.distanceTo(position) < 1.1;
        if (!someoneNearby &&
            (source != null || curious || sin(phase * 1.6) > .1)) {
          animal.position = _move(
            animal.position,
            direction * (pace * (source == null ? .82 : animal.kind.speed)),
            animal.radius,
          );
        }
      }
      if (inExplorationAtrium(animal.position)) animal.position = previous;
      animal.stride._track(previous, animal.position, elapsed);
      if (animal.kind == LiteEnemyKind.gambio || animal.kind.fordBoar) {
        final travel = animal.position.x - previous.x;
        if (travel.abs() > .002) animal._bodyFacingRight = travel > 0;
      }
    }
    for (final animal in fauna.where((animal) => animal.hp <= 0)) {
      _nature.faunaTargets.remove(animal.id);
    }
    fauna.removeWhere((animal) => animal.hp <= 0);
  }

  void _fleeGambio(LiteEnemy animal, double elapsed) {
    animal.hitFlash = max(0, animal.hitFlash - elapsed);
    final id = animal._gambioThreat;
    final fighter = _coopFighterById(id);
    final predator = switch (id) {
      0 when !hostDown && !isGhost() => position,
      _ when fighter != null && fighter.connected && fighter.hp > 0 => fighter.position,
      _ => null,
    };
    final at = animal.position;
    final away = LiteRun._unit(at - (predator ?? animal.shockSource!));
    final heading = away.magnitude > .01
        ? away : Point<double>(animal.bodyFacingRight == false ? -1 : 1, 0);
    final escape = _chooseLane(at, heading, elapsed * animal.kind.speed, animal.radius,
        rightFirst: animal.id.isEven);
    if (escape != at && !inExplorationAtrium(escape)) {
      animal.position = escape;
      return;
    }
    if (id == null || predator == null || predator.distanceTo(at) > animal.radius + .58 ||
        !_guardCanSee(at, predator) || openProtects(id) ||
        (fighter?.burstRemaining ?? burstRemaining) > 0) {
      return;
    }
    var pushed = predator;
    for (var i = 0; i < 6; i++) {
      final next = _move(pushed, heading * -.10, LiteRun._playerRadius);
      if (next == pushed || inExplorationAtrium(next)) break;
      pushed = next;
    }
    if (pushed == predator) return;
    if (fighter == null) {
      position = pushed;
    } else {
      fighter.position = pushed;
    }
    animal._gambioThreat = null;
    animal._bodyFacingRight = heading.x < 0;
    animal._strikePose = animal.kind._thirdGroundStrikePose;
    _bestiaryCue(LiteBestiaryCue.gambioShove, at, heading * -1,
        predator.distanceTo(pushed), -animal.id);
  }

  void _noteFaunaHit(LiteEnemy creature, LiteCoopFighter? fighter, {required bool direct}) {
    final from = fighter?.position ?? position;
    if (creature.kind == LiteEnemyKind.gambio) {
      if (direct) creature._gambioThreat = fighter?.id ?? 0;
      final fromSide = creature.position.x - from.x;
      if (fromSide.abs() > .002) creature._bodyFacingRight = fromSide > 0;
    }
    creature.shockSource = from;
    creature.shockRemaining = 1;
    _noteFaunaProvocation(fighter);
  }

  void _noteFaunaProvocation(LiteCoopFighter? fighter) {
    final history = fighter == null
        ? _provokedRooms
        : _nature.guestProvocations.putIfAbsent(fighter.account, () => {});
    if (history.add(visibleCampaignFloor) && history.length == 6) {
      if (fighter == null) {
        achievements.add('fauna-in-allarme');
      } else {
        achievements.add('fauna-in-allarme-ospite-${fighter.account}');
      }
      message = fighter == null
          ? 'La fauna ha imparato a temerti. Dalla prossima stanza ti attacca a vista.'
          : 'La fauna ha imparato a temere ${fighter.name}. Dalla prossima stanza lo attacca a vista.';
    }
  }

  void _noteFaunaCleared() {
    if (fauna.isEmpty ||
        _provokedRooms.contains(visibleCampaignFloor) ||
        goblinCamp) {
      return;
    }
    if (!_sparedRooms.add(stage)) return;
    _progressOptionalQuest('fauna');
    for (final animal in fauna) {
      final species = LiteAnimal.forCreature(animal.kind);
      if (species != null)
        achievements.add('fauna-risparmiata-${species.name}');
    }
    if (_sparedRooms.length >= 3) {
      _unlockAnimal(LiteAnimal.pollo, 'Amico di penna');
    }
    if (_sparedRooms.length >= 4 &&
        achievements.contains('fauna-risparmiata-raganella')) {
      _unlockAnimal(LiteAnimal.raganella, 'Sovrana dello stagno');
    }
    if (_sparedRooms.length >= 5 &&
        achievements.contains('fauna-risparmiata-pipistrello')) {
      _unlockAnimal(LiteAnimal.pipistrello, 'Ospite del tramonto');
    }
  }

  void _unlockAnimal(LiteAnimal animal, String title) {
    if (achievements.add(LiteRun.heroUnlockKey(animal.hero))) {
      achievements.add('fauna-premio-${animal.name}');
      message = '$title · ${animal.creature.label} giocabile.';
    }
  }

  bool _tryAnimalRebirth([LiteCoopFighter? fighter]) {
    final former = fighter?.hero ?? hero;
    if (LiteAnimal.forHero(former) == null || _rng.nextInt(100) >= 12) {
      return false;
    }
    final fraction = difficulty.index >= LiteDifficulty.difficile.index
        ? .30
        : .65;
    achievements.add(LiteRun.heroUnlockKey(LiteHero.doppelganger));
    if (fighter == null) {
      hero = LiteHero.doppelganger;
      weapon = LiteWeapon.guanti;
      hp = maxHp * fraction;
      _invulnerability = 1.9;
      _windup = _burstTime = 0;
      _block.held = false;
      endRescue();
    } else {
      fighter
        ..hero = LiteHero.doppelganger
        ..weapon = LiteWeapon.guanti
        ..hp = fighter.maxHp * fraction
        .._protection = 1.9
        .._windup = 0
        .._dashRemaining = 0;
      fighter._block.held = false;
      endRescue(fighter);
    }
    message =
        'Muta del Doppelganger · ritorni con il ${(fraction * 100).round()}% della Vita.';
    return true;
  }

  bool _animalStrike(
    LiteHero animal,
    Point<double> origin,
    Point<double> direction,
    int level,
    int? owner,
  ) {
    final fighter = _coopFighterById(owner);
    if (animal == LiteHero.polloMeccanico) {
      final extraDamage = _attributeDamage(fighter) / 3;
      final range = 11.5 * attributeAttackReach(fighter);
      final forward = LiteRun._unit(direction);
      final side = Point(-forward.y, forward.x);
      for (var index = -1; index <= 1; index++) {
        final at = origin + forward * .36 + side * (.23 * index);
        projectiles.add(
          LiteProjectile(
            position: _blocked(at, .1) ? origin : at,
            direction: _rotate(forward, index * .16),
            speed: 18,
            remaining: range,
            damage: 7 + level * .75 + extraDamage,
            magic: true,
            kind: LiteProjectileKind.posteaRay,
            ownerCanHeal: owner == null,
            sourceCloneId: owner,
          ),
        );
      }
      return true;
    }
    if (LiteAnimal.forHero(animal) == null) return false;
    _melee(
      origin,
      direction,
      LiteWeapon.guanti,
      (animal == LiteHero.pollo ? 11.0 : 9.0) +
          level +
          _attributeDamage(fighter),
      ownerCanHeal: owner == null,
      sourceCloneId: owner,
      reach:
          (animal == LiteHero.raganella ? 3.1 : 1.85) *
          attributeAttackReach(fighter),
      minDot: .42,
    );
    return true;
  }

  bool _ownsPosteaEgg(LiteProjectile ray, LiteProjectile egg) =>
      egg.kind == LiteProjectileKind.posteaEgg &&
      egg.fromEnemy == ray.fromEnemy &&
      egg.eggFuse != null &&
      egg.remaining > 0 &&
      ray.sourceCloneId == egg.sourceCloneId;

  void _steerPosteaRay(LiteProjectile shot, double elapsed) {
    Point<double>? target;
    var best = 100.0;
    for (final egg in projectiles) {
      if (!_ownsPosteaEgg(shot, egg)) continue;
      final offset = egg.position - shot.position;
      final direction = LiteRun._unit(offset);
      final aim = shot.direction;
      if (offset.magnitude > 10 ||
          aim.x * direction.x + aim.y * direction.y < .93 ||
          _lineBlocked(shot.position, egg.position)) {
        continue;
      }
      final distance = offset.magnitude * offset.magnitude;
      if (distance < best) {
        best = distance;
        target = egg.position;
      }
    }
    if (target == null) {
      for (final enemy in enemies) {
        if (enemy.hp <= 0 || _enemyIntangible(enemy)) continue;
        final distance = LiteRun._distanceSquared(
          shot.position,
          enemy.position,
        );
        if (distance >= best || _lineBlocked(shot.position, enemy.position))
          continue;
        best = distance;
        target = enemy.position;
      }
    }
    if (target == null) return;
    final desired = LiteRun._unit(target - shot.position);
    // Turn at a limited angle, keeping the three trajectories readable.
    final direction = shot.direction;
    final angle = atan2(
      direction.x * desired.y - direction.y * desired.x,
      direction.x * desired.x + direction.y * desired.y,
    );
    final limit = 5.4 * elapsed;
    shot.direction = _rotate(direction, angle.clamp(-limit, limit));
  }

  bool _ignitePosteaEgg(LiteProjectile ray, Point<double> at) {
    for (final egg in projectiles) {
      if (_ownsPosteaEgg(ray, egg) &&
          LiteRun._distanceSquared(at, egg.position) <= .34 * .34) {
        _explodeEgg(egg);
        return true;
      }
    }
    return false;
  }

  void _throwEggs(
    Point<double> origin,
    Point<double> direction,
    int? owner, {
    required double damage,
    required double spread,
    bool mechanical = false,
  }) {
    final heading = LiteRun._unit(direction);
    final away = heading * -1.0;
    final side = Point(-heading.y, heading.x);
    for (var i = -1; i <= 1; i++) {
      final at = origin + away * .42 + side * (.13 * i);
      projectiles.add(
        LiteProjectile(
          position: _blocked(at, .1) ? origin : at,
          direction: _rotate(away, spread * i),
          speed: mechanical ? 14 : 12,
          remaining: mechanical ? 6.8 : 4.2,
          damage: damage,
          kind: mechanical
              ? LiteProjectileKind.posteaEgg
              : LiteProjectileKind.egg,
          ownerCanHeal: owner == null,
          sourceCloneId: owner,
        ),
      );
    }
  }

  void _tickEgg(LiteProjectile shot, double elapsed) {
    if (shot.eggFuse case final end?) {
      shot.eggFuse = end - elapsed;
      if (shot.eggFuse! <= 1e-9) _explodeEgg(shot);
      return;
    }
    final distance = min(shot.remaining, shot.speed * elapsed);
    final next = shot.position + shot.direction * distance;
    if (shot.isMegaPolloEgg && !_megaPolloSameArea(shot.origin, next)) {
      shot.remaining = 0;
      return;
    }
    if (_blocked(next, .14)) {
      shot.eggFuse = .9;
      return;
    }
    shot.position = next;
    if (!shot.isMegaPolloEgg &&
        (_tctEggContact(shot) ||
            _attackableCreatures.any(
              (enemy) =>
                  enemy.hp > 0 &&
                  LiteRun._distance(next, enemy.position) <= enemy.radius + .14,
            ))) {
      _explodeEgg(shot);
      return;
    }
    shot.remaining -= distance;
    if (shot.remaining <= 1e-9) {
      shot.remaining = 1;
      shot.eggFuse = .9;
    }
  }

  void _explodeEgg(LiteProjectile shot) {
    if (shot.isMegaPolloEgg) {
      _explodeMegaPolloEgg(shot);
    } else {
      _openBurst(
        shot.position,
        shot.kind == LiteProjectileKind.posteaEgg ? 2.25 : 1.65,
        shot.damage,
        shot.sourceCloneId ?? 0,
        push: .48,
      );
    }
    _recordImpact(LiteImpactTarget.explosion, _nextId++, shot.position);
    shot.remaining = 0;
  }
}
