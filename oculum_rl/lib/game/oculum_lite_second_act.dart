part of 'oculum_lite_run.dart';

enum LiteRealm {
  inferno('Inferno', 'Quattro stirpi infernali. Spezza il patto del Diavolo.'),
  caramella(
    'Regno Caramella',
    'Segui gli avvallamenti. Divoramitù caccia sotto i savoiardi.',
  ),
  postea(
    'Postea',
    'Linea di montaggio runica. Droni e automi coprono angoli diversi.',
  );

  const LiteRealm(this.label, this.description);
  final String label, description;
}

enum LiteActRelic {
  fendente('Fendente', '+4% Danni. +3% se tocca Iride.'),
  iride('Iride', '+0,22 Oculum/s. +0,18 se tocca Fendente.'),
  custodia('Custodia', '−5% Danni subiti. −3% se tocca Iride.');

  const LiteActRelic(this.label, this.description);
  final String label, description;
}

class LiteBurrow {
  static const _minimumWarning = .82;
  static const _leapDuration = .76;

  double delay = 1.25;
  double warning = 0;
  double _warningDuration = _minimumWarning;
  double leap = 0;
  Point<double> start = const Point(0, 0);
  Point<double> end = const Point(0, 0);
  final _hit = <int>{};
  bool get exposed => leap > 0;
  double get progress => (leap / _leapDuration).clamp(0, 1);
  Map<String, Object> get frame => {
    'delay': delay,
    'warning': warning,
    if ((warning > 0 || exposed) && _warningDuration > _minimumWarning)
      'warningDuration': _warningDuration,
    'leap': leap,
    'start': _savePoint(start),
    'end': _savePoint(end),
    'hit': _hit.toList(),
  };
  void restore(Object? raw) {
    if (raw is! Map) return;
    delay = _num(raw['delay']).clamp(0, 4);
    warning = _num(raw['warning']).clamp(0, 6);
    _warningDuration = _num(
      raw['warningDuration'],
      max(_minimumWarning, warning),
    ).clamp(_minimumWarning, 6);
    leap = _num(raw['leap']).clamp(0, _leapDuration);
    start = _point(raw['start']);
    end = _point(raw['end']);
    _hit.addAll(_list(raw['hit']).whereType<int>().take(12));
  }
}

class LiteDivoramituField {
  LiteDivoramituField(this.center, this._damage, {int? tctSource})
    : _tctSource = tctSource;
  static const duration = 3.0;
  static const radius = 2.75;
  static const coreRadius = 1.20;
  static const _pulse = .6;

  final Point<double> center;
  final double _damage;
  final int? _tctSource;
  double remaining = duration;
  double _nextPulse = _pulse;

  Map<String, Object> get _frame => {
    'center': _savePoint(center),
    'damage': _damage,
    'remaining': remaining,
    'nextPulse': _nextPulse,
    if (_tctSource case final source?) 'tctSource': source,
  };

  static LiteDivoramituField _read(Map<String, dynamic> data) =>
      LiteDivoramituField(
          _point(data['center']),
          _num(data['damage']).clamp(0, 100),
          tctSource: data['tctSource'] is int ? data['tctSource'] as int : null,
        )
        ..remaining = _num(data['remaining']).clamp(0, duration)
        .._nextPulse = _num(data['nextPulse'], _pulse).clamp(0, _pulse);
}

extension _LitePetDivoramitu on LiteRun {
  bool _tickPetDivoramitu(
    LiteClone pet,
    LiteEnemy? enemy,
    Point<double> owner,
    double training,
    double elapsed,
  ) {
    if (pet._burrowDestination case final destination?) {
      final movementTime = _alliedMovementTime(elapsed);
      final step = min(1.0, movementTime / max(movementTime, pet._burrowTime));
      pet.position += (destination - pet.position) * step;
      pet._burrowTime = max(0, pet._burrowTime - movementTime);
      if (pet._burrowTime > 0) return true;
      pet._burrowDestination = null;
      pet._swing = .23;
      _divoramituFields.add(
        LiteDivoramituField(destination, 5 * (1 + training)),
      );
      _recordImpact(LiteImpactTarget.explosion, _nextId++, destination);
      for (final target in enemies) {
        if (target.hitboxContains(destination, extra: 1.35)) {
          _hitEnemy(
            target,
            17 * (1 + training),
            ownerCanHeal: false,
            impactFrom: destination,
          );
        }
      }
      return true;
    }
    if (pet._burrowCooldown > 0 ||
        enemy == null ||
        pet.position.distanceTo(owner) > 12 ||
        pet.position.distanceTo(enemy.position) > 7.5) {
      return false;
    }
    pet
      .._burrowDestination = _safePoint(enemy.position, .35, pet.position)
      .._burrowTime = .62
      .._burrowCooldown = 10;
    return true;
  }

  double _divoramituFieldPace(Point<double> at) {
    for (final field in _divoramituFields) {
      final distance = at.distanceTo(field.center);
      if (distance > LiteDivoramituField.coreRadius &&
          distance <= LiteDivoramituField.radius) {
        return .60;
      }
    }
    return 1;
  }

  bool _divoramituFieldSupports(LiteDivoramituField field, int? actorId) {
    final source = field._tctSource;
    if (_tctMatch == null) return source == null;
    return source != null &&
        actorId != null &&
        _tctCanAttack(source) &&
        tctCompanionOwner(source) == _tctAttackSlot(actorId);
  }

  double _divoramituAllyPace(Point<double> at, {int? actorId}) =>
      _divoramituFields.any(
        (field) =>
            at.distanceTo(field.center) <= LiteDivoramituField.radius &&
            _divoramituFieldSupports(field, actorId),
      )
      ? 1.40
      : 1;

  double _divoramituAllyAttack(Point<double> at, {int? actorId}) =>
      _divoramituFields.any(
        (field) =>
            at.distanceTo(field.center) <= LiteDivoramituField.coreRadius &&
            _divoramituFieldSupports(field, actorId),
      )
      ? 2
      : 1;

  double _divoramituRivalPace(Point<double> at, int actorId) {
    if (_tctMatch == null || _divoramituFields.isEmpty) return 1;
    final slot = _tctAttackSlot(actorId);
    if (slot == null) return 1;
    for (final field in _divoramituFields) {
      final source = field._tctSource;
      if (source == null || tctCompanionOwner(source) == slot) continue;
      final distance = at.distanceTo(field.center);
      if (distance > LiteDivoramituField.coreRadius &&
          distance <= LiteDivoramituField.radius &&
          _tctCanAttack(source)) {
        return .60;
      }
    }
    return 1;
  }

  void _tickDivoramituFields(double elapsed) {
    for (final field in _divoramituFields) {
      final source = field._tctSource;
      if (source != null && (_tctMatch == null || !_tctCanAttack(source))) {
        field.remaining = 0;
        continue;
      }
      final active = min(elapsed, field.remaining);
      field.remaining -= active;
      field._nextPulse -= active;
      if (field._nextPulse > 0 || active <= 0) continue;
      field._nextPulse += LiteDivoramituField._pulse;
      if (source != null) {
        for (final rival in _tctTargets(source)) {
          final at = rival?.position ?? position;
          if (at.distanceTo(field.center) <= LiteDivoramituField.coreRadius &&
              !_lineBlocked(field.center, at)) {
            _tctHit(rival, field._damage);
          }
        }
        continue;
      }
      for (final enemy in enemies) {
        if (enemy.position.distanceTo(field.center) <=
            LiteDivoramituField.coreRadius) {
          _hitEnemy(
            enemy,
            field._damage,
            ownerCanHeal: false,
            impactFrom: field.center,
          );
        }
      }
    }
    _divoramituFields.removeWhere((field) => field.remaining <= 0);
  }
}

typedef LiteActRelicLayout = ({String arena, int revision, String items});

extension LiteSecondAct on LiteRun {
  static const actTwoRooms = 4;
  bool get canChooseActTwo =>
      stage == LiteRun.secondActEntranceFloor &&
      restHub &&
      realm == null &&
      !inSolarDungeon &&
      !finished &&
      canHostUsePortal;
  LiteRealm get seededRealm =>
      LiteRealm.values[_LiteRandom(seed ^ 0x0ac72f41)
          .nextInt(LiteRealm.values.length)];
  bool get inActTwo => realm != null;
  bool get nextActTwoRoom => inActTwo && stageClear && actRoom < actTwoRooms;
  bool get canClaimActRelic =>
      inActTwo &&
      stageClear &&
      actRoom < actTwoRooms &&
      _actRelicClaims < actRoom &&
      actRelics.length < 3;

  LiteActRelicLayout get actRelicLayout => (
    arena: inputArena,
    revision: _actRelicRevision,
    items: actRelics.map((relic) => relic.name).join(','),
  );

  bool canEditActRelicsFor([LiteCoopFighter? fighter]) =>
      !finished &&
      stageClear &&
      (fighter == null
          ? hp > 0
          : fighter.hp > 0 &&
                fighter.connected &&
                !fighter.hired &&
                coopFighters.contains(fighter));

  bool takeActRelic(LiteActRelic relic) {
    if (!canClaimActRelic) return false;
    actRelics.add(relic);
    _actRelicClaims = actRoom;
    _actRelicRevision++;
    return true;
  }

  bool moveActRelic(int index, int direction) {
    final next = index + direction;
    if (!stageClear ||
        direction.abs() != 1 ||
        index < 0 ||
        index >= actRelics.length ||
        next < 0 ||
        next >= actRelics.length) {
      return false;
    }
    final relic = actRelics.removeAt(index);
    actRelics.insert(next, relic);
    _actRelicRevision++;
    return true;
  }

  double _relicEffect(
    LiteActRelic type,
    LiteActRelic link,
    double base,
    double extra,
  ) {
    var total = 0.0;
    for (var index = 0; index < actRelics.length; index++) {
      if (actRelics[index] != type) continue;
      total += base;
      if ((index > 0 && actRelics[index - 1] == link) ||
          (index + 1 < actRelics.length && actRelics[index + 1] == link)) {
        total += extra;
      }
    }
    return total;
  }

  double get relicDamage =>
      _relicEffect(LiteActRelic.fendente, LiteActRelic.iride, .04, .03);
  double get relicMana =>
      _relicEffect(LiteActRelic.iride, LiteActRelic.fendente, .22, .18);
  double get relicProtection =>
      _relicEffect(LiteActRelic.custodia, LiteActRelic.iride, .05, .03);

  void _tickRelicMana(double elapsed, [LiteCoopFighter? fighter]) {
    if (actRelics.isEmpty || stageClear) return;
    final income = relicMana * elapsed;
    if (fighter == null) {
      oculum = min(maxOculum, oculum + income);
    } else {
      fighter.oculum = min(fighter.maxOculum, fighter.oculum + income);
    }
  }

  bool enterSecondAct(LiteRealm area) {
    if (!canChooseActTwo) return false;
    _leaveInventoryDropRoom();
    realm = area;
    actRoom = 1;
    _openActRoom();
    return true;
  }

  bool advanceActTwo() {
    if (!nextActTwoRoom || !canHostUsePortal) return false;
    _leaveInventoryDropRoom();
    actRoom++;
    _openActRoom();
    return true;
  }

  void _openActRoom() {
    _clearArenaActions();
    _arenaEventStart = time;
    _consumeMealForVisit();
    _dismissRoomWolves();
    _powerOffers.clear();
    stageClear = restHub = false;
    _registerOpenRoom();
    arenaTrial = null;
    this.enemies.clear();
    loot.clear();
    projectiles.clear();
    groundShots.clear();
    _combatImpacts.clear();
    _prepareRoutedFloor();
    position = _floorSpawn;
    for (var i = 0; i < coopFighters.length; i++) {
      coopFighters[i].position = _coopSpawn(i);
    }
    for (final clone in clones) {
      clone.position = position + const Point(0, 1.55);
    }
    final shift = actRoom.isOdd ? 0.0 : 3.25;
    obstacles
      ..clear()
      ..addAll(switch (realm!) {
        LiteRealm.inferno => [
          _bossHallCover(9, 3.0 + shift, 2.5, 2.3, breakable: true),
          _bossHallCover(13.3, 14.2 - shift, 2.0, 3.5),
          _bossHallCover(21.0 + shift, 7.4, 2.3, 2.1, breakable: true),
        ],
        LiteRealm.caramella => [
          _bossHallCover(11.5, 6.5 + shift, 2.45, 1.8, breakable: true),
          _bossHallCover(14.4 + shift, 14.8, 3.6, 1.9),
          _bossHallCover(23.5, 4.2 + shift, 1.65, 3.2, breakable: true),
        ],
        LiteRealm.postea => [
          _bossHallCover(10.0, 3.4, 3.1, 3.8),
          _bossHallCover(10.0, 15.7, 3.1, 3.8),
          _bossHallCover(16.0 + shift, 7.4, 1.9, 1.85, breakable: true),
          _bossHallCover(22.0, 13.2 - shift, 2.45, 1.8, breakable: true),
        ],
      });
    _openFloorMap();
    _placeSecretRoom();
    final formation = switch (realm!) {
      LiteRealm.inferno => switch (actRoom) {
        1 => [
          LiteEnemyKind.demoneMinore,
          LiteEnemyKind.demoneMinore,
          LiteEnemyKind.demoneIntermedio,
        ],
        2 => [
          LiteEnemyKind.demoneIntermedio,
          LiteEnemyKind.demoneMinore,
          LiteEnemyKind.demoneIntermedio,
          LiteEnemyKind.demoneMinore,
        ],
        3 => [
          LiteEnemyKind.demoneMaggiore,
          LiteEnemyKind.demoneMaggiore,
          LiteEnemyKind.demoneIntermedio,
          LiteEnemyKind.diavolo,
        ],
        _ => [
          LiteEnemyKind.diavolo,
          LiteEnemyKind.demoneIntermedio,
          LiteEnemyKind.demoneMinore,
        ],
      },
      LiteRealm.caramella => switch (actRoom) {
        1 => [LiteEnemyKind.slime, LiteEnemyKind.slime, LiteEnemyKind.orbryx],
        2 => [
          LiteEnemyKind.divoramitu,
          LiteEnemyKind.slime,
          LiteEnemyKind.slime,
        ],
        3 => [LiteEnemyKind.orbryx, LiteEnemyKind.slime, LiteEnemyKind.orbryx],
        _ => [
          LiteEnemyKind.divoramituBoss,
          LiteEnemyKind.slime,
          LiteEnemyKind.slime,
        ],
      },
      LiteRealm.postea => switch (actRoom) {
        1 => [
          LiteEnemyKind.dronePostea,
          LiteEnemyKind.dronePostea,
          LiteEnemyKind.ragnoSaldatore,
        ],
        2 => [
          LiteEnemyKind.ragnoSaldatore,
          LiteEnemyKind.ragnoSaldatore,
          LiteEnemyKind.dronePostea,
        ],
        3 => [
          LiteEnemyKind.miruscyrus,
          LiteEnemyKind.dronePostea,
          LiteEnemyKind.ragnoSaldatore,
        ],
        _ => [
          LiteEnemyKind.miruscyrus,
          LiteEnemyKind.miruscyrus,
          LiteEnemyKind.dronePostea,
        ],
      },
    };
    final champion = switch (realm!) {
      LiteRealm.inferno => const [
        LiteEnemyKind.demoneMinore,
        LiteEnemyKind.demoneIntermedio,
        LiteEnemyKind.demoneMaggiore,
        LiteEnemyKind.diavolo,
      ][actRoom - 1],
      LiteRealm.caramella => const [
        LiteEnemyKind.slime,
        LiteEnemyKind.divoramitu,
        LiteEnemyKind.orbryx,
        LiteEnemyKind.divoramituBoss,
      ][actRoom - 1],
      LiteRealm.postea => const [
        LiteEnemyKind.dronePostea,
        LiteEnemyKind.ragnoSaldatore,
        LiteEnemyKind.miruscyrus,
        LiteEnemyKind.costrutto,
      ][actRoom - 1],
    };
    final present = formation.indexOf(champion);
    final chamberIndex = present >= 0 ? present : formation.length - 1;
    final enemies = [...formation]..[chamberIndex] = champion;
    quests
      ..clear()
      ..addAll([
        LiteQuest(
          'ii:${realm!.name}:$actRoom:ondata',
          'Supera la visitazione',
          enemies.length,
          4,
        ),
        LiteQuest(
          'ii:${realm!.name}:$actRoom:bottino',
          'Raccogli il bottino',
          2,
          6,
        ),
        LiteQuest(
          'ii:${realm!.name}:$actRoom:conquista',
          'Conquista la sala',
          1,
          0,
        ),
      ]);
    for (var i = 0; i < enemies.length; i++) {
      final kind = enemies[i];
      final x = kind.boss || kind.elite ? 25.5 : 17.7 + (i.isEven ? 0 : 3.4);
      final y = kind.boss ? 11.0 : 4.6 + i * 4.2;
      final enemy = _spawnEnemy(
        kind,
        i == chamberIndex ? chamberCenter : _bossHallPoint(Point(x, y)),
        bossEncounter:
            i == chamberIndex &&
            kind == LiteEnemyKind.costrutto &&
            realm == LiteRealm.postea &&
            actRoom == actTwoRooms,
      );
      enemy.cooldown += i * .14;
      if (i == chamberIndex) _seatChampion(enemy);
    }
    _placePatalpaEncounter();
    _placeBushAmbush();
    _syncInfernalPact();
    message =
        'Atto II · ${realm!.label} · Visitazione $actRoom/$actTwoRooms'
        ' · ${arenaEventKind!.label}';
  }

  bool _completeActRoom() {
    if (!inActTwo || stageClear) return false;
    final finalRoom = actRoom == actTwoRooms;
    _progressQuest(2);
    _offerPowers();
    _awardPartyObser(finalRoom ? 62 : 24);
    for (final (kind, unlockedAt) in [
      (LiteHero.demoneMinore, 1),
      (LiteHero.demoneIntermedio, 2),
      (LiteHero.demoneMaggiore, 3),
      (LiteHero.diavolo, 4),
    ]) {
      if (realm == LiteRealm.inferno && actRoom == unlockedAt) {
        achievements.add(LiteRun.heroUnlockKey(kind));
      }
    }
    if (finalRoom) {
      final boon = switch (realm!) {
        LiteRealm.inferno => LiteRestItem.spirale,
        LiteRealm.caramella => LiteRestItem.stufato,
        LiteRealm.postea => LiteRestItem.bastione,
      };
      void boost(LiteCoopFighter? fighter) {
        final kit = fighter?.supply ?? supply;
        final rank = boon.evolution ? min(3, kit.rank(boon) + 1) : 1;
        _grantRestItem(boon, rank, kit, fighter, min(lastStage, stage + 2));
      }

      boost(null);
      for (final fighter in coopFighters) {
        boost(fighter);
      }
      achievements.add('atto-ii-${realm!.name}');
      message = '${realm!.label} superato · 62 Obser e ${boon.label}.';
    } else {
      message = 'Visitazione completata · +24 Obser. Raggiungi il portale.';
    }
    stageClear = true;
    _awardCombatZoneDust();
    return true;
  }

  void _tickBurrow(LiteEnemy beast, double elapsed) {
    final state = beast.burrow!;
    if (beast.stunned > 0) {
      beast.stunned = max(0, beast.stunned - elapsed);
      // Below ground, the warning must still lead to an exposed leap.
      if (state.exposed) return;
    }
    final speedScale = beast.burrowSpeed / beast.kind.speed;
    if (state.leap > 0) {
      state.leap = min(
        LiteBurrow._leapDuration,
        state.leap + elapsed * speedScale,
      );
      beast.position = state.start + (state.end - state.start) * state.progress;
      final damage =
          beast.attackDamage *
          difficulty.enemyStrength *
          difficulty._enemyAttackPower *
          _challengeDamageScale(beast.kind, source: beast) *
          (beast.kind.boss ? 1.15 : 1.0);
      if (!invulnerable &&
          !hostDown &&
          beast.hitboxContains(position, extra: .26) &&
          state._hit.add(0)) {
        _damagePlayer(damage, hostileSourceId: beast.id);
      }
      for (final ally in _damageableAllies) {
        if (ally.hp <= 0 ||
            ally is LiteCoopFighter && ally.protected ||
            !beast.hitboxContains(ally.position, extra: .28) ||
            !state._hit.add(ally.id))
          continue;
        _hitAlly(ally, damage, hostileSourceId: beast.id);
      }
      if (state.leap >= LiteBurrow._leapDuration) {
        state.leap = 0;
        final recovery = beast.kind.boss
            ? (beast.hp < beast.maxHp * .5 ? .83 : 1.35)
            : 1.9;
        state.delay = difficulty._attackRecovery(
          recovery,
          state._warningDuration + LiteBurrow._leapDuration,
        );
        _recordImpact(LiteImpactTarget.explosion, _nextId++, beast.position);
      }
      return;
    }
    if (state.warning > 0) {
      final portion = min(1.0, elapsed * speedScale / state.warning);
      beast.position += (state.start - beast.position) * portion;
      state.warning = max(0, state.warning - elapsed * speedScale);
      if (state.warning == 0) state.leap = elapsed;
      return;
    }
    state.delay -= elapsed * speedScale * (1 + _floorCyclePressure(beast) * .22);
    if (state.delay > 0) return;
    final target = _enemyAimFrom(beast.position);
    var heading = LiteRun._unit(target - beast.position);
    if (heading.magnitude == 0) heading = const Point(1, 0);
    final rawStart = target - heading * 3.5;
    final rawEnd = target + heading * 4.1;
    Point<double> bounds(Point<double> p) =>
        Point(p.x.clamp(1, width - 1), p.y.clamp(1, height - 1));
    final start = bounds(rawStart);
    final warning = max(
      LiteBurrow._minimumWarning,
      beast.position.distanceTo(start) / 12,
    );
    state
      ..start = start
      ..end = bounds(rawEnd)
      ..warning = warning
      .._warningDuration = warning
      .._hit.clear();
    beast.attackTarget = state.end;
  }

  void _infernalMove(
    LiteHero character,
    Point<double> at,
    Point<double> direction,
    LiteCoopFighter? fighter,
    int grade, {
    bool open = false,
  }) {
    final owner = fighter?.id;
    final power = open ? LiteRun.openPower : 1.0;
    switch (character) {
      case LiteHero.demoneMinore:
        final arrived = _playableShadowStep(
          at,
          direction,
          fighter,
          distance: open ? 4.2 : 2.5,
          protection: .22,
        );
        _melee(
          arrived,
          direction,
          LiteWeapon.guanti,
          ((open ? 18 : 11) + grade * 4.0) * power,
          sourceCloneId: owner,
          ownerCanHeal: owner == null,
          reach: 2.4,
          minDot: .15,
        );
      case LiteHero.demoneIntermedio:
        if (open) {
          _openBurst(
            at,
            3.1 + grade * .27,
            (21 + 8.0 * grade) * power,
            owner ?? 0,
            push: 2.4,
          );
        } else {
          _fissure(at, direction, 6.8, 15 + grade * 4.0, owner);
        }
      case LiteHero.demoneMaggiore:
        final arrived = _playableShadowStep(
          at,
          direction,
          fighter,
          distance: open ? 5.1 : 3.2,
          protection: .26,
        );
        _openBurst(
          arrived,
          2.1 + grade * .3,
          ((open ? 23 : 12) + grade * 5.0) * power,
          owner ?? 0,
          push: .75,
        );
        if (open) {
          if (fighter == null) {
            oculum = min(maxOculum, oculum + 2);
          } else {
            fighter.oculum = min(fighter.maxOculum, fighter.oculum + 2);
          }
        }
      case LiteHero.diavolo:
        if (open) {
          _openFiveFlames(at, direction, fighter, grade);
        } else {
          _launchFireball(at, direction, 14 + grade * 4.0, 1, owner);
        }
      default:
        break;
    }
  }
}
