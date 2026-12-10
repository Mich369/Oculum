import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/oculum_lite_alert_dialogue.dart';
import '../game/oculum_lite_audio.dart';
import '../game/oculum_lite_coop.dart';
import '../widgets/oculum_lite_trade.dart';
import '../game/oculum_lite_run.dart';
import '../game/oculum_lite_tct_catalog.dart';
import '../game/oculum_lite_tct_match.dart';
import '../widgets/oculum_lite_alert_subtitle.dart';
import '../widgets/oculum_lite_ally_hud.dart';
import '../widgets/oculum_lite_arena.dart';
import '../widgets/oculum_lite_command_guide.dart';
import '../widgets/oculum_lite_attributes_panel.dart';
import '../widgets/oculum_lite_floor_map.dart';
import '../widgets/oculum_lite_ghost_possession.dart';
import '../widgets/oculum_lite_grimoire_panel.dart';
import '../widgets/oculum_lite_eye_symbols_panel.dart';
import '../widgets/oculum_lite_inventory_panel.dart';
import '../widgets/oculum_lite_routes.dart';
import '../widgets/oculum_lite_reysercth_dialog.dart';
import '../widgets/oculum_lite_rest_panel.dart';
import '../widgets/oculum_rl_run_report.dart';

class OculumLiteCoopPage extends StatefulWidget {
  const OculumLiteCoopPage({
    super.key,
    required this.session,
    this.hostAppearance,
    this.hostName,
    this.guestAppearances = const {},
  });
  final OculumLiteCoop session;
  final OculumLiteAppearance? hostAppearance;
  final String? hostName;
  final Map<String, OculumLiteAppearance> guestAppearances;

  @override
  State<OculumLiteCoopPage> createState() => _OculumLiteCoopPageState();
}

class _OculumLiteCoopPageState extends State<OculumLiteCoopPage>
    with WidgetsBindingObserver {
  static const _movementKeys = [
    LogicalKeyboardKey.keyW,
    LogicalKeyboardKey.keyA,
    LogicalKeyboardKey.keyS,
    LogicalKeyboardKey.keyD,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
  ];
  final _focus = FocusNode(debugLabel: 'Oculum RL cooperativa');
  final _audio = OculumLiteAudio(cooperative: true);
  late final _alerts = LiteAlertPresenter(
    play: _audio.playAlert,
    playSpatial: _audio.playSpatialAlert,
    stop: _audio.stopAlert,
    speaking: () => _audio.alertSpeaking,
  );
  static const _allyHudKey = 'oculum.rl.coop.allyHud';
  static const _defaultAllyHud = (visible: true, compact: true, right: true);
  var _allyHud = _defaultAllyHud;
  SharedPreferences? _preferences;
  final _held = <LogicalKeyboardKey>{};
  Point<double> _touch = const Point(0, 0);
  int? _movePointer;
  bool _touchWalk = false;
  bool _foreground = true;
  bool _returningForRetry = false;
  bool _settingsOpen = false;
  bool _inventoryGridOpen = false;
  bool _mapOpen = false;
  bool _routeDialogOpen = false;
  bool _wasSpectating = false;
  bool _wasConnectionPaused = false;
  (int, String)? _pausedMovementArena;
  (int, String)? _lastInputArena;
  (int, String)? _merchantArena;
  String? _watchedAccount;
  OculumLiteCoop get _session => widget.session;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadPreferences());
    _session.addListener(_updateMusic);
    _session.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) _clear();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_updateMusic);
    _clear();
    _session.stop();
    _alerts.dispose();
    _audio.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      _preferences = preferences;
      _audio.restorePreferences(preferences);
      if (preferences.getStringList(_allyHudKey) case final options?) {
        setState(() {
          _allyHud = (
            visible: options.contains('visible'),
            compact: options.contains('compact'),
            right: options.contains('right'),
          );
        });
      }
    } on Exception {
      // The game can use its defaults if storage is unavailable.
    }
    if (mounted) _updateMusic();
  }

  void _updateAllyHud({bool? visible, bool? compact, bool? right}) {
    setState(() {
      _allyHud = (
        visible: visible ?? _allyHud.visible,
        compact: compact ?? _allyHud.compact,
        right: right ?? _allyHud.right,
      );
    });
    final options = [
      if (_allyHud.visible) 'visible',
      if (_allyHud.compact) 'compact',
      if (_allyHud.right) 'right',
    ];
    unawaited(_persistAllyHud(options));
  }

  Future<void> _persistAllyHud(List<String> options) async {
    try {
      await _preferences?.setStringList(_allyHudKey, options);
    } on Exception {
      // The controls remain usable for the current game without storage.
    }
  }

  void _updateMusic() {
    final run = _session.run;
    final spectating = _isSpectating;
    final arena = run == null ? null : (run.stage, run.inputArena);
    final changedArena =
        arena != null && _lastInputArena != null && arena != _lastInputArena;
    if (changedArena) {
      _clear();
    }
    _lastInputArena = arena;
    if (!_session.host && !_session.onlineTct && _session.pausedByHost) {
      if (!_wasConnectionPaused) {
        _pausedMovementArena = arena;
      }
      _wasConnectionPaused = true;
    } else if (_wasConnectionPaused) {
      _wasConnectionPaused = false;
      if (!changedArena) {
        if (_pausedMovementArena != null && _pausedMovementArena != arena) {
          _clear();
        } else if (!spectating) {
          _setMove(resend: true);
        }
      }
      _pausedMovementArena = null;
    }
    if (spectating != _wasSpectating) {
      _wasSpectating = spectating;
      _watchedAccount = null;
      _clear();
    }
    if (_session.retryLobbyReady && !_returningForRetry) {
      _returningForRetry = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop(true);
        } else {
          _returningForRetry = false;
        }
      });
    }
    final local = _session.localFighter;
    final fighterId = _session.host ? 0 : local?.id;
    final views = spectating && run != null
        ? _spectatorViews(run)
        : const <({String? account, String label})>[];
    final watchedAccount = views.isEmpty
        ? null
        : views[_spectatorViewIndex(views)].account;
    _audio.update(
      run,
      playing: run != null && !run.finished && !_session.pausedByHost,
      shopping:
          run != null &&
          !run.finished &&
          !spectating &&
          fighterId != null &&
          !_session.pausedByHost &&
          _merchantArena == (run.seed, run.inputArena),
      viewerId: views.isEmpty
          ? (fighterId ?? 0)
          : (run?.coopFighter(watchedAccount ?? '')?.id ?? 0),
    );
    _alerts.update(
      run,
      session: _session,
      viewerId: fighterId,
      playing:
          run != null &&
          !_session.pausedByHost &&
          _session.canAct &&
          !run.finished &&
          (_session.host ? !run.hostDown : (local?.hp ?? 0) > 0),
    );
    if (run != null &&
        !run.finished &&
        !_session.pausedByHost &&
        fighterId != null) {
      _audio.burstSound(run, fighterId);
      _audio.banditSpottingSound(run, fighterId);
    }
  }

  bool get _isSpectating =>
      (_session.host || _session.localFighter != null) &&
      _session.run?.isSpectating(_session.localFighter) == true;

  List<({String? account, String label})> _spectatorViews(LiteRun run) => [
    if (!run.hostDown) (account: null, label: 'Master'),
    for (final fighter in run.coopFighters)
      if (fighter.hp > 0 && fighter.connected)
        (account: fighter.account, label: fighter.name),
  ];

  int _spectatorViewIndex(List<({String? account, String label})> views) =>
      max(0, views.indexWhere((view) => view.account == _watchedAccount));

  void _cycleSpectatorView(int direction) {
    final run = _session.run;
    if (run == null || !_isSpectating || run.finished) return;
    final views = _spectatorViews(run);
    if (views.length < 2) return;
    final current = _spectatorViewIndex(views);
    setState(
      () =>
          _watchedAccount = views[(current + direction) % views.length].account,
    );
  }

  bool get _canContinueAsSpectator =>
      _session.host &&
      _session.canAct &&
      _session.nearPortal(_session.localAccount);

  Widget _spectatorBar(String? label, {required bool canCycle}) => Card(
    color: const Color(0xf0211928),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Visuale precedente',
          onPressed: canCycle ? () => _cycleSpectatorView(-1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label == null ? 'Spettatore' : 'Visuale di $label',
                  textAlign: TextAlign.center,
                ),
                Text(
                  canCycle
                      ? 'In attesa di rianimazione · A/D o ←/→'
                      : 'In attesa di rianimazione',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                if (_canContinueAsSpectator)
                  TextButton(
                    onPressed: _interact,
                    child: const Text('Prosegui · R'),
                  ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'Visuale successiva',
          onPressed: canCycle ? () => _cycleSpectatorView(1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    ),
  );

  void _setMove({bool resend = false}) {
    if (_mapOpen || !_foreground) return;
    int held(LogicalKeyboardKey key, LogicalKeyboardKey arrow) =>
        _held.contains(key) || _held.contains(arrow) ? 1 : 0;
    _session.setMovement(
      Point(
        (_touch.x +
                held(LogicalKeyboardKey.keyD, LogicalKeyboardKey.arrowRight) -
                held(LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowLeft))
            .clamp(-1.0, 1.0),
        (_touch.y +
                held(LogicalKeyboardKey.keyS, LogicalKeyboardKey.arrowDown) -
                held(LogicalKeyboardKey.keyW, LogicalKeyboardKey.arrowUp))
            .clamp(-1.0, 1.0),
      ),
      walk:
          _touchWalk ||
          _held.contains(LogicalKeyboardKey.controlLeft) ||
          _held.contains(LogicalKeyboardKey.controlRight),
      resend: resend,
    );
  }

  void _clear() {
    _held.clear();
    _touch = const Point(0, 0);
    _movePointer = null;
    _session.releaseHeldControls(walk: _touchWalk);
  }

  LiteHero? get _localHero {
    final run = _session.run;
    return _session.host ? run?.hero : _session.localFighter?.hero;
  }

  LiteCoopFighter? _grimoireFighter() =>
      _session.host ? null : _session.localFighter;

  void _useMouseSlot(int slot) {
    final run = _session.run;
    final fighter = _grimoireFighter();
    if (slot == 0 && run?.hasLooseRock(fighter) == true) {
      _session.fire();
      return;
    }
    if (run?.grimoireConfigured(fighter) == true &&
        (slot != 0 ||
            run!.grimoireSlots(fighter)[0]?.kind !=
                LiteGrimoireActionKind.weapon)) {
      _session.useGrimoireSlot(slot);
    } else if (slot == 0) {
      _session.fire();
    } else {
      _session.talent();
    }
  }

  void _holdPrimary(bool held) {
    final run = _session.run;
    final fighter = _grimoireFighter();
    _session.holdFire(
      held &&
          (run?.grimoireConfigured(fighter) != true ||
              run!.grimoireSlots(fighter)[0]?.kind ==
                  LiteGrimoireActionKind.weapon),
    );
  }

  Future<void> _openGrimoire(LiteRun run) async {
    _clear();
    await showOculumLiteGrimoire(
      context,
      run: run,
      fighter: _grimoireFighter(),
      onAssign: _session.equipGrimoireSlot,
    );
    if (mounted) _focus.requestFocus();
  }

  Future<void> _openInventoryGrid() async {
    LiteInventoryGrid? read() {
      final world = _session.run;
      final fighter = _session.localFighter;
      return _session.host || fighter != null
          ? world?.inventoryGrid(fighter)
          : null;
    }

    if (_inventoryGridOpen || _session.onlineTct || read() == null) return;
    _inventoryGridOpen = true;
    _clear();
    try {
      await showLiteInventoryGrid(
        context,
        refresh: _session,
        read: read,
        canEdit: () => _session.canAct && _session.run?.finished == false,
        onPlace: _session.placeInventoryItem,
        onDrop: _session.dropInventoryItem,
        onPickUp: _session.pickUpInventoryDrop,
        readQuickSlots: () => _session.run?.quickSlots(_grimoireFighter()),
        onQuickWeapon: _session.assignQuickWeapon,
        onQuickScroll: _session.assignQuickScroll,
      );
    } finally {
      _inventoryGridOpen = false;
      if (mounted) _focus.requestFocus();
    }
  }

  bool _ghostBodyInteraction(LiteRun run, LiteCoopFighter? fighter) =>
      run.canUseGhostBodyRest(fighter) ||
      run.restStationNearby(fighter) != null ||
      _session.nearPortal(_session.localAccount);

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_foreground || _mapOpen) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      unawaited(_openSettings());
      return KeyEventResult.handled;
    }
    if (!_session.onlineTct &&
        key == LogicalKeyboardKey.keyI &&
        event is KeyDownEvent) {
      unawaited(_openInventoryGrid());
      return KeyEventResult.handled;
    }
    if (_isSpectating) {
      if (event is KeyDownEvent &&
          (key == LogicalKeyboardKey.keyA ||
              key == LogicalKeyboardKey.arrowLeft)) {
        _cycleSpectatorView(-1);
      } else if (event is KeyDownEvent &&
          (key == LogicalKeyboardKey.keyD ||
              key == LogicalKeyboardKey.arrowRight)) {
        _cycleSpectatorView(1);
      } else if (event is KeyDownEvent &&
          key == LogicalKeyboardKey.keyR &&
          _canContinueAsSpectator) {
        unawaited(_interact());
      }
      return KeyEventResult.handled;
    }
    if (_movementKeys.contains(key)) {
      if (event is KeyUpEvent) {
        _held.remove(key);
      } else if (event is KeyDownEvent) {
        _held.add(key);
      }
      _setMove();
      return KeyEventResult.handled;
    }
    final ghostRun = _session.run;
    final ghostFighter = _grimoireFighter();
    if (ghostRun != null && ghostRun.isGhost(ghostFighter)) {
      final controllingBody = ghostRun.hasControlledGhostBody(ghostFighter);
      if (key == LogicalKeyboardKey.keyR) {
        if (event is KeyDownEvent) {
          if (controllingBody &&
              _ghostBodyInteraction(ghostRun, ghostFighter)) {
            unawaited(_interact());
          } else {
            _session.rest();
          }
        }
        return KeyEventResult.handled;
      }
      if (controllingBody && key == LogicalKeyboardKey.space) {
        if (event is KeyDownEvent) _session.useOpen();
        return KeyEventResult.handled;
      }
      if (controllingBody && key == LogicalKeyboardKey.keyF) {
        if (event is KeyDownEvent || event is KeyUpEvent) {
          _session.setBlocking(event is KeyDownEvent && !_session.pausedByHost);
        }
        return KeyEventResult.handled;
      }
      if (controllingBody &&
          event is KeyDownEvent &&
          (key == LogicalKeyboardKey.shiftLeft ||
              key == LogicalKeyboardKey.shiftRight)) {
        _session.dash();
        return KeyEventResult.handled;
      }
      if (event is KeyDownEvent && key == LogicalKeyboardKey.keyV) {
        _session.talent();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyE) {
        if (event is KeyDownEvent &&
            _session.run?.canStabilizeGhostBody(_grimoireFighter()) == true) {
          _session.castLearnedArt();
        }
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.keyF) {
      if (event is KeyUpEvent || event is KeyDownEvent) {
        _session.setBlocking(event is KeyDownEvent && !_session.pausedByHost);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyR) {
      if (event is KeyUpEvent) {
        _session.setRescuing(false);
      } else if (event is KeyDownEvent && !_session.pausedByHost) {
        if (_session.canRescue && _redGrip == 0 && !_canOpenVampireCoffin) {
          _session.setRescuing(true);
        } else {
          _interact();
        }
      }
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final index = liteGrimoireKeyboardSlot(key);
    if (index >= 0 &&
        _session.run?.grimoireConfigured(_grimoireFighter()) == true) {
      _session.useGrimoireSlot(index);
    } else if (key == LogicalKeyboardKey.space) {
      _session.useOpen();
    } else if (key == LogicalKeyboardKey.keyQ &&
        (_localHero == LiteHero.slimeBlu || _localHero == LiteHero.reGoblin)) {
      _session.rifleSkill();
    } else if (key == LogicalKeyboardKey.keyV) {
      _session.talent();
    } else if (key == LogicalKeyboardKey.keyB &&
        _localHero == LiteHero.lusierTre) {
      _session.callSolarRetinue();
    } else if (key == LogicalKeyboardKey.keyB &&
        _localHero == LiteHero.scostubandito) {
      _session.bomb();
    } else if (key == LogicalKeyboardKey.keyE) {
      _session.castLearnedArt();
    } else if (key == LogicalKeyboardKey.keyZ) {
      _session.castLearnedArt(extra: true);
    } else if (key == LogicalKeyboardKey.keyC) {
      _session.toggleAssassinBox();
    } else if (key == LogicalKeyboardKey.keyG) {
      if (_localHero == LiteHero.scostubandito) {
        _session.rifleSkill();
      } else {
        _session.weaponTechnique();
      }
    } else if (key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight) {
      _session.dash();
    } else if (key == LogicalKeyboardKey.digit4 &&
        _session.run?.campaignQuickSlots == true) {
      _session.cycleCombatWeapon();
    } else if (index >= 2 && _session.run != null) {
      final run = _session.run!;
      if (run.combatScrollAvailable(index - 2, _grimoireFighter())) {
        _session.castCombatScroll(index - 2);
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  bool _wellPreviewOpen = false;

  Future<void> _showWell(LiteRun run) async {
    if (_wellPreviewOpen || !run.hasPowerWell) return;
    _wellPreviewOpen = true;
    _clear();
    final arena = run.inputArena;
    final choice = await showOculumLiteWell(
      context,
      run,
      canChoose: _session.host,
    );
    _wellPreviewOpen = false;
    if (!mounted) return;
    if (choice != null)
      _session.authority?.claimPowerWell(choice, arena: arena);
    _focus.requestFocus();
  }

  int get _redGrip {
    final world = _session.run;
    if (world == null) return 0;
    final guest = _session.localFighter;
    return _session.host || guest != null
        ? world.banditRopes(guest) + world.gripRemaining(guest)
        : 0;
  }

  bool get _canOpenVampireCoffin =>
      _session.canAct &&
      _session.run?.canOpenVampireCoffin(_session.localFighter) == true;

  Future<void> _interact() async {
    if (_routeDialogOpen) return;
    if (_redGrip > 0) {
      _session.struggleRedGrip();
      return;
    }
    final current = _session.run;
    final fighter = _session.localFighter;
    if (_session.canAct &&
        (current?.canOpenVampireCoffin(fighter) == true ||
            current?.canRecruitWildPet(fighter) == true ||
            current?.canOpenFloorChest(fighter) == true ||
            current?.canUseFieldEvent(fighter) == true ||
            current?.nearLooseRock(fighter) == true)) {
      _session.rest();
      return;
    }
    if (_session.canAct &&
        _session.run?.canSpeakToVampire(_session.localFighter) == true) {
      _clear();
      final pact = await showLiteVampirePact(context);
      if (mounted && pact != null) _session.acceptVampirePact(pact);
      if (mounted) _focus.requestFocus();
      return;
    }
    final raysertchBuyer = _session.localFighter;
    if (_session.run case final world?
        when _session.canAct &&
            (_session.host || raysertchBuyer != null) &&
            world.canSpeakToReysercth(raysertchBuyer)) {
      _clear();
      final choice = await _visitMerchant(
        world,
        () => showLiteReysercth(context, world, fighter: raysertchBuyer),
      );
      if (mounted && choice != null) _session.acceptReysercthMod(choice);
      if (mounted) _focus.requestFocus();
      return;
    }
    if (_session.run case final world?
        when _session.canAct &&
            world.canSpeakToBountyHunter(_session.localFighter)) {
      _clear();
      final contract = await _visitMerchant(
        world,
        () => showLiteBountyHunter(context, world, _session.localFighter),
      );
      if (mounted && contract != null) _session.hireBounty(contract);
      if (mounted) _focus.requestFocus();
      return;
    }
    if (_session.run case final world?
        when _session.canAct &&
            world.canSpeakToRarePetVendor(_session.localFighter)) {
      _clear();
      final buy = await _visitMerchant(
        world,
        () => showLiteRarePetVendor(context, world, _session.localFighter),
      );
      if (mounted && buy == true) _session.buyRarePet();
      if (mounted) _focus.requestFocus();
      return;
    }
    if (_session.run case final world?
        when _session.canAct &&
            world.canSpeakToPetTrader(_session.localFighter)) {
      _clear();
      final trade = await _visitMerchant(
        world,
        () => showLitePetTrader(context, world, _session.localFighter),
      );
      if (mounted && trade != null) _session.tradePet(trade.$1, trade.$2);
      if (mounted) _focus.requestFocus();
      return;
    }
    final station = _session.run?.restStationNearby(_session.localFighter);
    if (_session.canAct && station != null) {
      await _openBotteghe(station: station);
      return;
    }
    if (_session.startBossRush()) return;
    if (_session.challengeBaghest()) return;
    if (_session.solarInteraction() || _session.advanceActTwo()) return;
    if (_session.run case final world?
        when _session.host && world.canChooseActTwo) {
      _clear();
      _session.enterSecondAct(world.seededRealm);
      _focus.requestFocus();
      return;
    }
    if (_session.canRest) {
      _session.rest();
      return;
    }
    if (!_session.nearPortal(_session.localAccount)) {
      _session.reload();
      return;
    }
    if (!_session.host) {
      _session.confirmPortal();
      return;
    }
    final run = _session.run;
    if (run == null) return;
    if (run.inThirdAct || run.inDesertEye) {
      _session.confirmPortal(run.biome);
      return;
    }
    if (run.awaitsRestHub) {
      _session.enterRestHub();
      return;
    }
    final session = _session;
    final scope = session.portalScope;
    if (scope == null) return;
    _routeDialogOpen = true;
    _clear();
    try {
      final next = await chooseOculumLiteRoute(
        context,
        run,
        fixedDestination: true,
      );
      if (mounted && identical(_session, session) && next != null) {
        session.confirmPortal(next, scope);
      }
    } finally {
      _routeDialogOpen = false;
      if (mounted) _focus.requestFocus();
    }
  }

  Future<void> _openAttributes() async {
    _clear();
    await showLiteAttributePanel(
      context,
      refresh: _session,
      read: () {
        final world = _session.run;
        final fighter = _session.localFighter;
        if (world == null || (!_session.host && fighter == null)) return null;
        final custom = fighter?.customAttributes ?? world.customAttributes;
        return (
          scores: world.attributesOf(fighter),
          freePoints: custom ? world.freeAttributePoints(fighter) : null,
          canSpend:
              _session.canAct &&
              !world.finished &&
              (fighter?.hp ?? world.hp) > 0,
        );
      },
      onSpend: _session.spendAttributePoint,
    );
    if (mounted) _focus.requestFocus();
  }

  Future<void> _openEyeSymbols() async {
    _clear();
    await showLiteEyeSymbolsPanel(
      context,
      refresh: _session,
      read: () {
        final run = _session.run;
        final fighter = _session.localFighter;
        if (run == null || (!_session.host && fighter == null)) return null;
        return (
          run: run,
          fighter: fighter,
          canAct: _session.canAct && !_session.pausedByHost,
        );
      },
      buy: _session.buyEyeRelicUpgrade,
    );
    if (mounted) _focus.requestFocus();
  }

  Future<void> _openRelics() async {
    _clear();
    await showLiteActRelics(
      context,
      refresh: _session,
      read: () {
        final world = _session.run;
        if (world == null ||
            (!_session.host && _session.localFighter == null)) {
          return null;
        }
        return (run: world, canEdit: _session.canEditActRelics);
      },
      take: _session.takeActRelic,
      move: _session.moveActRelic,
    );
    if (mounted) _focus.requestFocus();
  }

  Future<T?> _visitMerchant<T>(LiteRun run, Future<T> Function() open) async {
    if (_merchantArena != null) return null;
    _merchantArena = (run.seed, run.inputArena);
    _clear();
    _updateMusic();
    try {
      return await open();
    } finally {
      _merchantArena = null;
      _audio.stopMerchantGreeting();
      if (mounted) {
        _updateMusic();
        _focus.requestFocus();
      }
    }
  }

  Future<void> _openBotteghe({LiteRestStation? station}) async {
    final run = _session.run;
    if (run == null) return;
    await _visitMerchant(
      run,
      () => showLiteRestHub(
        context,
        world: () => _session.run,
        initialStation: station,
        openInventory: _openInventoryGrid,
        playVoice: _audio.playMerchantGreeting,
        fighter: () => _session.localFighter,
        refresh: _session,
        buy: _session.buyRestItem,
        buyTemper: _session.buyWeaponTemper,
        buyExpansion: _session.buyInventoryExpansion,
        buySignature: _session.buySignature,
        equipWeapon: _session.equipWeapon,
        fuseWeapons: _session.fuseWeapons,
        splitWeapons: _session.splitWeapons,
        equip: _session.equipRestArt,
        remember: _session.rememberRestItem,
        exchange: _session.exchangeLunarPiece,
      ),
    );
  }

  Widget _rescueControl(LiteRescueStatus? status) {
    final progress = ((status?.progress ?? 0) * 100).floor();
    final label = status == null
        ? 'Tieni premuto per soccorrere · R'
        : status.paused
        ? 'Soccorso interrotto · $progress%'
        : '${status.reload ? 'Soccorso e ricarica' : 'Soccorso'} · $progress%';
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _session.setRescuing(true),
      onPointerUp: (_) => _session.setRescuing(false),
      onPointerCancel: (_) => _session.setRescuing(false),
      child: Chip(
        avatar: const Icon(Icons.health_and_safety_outlined),
        label: Text(label),
      ),
    );
  }

  Future<void> _choosePower(LiteRun run) async {
    final arena = run.inputArena;
    _clear();
    final choice = await chooseOculumLitePower(context, run);
    if (!mounted) return;
    if (choice != null && run.inputArena == arena) run.choosePowerUp(choice);
    _focus.requestFocus();
  }

  Widget _movePad() => SizedBox.square(
    dimension: 110,
    child: LayoutBuilder(
      builder: (context, limits) {
        void set(Offset at) {
          final offset = at - limits.biggest.center(Offset.zero);
          _touch = Point(
            (offset.dx / 36).clamp(-1.0, 1.0),
            (offset.dy / 36).clamp(-1.0, 1.0),
          );
          _setMove();
        }

        void release(PointerEvent event) {
          if (_movePointer != event.pointer) return;
          _movePointer = null;
          _touch = const Point(0, 0);
          _setMove();
        }

        return Listener(
          onPointerDown: (event) {
            if (_mapOpen || !_foreground || _movePointer != null) return;
            _movePointer = event.pointer;
            _focus.requestFocus();
            set(event.localPosition);
          },
          onPointerMove: (event) {
            if (_movePointer == event.pointer) set(event.localPosition);
          },
          onPointerUp: release,
          onPointerCancel: release,
          child: const Material(
            color: Color(0xac24232b),
            shape: CircleBorder(side: BorderSide(color: Color(0xff957554))),
            child: Icon(
              Icons.control_camera,
              color: Color(0xffe3c58e),
              size: 44,
            ),
          ),
        );
      },
    ),
  );

  Future<void> _openSettings() async {
    if (_settingsOpen) return;
    _settingsOpen = true;
    _clear();
    try {
      final request = await showDialog<bool>(
        context: context,
        builder: (dialog) => AnimatedBuilder(
          animation: _session,
          builder: (context, _) => AlertDialog(
            title: const Text('Impostazioni'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_session.onlineTct)
                    StatefulBuilder(
                      builder: (context, update) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Mostra HUD alleati'),
                            value: _allyHud.visible,
                            onChanged: (value) => update(
                              () => _updateAllyHud(visible: value),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('HUD alleati compatto'),
                            value: _allyHud.compact,
                            onChanged: !_allyHud.visible
                                ? null
                                : (value) => update(
                                    () => _updateAllyHud(compact: value),
                                  ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('HUD alleati a destra'),
                            subtitle: Text(
                              _allyHud.right ? 'Lato destro' : 'Lato sinistro',
                            ),
                            value: _allyHud.right,
                            onChanged: !_allyHud.visible
                                ? null
                                : (value) => update(
                                    () => _updateAllyHud(right: value),
                                  ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  const Text(
                    'Nuova run apre un voto. Se passa, la squadra torna alla scelta dei personaggi.',
                  ),
                ],
              ),
            ),
            actions: [
              if (_session.run case final world?)
                OculumRlCopyRunReport(
                  run: world,
                  role: _session.host
                      ? OculumRlReportRole.host
                      : OculumRlReportRole.guest,
                  fighter: _session.localFighter,
                ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Chiudi'),
              ),
              FilledButton.icon(
                onPressed: _session.canRequestNewRun
                    ? () => Navigator.pop(dialog, true)
                    : null,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Nuova run'),
              ),
            ],
          ),
        ),
      );
      if (mounted && request == true) _session.requestNewRun();
    } finally {
      _settingsOpen = false;
      if (mounted) {
        _focus.requestFocus();
        _updateMusic();
      }
    }
  }

  Widget _newRunVoteCard(LiteRun run) {
    const edge = Color(0xffad824e);
    const yesColor = Color(0xff65c5aa);
    const noColor = Color(0xffd97d81);
    final yes = _session.newRunYes;
    final no = _session.newRunNo;
    final decision = _session.newRunDecision;
    final voted = _session.localNewRunChoice;
    final voters = _session.newRunVoters;
    final remaining = _session.newRunSecondsRemaining;
    String? result;
    if (decision == true) {
      result = _session.newRunVoteTied
          ? 'Lo spareggio ha scelto la nuova run.'
          : 'Nuova run approvata.';
    } else if (decision == false) {
      result = 'La squadra continua questa run.';
    } else if (voted != null) {
      result = voted ? 'Hai votato sì.' : 'Hai votato no.';
    }
    return Card(
      color: const Color(0xf0211928),
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: edge),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.visibility_outlined, size: 16, color: edge),
                const SizedBox(width: 7),
                Text(
                  'Nuova run',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: const Color(0xffefd8ae),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (decision == null && remaining > 0) ...[
                  const SizedBox(width: 10),
                  Text(
                    '$remaining s',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              label: '$yes voti a favore, $no contrari',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (
                    var seat = 0;
                    seat < (voters > 0 ? voters : run.playerCount);
                    seat++
                  )
                    Container(
                      width: 18,
                      height: 7,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: seat < yes
                            ? yesColor
                            : seat < yes + no
                            ? noColor
                            : const Color(0xff4a3a4d),
                        border: Border.all(color: const Color(0xff16101f)),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  const SizedBox(width: 2),
                  Text(
                    '$yes sì · $no no',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            if (result != null) ...[const SizedBox(height: 7), Text(result)],
            if (decision == null && voted == null) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilledButton.tonal(
                    onPressed: () => _session.voteNewRun(true),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Sì, nuova run'),
                  ),
                  OutlinedButton(
                    onPressed: () => _session.voteNewRun(false),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Resta'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _tctFighterName(LiteRun run, String slot) =>
      slot == run.tctMatch?.hostSlot
      ? widget.hostName ?? 'Master'
      : run.coopFighter(slot)?.name ?? slot;

  Future<void> _openTctMarket() =>
      showDialog<void>(
        context: context,
        builder: (_) => AnimatedBuilder(
          animation: _session,
          builder: (context, _) {
            final run = _session.run;
            final match = run?.tctMatch;
            final slot = _session.tctLocalSlot;
            if (run == null ||
                match == null ||
                slot == null ||
                !_session.canShopTct) {
              return AlertDialog(
                title: const Text('Mercato tra gli scontri'),
                content: const Text('L’intervallo non è disponibile.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Chiudi'),
                  ),
                ],
              );
            }
            return AlertDialog(
              title: Text('Mercato · ${match.balanceOf(slot)} Obser'),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final shop in LiteTctCatalog.shopsOf(match))
                        ExpansionTile(
                          key: ValueKey(shop),
                          title: Text(shop.label),
                          children: [
                            for (final offer in LiteTctCatalog.offersOf(
                              match,
                              shop,
                            ))
                              if (run.tctOfferPrice(slot, shop.name, offer.id)
                                  case final price?)
                                ListTile(
                                  leading: switch (OculumLiteArena.tctOfferArt(
                                    offer,
                                  )) {
                                    final icon? => Image(
                                      image: icon,
                                      width: 34,
                                      height: 34,
                                      excludeFromSemantics: true,
                                    ),
                                    null => null,
                                  },
                                  title: Text(offer.label),
                                  subtitle: offer.description == null
                                      ? null
                                      : Text(offer.description!),
                                  trailing: TextButton(
                                    onPressed: price <= match.balanceOf(slot)
                                        ? () => _session.buyTct(
                                            shop.name,
                                            offer.id,
                                          )
                                        : null,
                                    child: Text('$price Obser'),
                                  ),
                                ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Chiudi'),
                ),
              ],
            );
          },
        ),
      ).whenComplete(() {
        if (mounted) _focus.requestFocus();
      });

  Widget _tctScore(LiteRun run, LiteTctMatch match) {
    final slot = _session.tctLocalSlot!;
    final remaining = match.shoppingRemaining;
    final secs = remaining == null
        ? 0
        : (remaining.inMilliseconds / 1000).ceil();
    final time = '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
    final title = switch (match.phase) {
      LiteTctPhase.fighting =>
        'Scontro ${match.currentFight!.round}/${LiteTctMatch.rounds}',
      LiteTctPhase.shopping => 'Intervallo protetto · $time',
      LiteTctPhase.completed => 'Tre scontri conclusi',
    };
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$title · ${match.balanceOf(slot)} Obser'),
            if (match.phase != LiteTctPhase.fighting)
              for (final result in match.results)
                Text(
                  'Scontro ${result.fight.round} · '
                  '${_tctFighterName(run, result.winner)} · '
                  '+${result.winner == slot ? LiteTctMatch.winnerObser : LiteTctMatch.otherObser} Obser per te',
                  textAlign: TextAlign.center,
                ),
            if (match.phase == LiteTctPhase.shopping)
              TextButton(
                onPressed: _session.canShopTct
                    ? () => unawaited(_openTctMarket())
                    : null,
                child: const Text('Apri mercato'),
              ),
            if (match.phase == LiteTctPhase.fighting &&
                run.tctPotionCount(slot) > 0)
              TextButton(
                onPressed: _session.canAct ? _session.useTctPotion : null,
                child: Text(
                  'Usa Foglia di Linfa Viva ×${run.tctPotionCount(slot)}',
                ),
              ),
            if (match.phase == LiteTctPhase.completed)
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Torna alla stanza'),
              ),
          ],
        ),
      ),
    );
  }

  String? get _connectionNotice {
    if (!_session.transportReady) {
      return 'Connessione interrotta. Riconnessione in corso…';
    }
    if (!_session.pausedByHost) return null;
    return _session.awaitingHostFrame
        ? 'Collegamento ripristinato. Attendo la partita del Master…'
        : 'Partita sospesa. In attesa del Master.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        _session.onlineTct ? 'Tutti contro tutti' : 'Oculum RL · Cooperativa',
      ),
      actions: [
        if (!_session.onlineTct)
          IconButton(
            tooltip: 'Griglia inventario · I',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: _openInventoryGrid,
          ),
        if (!_session.onlineTct)
          AnimatedBuilder(
            animation: _session,
            builder: (context, _) {
              final mine = _session.host ? 0 : _session.localFighter?.id;
              final incoming =
                  _session.run?.allyTrades
                      .where((offer) => offer.receiver == mine)
                      .length ??
                  0;
              return IconButton(
                tooltip: 'Scambio tra alleati',
                icon: Badge(
                  isLabelVisible: incoming > 0,
                  label: Text('$incoming'),
                  child: const Icon(Icons.swap_horiz),
                ),
                onPressed: !_session.canAct
                    ? null
                    : () {
                        _clear();
                        showDialog<void>(
                          context: context,
                          builder: (_) =>
                              OculumLiteTradeDialog(session: _session),
                        );
                      },
              );
            },
          ),
        IconButton(
          tooltip: 'Impostazioni · Esc',
          icon: const Icon(Icons.settings_outlined),
          onPressed: _openSettings,
        ),
      ],
    ),
    bottomNavigationBar: AnimatedBuilder(
      animation: _session,
      builder: (context, _) {
        final run = _session.run;
        if (run == null || (!_session.host && _session.localFighter == null)) {
          return const SizedBox.shrink();
        }
        if (run.tctMatch case final match?) return _tctScore(run, match);
        final fighter = _grimoireFighter();
        if (_isSpectating && !run.finished) return const SizedBox.shrink();
        if (run.isGhost(fighter)) {
          final possession = run.ghostPossessionStatus(fighter);
          final controlling = possession?.controlling == true;
          final bodyOpen = run.ghostBodyOpenName(fighter);
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(
                controlling
                    ? 'WASD o frecce · Sinistro: ${run.ghostBodyAttackName(fighter)} · '
                          'Destro o V: ${run.ghostTalentName(fighter)}'
                          '${bodyOpen == null ? '' : ' · Spazio: $bodyOpen'}'
                          ' · Shift: Scatto · F: Difesa'
                    : 'Fantasma · WASD o frecce · Sinistro: Pugno · Destro o V: '
                          '${run.ghostTalentName(fighter)}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return OculumLiteCommandGuide(
          run: run,
          fighter: _grimoireFighter(),
          cooperative: true,
        );
      },
    ),
    body: Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      onFocusChange: (focused) {
        if (!focused) _clear();
      },
      child: AnimatedBuilder(
        animation: _session,
        builder: (context, _) {
          final run = _session.run;
          if (run == null) {
            return Center(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  !_session.transportReady
                      ? _connectionNotice!
                      : 'Caricamento della partita del Master…',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final mine = _session.localFighter;
          final connectionNotice = _connectionNotice;
          final hero = _localHero;
          final restStation = _session.canAct
              ? run.restStationNearby(mine)
              : null;
          final openRecovery = run.openRoomsRemaining(mine);
          final openGrade = mine?.openGrade ?? run.openGrade;
          final down = _session.host ? run.hostDown : mine?.hp == 0;
          final ghost = run.ghostStatus(mine);
          final spectating = _isSpectating && !run.finished;
          final views = spectating ? _spectatorViews(run) : null;
          final watched = views == null || views.isEmpty
              ? null
              : views[_spectatorViewIndex(views)];
          final cameraAccount = spectating ? watched?.account : mine?.account;
          final showSecretRadar =
              !spectating && (_session.host || mine != null);
          final focus = cameraAccount == null
              ? null
              : run.coopFighter(cameraAccount);
          final terrain = run.floorWingTerrainAt(
            focus?.position ?? run.position,
          );
          final revivalIn = down ? run.revivalTokenRemaining(mine) : 0.0;
          final rescueIn = down ? run.downedCoopRemaining(mine) : 0.0;
          final ghostPlaying =
              ghost != null && _session.canAct && !_session.pausedByHost;
          final possession = ghostPlaying
              ? run.ghostPossessionStatus(mine)
              : null;
          final possessing = possession != null && !possession.controlling;
          final body = possession?.controlling == true ? possession : null;
          final controllingBody = body != null;
          final life = body?.bodyLife ?? mine?.hp ?? run.hp;
          final maxLife = body?.bodyMaxLife ?? mine?.maxHp ?? run.maxHp;
          final equipped =
              body?.targetName ?? mine?.weapon.label ?? run.weapon.label;
          final bodyOpen = run.ghostBodyOpenName(mine);
          final canPossess =
              ghostPlaying &&
              (possession != null || run.canTapGhostPossession(mine));
          final possessionBlockedReason = ghostPlaying && !canPossess
              ? run.ghostPossessionBlockedReason(mine)
              : null;
          final rescueStatus = _session.rescueStatus;
          final playing =
              _session.canAct &&
              !down &&
              !run.finished &&
              !_session.pausedByHost;
          final threshold = !_mapOpen &&
                  !spectating &&
                  _session.canAct &&
                  (_session.host || mine != null)
              ? run.thirdThresholdFor(mine)
              : null;
          final coffinNearby = playing && run.canOpenVampireCoffin(mine);
          return LayoutBuilder(
            builder: (context, limits) => Stack(
              fit: StackFit.expand,
              children: [
                OculumLiteArena(
                  run: run,
                  animationLead: _session.animationLead,
                  openSceneLead: _session.openSceneLead,
                  appearance: widget.hostAppearance,
                  guestAppearances: widget.guestAppearances,
                  focusAccount: cameraAccount,
                  showSecretRadar: showSecretRadar,
                  onAim: spectating ? null : (at) => _session.aim = at,
                  onAttack: playing || ghostPlaying && !possessing
                      ? (at) {
                          if (_mapOpen || !_foreground) return;
                          _focus.requestFocus();
                          if (ghostPlaying) {
                            _session.fire();
                          } else if (run.powerWellAt(at)) {
                            unawaited(_showWell(run));
                          } else {
                            _useMouseSlot(0);
                          }
                        }
                      : null,
                  onAttackHeld: playing || ghostPlaying && !possessing
                      ? (held) {
                          if (held && (_mapOpen || !_foreground)) return;
                          if (ghostPlaying) {
                            _session.holdFire(held);
                          } else {
                            _holdPrimary(held);
                          }
                        }
                      : null,
                  onTalent: playing || ghostPlaying && !possessing
                      ? (_) {
                          if (_mapOpen || !_foreground) return;
                          _focus.requestFocus();
                          if (ghostPlaying) {
                            _session.talent();
                          } else {
                            _useMouseSlot(1);
                          }
                        }
                      : null,
                ),
                if (!run.finished &&
                    (run.hasFloorMap ||
                        showSecretRadar &&
                            run.secretRadarChamber(fighter: mine) != null))
                  Positioned(
                    left: 9,
                    top: 100,
                    child: OculumLiteFloorMap(
                      key: ValueKey(run.inputArena),
                      run: run,
                      tiny: limits.maxWidth < 680,
                      followedAccount: cameraAccount,
                      showSecretRadar: showSecretRadar,
                      onOpen: (open) {
                        if (!mounted) return;
                        _mapOpen = open;
                        _clear();
                        if (!open) _focus.requestFocus();
                      },
                    ),
                  ),
                Positioned(
                  top: 6,
                  left: 8,
                  right: 8,
                  child: Card(
                    color: const Color(0xe6211820),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 3,
                        children: [
                          if (!_session.onlineTct)
                            Text(
                              '${run.arenaLabel}${run.bossStatus}'
                              '${terrain == LiteFloorWingTerrain.local ? '' : ' · ${terrain.label}'}'
                              '${run.arenaSpeed > 1 ? ' · Ritmo +${run.arenaSpeedBonus}%' : ''}',
                            ),
                          if (run.arenaEvent case final event?)
                            Text(
                              event.notice,
                              style: const TextStyle(color: Color(0xfff1c58b)),
                            ),
                          if (!_session.onlineTct)
                            Text(
                              '${run.playerCount} · Vita mostri ×${run.monsterLifeMultiplier.toStringAsFixed(2)}',
                            ),
                          if (!_session.onlineTct &&
                              connectionNotice == null &&
                              !run.finished)
                            for (final fighter in run.coopFighters)
                              if (!fighter.connected)
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    fighter == mine
                                        ? 'Rientro in corso · attendo conferma del Master'
                                        : '${fighter.name} · collegamento interrotto',
                                    style: const TextStyle(color: Color(0xfff1c58b)),
                                  ),
                                ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$equipped · Vita ${life.ceil()}/${maxLife.ceil()}',
                              ),
                              const SizedBox(height: 3),
                              SizedBox(
                                width: 116,
                                child: OculumLitePlayerLifeBar(
                                  seat: run.coopPlayerSeat(mine),
                                  value: life / maxLife,
                                ),
                              ),
                            ],
                          ),
                          Text('Livello ${mine?.level ?? run.level}'),
                          if ((_session.host || mine != null) &&
                              run.irideHealingVisible(mine))
                            Text(
                              'Iride · ${run.irideHealsRemaining(mine)}/3 cure',
                            ),
                          if (!_session.onlineTct &&
                              (_session.host || mine != null) &&
                              (run.eyeSymbolsOf(mine) > 0 ||
                                  run.secretRelics(mine).isNotEmpty))
                            TextButton(
                              onPressed: () => unawaited(_openEyeSymbols()),
                              child: Text(
                                'Simboli degli Occhi · ${run.eyeSymbolsOf(mine)}',
                              ),
                            ),
                          if (_session.host || mine != null)
                            IconButton(
                              tooltip: 'Grimorio',
                              onPressed: playing
                                  ? () => unawaited(_openGrimoire(run))
                                  : null,
                              icon: const Icon(Icons.auto_stories_outlined),
                            ),
                          OculumLiteAttributesButton(
                            freePoints:
                                (mine?.customAttributes ?? run.customAttributes)
                                ? run.freeAttributePoints(mine)
                                : null,
                            onPressed: () => unawaited(_openAttributes()),
                          ),
                          Text(
                            'Oculum ${(mine?.oculum ?? run.oculum).floor()}'
                            '/${(mine?.maxOculum ?? run.maxOculum).floor()}',
                          ),
                          if (run.rareFloorBuffRank(
                                LiteRareFloorBuff.scudoOculum,
                                mine,
                              ) >
                              0)
                            Text(
                              'Scudo Oculum ${run.floorOculumWard(mine).ceil()}',
                            ),
                          if (run.heldProp(mine) case final carried? when !down)
                            Text(
                              '${carried.label} · ${run.heldPropCharges(mine)} lanci',
                            ),
                          if (run.vampireCoffinPosition case final coffin?
                              when coffin.distanceTo(
                                    mine?.position ?? run.position,
                                  ) <
                                  3.5)
                            Text(
                              run.vampireCoffinOpened
                                  ? 'Bara del Vampiro · Aperta'
                                  : 'Bara del Vampiro · ${run.revivalEyeCharges}/12 cariche',
                            ),
                          if (run.revivalEyePosition case final eye?
                              when eye.distanceTo(
                                    mine?.position ?? run.position,
                                  ) <
                                  3.5)
                            Text(
                              'Occhio · ${run.revivalEyeCharges}/12'
                              '${run.revivalEyeCanAct ? ' · Calpestalo' : ''}',
                            ),
                          if ((mine?.weapon ?? run.weapon) == LiteWeapon.arco)
                            Text('Frecce ${mine?.arrows ?? run.arrows}'),
                          if ((mine?.weapon ?? run.weapon) ==
                              LiteWeapon.pistolaRicognitore)
                            Text(
                              run.pistolReloading(mine)
                                  ? 'Pistola · Ricarica…'
                                  : 'Pistola ${run.pistolRounds(mine)}/${run.pistolCapacity(mine)}',
                            ),
                          if (hero == LiteHero.scostubandito) ...[
                            Text(
                              'Colpi infusi ${mine?.banditRounds ?? run.banditRounds}',
                            ),
                            if (mine?.banditDodgeReady ?? run.banditDodgeReady)
                              const Text('Prossimo scatto intangibile'),
                          ],
                          if (threshold != null)
                            OculumLiteThresholdOmen(room: threshold)
                          else if (_session.destination case final next?)
                            Text(
                              run.awaitsRestHub
                                  ? 'Portale · Sala di ristoro'
                                  : run.inSecretAct
                                  ? 'Varco segreto · ${run.secretDepth + 1}/${LiteSecretAct.stageCount}'
                                  : run.inThirdAct
                                  ? 'Varco dell’Atto III'
                                  : 'Portale · ${next.label}',
                            ),
                          for (final quest in run.missions)
                            Text(
                              '${quest.name} ${quest.current}/${quest.target}',
                            ),
                          OculumLiteCompanionStatus(run: run),
                          OculumLiteTrialStatus(run: run),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_allyHud.visible && !_session.onlineTct && !run.finished)
                  Align(
                    alignment: _allyHud.right
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: min(
                            _allyHud.compact ? 150.0 : 187.0,
                            limits.maxWidth * .42,
                          ),
                          maxHeight: max(
                            limits.maxHeight * .48,
                            min(limits.maxHeight, 300.0),
                          ),
                        ),
                        child: OculumLiteAllyHud(
                          run: run,
                          viewingAsHost: _session.host,
                          localFighter: mine,
                          hostName: widget.hostName,
                          hostAppearance: widget.hostAppearance,
                          guestAppearances: widget.guestAppearances,
                          compact: _allyHud.compact,
                          awaitingFrame: _session.pausedByHost,
                        ),
                      ),
                    ),
                  ),
                if (_session.pausedByHost ||
                    run.finished ||
                    !_session.canAct ||
                    (down && ghost == null && !spectating))
                  Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              liveRegion: connectionNotice != null,
                              child: Text(
                                connectionNotice ??
                                    (!_session.canAct
                                        ? 'Osservatore · Guarda lo scontro del gruppo.'
                                        : down && !run.finished
                                        ? 'Sei a terra. Un alleato può soccorrerti con R.'
                                        : run.message),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            if (revivalIn > 0 && !run.finished)
                              Text(
                                'Gettone di Rinascita tra ${revivalIn.ceil()} s',
                              )
                            else if (rescueIn > 0 && !run.finished)
                              Text('Forma spettrale tra ${rescueIn.ceil()} s'),
                            if (_session.canContinueCampaign &&
                                run.canEnterThirdAct)
                              FilledButton(
                                onPressed: _session.enterThirdAct,
                                child: const Text('Entra nell’Atto III'),
                              ),
                            if (_session.canContinueCampaign &&
                                run.canEnterSecretAct)
                              FilledButton(
                                onPressed: _session.enterSecretAct,
                                child: const Text(
                                  'Apri il varco dei 33 piani segreti',
                                ),
                              ),
                            if (run.finished && _session.canAct) ...[
                              const SizedBox(height: 10),
                              Text(switch (_session.retryDecision) {
                                true =>
                                  _session.retryTied
                                      ? 'Lo spareggio ha scelto un nuovo tentativo.'
                                      : 'Nuovo tentativo approvato.',
                                false =>
                                  _session.retryTied
                                      ? 'Lo spareggio ha chiuso il tentativo.'
                                      : 'La squadra ha scelto di terminare.',
                                null =>
                                  'Nuovo tentativo · ${_session.retryYes} sì · ${_session.retryNo} no',
                              }),
                              if (_session.retryDecision == null)
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 8,
                                  children: [
                                    FilledButton.tonal(
                                      onPressed:
                                          _session.localRetryChoice != null
                                          ? null
                                          : () => _session.voteRetry(true),
                                      child: const Text('Vota per ritentare'),
                                    ),
                                    OutlinedButton(
                                      onPressed:
                                          _session.localRetryChoice != null
                                          ? null
                                          : () => _session.voteRetry(false),
                                      child: const Text('Vota per terminare'),
                                    ),
                                  ],
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                if ((_session.newRunVoteActive ||
                        _session.newRunDecision != null) &&
                    _session.canAct &&
                    !run.finished)
                  Positioned(
                    top: 110,
                    right: 8,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: min(330, limits.maxWidth - 16),
                      ),
                      child: _newRunVoteCard(run),
                    ),
                  ),
                if (!spectating && _session.canAct)
                  if (run.coopImpostorHint(
                        _session.host ? null : _session.localFighter,
                      )
                      case final notice?)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 72,
                      child: IgnorePointer(
                        child: Center(
                          child: Card(
                            color: const Color(0xe6251426),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Text(notice, textAlign: TextAlign.center),
                            ),
                          ),
                        ),
                      ),
                    ),
                if (spectating)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Center(
                      child: _spectatorBar(
                        watched?.label,
                        canCycle: (views?.length ?? 0) > 1,
                      ),
                    ),
                  ),
                if (canPossess || possessionBlockedReason != null)
                  Align(
                    alignment: const Alignment(0, .28),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: OculumLiteGhostPossession(
                        status: possession,
                        blockedReason: possessionBlockedReason,
                        releaseShortcutTaken:
                            controllingBody && _ghostBodyInteraction(run, mine),
                        onStabilize:
                            controllingBody && run.canStabilizeGhostBody(mine)
                            ? () {
                                _session.castLearnedArt();
                                _focus.requestFocus();
                              }
                            : null,
                        onTap: () {
                          _session.rest(possessionOnly: true);
                          _focus.requestFocus();
                        },
                      ),
                    ),
                  ),
                if (ghostPlaying)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (liteShowTouchControls(
                          limits.maxWidth,
                          cooperative: true,
                        ))
                          _movePad()
                        else
                          const SizedBox(width: 8),
                        Flexible(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Wrap(
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    '${ghost.weakened ? 'Fantasma indebolito' : 'Fantasma'} · '
                                    '${ghost.damageTaken.floor()}/${ghost.damageLimit.ceil()} Danni subiti'
                                    '${ghost.bonusDamageRemaining > 0 ? ' · Danno ×2 ${ghost.bonusDamageRemaining.ceil()} s' : ''}'
                                    '${ghost.invulnerabilityRemaining > 0
                                        ? ' · Invulnerabile ${ghost.invulnerabilityRemaining.ceil()} s'
                                        : ghost.defenseRemaining > 0
                                        ? ' · Difesa ${ghost.defenseRemaining.ceil()} s'
                                        : ''}',
                                  ),
                                  FilledButton.tonal(
                                    onPressed:
                                        possessing ||
                                            !controllingBody &&
                                                ghost.punchRemaining > 0
                                        ? null
                                        : _session.fire,
                                    child: Text(
                                      controllingBody
                                          ? run.ghostBodyAttackName(mine)!
                                          : ghost.punchRemaining > 0
                                          ? 'Pugno ${ghost.punchRemaining.toStringAsFixed(1)} s'
                                          : 'Pugno spettrale',
                                    ),
                                  ),
                                  FilledButton.tonal(
                                    onPressed:
                                        possessing ||
                                            !controllingBody &&
                                                ghost.talentRemaining > 0
                                        ? null
                                        : _session.talent,
                                    child: Text(
                                      '${run.ghostTalentName(mine)}'
                                      '${!controllingBody && ghost.talentRemaining > 0 ? ' · ${ghost.talentRemaining.ceil()} s' : ''}',
                                    ),
                                  ),
                                  if (bodyOpen != null)
                                    FilledButton.tonal(
                                      onPressed: run.canUseGhostBodyOpen(mine)
                                          ? _session.useOpen
                                          : null,
                                      child: Text(
                                        openRecovery > 0
                                            ? 'Open · $openRecovery ${openRecovery == 1 ? 'stanza' : 'stanze'}'
                                            : 'Open · $bodyOpen · ${LiteRun.granSummonCost} Oculum',
                                      ),
                                    ),
                                  if (controllingBody &&
                                      run.canOpenFloorChest(mine))
                                    FilledButton.tonal(
                                      onPressed: _interact,
                                      child: const Text('Apri il baule · R'),
                                    )
                                  else if (controllingBody &&
                                      restStation != null)
                                    FilledButton.tonal(
                                      onPressed: _interact,
                                      child: Text(
                                        'Parla con ${run.restStationName(restStation)}',
                                      ),
                                    )
                                  else if (controllingBody &&
                                      _session.nearPortal(
                                        _session.localAccount,
                                      ))
                                    FilledButton.tonal(
                                      onPressed: _interact,
                                      child: const Text('Portale'),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (playing)
                  Positioned(
                    bottom: 12,
                    left: 12,
                    right: 12,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OculumLiteAlertSubtitle(presenter: _alerts),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (liteShowTouchControls(
                              limits.maxWidth,
                              cooperative: true,
                            ))
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FilterChip(
                                    label: const Text('Cammina'),
                                    selected: _touchWalk,
                                    onSelected: (selected) {
                                      setState(() => _touchWalk = selected);
                                      _setMove();
                                    },
                                  ),
                                  _movePad(),
                                ],
                              )
                            else
                              const SizedBox(),
                            Flexible(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                alignment: WrapAlignment.end,
                                children: [
                                  if (liteShowTouchControls(
                                    limits.maxWidth,
                                    cooperative: true,
                                  )) ...[
                                    FilledButton.tonal(
                                      onPressed: () => _useMouseSlot(0),
                                      child: Text(
                                        run.grimoireConfigured(mine)
                                            ? liteGrimoireActionName(
                                                run.grimoireSlots(mine)[0],
                                                mine?.hero ?? run.hero,
                                              )
                                            : 'Attacca',
                                      ),
                                    ),
                                    FilledButton.tonal(
                                      onPressed: () => _useMouseSlot(1),
                                      child: Text(
                                        run.grimoireConfigured(mine)
                                            ? liteGrimoireActionName(
                                                run.grimoireSlots(mine)[1],
                                                mine?.hero ?? run.hero,
                                              )
                                            : hero?.talentName ?? 'Talento',
                                      ),
                                    ),
                                    FilledButton.tonal(
                                      onPressed: _session.dash,
                                      child: const Text('Scatto'),
                                    ),
                                  ],
                                  if (hero == LiteHero.assassino)
                                    FilledButton.tonal(
                                      onPressed: _session.canAct
                                          ? _session.toggleAssassinBox
                                          : null,
                                      child: Text(
                                        (mine?.assassinBoxActive ??
                                                run.assassinBoxActive)
                                            ? 'C · Esci dal cespuglio'
                                            : 'C · Mimetizzati nel cespuglio',
                                      ),
                                    ),
                                  if (hero != null)
                                    FilledButton.tonal(
                                      onPressed:
                                          run.restHub ||
                                              openRecovery > 0 ||
                                              (mine?.oculum ?? run.oculum) <
                                                  LiteRun.granSummonCost
                                          ? null
                                          : _session.useOpen,
                                      child: Text(
                                        openRecovery > 0
                                            ? 'Spazio · Open · $openRecovery ${openRecovery == 1 ? 'stanza' : 'stanze'}'
                                            : 'Spazio · Open $openGrade · ${hero.openName}',
                                      ),
                                    ),
                                  if (hero == LiteHero.lusierTre)
                                    FilledButton.tonal(
                                      onPressed: _session.callSolarRetinue,
                                      child: Text(
                                        'B · Scorta · ${(mine?.supply ?? run.supply).lusierCards}/12 carte',
                                      ),
                                    ),
                                  if (hero == LiteHero.scostubandito)
                                    FilledButton.tonal(
                                      onPressed: _session.rifleSkill,
                                      child: const Text('Fucile schivata · G'),
                                    ),
                                  if (hero == LiteHero.reGoblin)
                                    FilledButton.tonal(
                                      onPressed: _session.rifleSkill,
                                      child: const Text('Richiamo reale · Q'),
                                    ),
                                  if (hero == LiteHero.slimeBlu)
                                    FilledButton.tonal(
                                      onPressed: _session.rifleSkill,
                                      child: const Text('Scia invisibile · Q'),
                                    ),
                                  if (hero == LiteHero.scostubandito)
                                    FilledButton.tonal(
                                      onPressed:
                                          (mine?.bombCooldown ??
                                                  run.bombCooldown) >
                                              0
                                          ? null
                                          : _session.bomb,
                                      child: const Text('Bomba · B'),
                                    ),
                                  OculumLiteBlockControl(
                                    resistance:
                                        mine?.blockResistance ??
                                        run.blockResistance,
                                    capacity:
                                        mine?.maxBlockResistance ??
                                        run.maxBlockResistance,
                                    active: mine?.blocking ?? run.blocking,
                                    briganteHits:
                                        (mine?.hero ?? run.hero) ==
                                            LiteHero.brigantePet
                                        ? run.briganteGuardHits(mine)
                                        : null,
                                    exposed:
                                        mine?.blockExposed ?? run.blockExposed,
                                    onHeld: _session.setBlocking,
                                  ),
                                  if (run.hasPowerWell && !run.powerWellClaimed)
                                    FilledButton.tonal(
                                      onPressed: () => _showWell(run),
                                      child: const Text('Offerte del pozzo'),
                                    ),
                                  if (_session.host &&
                                      run.powerOffers.isNotEmpty)
                                    FilledButton.tonal(
                                      onPressed: () => _choosePower(run),
                                      child: const Text(
                                        'Potenziamento squadra',
                                      ),
                                    ),
                                  if (run.hasActiveWeaponTechnique(mine) &&
                                      hero != LiteHero.scostubandito)
                                    Tooltip(
                                      message: '3 Oculum · recupero 4,2 s',
                                      child: FilledButton.tonal(
                                        onPressed:
                                            (mine?.weaponArtCooldown ??
                                                    run.weaponArtCooldown) >
                                                0
                                            ? null
                                            : _session.weaponTechnique,
                                        child: Text(
                                          'G · ${run.weaponArtLabel(mine)}',
                                        ),
                                      ),
                                    ),
                                  if ((_session.host || mine != null) &&
                                      (run.canClaimActRelic ||
                                          run.actRelics.isNotEmpty))
                                    FilledButton.tonal(
                                      onPressed: _openRelics,
                                      child: const Text('Reliquie'),
                                    ),
                                  if (run.posteaOrganizationInteraction(mine)
                                      case final action?)
                                    FilledButton.tonal(
                                      onPressed: () => _session
                                          .usePosteaOrganization(action),
                                      child: Text(action.label),
                                    ),
                                  if (restStation case final station?
                                      when run.restHub)
                                    FilledButton.tonal(
                                      onPressed: () =>
                                          _openBotteghe(station: station),
                                      child: const Text('Botteghe'),
                                    ),
                                  if (run.grimoireConfigured(mine))
                                    for (final slot in [2, 3, 4, 5])
                                      if (run.grimoireSlots(mine)[slot]
                                          case final action?)
                                        FilledButton.tonal(
                                          onPressed: () =>
                                              _session.useGrimoireSlot(slot),
                                          child: Text(
                                            liteGrimoireBindings[slot] +
                                                ' · ' +
                                                liteGrimoireActionName(
                                                  action,
                                                  mine?.hero ?? run.hero,
                                                ),
                                          ),
                                        ),
                                  if (run.campaignQuickSlots &&
                                      run.canSwitchCombatWeapon(mine))
                                    FilledButton.tonal(
                                      onPressed: _session.cycleCombatWeapon,
                                      child: const Text('4 · Cambia arma'),
                                    ),
                                  if (!run.grimoireConfigured(mine))
                                    for (final entry
                                        in liteLegacyScrollBindings(
                                          run,
                                          mine,
                                        ).entries)
                                      FilledButton.tonal(
                                        onPressed: () => _session
                                            .castCombatScroll(entry.key),
                                        child: Text(entry.value.label),
                                      ),
                                  if (run.activeArt(mine) case final art?
                                      when !run.restHub)
                                    FilledButton.tonal(
                                      onPressed: _session.castLearnedArt,
                                      child: Text('E · ${art.label}'),
                                    ),
                                  if (run.extraArt(mine) case final art?
                                      when !run.restHub)
                                    FilledButton.tonal(
                                      onPressed: () =>
                                          _session.castLearnedArt(extra: true),
                                      child: Text('Z · ${art.label}'),
                                    ),
                                  if (!run.usesSuspendedFloor &&
                                      !run.restHub &&
                                      run.nearDashPad(mine))
                                    FilledButton.tonal(
                                      onPressed: _session.dash,
                                      child: const Text(
                                        'Shift · Aggancia la pedana',
                                      ),
                                    ),
                                  if (run.fieldEvent case final event?
                                      when !run.finished &&
                                          event.phase ==
                                              LiteFieldEventPhase.active)
                                    Text(
                                      event.command,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xfff6ce77),
                                      ),
                                    ),
                                  if (!run.finished &&
                                      _redGrip == 0 &&
                                      !coffinNearby &&
                                      (_session.canRescue ||
                                          rescueStatus != null))
                                    _rescueControl(rescueStatus)
                                  else if (!run.finished)
                                    FilledButton(
                                      onPressed: _interact,
                                      child: Text(
                                        _redGrip > 0
                                            ? run.inBanditEscape
                                                  ? 'Corde · Premi R · $_redGrip'
                                                  : 'Presa di Baghest · Premi R · $_redGrip'
                                            : _session.canChallengeBaghest
                                            ? 'Sfida Baghest · R'
                                            : _session.canEnterSolarDungeon
                                            ? 'Scendi le scale d’oro · R'
                                            : _session.canEnterSolarBoss
                                            ? 'Sfida il Guardiano Solare · R'
                                            : coffinNearby
                                            ? 'Apri la bara · R'
                                            : run.canRecruitWildPet(mine)
                                            ? 'Avvicina ${run.wildPetEncounter!.species.label} · R'
                                            : run.canOpenFloorChest(mine)
                                            ? 'Apri il baule · R'
                                            : run.canUseFieldEvent(mine)
                                            ? run.fieldEvent!.command
                                            : run.nearLooseRock(mine)
                                            ? 'Raccogli l’oggetto · R'
                                            : run.canSpeakToVampire(mine)
                                            ? 'Parla col Vampiro · R'
                                            : run.canSpeakToReysercth(mine)
                                            ? '$liteResertchWorkshopLabel · R'
                                            : run.canSpeakToBountyHunter(mine)
                                            ? 'Cacciatore di taglie · R'
                                            : run.canSpeakToRarePetVendor(mine)
                                            ? 'Parla con la Brigante dei pet · R'
                                            : run.canSpeakToPetTrader(mine)
                                            ? 'Parla col Bandito dei pet · R'
                                            : restStation != null
                                            ? (restStation ==
                                                          LiteRestStation
                                                              .forge &&
                                                      run.partyHasSmith
                                                  ? 'Usa la forgia · R'
                                                  : 'Parla con ${run.restStationName(restStation)} · R')
                                            : _session.canStartBossRush
                                            ? 'Entra nella Boss Rush · R'
                                            : run.canUseAnnexArenaGate(mine)
                                            ? 'Entra nell’arena · R'
                                            : _session.canRest
                                            ? 'Ristoro · R'
                                            : _session.nearPortal(
                                                _session.localAccount,
                                              )
                                            ? (run.inDesertEye
                                                  ? 'Varco di ritorno · R'
                                                  : run.awaitsRestHub
                                                  ? 'Sala di ristoro · R'
                                                  : _session.host &&
                                                        run.canChooseActTwo
                                                  ? 'Entra nell’Atto II · R'
                                                  : run.inSecretAct
                                                  ? 'Conferma il varco segreto · R'
                                                  : 'Conferma portale')
                                            : 'Ricarica · R',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
