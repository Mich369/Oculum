part of 'oculum_lite_run.dart';

enum _SecretRosterAction {
  impact,
  spike,
  pounce,
  grapple,
  sidestep,
  repel,
  ward,
  cover,
  heal,
  leech,
}

class _SecretRosterMove {
  const _SecretRosterMove(
    this.id,
    this.label,
    this.shape,
    this.action,
    this.startRange,
    this.extent,
    this.width,
    this.windup,
    this.recovery,
    this.damage, {
    this.guard = 0,
    this.singleTarget = false,
    this.sourceId,
    this.element,
  });

  final String id, label, shape;
  final _SecretRosterAction action;
  final double startRange, extent, width, windup, recovery, damage, guard;
  final bool singleTarget;
  final String? sourceId, element;
}

class _SecretRosterProfile {
  const _SecretRosterProfile(
    this.hp,
    this.pace,
    this.flank,
    this.moves, {
    this.radius = .52,
    this.width = 2.4,
    this.body = 'quadrupede',
    this.holdsWeapon = false,
  });

  final double hp, pace, flank;
  final List<_SecretRosterMove> moves;
  final double radius, width;
  final String body;
  final bool holdsWeapon;
}

const _secretAuthoredRosterProfiles = {
  'habitat_foresta_elementale_mantide_dell_aureola':
      _SecretRosterProfile(92, 3.45, .34, [
        _SecretRosterMove(
          'aureola-raggio',
          'Raggio di luce',
          'line',
          _SecretRosterAction.impact,
          7.8,
          8.2,
          .41,
          .68,
          .94,
          17,
        ),
        _SecretRosterMove(
          'aureola-caccia',
          'Caccia serrata',
          'cone',
          _SecretRosterAction.pounce,
          3.95,
          4.1,
          .71,
          .50,
          1.24,
          23,
        ),
      ]),
  'habitat_sotterraneo_maggiore_rospo_del_ferro_lunare':
      _SecretRosterProfile(131, 2.35, .10, [
        _SecretRosterMove(
          'ferro-spina',
          'Spina del ferro lunare',
          'line',
          _SecretRosterAction.spike,
          6.5,
          7,
          .29,
          .62,
          1.16,
          19,
        ),
        _SecretRosterMove(
          'ferro-presa',
          'Nodo di presa',
          'circle',
          _SecretRosterAction.grapple,
          4.4,
          1.60,
          0,
          .85,
          1.45,
          22,
        ),
      ]),
  'eiva_serracapo_mosaici_variante_acqua': _SecretRosterProfile(117, 3.6, .80, [
    _SecretRosterMove(
      'malleus-wash',
      'Malleus Wash',
      'cone',
      _SecretRosterAction.impact,
      4.9,
      5.3,
      .55,
      .58,
      .95,
      24,
    ),
    _SecretRosterMove(
      'concha-slide',
      'Concha Slide',
      'line',
      _SecretRosterAction.sidestep,
      7.5,
      2.9,
      .26,
      .32,
      .27,
      0,
    ),
  ]),
  'habitat_isole_razza_del_cielo_basso': _SecretRosterProfile(108, 4.2, .64, [
    _SecretRosterMove(
      'cielo-spina',
      'Spina di nuvola',
      'line',
      _SecretRosterAction.spike,
      8.1,
      8.5,
      .31,
      .56,
      .84,
      25,
    ),
    _SecretRosterMove(
      'cielo-presa',
      'Nodo di presa',
      'cone',
      _SecretRosterAction.grapple,
      2.8,
      3.45,
      .61,
      .53,
      1.12,
      20,
    ),
  ]),
  'smiling_storm': _SecretRosterProfile(168, 3.15, .6, [
    _SecretRosterMove(
      'tempesta-soffio',
      'Soffio Violento',
      'cone',
      _SecretRosterAction.repel,
      6.8,
      7.6,
      .56,
      .84,
      1.25,
      28,
    ),
    _SecretRosterMove(
      'tempesta-fulmine',
      'Fulmine Letale · Open',
      'line',
      _SecretRosterAction.impact,
      9.5,
      10.5,
      .40,
      1.10,
      1.7,
      42,
    ),
  ]),
  'habitat_postea_mantide_a_pistoni': _SecretRosterProfile(156, 3.05, .24, [
    _SecretRosterMove(
      'pistoni-urto',
      'Urto di pistone',
      'line',
      _SecretRosterAction.pounce,
      4.1,
      4.8,
      .64,
      .68,
      1.10,
      32,
    ),
    _SecretRosterMove(
      'pistoni-piastre',
      'Piastre sovrapposte',
      'circle',
      _SecretRosterAction.ward,
      6.8,
      1.20,
      0,
      .66,
      1.30,
      0,
      guard: .18,
    ),
  ]),
  'habitat_ghiaccio_tessitrice_delle_aurore':
      _SecretRosterProfile(145, 3.7, .76, [
        _SecretRosterMove(
          'aurore-falciata',
          'Falciata delle aurore',
          'cone',
          _SecretRosterAction.impact,
          4.4,
          4.8,
          .48,
          .64,
          .94,
          31,
        ),
        _SecretRosterMove(
          'aurore-scarto',
          'Passo laterale',
          'line',
          _SecretRosterAction.sidestep,
          6.2,
          2.2,
          .25,
          .42,
          .70,
          0,
          guard: .08,
        ),
      ]),
  'habitat_morti_scheletro_del_traghettatore':
      _SecretRosterProfile(158, 2.5, .42, [
        _SecretRosterMove(
          'traghetto-raggio',
          'Raggio necromantico',
          'line',
          _SecretRosterAction.impact,
          8.6,
          9.4,
          .45,
          .94,
          1.42,
          35,
        ),
        _SecretRosterMove(
          'traghetto-riparo',
          'Riparo intessuto',
          'circle',
          _SecretRosterAction.cover,
          5.8,
          .81,
          0,
          .79,
          1.68,
          0,
        ),
      ]),
  'habitat_oblio_serpente_dei_nomi_rubati':
      _SecretRosterProfile(156, 3.40, .55, [
        _SecretRosterMove(
          'nomi-puntura',
          'Puntura',
          'line',
          _SecretRosterAction.spike,
          6.8,
          7.1,
          .33,
          .58,
          .88,
          24,
          singleTarget: true,
          sourceId: 'habitat_oblio_serpente_dei_nomi_rubati_strike',
        ),
        _SecretRosterMove(
          'nomi-linfa',
          'Linfa ricucente',
          'circle',
          _SecretRosterAction.heal,
          8.5,
          .90,
          0,
          .91,
          1.65,
          .17,
          sourceId: 'habitat_oblio_serpente_dei_nomi_rubati_utility',
        ),
      ]),
  'habitat_sacro_falena_dei_ceri_eterni': _SecretRosterProfile(142, 3.75, .67, [
    _SecretRosterMove(
      'ceri-raggio',
      'Raggio di luce',
      'line',
      _SecretRosterAction.impact,
      8.6,
      9,
      .49,
      .75,
      1.07,
      27,
      singleTarget: true,
      sourceId: 'habitat_sacro_falena_dei_ceri_eterni_strike',
    ),
    _SecretRosterMove(
      'ceri-linfa',
      'Linfa ricucente',
      'circle',
      _SecretRosterAction.heal,
      6.5,
      1.12,
      0,
      .68,
      1.48,
      .12,
      sourceId: 'habitat_sacro_falena_dei_ceri_eterni_utility',
    ),
  ]),
  'habitat_shadow_hell_segugio_dal_riflesso_obliterato': _SecretRosterProfile(
    171,
    4.25,
    .42,
    [
      _SecretRosterMove(
        'riflesso-affondo',
        'Affondo',
        'line',
        _SecretRosterAction.pounce,
        4.6,
        4.1,
        .56,
        .49,
        .82,
        27,
        singleTarget: true,
        sourceId: 'habitat_shadow_hell_segugio_dal_riflesso_obliterato_strike',
      ),
      _SecretRosterMove(
        'riflesso-caccia',
        'Caccia serrata',
        'cone',
        _SecretRosterAction.pounce,
        4.1,
        3.85,
        .68,
        .86,
        1.27,
        39,
        singleTarget: true,
        sourceId: 'habitat_shadow_hell_segugio_dal_riflesso_obliterato_utility',
      ),
    ],
  ),
  'habitat_vero_inferno_falena_dell_ultimo_giudizio':
      _SecretRosterProfile(160, 3.95, .70, [
        _SecretRosterMove(
          'giudizio-falciata',
          'Falciata',
          'cone',
          _SecretRosterAction.impact,
          4.85,
          5.1,
          .65,
          .69,
          1.03,
          34,
          singleTarget: true,
          sourceId: 'habitat_vero_inferno_falena_dell_ultimo_giudizio_strike',
        ),
        _SecretRosterMove(
          'giudizio-passo',
          'Passo laterale',
          'line',
          _SecretRosterAction.sidestep,
          7,
          2.65,
          .32,
          .43,
          .61,
          0,
          guard: .10,
          sourceId: 'habitat_vero_inferno_falena_dell_ultimo_giudizio_utility',
        ),
      ]),
};

const _secretRosterProfiles = <String, _SecretRosterProfile>{
  ..._secretAuthoredRosterProfiles,
  ..._secretCatalogOrdinary,
};

extension LiteSecretRoster on LiteRun {
  ({double width, String body, bool holdsWeapon})? secretRosterVisual(
    LiteEnemy enemy, {String? identity}
  ) {
    final profile = _secretRosterProfiles[identity ?? secretEnemyId(enemy)];
    if (profile == null) return null;
    return (
      width: profile.width,
      body: profile.body,
      holdsWeapon: profile.holdsWeapon,
    );
  }

  List<({String id, String name, String? sourceId, String? element})>
  secretRosterMoves(LiteEnemy enemy) => [
    for (final move
        in _canonicalKit(secretEnemyId(enemy))?.skills ??
            _secretRosterProfiles[secretEnemyId(enemy)]?.moves ??
            const <_SecretRosterMove>[])
      (
        id: move.id,
        name: move.label,
        sourceId: move.sourceId,
        element: move.element,
      ),
  ];

  LiteSecretCue? secretRosterCue(LiteEnemy enemy) {
    final species = secretEnemyId(enemy);
    final profile = _secretRosterProfiles[species];
    final target = enemy.attackTarget;
    final id = _secretMoves[enemy.id];
    if (profile == null || target == null || id == null || !enemy.attacking) {
      return null;
    }
    final move = _secretTechnique(species, profile, id);
    if (move == null) return null;
    final recipient = move.action == _SecretRosterAction.heal
        ? enemies
              .where((ally) => ally.id == enemy._secretRecipient && ally.hp > 0)
              .firstOrNull
        : null;
    return LiteSecretCue._(
      id,
      move.label,
      move.shape,
      enemy.position,
      recipient?.position ?? target,
      move.extent,
      move.shape == 'line' ? move.width : 0,
      move.shape == 'cone' ? move.width : 0,
      enemy.windup,
      move.windup,
      element: move.element,
      support: switch (move.action) {
        _SecretRosterAction.heal ||
        _SecretRosterAction.ward ||
        _SecretRosterAction.cover ||
        _SecretRosterAction.sidestep => true,
        _ => false,
      },
    );
  }

  _SecretRosterMove? _secretTechnique(
    String? species,
    _SecretRosterProfile profile,
    String id,
  ) {
    final kit = _canonicalKit(species);
    if (kit?.open.id == id) return kit!.open;
    final selected = kit?.skills.where((move) => move.id == id).firstOrNull;
    // An older Master can still be fighting with the authored two-move kit.
    return selected ?? profile.moves.where((move) => move.id == id).firstOrNull;
  }

  bool _tickSecretRoster(LiteEnemy enemy, double elapsed) {
    final species = secretEnemyId(enemy);
    final profile = _secretRosterProfiles[species];
    if (profile == null) return false;
    final kit = _canonicalKit(species);
    if (secretRosterCue(enemy) case final cue?) {
      // The older save format could have a lightning windup before it had a token.
      if (cue.id == 'tempesta-fulmine') enemy._openSpent = true;
      final move = _secretTechnique(species, profile, cue.id)!;
      _stepSecretRosterMove(enemy, cue, move, elapsed);
      if (enemy.windup <= elapsed) {
        _releaseSecretRosterMove(enemy, secretRosterCue(enemy)!, move);
        enemy
          ..windup = 0
          ..cooldown = isFloorWingEnemy(enemy)
              ? max(.45, move.recovery * .85)
              : move.recovery * _secretRecoveryScale
          ..combatCycle = enemy.combatCycle + 1
          .._strikePose = .24
          ..attackTarget = null
          .._secretRecipient = null;
        _secretMoves.remove(enemy.id);
      } else {
        enemy.windup -= elapsed;
      }
      return true;
    }
    _secretMoves.remove(enemy.id);
    enemy._secretRecipient = null;
    final tacticalRole = kit != null && species == _frondRaiderId
        ? LiteEnemyRole.assaltatore
        : profile.moves.any((move) => move.action == _SecretRosterAction.heal)
        ? LiteEnemyRole.incantatore
        : profile.moves.any((move) => move.guard > 0 || move.action == _SecretRosterAction.cover)
        ? LiteEnemyRole.difensore
        : profile.moves.any((move) => move.action == _SecretRosterAction.pounce || move.action == _SecretRosterAction.grapple)
        ? LiteEnemyRole.assaltatore
        : profile.moves.any((move) => move.startRange >= 6)
        ? LiteEnemyRole.tiratore
        : LiteEnemyRole.equilibrato;
    enemy.cooldown = max(0, enemy.cooldown - elapsed * _enemySkillRecovery(enemy, tacticalRole));
    final target = _enemyAimFrom(enemy.position);
    if (!_floorWingMayPursue(enemy, target)) return true;
    final delta = target - enemy.position;
    final distance = delta.magnitude;
    if (distance > 12 || distance < .05) return true;
    final forward = LiteRun._unit(delta);
    final flank =
        Point(-forward.y, forward.x) * (enemy.combatCycle.isEven ? 1.0 : -1.0);
    final blockedAttack = _lineBlocked(enemy.position, target);
    final moves = kit?.skills ?? profile.moves;
    final legacyOpen = moves.last.id == 'tempesta-fulmine' ? moves.last : null;
    final open = kit?.open ?? legacyOpen;
    final moveCount = moves.length - (legacyOpen == null ? 0 : 1);
    var move = moves[enemy.combatCycle % moveCount];
    bool locked(_SecretRosterMove action) =>
        action.guard > 0 && enemy.erratoWard >= enemy.maxHp * action.guard ||
        action.action == _SecretRosterAction.cover &&
            obstacles.any((cover) => cover.secretRosterCoverOwner == enemy.id && cover.hp > 0);
    LiteEnemy? healTarget(_SecretRosterMove action) => action.action == _SecretRosterAction.heal
        ? _woundedSecretRecipient(enemy, action.startRange) : null;
    bool available(_SecretRosterMove action, LiteEnemy? heal) =>
        !locked(action) && (action.action == _SecretRosterAction.heal ? heal != null :
            !blockedAttack && distance <= action.startRange);
    var recipient = healTarget(move);
    if (locked(move) || (move.action == _SecretRosterAction.heal && recipient == null)) {
      move = moves.first;
      recipient = healTarget(move);
    }
    final kitOpenInReach = enemy.hp <= enemy.maxHp * .72 || distance <= 3.2;
    if (enemy.cooldown <= 0 && open != null && _enemyOpenReady(enemy) &&
        (kit == null || kitOpenInReach) &&
        _enemyCanSeeOpenTarget(enemy, open.startRange, aimedAt: target) &&
        _considerEnemyOpen(enemy)) {
      move = open;
      recipient = null;
    } else if ((kit != null || difficulty.index >= LiteDifficulty.difficile.index) &&
        !available(move, recipient)) {
      // Take a usable move from this creature's own rotation instead of winding
      // up out of reach, refreshing existing armour, or healing an empty slot.
      for (final alternate in moves.take(moveCount)) {
        if (alternate == move) continue;
        final patient = healTarget(alternate);
        if (!available(alternate, patient)) continue;
        move = alternate;
        recipient = patient;
        break;
      }
    }
    final canAct = available(move, recipient);
    if (enemy.cooldown <= 0 && canAct) {
      final aim = switch (move.action) {
        _SecretRosterAction.sidestep => enemy.position + flank * move.extent,
        _SecretRosterAction.cover when kit != null => enemy.position + flank * 1.6,
        _SecretRosterAction.cover => enemy.position + forward * 1.7,
        _SecretRosterAction.ward => enemy.position,
        _SecretRosterAction.heal => recipient!.position,
        _ => target,
      };
      enemy
        ..attackTarget = aim
        .._secretRecipient = recipient?.id
        ..windup = move.windup;
      _secretMoves[enemy.id] = move.id;
      return true;
    }
    if (enemy.strikePose > 0) return true;
    // A defensive action waiting out its cooldown must not make the rest
    // of the kit irrelevant: step into the selected damaging moves' range.
    final startRange = kit != null && move.damage <= 0
        ? kit.attackReach
        : move.startRange;
    final approach = distance > startRange * .70 || blockedAttack;
    if (!approach && profile.flank < .25) return true;
    final heading = LiteRun._unit(
      (approach ? forward : forward * -.10) + flank * profile.flank,
    );
    final pace = profile.pace * terrainSpeedAt(enemy.position, enemy: true);
    _moveSecretCreature(enemy, heading, elapsed * pace);
    return true;
  }

  void _moveSecretCreature(
    LiteEnemy enemy,
    Point<double> heading,
    double travel,
  ) {
    final before = enemy.position;
    enemy.position = _chooseLane(
      before,
      heading,
      travel,
      enemy.radius,
      rightFirst: enemy.combatCycle.isEven,
    );
    if ((enemy.position.x - before.x).abs() > .002) {
      enemy._bodyFacingRight = enemy.position.x > before.x;
    }
  }

  void _stepSecretRosterMove(
    LiteEnemy enemy,
    LiteSecretCue cue,
    _SecretRosterMove move,
    double elapsed,
  ) {
    final window = switch (move.action) {
      _SecretRosterAction.sidestep => .24,
      _SecretRosterAction.pounce when cue.id == 'urn-ram' => 0.0,
      _SecretRosterAction.pounce => .20,
      _SecretRosterAction.grapple when cue.id == 'ferro-presa' => .20,
      _ => 0.0,
    };
    final movement = min(elapsed, max(0.0, window - enemy.windup + elapsed));
    if (window == 0 || movement <= 0) return;
    final delta = cue.target - enemy.position;
    final stopsShort = move.action == _SecretRosterAction.sidestep ? .012 : .88;
    final travel = min(max(0.0, delta.magnitude - stopsShort), movement * 13);
    if (travel <= .001) return;
    _moveSecretCreature(enemy, LiteRun._unit(delta), travel);
    if (move.action == _SecretRosterAction.sidestep ||
        cue.id == 'riflesso-caccia') {
      _recordBurstTrace(-enemy.id, enemy.position, .20);
    }
  }

  void _releaseSecretRosterMove(
    LiteEnemy enemy,
    LiteSecretCue cue,
    _SecretRosterMove move,
  ) {
    final strength =
        difficulty.enemyStrength *
        (1 + .023 * secretDepth) *
        move.damage *
        _seedEnemyScale *
        _secretDamageScale;
    final heading = LiteRun._unit(cue.target - cue.origin);
    final cold = move.element == 'ghiaccio';
    final conditions = cold ? _coldHitConditions : const <LiteCondition>[];
    if (move.action == _SecretRosterAction.heal) {
      for (final ally in enemies) {
        if (ally.id == enemy._secretRecipient &&
            ally.hp > 0 &&
            ally.position.distanceTo(cue.origin) <= move.startRange &&
            !_lineBlocked(cue.origin, ally.position)) {
          final amount = min(ally.maxHp - ally.hp, ally.maxHp * move.damage);
          if (amount > 0) {
            ally.hp += amount;
            _recordImpact(
              LiteImpactTarget.bunnysHeal,
              ally.id,
              ally.position,
              life: amount,
            );
          }
          break;
        }
      }
      return;
    }
    if (move.action == _SecretRosterAction.spike) {
      projectiles.add(
        LiteProjectile(
          position: cue.origin,
          direction: heading,
          speed: cue.id == 'cielo-spina' ? 15 : 11,
          remaining: cue.radius,
          damage: strength,
          fromEnemy: true,
          magic: true,
          carriesChill: cold,
          kind: switch (move.element) {
            'ghiaccio' => LiteProjectileKind.frostBolt,
            'solare' || 'luce' || 'angelico' => LiteProjectileKind.solarBolt,
            _ =>
              cue.id == 'cielo-spina'
                  ? LiteProjectileKind.pulse
                  : LiteProjectileKind.veyrthSphere,
          },
        ),
      );
      return;
    }
    if (move.guard > 0) {
      enemy.erratoWard = max(enemy.erratoWard, enemy.maxHp * move.guard);
    }
    if (move.action == _SecretRosterAction.sidestep ||
        move.action == _SecretRosterAction.ward)
      return;
    if (move.action == _SecretRosterAction.cover) {
      _spawnWovenCover(enemy, cue);
      return;
    }
    if (move.id == 'urn-ram') {
      var ground = cue.origin;
      const stride = .12;
      final slices = (cue.radius / stride).ceil();
      for (var i = 1; i <= slices; i++) {
        final next = cue.origin + heading * (cue.radius * i / slices);
        if (_blocked(next, enemy.radius)) break;
        ground = next;
      }
      final reached = ground.distanceTo(cue.origin);
      enemy.position = ground;
      bool ramHits(Point<double> at) => reached > 0 && cue.covers(at) &&
          ((at.x - cue.origin.x) * heading.x + (at.y - cue.origin.y) * heading.y) <= reached + enemy.radius &&
          !_lineBlocked(cue.origin, at);
      final target = _damageableAllies.where((ally) => ally.hp > 0 && ramHits(ally.position))
          .fold<LiteClone?>(null, (nearest, ally) => nearest == null ||
              ally.position.distanceTo(cue.origin) < nearest.position.distanceTo(cue.origin) ? ally : nearest);
      if (!hostDown && ramHits(position) && (target == null ||
          position.distanceTo(cue.origin) <= target.position.distanceTo(cue.origin))) {
        _damagePlayer(strength, hostileSourceId: enemy.id);
      } else if (target != null) {
        _hitAlly(target, strength, hostileSourceId: enemy.id);
      }
      _recordImpact(LiteImpactTarget.chamberStrike, _nextId++, ground);
      return;
    }
    bool hits(Point<double> at) =>
        cue.covers(at) && !_lineBlocked(cue.origin, at);

    final grapple = move.action == _SecretRosterAction.grapple;
    final repel = move.action == _SecretRosterAction.repel;
    final displacement = grapple || repel;
    Point<double> caught(Point<double> at, double radius) => _move(
      at,
      LiteRun._unit(cue.origin - at) *
          min(.85, at.distanceTo(cue.origin) * .28),
      radius,
    );
    Point<double> moved(Point<double> at) => grapple
        ? caught(at, .38)
        : _move(at, LiteRun._unit(at - cue.origin) * 2.15, .38);
    final hostEligible = !hostDown && hits(position);
    final candidates = _damageableAllies.where(
      (ally) => ally.hp > 0 && hits(ally.position),
    );
    final closest = move.singleTarget
        ? candidates.fold<LiteClone?>(
            null,
            (found, ally) =>
                found == null ||
                    ally.position.distanceTo(cue.origin) <
                        found.position.distanceTo(cue.origin)
                ? ally
                : found,
          )
        : null;
    final hitsHost =
        hostEligible &&
        (!move.singleTarget ||
            closest == null ||
            position.distanceTo(cue.origin) <=
                closest.position.distanceTo(cue.origin));
    double lifeTaken = 0;
    if (hitsHost) {
      final before = hp;
      _damagePlayer(
        strength,
        hitConditions: conditions,
        hostileSourceId: enemy.id,
      );
      lifeTaken += max(0, before - hp);
      if (displacement && hp > 0 && hp < before) position = moved(position);
    }
    for (final ally in candidates) {
      if (move.singleTarget && (hitsHost || ally.id != closest?.id)) continue;
      final before = ally.hp;
      _hitAlly(
        ally,
        strength,
        hitConditions: conditions,
        hostileSourceId: enemy.id,
      );
      lifeTaken += max(0, before - ally.hp);
      if (displacement && ally.hp > 0 && ally.hp < before) {
        ally.position = moved(ally.position);
      }
    }
    if (move.action == _SecretRosterAction.leech && lifeTaken > 0) {
      enemy.hp = min(enemy.maxHp, enemy.hp + lifeTaken * .10);
    }
    _recordImpact(LiteImpactTarget.chamberStrike, _nextId++, cue.target);
  }

  LiteEnemy? _woundedSecretRecipient(LiteEnemy source, double range) =>
      enemies.fold<LiteEnemy?>(null, (weakest, ally) {
        if (source.id == ally.id ||
            ally.hp <= 0 ||
            ally.hp >= ally.maxHp ||
            source.position.distanceTo(ally.position) > range ||
            _lineBlocked(source.position, ally.position))
          return weakest;
        return weakest == null ||
                ally.hp / ally.maxHp < weakest.hp / weakest.maxHp
            ? ally
            : weakest;
      });

  void _spawnWovenCover(LiteEnemy enemy, LiteSecretCue cue) {
    const radius = .58;
    if (_blocked(cue.target, radius) ||
        enemies.any(
          (other) =>
              other.hp > 0 &&
              other.position.distanceTo(cue.target) < radius + other.radius,
        ) ||
        (!hostDown && position.distanceTo(cue.target) < 1.02) ||
        _damageableAllies.any(
          (ally) => ally.hp > 0 && ally.position.distanceTo(cue.target) < 1.02,
        ))
      return;
    obstacles.add(
      LiteObstacle(
        cue.target.x - radius,
        cue.target.y - .47,
        radius * 2,
        .94,
        breakable: true,
        hp: 68 * monsterLifeMultiplier,
        secretRosterCoverOwner: enemy.id,
      ),
    );
  }
}

const _secretCatalogOrdinary = <String, _SecretRosterProfile>{
  "base_foresta_02": _SecretRosterProfile(
    92.0000,
    3.0500,
    0.3800,
    [
      _SecretRosterMove(
        "base_foresta_02_colpo",
        "Balzo del sentiero",
        "line",
        _SecretRosterAction.pounce,
        3.4245,
        2.6050,
        0.5200,
        0.4100,
        0.7462,
        15.0000,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "base_foresta_02_colpo",
        element: "natura",
      ),
      _SecretRosterMove(
        "base_foresta_02_riparo",
        "Piume a ventaglio",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.5248,
        0.9840,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "base_foresta_02_riparo",
        element: "natura",
      ),
    ],
    radius: 0.3600,
    width: 1.3500,
    body: "membrane",
    holdsWeapon: false,
  ),
  "habitat_foresta_elementale_pantera_del_sottobosco_oscuro": _SecretRosterProfile(
    96.3000,
    4.5200,
    0.3400,
    [
      _SecretRosterMove(
        "habitat_foresta_elementale_pantera_del_sottobosco_oscuro_strike",
        "Spina",
        "line",
        _SecretRosterAction.pounce,
        3.8565,
        3.0850,
        0.5580,
        0.5269,
        0.9589,
        17.4800,
        guard: 0.0000,
        singleTarget: true,
        sourceId:
            "habitat_foresta_elementale_pantera_del_sottobosco_oscuro_strike",
        element: "buio",
      ),
      _SecretRosterMove(
        "habitat_foresta_elementale_pantera_del_sottobosco_oscuro_utility",
        "Nodo di presa",
        "cone",
        _SecretRosterAction.grapple,
        2.7565,
        3.1350,
        0.6400,
        0.6744,
        1.1275,
        15.2076,
        guard: 0.0000,
        singleTarget: true,
        sourceId:
            "habitat_foresta_elementale_pantera_del_sottobosco_oscuro_utility",
        element: "buio",
      ),
    ],
    radius: 0.7375,
    width: 2.9500,
    body: "quadrupede",
    holdsWeapon: false,
  ),
  "base_foresta_03": _SecretRosterProfile(
    91.0000,
    3.8400,
    0.5900,
    [
      _SecretRosterMove(
        "base_foresta_03_colpo",
        "Colpo della cresta",
        "cone",
        _SecretRosterAction.impact,
        2.3514,
        2.7960,
        0.5400,
        0.4592,
        0.7134,
        13.4000,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "base_foresta_03_colpo",
        element: "natura",
      ),
      _SecretRosterMove(
        "base_foresta_03_riparo",
        "Guscio raccolto",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.5248,
        0.9840,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "base_foresta_03_riparo",
        element: "natura",
      ),
    ],
    radius: 0.4550,
    width: 1.8200,
    body: "quadrupede",
    holdsWeapon: false,
  ),
  "habitat_foresta_elementale_scarabeo_del_prisma": _SecretRosterProfile(
    92.0000,
    3.1800,
    0.7400,
    [
      _SecretRosterMove(
        "habitat_foresta_elementale_scarabeo_del_prisma_strike",
        "Raggio di luce",
        "line",
        _SecretRosterAction.impact,
        8.4000,
        9.3000,
        0.4124,
        0.7917,
        1.1721,
        14.4200,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_foresta_elementale_scarabeo_del_prisma_strike",
        element: "luce",
      ),
      _SecretRosterMove(
        "habitat_foresta_elementale_scarabeo_del_prisma_utility",
        "Linfa ricucente",
        "circle",
        _SecretRosterAction.heal,
        6.8000,
        0.9000,
        0.0000,
        0.8328,
        1.4189,
        0.1300,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "habitat_foresta_elementale_scarabeo_del_prisma_utility",
        element: "luce",
      ),
    ],
    radius: 0.3600,
    width: 2.0600,
    body: "carapace-alato",
    holdsWeapon: false,
  ),
  "habitat_foresta_elementale_tartaruga_delle_radici": _SecretRosterProfile(
    104.0000,
    2.2500,
    0.1600,
    [
      _SecretRosterMove(
        "habitat_foresta_elementale_tartaruga_delle_radici_strike",
        "Puntura",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3232,
        0.5880,
        1.0560,
        13.1222,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_foresta_elementale_tartaruga_delle_radici_strike",
        element: "terra",
      ),
      _SecretRosterMove(
        "habitat_foresta_elementale_tartaruga_delle_radici_utility",
        "Linfa ricucente",
        "circle",
        _SecretRosterAction.heal,
        6.8000,
        0.9000,
        0.0000,
        0.9720,
        1.6560,
        0.1338,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "habitat_foresta_elementale_tartaruga_delle_radici_utility",
        element: "terra",
      ),
    ],
    radius: 0.6450,
    width: 2.5800,
    body: "corazza",
    holdsWeapon: false,
  ),
  "habitat_foresta_elementale_gufo_della_nebbia_viva": _SecretRosterProfile(
    99.4000,
    3.8700,
    0.7700,
    [
      _SecretRosterMove(
        "habitat_foresta_elementale_gufo_della_nebbia_viva_strike",
        "Urto",
        "line",
        _SecretRosterAction.pounce,
        3.7458,
        2.9620,
        0.5416,
        0.5249,
        0.9553,
        16.4600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_foresta_elementale_gufo_della_nebbia_viva_strike",
        element: "nuvola",
      ),
      _SecretRosterMove(
        "habitat_foresta_elementale_gufo_della_nebbia_viva_utility",
        "Piastre sovrapposte",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.6719,
        1.2598,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "habitat_foresta_elementale_gufo_della_nebbia_viva_utility",
        element: "nuvola",
      ),
    ],
    radius: 0.4318,
    width: 2.5400,
    body: "volo",
    holdsWeapon: false,
  ),
  "base_sotterraneo_01": _SecretRosterProfile(
    84.6000,
    2.8700,
    0.8100,
    [
      _SecretRosterMove(
        "base_sotterraneo_01_colpo",
        "Morso del margine",
        "cone",
        _SecretRosterAction.impact,
        2.3298,
        2.7720,
        0.5400,
        0.5476,
        0.8507,
        13.5400,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "base_sotterraneo_01_colpo",
        element: "roccia",
      ),
      _SecretRosterMove(
        "base_sotterraneo_01_riparo",
        "Riparo delle zampe",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.6258,
        1.1734,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "base_sotterraneo_01_riparo",
        element: "roccia",
      ),
    ],
    radius: 0.3828,
    width: 1.7400,
    body: "crostaceo",
    holdsWeapon: false,
  ),
  "base_sotterraneo_03": _SecretRosterProfile(
    103.0000,
    2.7500,
    0.2900,
    [
      _SecretRosterMove(
        "base_sotterraneo_03_colpo",
        "Colpo della cresta",
        "cone",
        _SecretRosterAction.impact,
        2.3244,
        2.7660,
        0.5400,
        0.5593,
        0.8690,
        13.4000,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "base_sotterraneo_03_colpo",
        element: "roccia",
      ),
      _SecretRosterMove(
        "base_sotterraneo_03_riparo",
        "Guscio raccolto",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.6392,
        1.1986,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "base_sotterraneo_03_riparo",
        element: "roccia",
      ),
    ],
    radius: 0.4300,
    width: 1.7200,
    body: "corazza",
    holdsWeapon: false,
  ),
  "base_sotterraneo_02": _SecretRosterProfile(
    92.0000,
    4.1000,
    0.8700,
    [
      _SecretRosterMove(
        "base_sotterraneo_02_colpo",
        "Balzo del sentiero",
        "line",
        _SecretRosterAction.pounce,
        3.4866,
        2.6740,
        0.5200,
        0.4100,
        0.7462,
        15.0000,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "base_sotterraneo_02_colpo",
        element: "roccia",
      ),
      _SecretRosterMove(
        "base_sotterraneo_02_riparo",
        "Piume a ventaglio",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.5248,
        0.9840,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "base_sotterraneo_02_riparo",
        element: "roccia",
      ),
    ],
    radius: 0.3600,
    width: 1.5800,
    body: "volo",
    holdsWeapon: false,
  ),
  "base_sotterraneo_10": _SecretRosterProfile(
    88.8000,
    3.5200,
    0.4800,
    [
      _SecretRosterMove(
        "base_sotterraneo_10_colpo",
        "Urto della placca",
        "line",
        _SecretRosterAction.pounce,
        3.5325,
        2.7250,
        0.5200,
        0.4129,
        0.7514,
        13.5400,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "base_sotterraneo_10_colpo",
        element: "roccia",
      ),
      _SecretRosterMove(
        "base_sotterraneo_10_riparo",
        "Scarto del richiamo",
        "line",
        _SecretRosterAction.sidestep,
        6.0000,
        2.0000,
        0.3000,
        0.3551,
        0.5697,
        0.0000,
        guard: 0.0800,
        singleTarget: false,
        sourceId: "base_sotterraneo_10_riparo",
        element: "roccia",
      ),
    ],
    radius: 0.4375,
    width: 1.7500,
    body: "quadrupede",
    holdsWeapon: false,
  ),
  "habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale": _SecretRosterProfile(
    118.5000,
    4.0600,
    0.7000,
    [
      _SecretRosterMove(
        "habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale_strike",
        "Dardo",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3168,
        0.4691,
        0.8425,
        18.9644,
        guard: 0.0000,
        singleTarget: true,
        sourceId:
            "habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale_strike",
        element: "buio",
      ),
      _SecretRosterMove(
        "habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale_utility",
        "Riparo intessuto",
        "circle",
        _SecretRosterAction.cover,
        5.8000,
        0.8000,
        0.0000,
        0.7563,
        1.4744,
        0.0000,
        guard: 0.0000,
        singleTarget: false,
        sourceId:
            "habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale_utility",
        element: "buio",
      ),
    ],
    radius: 0.4114,
    width: 2.4200,
    body: "volo",
    holdsWeapon: false,
  ),
  "affogato_razziatore_delle_fronde": _SecretRosterProfile(
    97.3000,
    3.4900,
    0.6400,
    [
      _SecretRosterMove(
        "affogato_razziatore_delle_fronde_skill_spynalash",
        "Spynalash",
        "cone",
        _SecretRosterAction.impact,
        2.4270,
        2.8800,
        0.5400,
        0.5429,
        0.8434,
        16.4600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "affogato_razziatore_delle_fronde_skill_spynalash",
        element: "acqua",
      ),
      _SecretRosterMove(
        "affogato_razziatore_delle_fronde_skill_frondaglide",
        "Frondaglide",
        "line",
        _SecretRosterAction.sidestep,
        6.0000,
        2.2000,
        0.2900,
        0.3878,
        0.5041,
        0.0000,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "affogato_razziatore_delle_fronde_skill_frondaglide",
        element: "acqua",
      ),
    ],
    radius: 0.5250,
    width: 2.1000,
    body: "anfibio-bipede",
    holdsWeapon: true,
  ),
  "habitat_affogato_granchio_delle_anfore": _SecretRosterProfile(
    99.4000,
    2.9500,
    0.7800,
    [
      _SecretRosterMove(
        "habitat_affogato_granchio_delle_anfore_strike",
        "Urto",
        "line",
        _SecretRosterAction.pounce,
        3.7269,
        2.9410,
        0.5388,
        0.6000,
        1.0920,
        16.4600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_affogato_granchio_delle_anfore_strike",
        element: "acqua",
      ),
      _SecretRosterMove(
        "habitat_affogato_granchio_delle_anfore_utility",
        "Piastre sovrapposte",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.7680,
        1.4400,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "habitat_affogato_granchio_delle_anfore_utility",
        element: "acqua",
      ),
    ],
    radius: 0.5434,
    width: 2.4700,
    body: "crostaceo",
    holdsWeapon: false,
  ),
  "eiva_razza_cisterne_variante_natura": _SecretRosterProfile(
    91.0000,
    3.8800,
    0.9500,
    [
      _SecretRosterMove(
        "eiva_razza_cisterne_variante_natura_skill_attack",
        "Radix Lash",
        "cone",
        _SecretRosterAction.impact,
        2.6835,
        3.1650,
        0.5400,
        0.6720,
        1.0440,
        15.8800,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "eiva_razza_cisterne_variante_natura_skill_attack",
        element: "natura",
      ),
      _SecretRosterMove(
        "eiva_razza_cisterne_variante_natura_skill_protect",
        "Cyster Bark",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.7680,
        1.4400,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "eiva_razza_cisterne_variante_natura_skill_protect",
        element: "natura",
      ),
    ],
    radius: 0.5185,
    width: 3.0500,
    body: "nuoto-alare",
    holdsWeapon: false,
  ),
  "base_affogato_04": _SecretRosterProfile(
    88.8000,
    3.2700,
    0.7100,
    [
      _SecretRosterMove(
        "base_affogato_04_colpo",
        "Dardo del richiamo",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3000,
        0.4018,
        0.7216,
        12.3214,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "base_affogato_04_colpo",
        element: "acqua",
      ),
      _SecretRosterMove(
        "base_affogato_04_riparo",
        "Passo a spirale",
        "line",
        _SecretRosterAction.sidestep,
        6.0000,
        2.0000,
        0.3000,
        0.3526,
        0.5658,
        0.0000,
        guard: 0.0800,
        singleTarget: false,
        sourceId: "base_affogato_04_riparo",
        element: "acqua",
      ),
    ],
    radius: 0.3600,
    width: 1.4800,
    body: "nuoto",
    holdsWeapon: false,
  ),
  "affogato_tessitore_della_corrente_variante_spirituale": _SecretRosterProfile(
    89.9000,
    3.3400,
    0.5600,
    [
      _SecretRosterMove(
        "affogato_tessitore_della_corrente_variante_spirituale_skill_animyweft",
        "Animyweft",
        "cone",
        _SecretRosterAction.impact,
        2.3703,
        2.8170,
        0.5400,
        0.5172,
        0.8034,
        18.8000,
        guard: 0.0000,
        singleTarget: true,
        sourceId:
            "affogato_tessitore_della_corrente_variante_spirituale_skill_animyweft",
        element: "spirituale",
      ),
      _SecretRosterMove(
        "affogato_tessitore_della_corrente_variante_spirituale_skill_spiryshroud",
        "Spiryshroud",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.5910,
        1.1082,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId:
            "affogato_tessitore_della_corrente_variante_spirituale_skill_spiryshroud",
        element: "spirituale",
      ),
    ],
    radius: 0.4725,
    width: 1.8900,
    body: "anfibio-bipede",
    holdsWeapon: false,
  ),
  "habitat_affogato_medusa_del_porto_nero": _SecretRosterProfile(
    96.3000,
    2.6400,
    0.8400,
    [
      _SecretRosterMove(
        "habitat_affogato_medusa_del_porto_nero_strike",
        "Spina",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3112,
        0.5880,
        1.0560,
        15.9068,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_affogato_medusa_del_porto_nero_strike",
        element: "acqua",
      ),
      _SecretRosterMove(
        "habitat_affogato_medusa_del_porto_nero_utility",
        "Nodo di presa",
        "cone",
        _SecretRosterAction.grapple,
        2.5756,
        2.9340,
        0.6400,
        0.7680,
        1.2840,
        15.2076,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_affogato_medusa_del_porto_nero_utility",
        element: "acqua",
      ),
    ],
    radius: 0.3876,
    width: 2.2800,
    body: "nuoto",
    holdsWeapon: false,
  ),
  "habitat_isole_falena_dei_cristalli_di_pioggia": _SecretRosterProfile(
    92.0000,
    3.7300,
    0.8600,
    [
      _SecretRosterMove(
        "habitat_isole_falena_dei_cristalli_di_pioggia_strike",
        "Puntura",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3172,
        0.5098,
        0.9156,
        13.1222,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_isole_falena_dei_cristalli_di_pioggia_strike",
        element: "acqua",
      ),
      _SecretRosterMove(
        "habitat_isole_falena_dei_cristalli_di_pioggia_utility",
        "Linfa ricucente",
        "circle",
        _SecretRosterAction.heal,
        6.8000,
        0.9000,
        0.0000,
        0.8428,
        1.4359,
        0.1323,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "habitat_isole_falena_dei_cristalli_di_pioggia_utility",
        element: "acqua",
      ),
    ],
    radius: 0.4131,
    width: 2.4300,
    body: "volo",
    holdsWeapon: false,
  ),
  "habitat_postea_ratto_portabatterie": _SecretRosterProfile(
    96.3000,
    4.0200,
    0.4000,
    [
      _SecretRosterMove(
        "habitat_postea_ratto_portabatterie_strike",
        "Spina",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3000,
        0.4018,
        0.7216,
        15.9068,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_postea_ratto_portabatterie_strike",
        element: "roccia",
      ),
      _SecretRosterMove(
        "habitat_postea_ratto_portabatterie_utility",
        "Nodo di presa",
        "cone",
        _SecretRosterAction.grapple,
        2.4217,
        2.7630,
        0.6400,
        0.5248,
        0.8774,
        15.2076,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_postea_ratto_portabatterie_utility",
        element: "roccia",
      ),
    ],
    radius: 0.4275,
    width: 1.7100,
    body: "quadrupede",
    holdsWeapon: false,
  ),
  "habitat_postea_anguilla_del_trasformatore": _SecretRosterProfile(
    92.0000,
    4.1300,
    0.5700,
    [
      _SecretRosterMove(
        "habitat_postea_anguilla_del_trasformatore_strike",
        "Puntura",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3356,
        0.5507,
        0.9890,
        13.1222,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_postea_anguilla_del_trasformatore_strike",
        element: "fisico",
      ),
      _SecretRosterMove(
        "habitat_postea_anguilla_del_trasformatore_utility",
        "Linfa ricucente",
        "circle",
        _SecretRosterAction.heal,
        6.8000,
        0.9000,
        0.0000,
        0.9104,
        1.5510,
        0.1369,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "habitat_postea_anguilla_del_trasformatore_utility",
        element: "fisico",
      ),
    ],
    radius: 0.6358,
    width: 2.8900,
    body: "serpentino",
    holdsWeapon: false,
  ),
  "habitat_postea_granchio_delle_rotaie": _SecretRosterProfile(
    97.3000,
    3.2200,
    0.8400,
    [
      _SecretRosterMove(
        "habitat_postea_granchio_delle_rotaie_strike",
        "Falciata",
        "cone",
        _SecretRosterAction.impact,
        2.6835,
        3.1650,
        0.5400,
        0.6720,
        1.0440,
        15.4400,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_postea_granchio_delle_rotaie_strike",
        element: "fulmine",
      ),
      _SecretRosterMove(
        "habitat_postea_granchio_delle_rotaie_utility",
        "Passo laterale",
        "line",
        _SecretRosterAction.sidestep,
        6.0000,
        2.0000,
        0.3420,
        0.5160,
        0.8280,
        0.0000,
        guard: 0.0800,
        singleTarget: false,
        sourceId: "habitat_postea_granchio_delle_rotaie_utility",
        element: "fulmine",
      ),
    ],
    radius: 0.6710,
    width: 3.0500,
    body: "crostaceo",
    holdsWeapon: false,
  ),
  "habitat_postea_falena_al_neon_runico": _SecretRosterProfile(
    92.0000,
    4.0100,
    0.8100,
    [
      _SecretRosterMove(
        "habitat_postea_falena_al_neon_runico_strike",
        "Puntura",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3172,
        0.4769,
        0.8565,
        13.1222,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_postea_falena_al_neon_runico_strike",
        element: "fisico",
      ),
      _SecretRosterMove(
        "habitat_postea_falena_al_neon_runico_utility",
        "Linfa ricucente",
        "circle",
        _SecretRosterAction.heal,
        6.8000,
        0.9000,
        0.0000,
        0.7884,
        1.3432,
        0.1323,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "habitat_postea_falena_al_neon_runico_utility",
        element: "fisico",
      ),
    ],
    radius: 0.4131,
    width: 2.4300,
    body: "volo",
    holdsWeapon: false,
  ),
  "habitat_postea_regina_delle_officine": _SecretRosterProfile(
    164.0000,
    2.8100,
    0.1800,
    [
      _SecretRosterMove(
        "habitat_postea_regina_delle_officine_strike",
        "Affondo",
        "line",
        _SecretRosterAction.pounce,
        4.3074,
        3.5860,
        0.6248,
        0.6000,
        1.0920,
        17.6200,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_postea_regina_delle_officine_strike",
        element: "fisico",
      ),
      _SecretRosterMove(
        "habitat_postea_regina_delle_officine_utility",
        "Caccia serrata",
        "cone",
        _SecretRosterAction.pounce,
        4.2074,
        3.3860,
        0.6400,
        0.9840,
        1.4640,
        24.3156,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_postea_regina_delle_officine_utility",
        element: "fisico",
      ),
    ],
    radius: 1.1550,
    width: 4.6200,
    body: "corazza",
    holdsWeapon: false,
  ),
  "habitat_ghiaccio_granchio_del_lago_cieco": _SecretRosterProfile(
    96.3000,
    2.8800,
    0.7500,
    [
      _SecretRosterMove(
        "habitat_ghiaccio_granchio_del_lago_cieco_strike",
        "Spina",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3276,
        0.5880,
        1.0560,
        15.9068,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_ghiaccio_granchio_del_lago_cieco_strike",
        element: "ghiaccio",
      ),
      _SecretRosterMove(
        "habitat_ghiaccio_granchio_del_lago_cieco_utility",
        "Presa di ghiaccio",
        "cone",
        _SecretRosterAction.grapple,
        2.6863,
        3.0570,
        0.6400,
        0.7680,
        1.2840,
        15.2076,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_ghiaccio_granchio_del_lago_cieco_utility",
        element: "ghiaccio",
      ),
    ],
    radius: 0.5918,
    width: 2.6900,
    body: "crostaceo",
    holdsWeapon: false,
  ),
  "habitat_ghiaccio_lumaca_della_brina_cava": _SecretRosterProfile(
    111.4000,
    1.9800,
    0.1100,
    [
      _SecretRosterMove(
        "habitat_ghiaccio_lumaca_della_brina_cava_strike",
        "Urto",
        "line",
        _SecretRosterAction.pounce,
        3.6891,
        2.8990,
        0.5332,
        0.6000,
        1.0920,
        16.4600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_ghiaccio_lumaca_della_brina_cava_strike",
        element: "ghiaccio",
      ),
      _SecretRosterMove(
        "habitat_ghiaccio_lumaca_della_brina_cava_utility",
        "Piastre sovrapposte",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.7680,
        1.4400,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "habitat_ghiaccio_lumaca_della_brina_cava_utility",
        element: "ghiaccio",
      ),
    ],
    radius: 0.5825,
    width: 2.3300,
    body: "corazza",
    holdsWeapon: false,
  ),
  "habitat_ghiaccio_ragno_del_cristallo_gelato": _SecretRosterProfile(
    102.6000,
    3.6800,
    0.6600,
    [
      _SecretRosterMove(
        "habitat_ghiaccio_ragno_del_cristallo_gelato_strike",
        "Dardo",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3196,
        0.5272,
        0.9468,
        14.9786,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_ghiaccio_ragno_del_cristallo_gelato_strike",
        element: "ghiaccio",
      ),
      _SecretRosterMove(
        "habitat_ghiaccio_ragno_del_cristallo_gelato_utility",
        "Riparo intessuto",
        "circle",
        _SecretRosterAction.cover,
        5.8000,
        0.8000,
        0.0000,
        0.8500,
        1.6569,
        0.0000,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "habitat_ghiaccio_ragno_del_cristallo_gelato_utility",
        element: "ghiaccio",
      ),
    ],
    radius: 0.5478,
    width: 2.4900,
    body: "aracnide",
    holdsWeapon: false,
  ),
  "habitat_ghiaccio_riccio_delle_schegge_pallide": _SecretRosterProfile(
    109.3000,
    3.0200,
    0.3100,
    [
      _SecretRosterMove(
        "habitat_ghiaccio_riccio_delle_schegge_pallide_strike",
        "Falciata",
        "cone",
        _SecretRosterAction.impact,
        2.3487,
        2.7930,
        0.5400,
        0.5427,
        0.8431,
        15.4400,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_ghiaccio_riccio_delle_schegge_pallide_strike",
        element: "ghiaccio",
      ),
      _SecretRosterMove(
        "habitat_ghiaccio_riccio_delle_schegge_pallide_utility",
        "Passo laterale",
        "line",
        _SecretRosterAction.sidestep,
        6.0000,
        2.0000,
        0.3000,
        0.4167,
        0.6687,
        0.0000,
        guard: 0.0800,
        singleTarget: false,
        sourceId: "habitat_ghiaccio_riccio_delle_schegge_pallide_utility",
        element: "ghiaccio",
      ),
    ],
    radius: 0.4525,
    width: 1.8100,
    body: "corazza",
    holdsWeapon: false,
  ),
  "habitat_ghiaccio_regina_del_disgelo_nero": _SecretRosterProfile(
    164.0000,
    2.6400,
    0.2200,
    [
      _SecretRosterMove(
        "habitat_ghiaccio_regina_del_disgelo_nero_strike",
        "Affondo",
        "line",
        _SecretRosterAction.pounce,
        4.3560,
        3.6400,
        0.6320,
        0.6000,
        1.0920,
        17.6200,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_ghiaccio_regina_del_disgelo_nero_strike",
        element: "ghiaccio",
      ),
      _SecretRosterMove(
        "habitat_ghiaccio_regina_del_disgelo_nero_utility",
        "Caccia serrata",
        "cone",
        _SecretRosterAction.pounce,
        4.2560,
        3.4400,
        0.6400,
        0.9840,
        1.4640,
        24.3156,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_ghiaccio_regina_del_disgelo_nero_utility",
        element: "ghiaccio",
      ),
    ],
    radius: 1.2000,
    width: 4.8000,
    body: "corazza",
    holdsWeapon: false,
  ),
  "habitat_morti_topo_delle_urne": _SecretRosterProfile(
    94.1000,
    4.4000,
    0.5300,
    [
      _SecretRosterMove(
        "habitat_morti_topo_delle_urne_strike",
        "Affondo",
        "line",
        _SecretRosterAction.pounce,
        3.4299,
        2.6110,
        0.5200,
        0.4100,
        0.7462,
        14.5600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_morti_topo_delle_urne_strike",
        element: "necrotico",
      ),
      _SecretRosterMove(
        "habitat_morti_topo_delle_urne_utility",
        "Caccia serrata",
        "cone",
        _SecretRosterAction.pounce,
        3.3299,
        2.4110,
        0.6400,
        0.6724,
        1.0004,
        20.0928,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_morti_topo_delle_urne_utility",
        element: "necrotico",
      ),
    ],
    radius: 0.3600,
    width: 1.3700,
    body: "quadrupede",
    holdsWeapon: false,
  ),
  "habitat_morti_falena_del_sudario": _SecretRosterProfile(
    97.3000,
    3.4800,
    0.8200,
    [
      _SecretRosterMove(
        "habitat_morti_falena_del_sudario_strike",
        "Raggio necromantico",
        "line",
        _SecretRosterAction.impact,
        8.4000,
        9.3000,
        0.4364,
        0.9165,
        1.3568,
        15.4400,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_morti_falena_del_sudario_strike",
        element: "buio",
      ),
      _SecretRosterMove(
        "habitat_morti_falena_del_sudario_utility",
        "Passo laterale",
        "line",
        _SecretRosterAction.sidestep,
        6.0000,
        2.0000,
        0.3264,
        0.5118,
        0.8212,
        0.0000,
        guard: 0.0800,
        singleTarget: false,
        sourceId: "habitat_morti_falena_del_sudario_utility",
        element: "buio",
      ),
    ],
    radius: 0.4522,
    width: 2.6600,
    body: "volo",
    holdsWeapon: false,
  ),
  "blade_skull": _SecretRosterProfile(
    102.6000,
    3.2400,
    0.3500,
    [
      _SecretRosterMove(
        "blade_skull_bones",
        "Spuntoni di ossa",
        "circle",
        _SecretRosterAction.impact,
        6.0000,
        1.1000,
        0.0000,
        0.7820,
        1.1835,
        17.9450,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "blade_skull_bones",
        element: "fisico",
      ),
      _SecretRosterMove(
        "blade_skull_vampirism",
        "Vampirismo",
        "cone",
        _SecretRosterAction.leech,
        2.8500,
        3.2500,
        0.6200,
        0.8137,
        1.3209,
        20.7200,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "blade_skull_vampirism",
        element: "necrotico",
      ),
    ],
    radius: 0.5425,
    width: 2.1700,
    body: "bipede",
    holdsWeapon: true,
  ),
  "habitat_morti_ragno_di_falangi": _SecretRosterProfile(
    96.3000,
    3.7100,
    0.6700,
    [
      _SecretRosterMove(
        "habitat_morti_ragno_di_falangi_strike",
        "Raggio necromantico",
        "line",
        _SecretRosterAction.impact,
        8.4000,
        9.3000,
        0.4316,
        0.8379,
        1.2405,
        17.4800,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_morti_ragno_di_falangi_strike",
        element: "fisico",
      ),
      _SecretRosterMove(
        "habitat_morti_ragno_di_falangi_utility",
        "Nodo di presa",
        "cone",
        _SecretRosterAction.grapple,
        2.6458,
        3.0120,
        0.6400,
        0.6964,
        1.1644,
        15.2076,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_morti_ragno_di_falangi_utility",
        element: "fisico",
      ),
    ],
    radius: 0.5588,
    width: 2.5400,
    body: "aracnide",
    holdsWeapon: false,
  ),
  "habitat_morti_serpente_delle_vertebre": _SecretRosterProfile(
    102.6000,
    3.3700,
    0.4800,
    [
      _SecretRosterMove(
        "habitat_morti_serpente_delle_vertebre_strike",
        "Raggio necromantico",
        "line",
        _SecretRosterAction.impact,
        8.4000,
        9.3000,
        0.4776,
        0.9240,
        1.3680,
        16.4600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_morti_serpente_delle_vertebre_strike",
        element: "fisico",
      ),
      _SecretRosterMove(
        "habitat_morti_serpente_delle_vertebre_utility",
        "Riparo intessuto",
        "circle",
        _SecretRosterAction.cover,
        5.8000,
        0.8000,
        0.0000,
        0.9480,
        1.8480,
        0.0000,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "habitat_morti_serpente_delle_vertebre_utility",
        element: "fisico",
      ),
    ],
    radius: 0.8118,
    width: 3.6900,
    body: "serpentino",
    holdsWeapon: false,
  ),
  "habitat_oblio_falena_delle_pagine_vuote": _SecretRosterProfile(
    99.4000,
    3.8600,
    0.8500,
    [
      _SecretRosterMove(
        "habitat_oblio_falena_delle_pagine_vuote_strike",
        "Urto",
        "line",
        _SecretRosterAction.pounce,
        3.7809,
        3.0010,
        0.5468,
        0.5514,
        1.0036,
        16.4600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_oblio_falena_delle_pagine_vuote_strike",
        element: "oblio",
      ),
      _SecretRosterMove(
        "habitat_oblio_falena_delle_pagine_vuote_utility",
        "Piastre sovrapposte",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.7059,
        1.3235,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "habitat_oblio_falena_delle_pagine_vuote_utility",
        element: "oblio",
      ),
    ],
    radius: 0.4539,
    width: 2.6700,
    body: "volo",
    holdsWeapon: false,
  ),
  "habitat_oblio_segugio_senza_ricordo": _SecretRosterProfile(
    94.1000,
    4.4200,
    0.4200,
    [
      _SecretRosterMove(
        "habitat_oblio_segugio_senza_ricordo_strike",
        "Affondo",
        "line",
        _SecretRosterAction.pounce,
        3.8106,
        3.0340,
        0.5512,
        0.5057,
        0.9204,
        14.5600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_oblio_segugio_senza_ricordo_strike",
        element: "oblio",
      ),
      _SecretRosterMove(
        "habitat_oblio_segugio_senza_ricordo_utility",
        "Caccia serrata",
        "cone",
        _SecretRosterAction.pounce,
        3.7106,
        2.8340,
        0.6400,
        0.8293,
        1.2339,
        20.0928,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_oblio_segugio_senza_ricordo_utility",
        element: "oblio",
      ),
    ],
    radius: 0.6950,
    width: 2.7800,
    body: "quadrupede",
    holdsWeapon: false,
  ),
  "habitat_sacro_segugio_delle_reliquie": _SecretRosterProfile(
    99.4000,
    3.7200,
    0.3600,
    [
      _SecretRosterMove(
        "habitat_sacro_segugio_delle_reliquie_strike",
        "Raggio di luce",
        "line",
        _SecretRosterAction.impact,
        8.4000,
        9.3000,
        0.4404,
        0.9021,
        1.3356,
        16.4600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_sacro_segugio_delle_reliquie_strike",
        element: "angelico",
      ),
      _SecretRosterMove(
        "habitat_sacro_segugio_delle_reliquie_utility",
        "Piastre sovrapposte",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.7498,
        1.4059,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "habitat_sacro_segugio_delle_reliquie_utility",
        element: "angelico",
      ),
    ],
    radius: 0.6900,
    width: 2.7600,
    body: "quadrupede",
    holdsWeapon: false,
  ),
  "habitat_sacro_scarabeo_dell_altare_solare": _SecretRosterProfile(
    106.1000,
    3.1700,
    0.2700,
    [
      _SecretRosterMove(
        "habitat_sacro_scarabeo_dell_altare_solare_strike",
        "Raggio di luce",
        "line",
        _SecretRosterAction.impact,
        8.4000,
        9.3000,
        0.4380,
        0.9240,
        1.3680,
        14.5600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_sacro_scarabeo_dell_altare_solare_strike",
        element: "solare",
      ),
      _SecretRosterMove(
        "habitat_sacro_scarabeo_dell_altare_solare_utility",
        "Caccia serrata",
        "cone",
        _SecretRosterAction.pounce,
        3.6890,
        2.8100,
        0.6400,
        0.9840,
        1.4640,
        20.0928,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_sacro_scarabeo_dell_altare_solare_utility",
        element: "solare",
      ),
    ],
    radius: 0.6750,
    width: 2.7000,
    body: "corazza",
    holdsWeapon: false,
  ),
  "habitat_sacro_aberrazione_del_coro_diviso": _SecretRosterProfile(
    97.3000,
    2.7700,
    0.4700,
    [
      _SecretRosterMove(
        "habitat_sacro_aberrazione_del_coro_diviso_strike",
        "Raggio di luce",
        "line",
        _SecretRosterAction.impact,
        8.4000,
        9.3000,
        0.4820,
        0.9240,
        1.3680,
        15.4400,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_sacro_aberrazione_del_coro_diviso_strike",
        element: "solare",
      ),
      _SecretRosterMove(
        "habitat_sacro_aberrazione_del_coro_diviso_utility",
        "Passo laterale",
        "line",
        _SecretRosterAction.sidestep,
        6.0000,
        2.0000,
        0.3720,
        0.5160,
        0.8280,
        0.0000,
        guard: 0.0800,
        singleTarget: false,
        sourceId: "habitat_sacro_aberrazione_del_coro_diviso_utility",
        element: "solare",
      ),
    ],
    radius: 0.9500,
    width: 3.8000,
    body: "massa-asimmetrica",
    holdsWeapon: false,
  ),
  "habitat_sacro_serpente_del_sigillo_santo": _SecretRosterProfile(
    118.5000,
    3.5600,
    0.5600,
    [
      _SecretRosterMove(
        "habitat_sacro_serpente_del_sigillo_santo_strike",
        "Raggio di luce",
        "line",
        _SecretRosterAction.impact,
        8.4000,
        9.3000,
        0.4640,
        0.9240,
        1.3680,
        20.8400,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_sacro_serpente_del_sigillo_santo_strike",
        element: "angelico",
      ),
      _SecretRosterMove(
        "habitat_sacro_serpente_del_sigillo_santo_utility",
        "Riparo intessuto",
        "circle",
        _SecretRosterAction.cover,
        5.8000,
        0.8000,
        0.0000,
        0.9480,
        1.8480,
        0.0000,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "habitat_sacro_serpente_del_sigillo_santo_utility",
        element: "angelico",
      ),
    ],
    radius: 0.7370,
    width: 3.3500,
    body: "serpentino",
    holdsWeapon: false,
  ),
  "habitat_shadow_hell_falena_dell_aureola_infetta": _SecretRosterProfile(
    97.3000,
    4.0600,
    0.8300,
    [
      _SecretRosterMove(
        "habitat_shadow_hell_falena_dell_aureola_infetta_strike",
        "Falciata",
        "cone",
        _SecretRosterAction.impact,
        2.6673,
        3.1470,
        0.5400,
        0.6606,
        1.0263,
        15.4400,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_shadow_hell_falena_dell_aureola_infetta_strike",
        element: "diabolico",
      ),
      _SecretRosterMove(
        "habitat_shadow_hell_falena_dell_aureola_infetta_utility",
        "Passo laterale",
        "line",
        _SecretRosterAction.sidestep,
        6.0000,
        2.0000,
        0.3396,
        0.5073,
        0.8140,
        0.0000,
        guard: 0.0800,
        singleTarget: false,
        sourceId: "habitat_shadow_hell_falena_dell_aureola_infetta_utility",
        element: "diabolico",
      ),
    ],
    radius: 0.5083,
    width: 2.9900,
    body: "volo",
    holdsWeapon: false,
  ),
  "habitat_shadow_hell_ragno_dei_sigilli_corrotti": _SecretRosterProfile(
    99.4000,
    3.7900,
    0.6500,
    [
      _SecretRosterMove(
        "habitat_shadow_hell_ragno_dei_sigilli_corrotti_strike",
        "Urto",
        "line",
        _SecretRosterAction.pounce,
        3.8268,
        3.0520,
        0.5536,
        0.5930,
        1.0793,
        16.4600,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_shadow_hell_ragno_dei_sigilli_corrotti_strike",
        element: "oblio",
      ),
      _SecretRosterMove(
        "habitat_shadow_hell_ragno_dei_sigilli_corrotti_utility",
        "Piastre sovrapposte",
        "circle",
        _SecretRosterAction.ward,
        6.7000,
        1.1000,
        0.0000,
        0.7590,
        1.4232,
        0.0000,
        guard: 0.1600,
        singleTarget: false,
        sourceId: "habitat_shadow_hell_ragno_dei_sigilli_corrotti_utility",
        element: "oblio",
      ),
    ],
    radius: 0.6248,
    width: 2.8400,
    body: "aracnide",
    holdsWeapon: false,
  ),
  "habitat_shadow_hell_serpente_dell_ombra_diabolica": _SecretRosterProfile(
    92.0000,
    3.6100,
    0.6000,
    [
      _SecretRosterMove(
        "habitat_shadow_hell_serpente_dell_ombra_diabolica_strike",
        "Puntura",
        "line",
        _SecretRosterAction.spike,
        6.4000,
        7.2500,
        0.3560,
        0.5880,
        1.0560,
        13.1222,
        guard: 0.0000,
        singleTarget: true,
        sourceId: "habitat_shadow_hell_serpente_dell_ombra_diabolica_strike",
        element: "oblio",
      ),
      _SecretRosterMove(
        "habitat_shadow_hell_serpente_dell_ombra_diabolica_utility",
        "Linfa ricucente",
        "circle",
        _SecretRosterAction.heal,
        6.8000,
        0.9000,
        0.0000,
        0.9720,
        1.6560,
        0.1420,
        guard: 0.0000,
        singleTarget: false,
        sourceId: "habitat_shadow_hell_serpente_dell_ombra_diabolica_utility",
        element: "oblio",
      ),
    ],
    radius: 0.7480,
    width: 3.4000,
    body: "serpentino",
    holdsWeapon: false,
  ),
};
