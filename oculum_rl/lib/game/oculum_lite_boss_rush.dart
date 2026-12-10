part of 'oculum_lite_run.dart';

typedef _RushBossForm = ({
  LiteEnemyLivery? livery,
  LiteEnemyProfile? profile,
  int? chamberSeat,
  bool exalted,
  bool upgradedFayrek,
});

class _RushBoss {
  const _RushBoss(
    this.kind,
    this.floor, {
    this.life,
    this.secretId,
    this.fiveFlames = false,
    this.form,
  });

  final LiteEnemyKind kind;
  final int floor;
  final double? life;
  final String? secretId;
  final bool fiveFlames;
  final _RushBossForm? form;

  List<Object?> get frame => [
    kind.name,
    floor,
    if (life != null) ...[life, secretId, fiveFlames],
    if (form case final original?)
      {
        if (original.livery case final livery?) 'livery': livery.name,
        if (original.profile case final profile?) 'attributes': profile._frame,
        if (original.chamberSeat case final seat?) 'chamberSeat': seat,
        if (original.exalted) 'exalted': true,
        if (original.upgradedFayrek) 'upgradedFayrek': true,
      },
  ];

  static _RushBoss? read(Object? raw) {
    if (raw is! List ||
        (raw.length != 2 && raw.length != 5 && raw.length != 6) ||
        raw[1] is! int) {
      return null;
    }
    final kind = LiteEnemyKind.values
        .where((entry) => entry.name == raw[0])
        .firstOrNull;
    if (kind == null) return null;
    final floor = _int(raw[1]).clamp(0, 120);
    // Rushes already started on an older version retain their saved roster.
    if (raw.length == 2) return _RushBoss(kind, floor);
    final life = _num(raw[2]);
    final secretId = raw[3];
    if (life <= 0 ||
        (secretId != null &&
            (secretId is! String ||
                kind != LiteEnemyKind.arconte ||
                !_liteSecretBossData.containsKey(secretId)))) {
      return null;
    }
    final form = raw.length == 6 ? raw[5] : null;
    return _RushBoss(
      kind,
      floor,
      life: life,
      secretId: secretId as String?,
      fiveFlames: raw[4] == true && kind == LiteEnemyKind.diavolo,
      form: form is Map
          ? (
              livery: LiteEnemyLivery.values
                  .where((entry) => entry.name == form['livery'])
                  .firstOrNull,
              profile: LiteEnemyProfile._read(form['attributes']),
              chamberSeat: form['chamberSeat'] is int
                  ? form['chamberSeat'] as int
                  : null,
              exalted: form['exalted'] == true,
              upgradedFayrek: kind == LiteEnemyKind.fayrek &&
                  form['upgradedFayrek'] == true,
            )
          : null,
    );
  }
}

class _LiteBossRush {
  _LiteBossRush(this.arena, Iterable<_RushBoss> bosses)
    : roster = List.unmodifiable(bosses);

  final String arena;
  final List<_RushBoss> roster;
  final deployed = <int>[];
  double elapsed = 0;
  double? firstDefeat;
  bool completed = false;

  double get thirdAt =>
      firstDefeat != null && firstDefeat! <= 16 + 1e-8 ? 45 : 60;

  Map<String, Object?> get frame => {
    'arena': arena,
    'roster': [for (final boss in roster) boss.frame],
    'elapsed': elapsed,
    'deployed': deployed,
    if (firstDefeat != null) 'firstDefeat': firstDefeat,
    if (completed) 'completed': true,
  };

  static _LiteBossRush? read(Object? raw) {
    if (raw is! Map || raw['arena'] is! String) return null;
    final roster = <_RushBoss>[];
    for (final row in _list(raw['roster']).take(3)) {
      final boss = _RushBoss.read(row);
      if (boss == null) return null;
      roster.add(boss);
    }
    if (roster.isEmpty) return null;
    final state = _LiteBossRush(raw['arena'] as String, roster)
      ..elapsed = _num(raw['elapsed']).clamp(0, 60)
      ..completed = raw['completed'] == true;
    if (raw['firstDefeat'] case final num first) {
      state.firstDefeat = first.toDouble().clamp(0, 60);
    }
    state.deployed.addAll(
      _list(raw['deployed']).whereType<int>().take(roster.length + 1),
    );
    if (state.deployed.toSet().length != state.deployed.length ||
        state.deployed.isEmpty ||
        state.deployed.length > roster.length ||
        (state.completed && state.deployed.length != roster.length)) {
      return null;
    }
    return state;
  }
}

extension LiteBossRush on LiteRun {
  Point<double> get bossRushGate => _expandedArea
      ? const Point(77.65, 31.7)
      : usesSuspendedFloor
      ? _deepChamber
            ? const Point(57.3, 34.2)
            : const Point(47.1, 33.2)
      : const Point(28.1, 17.65);

  bool get bossRushActive =>
      _bossRush?.arena == inputArena && _bossRush?.completed == false;

  bool get hasBossRushGate =>
      explorationRoutes &&
      stage > 12 &&
      stageClear &&
      !finished &&
      !inSolarDungeon &&
      !goblinCamp &&
      !inDesertEye &&
      !restHub &&
      !baghestFight &&
      !_hasPartyInsidePosteaOrganization &&
      _recentBossDefeats.isNotEmpty &&
      _bossRush?.arena != inputArena &&
      (seed ^ stage ^ (thirdRoom * 29) ^ (actRoom * 167)) % 4 == 0;

  bool get canEnterBossRush => canEnterBossRushFor();

  bool canEnterBossRushFor([LiteCoopFighter? fighter]) {
    if (!hasBossRushGate || shopOpen) return false;
    if (fighter != null &&
        (fighter.hired || !fighter.connected || !coopFighters.contains(fighter))) {
      return false;
    }
    final at = fighter?.position ?? position;
    return (fighter?.hp ?? hp) > 0 &&
        !_dashLandings.containsKey(fighter?.id ?? 0) &&
        at.distanceTo(bossRushGate) <= 2 &&
        !_lineBlocked(at, bossRushGate);
  }

  int get bossRushDeployed => bossRushActive ? _bossRush!.deployed.length : 0;

  int get bossRushRosterSize => bossRushActive ? _bossRush!.roster.length : 0;

  int? get bossRushSecondsToNext {
    if (!bossRushActive) return null;
    final rush = _bossRush!;
    if (rush.deployed.length >= rush.roster.length) return null;
    final next = rush.deployed.length == 1 ? 30 : rush.thirdAt;
    return max(0, (next - rush.elapsed).ceil());
  }

  void _recordBossDefeat(LiteEnemy enemy) {
    final kind = enemy.kind;
    final lastPosteaRoom =
        realm == LiteRealm.postea &&
        actRoom == LiteSecondAct.actTwoRooms &&
        enemy.chamberSeat != null &&
        kind == LiteEnemyKind.costrutto;
    if ((!kind.boss && !lastPosteaRoom) || !enemies.contains(enemy)) return;
    _awardEyeSymbolForBoss(enemy);
    _recentBossDefeats.add(
      _RushBoss(
        kind,
        enemy.profile?.originFloor ?? visibleCampaignFloor,
        life: enemy.maxHp,
        secretId: _secretActors[enemy.id],
        fiveFlames: enemy.fiveFlames,
        form: (
          livery: enemy.livery,
          profile: enemy.profile,
          chamberSeat: enemy.chamberSeat,
          exalted: enemy.exalted,
          upgradedFayrek: enemy._upgradedFayrek,
        ),
      ),
    );
    if (_recentBossDefeats.length > 3) _recentBossDefeats.removeAt(0);
  }

  void _restoreBossDefeats(Object? raw) {
    final rows = _list(raw);
    for (final row in rows.skip(max(0, rows.length - 3))) {
      final boss = _RushBoss.read(row);
      if (boss != null && boss.life != null) _recentBossDefeats.add(boss);
    }
  }

  bool enterBossRush([LiteCoopFighter? fighter]) {
    if (!canEnterBossRushFor(fighter)) return false;
    _bossRush = _LiteBossRush(inputArena, _recentBossDefeats);
    stageClear = false;
    // The Rush seals the exit but keeps the same terrain under moving actors.
    _clearArenaActions(preserveCrossingDashes: true);
    projectiles.clear();
    groundShots.clear();
    _bringRushBoss(_bossRush!, 0);
    message = 'Boss Rush · Le uscite sono sigillate.';
    return true;
  }

  void _bringRushBoss(_LiteBossRush rush, int index) {
    final source = rush.roster[index];
    final kind = source.kind;
    final floor = source.floor;
    final earlierHp =
        (kind.health *
                difficulty.enemyStrength *
                (1 + .10 * floor) *
                (1 +
                    LiteRun.enemyLifeBonusAt(floor, late: !_legacyVeyrthFinal) /
                        100) *
                (1 + LiteRun.challengeBonus(floor, kind).life / 100) *
                monsterLifeMultiplier)
            .roundToDouble();
    const arrival = [
      Point<double>(27.65, 8.8),
      Point<double>(27.65, 12.8),
      Point<double>(25.70, 10.8),
    ];
    final enemy = _spawnEnemy(
      kind,
      _expandedArea
          ? [
              const Point<double>(79.5, 24.1),
              const Point<double>(79.8, 29.15),
              const Point<double>(75.15, 26.55),
            ][index]
          : _deepChamber
          ? _bossHallPoint(arrival[index])
          : floorPoint(arrival[index]),
      maxHealth: earlierHp,
      alternateLivery: false,
      originFloor: floor,
      bossEncounter: true,
      replayedBossFloor: floor,
      applyEnemyBalance: false,
      applySeedLife: false,
    );
    final original = source.form;
    if (original != null) {
      if (original.chamberSeat case final seat?) {
        _seatChampion(enemy, boost: false, originalSeat: seat);
      }
      enemy
        ..livery = original.livery
        ..profile = original.profile ?? enemy.profile
        ..exalted = original.exalted
        .._upgradedFayrek = original.upgradedFayrek;
    } else if (kind != LiteEnemyKind.aerovyr &&
        kind != LiteEnemyKind.megaPolloBionico &&
        kind != LiteEnemyKind.scienziatoPazzo &&
        source.secretId == null) {
      _seatChampion(enemy, boost: false, originalSeat: floor);
    }
    if (source.life case final life?) {
      // The recorded maximum already includes the original encounter modifiers.
      enemy
        .._maxHp = life
        ..hp = life
        ..fiveFlames = source.fiveFlames;
    }
    if (source.secretId case final secretId?) {
      _secretActors[enemy.id] = secretId;
    }
    rush.deployed.add(enemy.id);
  }

  _RushBoss? _rushBossFor(LiteEnemy enemy) {
    if (!bossRushActive) return null;
    final rush = _bossRush!;
    final index = rush.deployed.indexOf(enemy.id);
    return index < 0 ? null : rush.roster[index];
  }

  int? _rushOriginalFloor(LiteEnemy enemy) => _rushBossFor(enemy)?.floor;

  double _rushDamageRatio(LiteEnemy enemy) {
    final floor = _rushOriginalFloor(enemy);
    if (floor == null) return 1;
    return (1 +
            LiteRun.enemyDamageBonusAt(floor, late: !_legacyVeyrthFinal) /
                100) /
        _floorDamageScale;
  }

  void _tickBossRush(double elapsed) {
    final rush = _bossRush!;
    rush.elapsed = min(60.0, rush.elapsed + elapsed);
    bool alive(int id) =>
        enemies.any((enemy) => enemy.id == id && enemy.hp > 0);
    final firstDead = !alive(rush.deployed.first);
    if (firstDead) rush.firstDefeat ??= rush.elapsed;
    if (rush.roster.length > 1 &&
        rush.deployed.length == 1 &&
        (firstDead || rush.elapsed >= 30 - 1e-8)) {
      _bringRushBoss(rush, 1);
    }
    if (rush.roster.length > 2 &&
        rush.deployed.length == 2 &&
        (!alive(rush.deployed[1]) || rush.elapsed >= rush.thirdAt - 1e-8)) {
      _bringRushBoss(rush, 2);
    }
    if (rush.deployed.length == rush.roster.length &&
        enemies.every(
          (enemy) =>
              enemy.hp <= 0 ||
              isFloorMimic(enemy) ||
              isMegaPolloInDen(enemy) ||
              isFloorWingEnemy(enemy) ||
              isCoopImpostor(enemy) ||
              isPosteaGuard(enemy),
        )) {
      rush.completed = true;
      stageClear = true;
      _awardCombatZoneDust('boss-rush');
      projectiles.removeWhere((shot) => shot.fromEnemy);
      achievements.add('boss-rush-completata');
      _awardBossRushLevel();
      message =
          'Boss Rush superata · +1 livello e +1 Ascension Dust. Le uscite sono aperte.';
    }
  }

  void _awardBossRushLevel() {
    level++;
    _recoverAfterLevelUp();
    for (final fighter in coopFighters) {
      if (!fighter.connected) continue;
      _grantCoopExperience(fighter, 45 * fighter.level);
    }
  }
}
