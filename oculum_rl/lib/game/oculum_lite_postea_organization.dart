part of 'oculum_lite_run.dart';

enum LitePosteaOrganizationAction {
  enter('Entra nell’Organizzazione'),
  leave('Torna al Cortile Est'),
  archive('Attiva il terminale dell’Archivio'),
  pressure('Attiva il terminale della Camera a pressione');

  const LitePosteaOrganizationAction(this.label);
  final String label;
}

typedef LitePosteaTerminal = ({
  LitePosteaOrganizationAction action,
  Point<double> position,
  bool active,
  bool guarded,
});

class _LitePosteaOrganization {
  _LitePosteaOrganization(this.arena, [this.terminals = 0]);

  final String arena;
  int terminals;
  final guards = <int, _LitePosteaGuard>{};
  List<Object> get frame => [
    arena,
    terminals,
    [for (final guard in guards.values) guard.frame],
  ];
}

extension LitePosteaOrganization on LiteRun {
  static const label = 'Organizzazione di Postea';
  // This is the terminal-defeat receipt emitted by LiteMegaPolloCombat.
  static const megaPolloDefeatKey = LiteMegaPolloCombat.defeatKey;
  static const _organizationWidth = 201.0;
  static const _doorRange = 1.65;
  static const _entrance = Point<double>(108.8, 27);
  static const _outside = Point<double>(108.8, 29.8);
  static const _outsideFallback = Point<double>(105.0, 29.8);
  static const _arrival = Point<double>(150.2, 27);
  static const _lobbyExit = Point<double>(147.6, 27);
  static const _laboratoryExit = Point<double>(196, 30.75);
  static const _boss = Point<double>(192.0, 25.75);
  static const _gateLeft = 180.85;
  static const _gateTop = 24.9;
  static const _gateWidth = .82;
  static const _gateHeight = 4.2;
  static const _archiveBit = 1;
  static const _pressureBit = 2;
  static const _allTerminals = _archiveBit | _pressureBit;

  static const _facility = [
    LiteFloorPlatform(LiteMapSector.galleria, 144, 23, 154.6, 31),
    LiteFloorPlatform(LiteMapSector.galleria, 153.8, 25.2, 177.2, 28.8),
    LiteFloorPlatform(
      LiteMapSector.galleria,
      158.8,
      19.8,
      162.6,
      26,
      bridge: true,
    ),
    LiteFloorPlatform(LiteMapSector.galleria, 155.8, 11.8, 166.4, 20.5),
    LiteFloorPlatform(
      LiteMapSector.galleria,
      168.2,
      27.8,
      172,
      34.2,
      bridge: true,
    ),
    LiteFloorPlatform(LiteMapSector.galleria, 164.7, 33.5, 175.3, 42.2),
    LiteFloorPlatform(LiteMapSector.galleria, 176.4, 25.2, 184.9, 28.8),
    LiteFloorPlatform(LiteMapSector.galleria, 184, 20.3, 198.8, 34.7),
  ];
  static final _facilityGeometry = Expando<List<LiteFloorPlatform>>();

  bool get _hasPosteaOrganization =>
      biome == LiteBiome.postea &&
      hasFloorWings &&
      _tctMatch == null &&
      achievements.contains(megaPolloDefeatKey);

  _LitePosteaOrganization? get _activePosteaOrganization =>
      _hasPosteaOrganization && _posteaOrganization?.arena == inputArena
      ? _posteaOrganization
      : null;

  bool get posteaOrganizationDiscovered => _activePosteaOrganization != null;

  Point<double>? get posteaOrganizationEntrance =>
      _hasPosteaOrganization ? _entrance : null;

  bool _onPosteaOrganizationFloor(Point<double> at) =>
      posteaOrganizationDiscovered &&
      _facility.any((plate) => plate.contains(at));

  bool inPosteaOrganization([LiteCoopFighter? fighter]) =>
      _onPosteaOrganizationFloor(fighter?.position ?? position);

  List<LiteFloorPlatform> _includePosteaOrganization(
    List<LiteFloorPlatform> floor,
  ) => !posteaOrganizationDiscovered
      ? floor
      : _facilityGeometry[floor] ??= List.unmodifiable([
          ...floor,
          ..._facility,
        ]);

  bool get posteaOrganizationGateOpen =>
      _activePosteaOrganization?.terminals == _allTerminals;

  /// Spawn point for the final encounter once the security door opens.
  Point<double>? get posteaOrganizationBossSite =>
      posteaOrganizationGateOpen ? _boss : null;

  List<Point<double>> get posteaOrganizationDoorMarkers => [
    if (_hasPosteaOrganization) _entrance,
    if (posteaOrganizationDiscovered) _lobbyExit,
    if (posteaOrganizationGateOpen) _laboratoryExit,
  ];

  List<LitePosteaTerminal> get posteaOrganizationTerminals {
    final state = _activePosteaOrganization;
    if (state == null) return const [];
    final variant = (seed ^ stage).isOdd;
    return [
      (
        action: LitePosteaOrganizationAction.archive,
        position: Point(variant ? 163.25 : 160.65, 16.3),
        active: state.terminals & _archiveBit != 0,
        guarded: _posteaGuardBlocksTerminal(
          LitePosteaOrganizationAction.archive,
        ),
      ),
      (
        action: LitePosteaOrganizationAction.pressure,
        position: Point(variant ? 172.45 : 169.85, 37.5),
        active: state.terminals & _pressureBit != 0,
        guarded: _posteaGuardBlocksTerminal(
          LitePosteaOrganizationAction.pressure,
        ),
      ),
    ];
  }

  LiteFloorLandmark? get _posteaOrganizationLandmark {
    final entrance = posteaOrganizationEntrance;
    return entrance == null
        ? null
        : (site: LiteFloorSite.encounter, label: label, position: entrance);
  }

  LitePosteaOrganizationAction? posteaOrganizationInteraction([
    LiteCoopFighter? fighter,
  ]) {
    if (!_hasPosteaOrganization ||
        finished ||
        shopOpen ||
        (fighter?.hp ?? hp) <= 0 ||
        fighter != null &&
            (!fighter.connected || !coopFighters.contains(fighter))) {
      return null;
    }
    final at = fighter?.position ?? position;
    bool reaches(Point<double> site) =>
        at.distanceTo(site) <= _doorRange && !_lineBlocked(at, site);
    if (!inPosteaOrganization(fighter)) {
      return stageClear && !bossRushActive && reaches(_entrance)
          ? LitePosteaOrganizationAction.enter
          : null;
    }
    if (reaches(_lobbyExit) ||
        posteaOrganizationGateOpen && reaches(_laboratoryExit)) {
      return LitePosteaOrganizationAction.leave;
    }
    for (final terminal in posteaOrganizationTerminals) {
      if (!terminal.active && !terminal.guarded && reaches(terminal.position)) {
        return terminal.action;
      }
    }
    return null;
  }

  /// The optional action rejects a stale network intent after movement.
  bool interactPosteaOrganization([
    LiteCoopFighter? fighter,
    LitePosteaOrganizationAction? expected,
  ]) {
    final action = posteaOrganizationInteraction(fighter);
    if (action == null || expected != null && expected != action) return false;
    switch (action) {
      case LitePosteaOrganizationAction.enter:
        if (_activePosteaOrganization == null) {
          final state = _LitePosteaOrganization(inputArena);
          _posteaOrganization = state;
          _syncPosteaSecurityGate();
          _placePosteaGuards(state);
        }
        if (!_moveThroughPosteaDoor(_arrival, _lobbyExit, fighter)) {
          return false;
        }
        message = label;
      case LitePosteaOrganizationAction.leave:
        if (!_moveThroughPosteaDoor(_outside, _outsideFallback, fighter)) {
          return false;
        }
        message = 'Organizzazione · Ritorno al Cortile Est.';
      case LitePosteaOrganizationAction.archive:
      case LitePosteaOrganizationAction.pressure:
        final state = _activePosteaOrganization!;
        state.terminals |= action == LitePosteaOrganizationAction.archive
            ? _archiveBit
            : _pressureBit;
        _syncPosteaSecurityGate();
        message = posteaOrganizationGateOpen
            ? 'Organizzazione · Porta di sicurezza aperta.'
            : 'Organizzazione · Un terminale ancora da attivare.';
    }
    return true;
  }

  bool _moveThroughPosteaDoor(
    Point<double> target,
    Point<double> fallback,
    LiteCoopFighter? fighter,
  ) {
    const radius = LiteRun._playerRadius;
    final at = _safePoint(target, radius, fallback);
    if (_blocked(at, radius)) return false;
    _moveExpansionFighter(at, fighter);
    (fighter?.stride ?? stride)._reset();
    final owner = fighter?.id ?? 0;
    for (final clone in clones) {
      if (clone.ownerId != owner || clone.hp <= 0 || clone.corrupted) continue;
      final beside = at + Point(0.0, clone.id.isEven ? .94 : -.94);
      clone
        ..position = _safePoint(beside, radius, at)
        ..stride._reset();
    }
    return true;
  }

  bool _isPosteaSecurityGate(LiteObstacle wall) =>
      wall.fixedMap &&
      wall.left == _gateLeft &&
      wall.top == _gateTop &&
      wall.width == _gateWidth &&
      wall.height == _gateHeight;

  void _syncPosteaSecurityGate() {
    obstacles.removeWhere(_isPosteaSecurityGate);
    if (!posteaOrganizationGateOpen) {
      obstacles.add(
        LiteObstacle(
          _gateLeft,
          _gateTop,
          _gateWidth,
          _gateHeight,
          fixedMap: true,
        ),
      );
    }
  }

  void _restorePosteaOrganization(Object? raw) {
    if (!_hasPosteaOrganization) return;
    if (raw case [final String arena, final int terminals, ...final guardData]
        when arena == inputArena &&
            terminals >= 0 &&
            terminals <= _allTerminals &&
            guardData.length <= 1) {
      final state = _LitePosteaOrganization(arena, terminals);
      _posteaOrganization = state;
      _syncPosteaSecurityGate();
      if (guardData.isEmpty) {
        _placePosteaGuards(state);
      } else {
        _restorePosteaGuards(state, guardData.single);
      }
    }
  }
}
