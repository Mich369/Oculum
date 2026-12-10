import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'oculum_lite_run.dart';
import 'oculum_lite_tct_online.dart';

typedef LiteCoopSend = Future<bool> Function(Map<String, dynamic> packet);

/// An empty room has no checkpoint. A present checkpoint must decode before
/// the Master can accept the lease and start saving.
bool restoreLiteMasterCheckpoint(
  Object? snapshot,
  bool Function(Map<dynamic, dynamic> saved) restore,
) {
  if (snapshot == null) return true;
  if (snapshot is! Map ||
      snapshot['world'] is! Map ||
      snapshot['lobby'] is! Map) {
    return false;
  }
  try {
    return restore(snapshot);
  } on FormatException {
    return false;
  } on TypeError {
    return false;
  }
}

class _LiteNewRunVote {
  _LiteNewRunVote(this.id, LiteRun world, this.deadline)
    : stage = world.stage,
      arena = world.inputArena;

  final String id;
  final int stage;
  final String arena;
  final double deadline;
  final votes = <String, bool>{};
  bool? decision;
  bool tied = false;
  double? decidedAt;
  bool checkpointSaved = false;

  bool matches(LiteRun world) =>
      !world.finished && stage == world.stage && arena == world.inputArena;

  int get yes => votes.values.where((vote) => vote).length;
  int get no => votes.length - yes;

  Map<String, Object> frame(double now) => {
    'id': id,
    if (decision == null) 'remaining': (deadline - now).clamp(0.0, 18.0),
    'stage': stage,
    'arena': arena,
    'votes': Map<String, bool>.of(votes),
    if (decision case final result?) 'decision': result,
    if (tied) 'tied': true,
    if (checkpointSaved) 'checkpointSaved': true,
  };

  static _LiteNewRunVote? read(Object? data, LiteRun world, double now) {
    if (data is! Map) return null;
    final id = data['id'];
    final decision = data['decision'];
    if (id is! String ||
        id.isEmpty ||
        id.length > 64 ||
        (decision != null && decision is! bool)) {
      return null;
    }
    if (data['stage'] != world.stage ||
        data['arena'] != world.inputArena ||
        (decision != true && world.finished)) {
      return null;
    }
    final remaining = data['remaining'];
    final deadline =
        now +
        (remaining is num && remaining.isFinite
            ? remaining.clamp(0.0, 18.0)
            : 0);
    final vote = _LiteNewRunVote(id, world, deadline)
      ..decision = decision as bool?
      ..tied = decision != null && data['tied'] == true
      ..checkpointSaved = decision == true && data['checkpointSaved'] == true;
    if (data['votes'] case final Map votes) {
      for (final entry in votes.entries.take(world.playerCount)) {
        if (entry.key case final String account when entry.value is bool) {
          vote.votes[account] = entry.value as bool;
        }
      }
    }
    return vote;
  }
}

class OculumLiteCoop extends ChangeNotifier {
  OculumLiteCoop({
    required this.runId,
    required this.localAccount,
    required this.send,
    this.authority,
    int epoch = 0,
    this.localSessionId,
    this.tctRoster,
  }) : run = authority,
       _epoch = epoch,
       _authorityArena =
           LiteTctOnlineRoster.scope(authority) ?? authority?.inputArena;

  final String runId;
  final String localAccount;
  final LiteRun? authority;
  final LiteCoopSend send;
  final String? localSessionId;
  final LiteTctOnlineRoster? tctRoster;
  bool get onlineTct => tctRoster != null;
  String? get tctLocalSlot => tctRoster?.slotsByAccount[localAccount];
  int _tctOrder = 0;

  bool get canShopTct {
    final slot = tctLocalSlot;
    return slot != null &&
        _transportReady &&
        !pausedByHost &&
        run?.tctMatch?.isProtected(slot) == true;
  }

  void buyTct(String shop, String item) {
    final world = run;
    final slot = tctLocalSlot;
    final session = localSessionId;
    if (!canShopTct || world == null || slot == null || session == null) {
      return;
    }
    if (world.tctOfferPrice(slot, shop, item) == null) return;
    final nonce = ++_tctOrder;
    final round = world.tctMatch!.results.length;
    if (host) {
      world.buyTctOffer(
        slot,
        shop,
        item,
        '$session-$round-$nonce',
        DateTime.now().toUtc(),
      );
      notifyListeners();
      return;
    }
    unawaited(
      _transmit({
        'kind': 'playInput',
        'stage': world.stage,
        'tctRound': round,
        'tctPurchase': [shop, item, nonce],
      }),
    );
  }

  void useTctPotion() => _orderRest('tctPotion', '');
  int _epoch;
  int _sendGeneration = 0;
  bool _transportReady = true;
  bool _usesInputAcks = false;
  bool _supportsQuickGhostPossession = false;
  bool _waiting = false;
  final _inputPosts = <int>{};
  Map<String, dynamic>? _pendingInput;
  int get epoch => _epoch;
  LiteRun? run;
  Timer? _timer;
  final _clock = Stopwatch();
  final _lastInput = <String, int>{};
  final _lastControl = <String, int>{};
  final _lastRestAction = <String, int>{};
  final _satSession = <String, String>{};
  final _watching = <(String, String), ({double seen, bool shortOrigins})>{};
  final _lastControlAt = <String, double>{};
  String? _authorityArena;
  int _authorityArenaRevision = 0;
  int? _remoteArenaRevision;
  final _confirmed = <String>{};
  final _retryVotes = <String, bool>{};
  bool? _retryDecision;
  double? _retryDeadline;
  double? _retryDecidedAt;
  bool _retryTied = false;
  bool? get retryDecision => _retryDecision;
  bool get retryTied => _retryTied;
  bool? get localRetryChoice => _retryVotes[localAccount];
  int get retryYes => _retryVotes.values.where((yes) => yes).length;
  int get retryNo => _retryVotes.length - retryYes;
  _LiteNewRunVote? _newRunVote;
  String? _newRunArena;
  int _newRunArenaRevision = 0;
  bool _acceptedLobbyPacket = false;

  bool get newRunVoteActive =>
      _newRunVote != null &&
      _newRunVote!.decision == null &&
      run != null &&
      _newRunVote!.matches(run!);
  bool? get newRunDecision => _newRunVote?.decision;
  bool get newRunVoteTied => _newRunVote?.tied ?? false;
  int get newRunYes => _newRunVote?.yes ?? 0;
  int get newRunNo => _newRunVote?.no ?? 0;
  int get newRunVoters => run?.playerCount ?? 0;
  int get newRunSecondsRemaining => newRunVoteActive
      ? max(0, _newRunVote!.deadline - _clock.elapsedMilliseconds / 1000).ceil()
      : 0;
  bool? get localNewRunChoice => _newRunVote?.votes[localAccount];

  bool get canRequestNewRun =>
      !onlineTct &&
      canAct &&
      run != null &&
      run!.playerCount > 1 &&
      !run!.finished &&
      !newRunVoteActive &&
      newRunDecision != true;
  bool get awaitingNewRunCheckpoint =>
      host && newRunDecision == true && _newRunVote?.checkpointSaved == false;

  bool get retryLobbyReady {
    if (_acceptedLobbyPacket) return true;
    final live = _newRunVote;
    if (live?.decision == true) {
      return live!.checkpointSaved && _lobbyReturnDelayElapsed(live.decidedAt);
    }
    return _retryDecision == true && _lobbyReturnDelayElapsed(_retryDecidedAt);
  }

  bool _lobbyReturnDelayElapsed(double? decidedAt) =>
      !host || _clock.elapsedMilliseconds / 1000 >= (decidedAt ?? 0) + .92;

  void requestNewRun() {
    final world = run;
    if (!canRequestNewRun || world == null) return;
    if (host) {
      _proposeNewRun(world, localAccount);
    } else {
      unawaited(
        _transmit({
          'kind': 'playVote',
          'stage': world.stage,
          'arena': world.inputArena,
          'newRunPropose': true,
          'newRunArenaRevision': _newRunArenaRevision,
          if (_newRunVote case final vote?) 'newRunPrior': vote.id,
        }),
      );
    }
  }

  void voteNewRun(bool agree) {
    final world = run;
    final vote = _newRunVote;
    if (!canAct ||
        world == null ||
        vote == null ||
        !newRunVoteActive ||
        localNewRunChoice != null) {
      return;
    }
    if (host) {
      _recordNewRunVote(world, localAccount, vote.id, agree);
    } else {
      unawaited(
        _transmit({
          'kind': 'playVote',
          'stage': world.stage,
          'arena': world.inputArena,
          'newRunBallot': vote.id,
          'newRunChoice': agree,
          'newRunArenaRevision': _newRunArenaRevision,
        }),
      );
    }
  }

  void _proposeNewRun(LiteRun world, String account) {
    _syncNewRunArena(world);
    if (!canRequestNewRun) return;
    final now = _clock.elapsedMilliseconds / 1000;
    final rng = Random.secure();
    final id = '${rng.nextInt(1 << 30)}-${rng.nextInt(1 << 30)}';
    _newRunVote = _LiteNewRunVote(id, world, now + 18);
    _recordNewRunVote(world, account, id, true);
  }

  void _recordNewRunVote(LiteRun world, String account, String id, bool agree) {
    final vote = _newRunVote;
    if (vote == null ||
        vote.id != id ||
        vote.decision != null ||
        !vote.matches(world) ||
        vote.votes.containsKey(account) ||
        (account != localAccount && world.coopFighter(account) == null)) {
      return;
    }
    final now = _clock.elapsedMilliseconds / 1000;
    if (now < vote.deadline) vote.votes[account] = agree;
    _finishNewRunVote(world, now);
    _timeOfSend = -1;
    notifyListeners();
  }

  void _syncNewRunArena(LiteRun world) {
    final arena = world.inputArena;
    if (_newRunArena == arena) return;
    if (_newRunArena != null) _newRunArenaRevision++;
    _newRunArena = arena;
  }

  void _finishNewRunVote(LiteRun world, double now) {
    _syncNewRunArena(world);
    final vote = _newRunVote;
    if (vote == null || vote.decision == true) return;
    if (!vote.matches(world)) {
      _newRunVote = null;
      _timeOfSend = -1;
      return;
    }
    if (vote.decision != null ||
        (vote.votes.length < world.playerCount && now < vote.deadline)) {
      return;
    }
    vote.tied = vote.yes == vote.no;
    vote.decision = vote.tied ? Random.secure().nextBool() : vote.yes > vote.no;
    vote.decidedAt = now;
    if (vote.decision == true) _resetInputs();
    _timeOfSend = -1;
  }

  void confirmNewRunCheckpoint() {
    if (!awaitingNewRunCheckpoint) return;
    final vote = _newRunVote!;
    vote
      ..checkpointSaved = true
      ..decidedAt = _clock.elapsedMilliseconds / 1000;
    _timeOfSend = -1;
    notifyListeners();
  }

  void voteRetry(bool agree) {
    final world = run;
    if (!canAct || world == null || !world.finished || _retryDecision != null)
      return;
    if (host) {
      _recordRetryVote(world, localAccount, agree);
    } else {
      unawaited(
        _transmit({
          'kind': 'playVote',
          'stage': world.stage,
          'arena': world.inputArena,
          'retry': agree,
        }),
      );
    }
  }

  void _recordRetryVote(LiteRun world, String account, bool agree) {
    if (!world.finished ||
        _retryDecision != null ||
        _retryVotes.containsKey(account) ||
        (account != localAccount && world.coopFighter(account) == null))
      return;
    final now = _clock.elapsedMilliseconds / 1000;
    _retryDeadline ??= now + 18;
    _retryVotes[account] = agree;
    _finishRetryVote(world, now);
    _timeOfSend = -1;
    notifyListeners();
  }

  void _finishRetryVote(LiteRun world, double now) {
    final deadline = _retryDeadline;
    if (deadline == null ||
        _retryDecision != null ||
        (_retryVotes.length < world.playerCount && now < deadline))
      return;
    _retryTied = retryYes == retryNo;
    _retryDecision = _retryTied
        ? Random.secure().nextBool()
        : retryYes > retryNo;
    _retryDecidedAt = now;
    _timeOfSend = -1;
  }

  /// The authenticated Master has returned this attempt to the lobby.
  void acceptRetryLobby() {
    if (host) return;
    _acceptedLobbyPacket = true;
    notifyListeners();
  }

  bool _posting = false;
  bool _closed = false;
  int _counter = 0;
  int _remoteFrame = 0;
  double _timeOfStep = 0;
  double _timeOfSend = -1;
  double _timeOfFrame = -1;
  bool _fire = false;
  bool _attackHeld = false;
  bool _lastAttackHeld = false;
  bool _dodge = false;
  bool _dash = false;
  bool _assassinBox = false;
  bool _reload = false;
  bool _open = false;
  bool _rifleSkill = false;
  bool _weaponArt = false;
  bool _bomb = false;
  bool _blocking = false;
  bool _blockSent = false;
  bool _rescuing = false;
  bool _rescueSent = false;
  bool _rest = false;
  int _ghostPossessionTaps = 0;
  int _quickGhostAttempt = 0;
  ({int target, int attempt, int taps, double lastTap})? _quickGhostSequence;
  bool _quickGhostChanged = false;
  int _restCounter = 0;
  Map<String, Object>? _restAction;
  Point<double> _lastMoveSent = const Point(0, 0);
  bool _lastSlowSent = false;
  bool _slowed = false;
  Point<double> _move = const Point(0, 0);
  bool get slowed => _slowed;
  set slowed(bool value) => setMovement(_move, walk: value);
  Point<double> get move => _move;
  set move(Point<double> value) => setMovement(value, walk: _slowed);
  Point<double>? aim;
  LiteBiome? destination;
  int _remoteReadyCount = 0;
  int get readyCount => host ? _confirmed.length : _remoteReadyCount;
  bool get host => authority != null;
  bool get transportReady => _transportReady;
  bool get awaitingHostFrame => !host && _timeOfFrame < 0;
  bool get pausedByHost =>
      !_transportReady ||
      (!host &&
          _clock.isRunning &&
          (_timeOfFrame < 0 ||
              _clock.elapsedMilliseconds / 1000 > _timeOfFrame + 3));
  bool get active => _timer != null;
  double get openSceneLead => host || _timeOfFrame < 0 || pausedByHost
      ? 0
      : (_clock.elapsedMilliseconds / 1000 - _timeOfFrame).clamp(0.0, .20);
  double get animationLead =>
      openSceneLead.clamp(0.0, .16) *
      (run?.arenaSpeed ?? 1) *
      (run?.openTimeScale ?? 1);
  bool get canAct =>
      _transportReady &&
      newRunDecision != true &&
      (host || (!pausedByHost && localFighter != null)) &&
      (!onlineTct || _tctCanFight(run, localAccount));

  LiteCoopFighter? _fighter(LiteRun? world, String account) {
    final slot = onlineTct ? tctRoster!.slotsByAccount[account] : account;
    return slot == null ? null : world?.coopFighter(slot);
  }

  bool _tctCanFight(LiteRun? world, String account) {
    final match = world?.tctMatch;
    final fight = match?.currentFight;
    final slot = tctRoster?.slotsByAccount[account];
    return match != null &&
        fight != null &&
        slot != null &&
        match.canFight(fight, slot);
  }

  String? _inputScope(LiteRun? world) =>
      onlineTct ? LiteTctOnlineRoster.scope(world) : world?.inputArena;

  void setTransportReady(bool ready) {
    if (_closed || ready == _transportReady) return;
    _transportReady = ready;
    _resetInputs();
    if (!ready && host) {
      authority!.suspendCoopControls();
      _confirmed.clear();
    }
    if (!ready && !host) _timeOfFrame = -1;
    if (active && !host && ready) unawaited(_announce());
    notifyListeners();
  }

  void adoptAuthority(int epoch) {
    if (_closed || host || epoch <= _epoch) return;
    _epoch = epoch;
    _newRunVote = null;
    _newRunArena = null;
    _newRunArenaRevision = 0;
    _acceptedLobbyPacket = false;
    _remoteFrame = 0;
    _remoteArenaRevision = null;
    _timeOfFrame = -1;
    _resetInputs();
    if (active) unawaited(_announce());
    notifyListeners();
  }

  void _resetInputs() {
    _sendGeneration++;
    _posting = false;
    _inputPosts.clear();
    _pendingInput = null;
    _timeOfSend = -1;
    _move = const Point(0, 0);
    aim = null;
    _slowed = false;
    _lastMoveSent = const Point(0, 0);
    _lastSlowSent = false;
    _fire = _dodge = _dash = _reload = _open = _rifleSkill = _weaponArt =
        _bomb = _rest = _assassinBox = false;
    _blockSent = _rescueSent = _rescuing = false;
    _restAction = null;
    _ghostPossessionTaps = 0;
    _quickGhostSequence = null;
    _quickGhostChanged = false;
    _blocking = _attackHeld = false;
    authority?.setBlocking(false);
    authority?.endRescue();
    authority?.setAttackHeld(false);
    _lastAttackHeld = false;
  }

  void releaseHeldControls({required bool walk}) {
    if (_closed) return;
    final changed =
        _move != const Point<double>(0, 0) ||
        _slowed != walk ||
        _blocking ||
        _rescuing ||
        _attackHeld;
    _move = const Point(0, 0);
    _slowed = walk;
    _blocking = _rescuing = _attackHeld = false;
    if (authority case final world?) {
      world.setBlocking(false);
      world.endRescue();
      world.setAttackHeld(false);
    } else if (changed) {
      // The urgent slot carries the release of every held control together.
      _sendRelease();
    }
  }

  void setMovement(
    Point<double> direction, {
    required bool walk,
    bool resend = false,
  }) {
    if (_closed || (!resend && direction == _move && walk == _slowed)) {
      return;
    }
    final wasMoving = _move.magnitude > .01;
    final moving = direction.magnitude > .01;
    // Send a reversal or right-angle turn before a quick release can erase it.
    final sharpTurn = moving && wasMoving &&
        direction.x * _move.x + direction.y * _move.y <= 0;
    final immediate = moving != wasMoving || walk != _slowed || sharpTurn;
    _move = direction;
    _slowed = walk;
    // A held control can already match locally at rejoin. Send it to the
    // authority even when repeating the value does not change local state.
    if ((immediate || resend) && active && !host && canAct) {
      _sendGuestInput(_clock.elapsedMilliseconds / 1000, immediate: true);
    }
  }

  void _syncAuthorityArena(LiteRun world) {
    final arena = _inputScope(world);
    if (_authorityArena == arena) return;
    _authorityArena = arena;
    _authorityArenaRevision++;
    _resetInputs();
    if (onlineTct) world.suspendCoopControls();
    destination = null;
    _confirmed.clear();
  }

  LiteCoopFighter? get localFighter => _fighter(run, localAccount);
  bool get canRescue =>
      !onlineTct && canAct && (run?.canRescueNearby(localFighter) ?? false);
  bool get canRest =>
      !onlineTct && canAct && (run?.canUseRest(localFighter) ?? false);
  LiteRescueStatus? get rescueStatus =>
      host ? run?.rescueStatus : localFighter?.rescueStatus;

  void start() {
    if (_closed || _timer != null) return;
    _clock.start();
    _timeOfStep = _clock.elapsedMilliseconds / 1000;
    _timer = Timer.periodic(const Duration(milliseconds: 20), (_) => _tick());
    if (!host) unawaited(_announce());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _resetInputs();
    _clock.stop();
  }

  void fire() {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      world.attack(aim ?? world.position + const Point<double>(1, 0));
    } else if (canAct) {
      _fire = true;
    }
  }

  void holdFire(bool held) {
    final wasHeld = _attackHeld;
    _attackHeld = held && canAct;
    authority?.setAttackHeld(_attackHeld);
    if (wasHeld && !_attackHeld) _sendRelease();
  }

  void talent() {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      world.special(aim ?? world.position + const Point<double>(1, 0));
    } else if (canAct) {
      _dodge = true;
    }
  }

  void useOpen() {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      world.useOpen(aim ?? world.position + const Point<double>(1, 0));
    } else if (canAct) {
      _open = true;
    }
  }

  void bomb() {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      world.throwBanditBomb(aim ?? world.position + world.aim * 5);
    } else if (canAct) {
      _bomb = true;
    }
  }

  void weaponTechnique() {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      world.useWeaponArt(aim ?? world.position + world.aim);
      notifyListeners();
    } else if (canAct) {
      _weaponArt = true;
    }
  }

  void rifleSkill() {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      if (world.hero == LiteHero.reGoblin) {
        world.royalCall();
      } else if (world.hero == LiteHero.slimeBlu) {
        world.slimeDash(aim ?? world.position + world.aim);
      } else {
        world.banditRifleSkill();
      }
    } else if (canAct) {
      _rifleSkill = true;
    }
  }

  void setBlocking(bool held) {
    final wasHeld = _blocking;
    _blocking = held && canAct;
    authority?.setBlocking(_blocking);
    if (wasHeld && !_blocking) _sendRelease();
  }

  void _sendRelease() {
    if (active && !host && canAct) {
      _sendGuestInput(_clock.elapsedMilliseconds / 1000, immediate: true);
    }
  }

  void setRescuing(bool held) {
    final wasRescuing = _rescuing;
    _rescuing = held && canRescue && !pausedByHost;
    final world = authority;
    if (world != null) {
      if (_rescuing) {
        world.beginRescue();
      } else {
        world.endRescue();
      }
    } else if (_rescuing != wasRescuing && active && canAct) {
      _sendGuestInput(_clock.elapsedMilliseconds / 1000, immediate: true);
    }
  }

  void rest({bool possessionOnly = false}) {
    final current = run;
    if (pausedByHost || !canAct || current == null) return;
    final fighter = localFighter;
    if (!onlineTct && current.isGhost(fighter) &&
        (possessionOnly || !current.canUseGhostBodyRest(fighter))) {
      if (!current.canTapGhostPossession(fighter)) return;
      if (host) {
        if (current.tapGhostPossession()) notifyListeners();
      } else {
        final now = _clock.elapsedMilliseconds / 1000;
        final target = _supportsQuickGhostPossession && fighter != null
            ? current.quickGhostPossessionTarget(fighter)
            : null;
        if (target != null) {
          final draft = _quickGhostSequence;
          final sequence = draft != null && draft.target == target &&
              now - draft.lastTap <= LiteGhostPossession.rapidTapGap
              ? draft : null;
          final taps = (sequence?.taps ?? 0) + 1;
          if (taps <= LiteGhostPossession.requiredTapCount) {
            _quickGhostSequence = (
              target: target,
              attempt: sequence?.attempt ?? ++_quickGhostAttempt,
              taps: taps,
              lastTap: now,
            );
            _quickGhostChanged = true;
          }
        } else {
          _quickGhostSequence = null;
          _quickGhostChanged = false;
          // Timed presses keep their own action IDs and original aim.
          _ghostPossessionTaps = min(_ghostPossessionTaps + 1, 6);
          _sendGuestInput(now, immediate: true);
        }
      }
      return;
    }
    if (!canRest &&
        !current.canOpenVampireCoffin(localFighter) &&
        !current.canRecruitWildPet(localFighter) &&
        !current.canOpenFloorChest(localFighter) &&
        !current.canUseFieldEvent(localFighter) &&
        !current.nearLooseRock(localFighter)) {
      return;
    }
    final world = authority;
    if (world != null) {
      world.useRest();
    } else {
      _rest = true;
    }
  }

  void reload() {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      world.beginReload();
    } else if (canAct) {
      _reload = true;
    }
  }

  void dash() {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      world.dash(aim ?? world.position + const Point<double>(1, 0));
    } else if (canAct) {
      _dash = true;
    }
  }

  void toggleAssassinBox() {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      world.toggleAssassinBox();
    } else if (localFighter?.hero == LiteHero.assassino) {
      _assassinBox = !_assassinBox;
    }
  }

  bool nearPortal(String account) {
    final world = run;
    if (onlineTct || world == null || !world.coopPortalOpen) return false;
    if (host &&
        account == localAccount &&
        (world.awaitsRestHub ||
            world.nextActTwoRoom ||
            !world.canActAsFighter())) {
      return world.canHostUsePortal;
    }
    final fighter = world.coopFighter(account);
    // A missing local lobby fighter is still a spectator, not the Master.
    if (fighter == null) {
      if (!(host && account == localAccount)) return false;
    } else if (!world.canActAsFighter(fighter) || host && !fighter.connected) {
      // The guest's last frame can predate its own input heartbeat. Only the
      // authority decides whether that fighter is currently connected.
      return false;
    }
    final at = fighter?.position ?? world.position;
    return world.portalPosition.distanceTo(at) < 2.2;
  }

  void enterSecondAct(LiteRealm realm) {
    if (onlineTct) return;
    if (authority?.enterSecondAct(realm) != true) return;
    destination = null;
    _confirmed.clear();
    notifyListeners();
  }

  bool get canContinueCampaign =>
      !onlineTct && canAct && (host ||
          localFighter != null && run?.canActAsFighter(localFighter) == true);

  void enterSecretAct() => _requestCampaignAct('secret');

  void enterThirdAct() => _requestCampaignAct('third');

  void _requestCampaignAct(String act) {
    final world = run;
    if (!canContinueCampaign || world == null) return;
    if (host) {
      _enterCampaignAct(world, act);
      return;
    }
    unawaited(_transmit({
      'kind': 'playVote',
      'stage': world.stage,
      'arena': world.inputArena,
      'campaignAct': act,
    }));
  }

  void _enterCampaignAct(LiteRun world, String act) {
    final entered = switch (act) {
      'third' => world.enterThirdAct(),
      'secret' => world.enterSecretAct(),
      _ => false,
    };
    if (!entered) return;
    _syncAuthorityArena(world);
    _timeOfSend = -1;
    notifyListeners();
  }

  bool advanceActTwo() {
    final world = authority;
    if (world == null ||
        !world.nextActTwoRoom ||
        !world.canActAsFighter() ||
        !canAct ||
        !nearPortal(localAccount)) {
      return false;
    }
    confirmPortal(world.biome);
    return true;
  }

  bool get canStartBossRush =>
      !onlineTct && canAct && run?.canEnterBossRushFor(localFighter) == true;

  bool startBossRush() {
    final world = run;
    if (world == null || !canStartBossRush) return false;
    if (host) return _startBossRush(world);
    if (_restAction != null) return false;
    _orderRest('startBossRush', world.inputArena);
    return true;
  }

  bool _startBossRush(LiteRun world, [LiteCoopFighter? fighter]) {
    if (!world.enterBossRush(fighter)) return false;
    destination = null;
    _confirmed.clear();
    _timeOfSend = -1;
    notifyListeners();
    return true;
  }

  bool get canEnterSolarDungeon =>
      !onlineTct && canAct && run?.canEnterSolarDungeonFor(localFighter) == true;

  bool get canEnterSolarBoss =>
      !onlineTct && canAct && run?.canEnterSolarBossFor(localFighter) == true;

  bool solarInteraction() {
    final world = run;
    if (world == null || (!canEnterSolarDungeon && !canEnterSolarBoss)) {
      return false;
    }
    if (host) return _startSolarInteraction(world);
    if (_restAction != null) return false;
    _orderRest('solarInteraction', world.inputArena);
    return true;
  }

  bool _startSolarInteraction(LiteRun world, [LiteCoopFighter? fighter]) {
    if (!world.enterSolarDungeon(fighter) && !world.enterSolarBoss(fighter)) {
      return false;
    }
    destination = null;
    _confirmed.clear();
    _timeOfSend = -1;
    notifyListeners();
    return true;
  }

  void enterRestHub() {
    final world = authority;
    if (world == null || !world.awaitsRestHub || !world.canActAsFighter()) return;
    confirmPortal(world.biome);
  }

  void proposeTrade(int recipient, LiteTradeItem item, [LiteTradeItem? ask]) =>
      _orderRest('allyOffer', '$recipient/${item.key}/${ask?.key ?? ''}');

  void respondTrade(int id, {required bool accept}) =>
      _orderRest(accept ? 'allyAccept' : 'allyDecline', '$id');

  void tradePet(int give, LiteCompanion take) =>
      _orderRest('tradePet', give.toString() + ':' + take.name);
  void buyRarePet() => _orderRest('buyRarePet', '');
  void hireBounty(LiteBountyContract contract) =>
      _orderRest('bounty', contract.name);
  void buyRestItem(LiteRestItem item) {
    if (item == LiteRestItem.tempra) {
      final world = run;
      if (world == null) return;
      final fighter = host ? null : localFighter;
      if (!host && fighter == null) return;
      if (world.weaponTemperOffer(fighter) case final offer?) {
        buyWeaponTemper(offer);
      }
      return;
    }
    if (item == LiteRestItem.token) {
      final world = run;
      final fighter = host ? null : localFighter;
      if (world == null || !host && fighter == null) return;
      _orderRest(
        'buy',
        item.name,
        quotedPrice: world.restPrice(item, fighter: fighter),
      );
      return;
    }
    _orderRest('buy', item.name);
  }
  void buyWeaponTemper(LiteTemperOffer offer) =>
      _orderRest('weaponTemper', offer.stamp);
  void buyInventoryExpansion(LiteInventoryExpansionOffer offer) =>
      _orderRest('inventoryExpansion', '${offer.rank}/${offer.arena}');
  void callSolarRetinue() => _orderRest('lusierRetinue', '');
  void acceptReysercthMod(LiteReysercthMod upgrade) =>
      _orderRest('reysercth', upgrade.name);
  void acceptVampirePact(LiteVampirePact pact) =>
      _orderRest('vampire', pact.name);
  void buySignature(LiteWeapon item) => _orderRest('signature', item.name);
  void equipWeapon(LiteWeapon item) => _orderRest('equipWeapon', item.name);
  int? get _localFusionRevision =>
      authority?.supply.fusionRevision ?? localFighter?.supply.fusionRevision;

  void fuseWeapons(LiteWeapon primary, LiteWeapon secondary) => _orderRest(
    'fuse',
    '${primary.name}:${secondary.name}',
    fusionRevision: _localFusionRevision,
  );

  void splitWeapons() =>
      _orderRest('split', '', fusionRevision: _localFusionRevision);
  void rememberRestItem(LiteRestItem item) => _orderRest('remember', item.name);
  void exchangeLunarPiece() => _orderRest('exchange', '');
  void usePosteaOrganization(LitePosteaOrganizationAction action) =>
      _orderRest('posteaOrganization', action.name);
  void buyEyeRelicUpgrade(LiteEyeRelicUpgrade upgrade) =>
      _orderRest('eyeRelic', upgrade.name);

  bool get canEditActRelics =>
      !onlineTct && canAct && run?.canEditActRelicsFor(localFighter) == true;

  void takeActRelic(LiteActRelic relic, String arena) {
    if (!canEditActRelics || run?.canClaimActRelic != true) return;
    _orderRest('takeActRelic', '$arena/${relic.name}');
  }

  void moveActRelic(int index, int direction, LiteActRelicLayout expected) {
    if (!canEditActRelics) return;
    _orderRest('moveActRelic',
        '${expected.arena}/${expected.revision}/${expected.items}/$index/$direction');
  }

  bool get canChallengeBaghest =>
      !onlineTct && canAct && run?.canChallengeBaghestFor(localFighter) == true;

  bool challengeBaghest() {
    final world = run;
    if (world == null || !canChallengeBaghest) return false;
    if (host) return _startBaghest(world);
    if (_restAction != null) return false;
    _orderRest('challengeBaghest', world.inputArena);
    return true;
  }

  bool _startBaghest(LiteRun world, [LiteCoopFighter? fighter]) {
    if (!world.challengeBaghest(fighter)) return false;
    destination = null;
    _confirmed.clear();
    _timeOfSend = -1;
    notifyListeners();
    return true;
  }

  void struggleRedGrip() => _orderRest('struggle', '');
  void castLearnedArt({bool extra = false}) =>
      _orderRest(extra ? 'extraArt' : 'art', '');
  void equipRestArt(LiteRestItem item) => _orderRest('equipArt', item.name);
  void cycleCombatWeapon([int direction = 1]) {
    if (onlineTct || !canAct || run?.campaignQuickSlots != true) return;
    _orderRest('cycleWeapon', direction < 0 ? '-1' : '1');
  }

  void castCombatScroll(int slot) {
    if (host) {
      castHostScroll(slot);
    } else if (localFighter case final fighter?) {
      if (run?.combatScrollAt(slot, fighter) case final item?) {
        useRestScroll(item);
      }
    }
  }

  void castHostScroll(int slot) {
    final world = authority;
    if (!canAct ||
        world == null ||
        world.restHub ||
        world.hostDown ||
        world.gripRemaining() > 0 ||
        world.banditRopes() > 0) {
      return;
    }
    world.castScroll(slot, aim ?? world.position + world.aim);
  }

  void spendAttributePoint(LiteAttribute attribute) =>
      _orderRest('attribute', attribute.name);

  bool assignQuickWeapon(int slot, LiteWeapon? item) {
    if (onlineTct || !canAct || (!host && _restAction != null)) return false;
    if (authority case final world?) {
      final changed = world.assignQuickWeapon(slot, item);
      if (changed) notifyListeners();
      return changed;
    }
    _orderRest('quickWeapon', '$slot/${item?.name ?? '-'}');
    return true;
  }

  bool assignQuickScroll(LiteScroll? item) {
    if (onlineTct || !canAct || (!host && _restAction != null)) return false;
    if (authority case final world?) {
      final changed = world.assignQuickScroll(item);
      if (changed) notifyListeners();
      return changed;
    }
    _orderRest('quickScroll', item?.name ?? '-');
    return true;
  }

  bool placeInventoryItem(String id, LiteInventoryPlacement placement) {
    if (onlineTct || !canAct || (!host && _restAction != null)) return false;
    if (authority case final world?) {
      final placed = world.placeInventoryItem(id, placement);
      if (placed) notifyListeners();
      return placed;
    }
    _orderRest(
      'inventoryPlace',
      '$id/${placement.x}/${placement.y}/${placement.turns}',
    );
    return true;
  }

  bool dropInventoryItem(String id) {
    if (onlineTct || !canAct || (!host && _restAction != null)) return false;
    if (authority case final world?) {
      final dropped = world.dropInventoryItem(id);
      if (dropped) notifyListeners();
      return dropped;
    }
    _orderRest(
      'inventoryDrop',
      id,
      fusionRevision: id.startsWith('weapon:') ? _localFusionRevision : null,
    );
    return true;
  }

  bool pickUpInventoryDrop(int id) {
    if (onlineTct || !canAct || (!host && _restAction != null)) return false;
    if (authority case final world?) {
      final pickedUp = world.pickUpInventoryDrop(id);
      if (pickedUp) notifyListeners();
      return pickedUp;
    }
    _orderRest('inventoryPickUp', id.toString());
    return true;
  }

  void useRestScroll(LiteScroll scroll) => _orderRest('scroll', scroll.name);

  void equipGrimoireSlot(int slot, LiteGrimoireAction? action) =>
      _orderRest('grimoireEquip', slot.toString() + ':' + (action?.key ?? '-'));

  void useGrimoireSlot(int slot) => _orderRest('grimoireCast', slot.toString());

  void _orderRest(
    String kind,
    String item, {
    int? fusionRevision,
    int? quotedPrice,
  }) {
    if (!canAct) return;
    final world = authority;
    if (world != null) {
      _applyRest(
        world,
        kind,
        item,
        null,
        aim ?? (world.position + world.aim),
        fusionRevision: fusionRevision,
        quotedPrice: quotedPrice,
      );
      notifyListeners();
    } else if (canAct && _restAction == null) {
      _restAction = {
        'kind': kind,
        'item': item,
        'id': ++_restCounter,
        'fusionRevision': ?fusionRevision,
        'quotedPrice': ?quotedPrice,
      };
    }
  }

  void _applyRest(
    LiteRun world,
    Object? kind,
    Object? id,
    LiteCoopFighter? fighter,
    Point<double> aim, {
    Object? fusionRevision,
    Object? quotedPrice,
  }) {
    if (onlineTct && kind == 'tctPotion') {
      final slot = fighter?.account ?? tctLocalSlot;
      if (slot != null) world.useTctPotion(slot);
      return;
    }
    if (onlineTct &&
        kind != 'art' &&
        kind != 'extraArt' &&
        kind != 'grimoireCast') {
      return;
    }
    if (kind == 'challengeBaghest') {
      if (id == world.inputArena) _startBaghest(world, fighter);
      return;
    }
    if (kind == 'quickWeapon') {
      if (id is String && id.length <= 64) {
        if (id.split('/') case [final index, final name]) {
          final slot = int.tryParse(index);
          final item = LiteWeapon.values
              .where((item) => item.name == name)
              .firstOrNull;
          if (slot != null && (item != null || name == '-')) {
            world.assignQuickWeapon(slot, item, fighter);
          }
        }
      }
      return;
    }
    if (kind == 'quickScroll') {
      final item = LiteScroll.values
          .where((item) => item.name == id)
          .firstOrNull;
      if (item != null || id == '-') world.assignQuickScroll(item, fighter);
      return;
    }
    if (kind == 'solarInteraction') {
      if (id == world.inputArena) _startSolarInteraction(world, fighter);
      return;
    }
    if (kind == 'cycleWeapon') {
      if (world.campaignQuickSlots && (id == '1' || id == '-1')) {
        world.switchCombatWeapon(id == '1' ? 1 : -1, fighter);
      }
      return;
    }
    if (kind == 'startBossRush') {
      if (id == world.inputArena) _startBossRush(world, fighter);
      return;
    }
    if (kind == 'takeActRelic' || kind == 'moveActRelic') {
      if (id is! String || id.length > 160 || !world.canEditActRelicsFor(fighter)) {
        return;
      }
      final fields = id.split('/');
      if (fields.first != world.inputArena) return;
      if (kind == 'takeActRelic' && fields.length == 2) {
        final relic = LiteActRelic.values
            .where((relic) => relic.name == fields[1])
            .firstOrNull;
        if (relic != null) world.takeActRelic(relic);
      } else if (kind == 'moveActRelic' && fields.length == 5) {
        final layout = world.actRelicLayout;
        if (int.tryParse(fields[1]) != layout.revision ||
            fields[2] != layout.items) {
          return;
        }
        final index = int.tryParse(fields[3]);
        final direction = int.tryParse(fields[4]);
        if (index != null && direction != null) world.moveActRelic(index, direction);
      }
      return;
    }
    if (kind == 'inventoryExpansion') {
      if (id is String && id.length <= 96) {
        if (id.split('/') case [final offeredRank, final offeredArena]) {
          final rank = int.tryParse(offeredRank);
          if (rank != null) {
            world.buyInventoryExpansion(rank, offeredArena, fighter);
          }
        }
      }
      return;
    }
    if (kind == 'inventoryPlace') {
      if (id is String && id.length <= 96) {
        if (id.split('/') case [final key, final col, final row, final angle]) {
          final x = int.tryParse(col);
          final y = int.tryParse(row);
          final turns = int.tryParse(angle);
          if (x != null && y != null && turns != null) {
            world.placeInventoryItem(key, (x: x, y: y, turns: turns), fighter);
          }
        }
      }
      return;
    }
    if (kind == 'inventoryDrop') {
      if (id is String && id.length <= 96) {
        if (id.startsWith('weapon:') &&
            (fusionRevision != null ||
                world.weaponFusion(fighter)?.frame.contains(id.substring(7)) ==
                    true) &&
            (fusionRevision is! int ||
                fusionRevision !=
                    (fighter?.supply ?? world.supply).fusionRevision)) {
          return;
        }
        world.dropInventoryItem(id, fighter);
      }
      return;
    }
    if (kind == 'inventoryPickUp') {
      if (id is String && id.length <= 16) {
        final drop = int.tryParse(id);
        if (drop != null) world.pickUpInventoryDrop(drop, fighter);
      }
      return;
    }
    if (kind == 'allyOffer' && id is String && id.length <= 160) {
      final values = id.split('/');
      if (values.length != 3) return;
      final recipient = int.tryParse(values.first);
      final item = LiteTradeItem.read(values[1]);
      final ask = LiteTradeItem.read(values.last);
      if (recipient != null &&
          item != null &&
          (values.last.isEmpty || ask != null)) {
        world.proposeAllyTrade(fighter?.id ?? 0, recipient, item, ask);
      }
      return;
    }
    if ((kind == 'allyAccept' || kind == 'allyDecline') && id is String) {
      final offer = int.tryParse(id);
      if (offer != null) {
        world.respondAllyTrade(
          fighter?.id ?? 0,
          offer,
          accept: kind == 'allyAccept',
        );
      }
      return;
    }
    if (kind == 'grimoireCast' && id is String) {
      final slot = int.tryParse(id);
      if (slot != null) world.useGrimoire(slot, aim, fighter);
      return;
    }
    if (kind == 'grimoireEquip' && id is String) {
      final separator = id.indexOf(':');
      if (separator < 1) return;
      final slot = int.tryParse(id.substring(0, separator));
      final key = id.substring(separator + 1);
      final action = LiteGrimoireAction.tryRead(key);
      if (slot != null && (key == '-' || action != null)) {
        world.assignGrimoire(slot, action, fighter);
      }
      return;
    }
    if (kind == 'attribute') {
      final attribute = LiteAttribute.values
          .where((value) => value.name == id)
          .firstOrNull;
      if (attribute != null) world.spendAttributePoint(attribute, fighter);
      return;
    }
    if (kind == 'art' || kind == 'extraArt') {
      world.useLearnedArt(aim, fighter, kind == 'extraArt');
      return;
    }
    if (kind == 'struggle') {
      if (!world.fightBanditRopes(fighter)) world.shakeRedGrip(fighter);
      return;
    }
    if (kind == 'exchange') {
      world.exchangeLunarPiece(fighter: fighter);
      return;
    }
    if (kind == 'posteaOrganization') {
      final action = LitePosteaOrganizationAction.values
          .where((action) => action.name == id)
          .firstOrNull;
      if (action != null) world.interactPosteaOrganization(fighter, action);
      return;
    }
    if (kind == 'eyeRelic') {
      final upgrade = LiteEyeRelicUpgrade.values
          .where((upgrade) => upgrade.name == id)
          .firstOrNull;
      if (upgrade != null) world.buyEyeRelicUpgrade(upgrade, fighter: fighter);
      return;
    }
    if (kind == 'scroll' && fighter != null) {
      final scroll = LiteScroll.values
          .where((value) => value.name == id)
          .firstOrNull;
      if (scroll != null) {
        if (!world.campaignQuickSlots) {
          world.castRestScroll(scroll, aim, fighter);
        } else if (scroll == world.quickCombatScroll(fighter)) {
          world.castCombatScroll(world.quickScrollIndex(fighter), aim, fighter);
        }
      }
      return;
    }
    if (kind == 'bounty') {
      final choice = LiteBountyContract.values
          .where((contract) => contract.name == id)
          .firstOrNull;
      if (choice != null) world.hireBounty(choice, fighter);
      return;
    }
    if (kind == 'buyRarePet') {
      world.buyRarePet(fighter);
      return;
    }
    if (kind == 'tradePet' && id is String) {
      final parts = id.split(':');
      if (parts.length != 2) return;
      final give = int.tryParse(parts.first);
      final take = LiteCompanion.values
          .where((pet) => pet.name == parts.last)
          .firstOrNull;
      if (give != null && take != null) world.tradePet(give, take, fighter);
      return;
    }
    if (kind == 'vampire') {
      final pact = LiteVampirePact.values
          .where((choice) => choice.name == id)
          .firstOrNull;
      if (pact != null) world.acceptVampirePact(pact, fighter);
      return;
    }
    if (kind == 'reysercth') {
      final choice = LiteReysercthMod.values
          .where((value) => value.name == id)
          .firstOrNull;
      if (choice != null) world.acceptReysercthMod(choice, fighter);
      return;
    }
    if (kind == 'lusierRetinue') {
      world.callSolarRetinue(fighter);
      return;
    }
    if (kind == 'signature' || kind == 'equipWeapon') {
      final weapon = LiteWeapon.values
          .where((value) => value.name == id)
          .firstOrNull;
      if (weapon == null) return;
      if (kind == 'signature') {
        world.buySignature(weapon, fighter);
      } else {
        world.equipFromForge(weapon, fighter);
      }
      return;
    }
    if (kind == 'fuse' || kind == 'split') {
      // Session action IDs reset on reconnect. This revision is carried by
      // the loadout so a replay cannot charge again or split a newer pair.
      if (fusionRevision is! int ||
          fusionRevision != (fighter?.supply ?? world.supply).fusionRevision) {
        return;
      }
      if (kind == 'split') {
        world.splitWeapons(fighter);
      } else if (id is String) {
        final pair = LiteWeaponFusion.read(id.split(':'));
        if (pair != null) {
          world.fuseWeapons(pair.primary, pair.secondary, fighter);
        }
      }
      return;
    }
    if (kind == 'weaponTemper') {
      if (id is String && id.length <= 160) world.buyWeaponTemper(id, fighter);
      return;
    }
    final item = LiteRestItem.values
        .where((value) => value.name == id)
        .firstOrNull;
    if (item == null) return;
    if (kind == 'buy' && item != LiteRestItem.tempra) {
      if (item == LiteRestItem.token &&
          quotedPrice != null &&
          quotedPrice != world.restPrice(item, fighter: fighter)) {
        world.message = 'Il prezzo del Gettone è cambiato. Controlla il nuovo prezzo.';
        return;
      }
      world.buyRestItem(item, fighter: fighter);
    }
    if (kind == 'equipArt') world.equipRestArt(item, fighter: fighter);
    if (kind == 'remember') world.rememberRestItem(item, fighter: fighter);
  }

  /// A dialog captures this before opening so its choice cannot be reused
  /// after a transition, even if the group returns to the same arena name.
  (String, int)? get portalScope {
    final arena = _inputScope(run);
    if (!host || arena == null) return null;
    final world = authority!;
    _syncAuthorityArena(world);
    return (arena, _authorityArenaRevision);
  }

  void confirmPortal([LiteBiome? choice, (String, int)? expectedScope]) {
    if (expectedScope != null && portalScope != expectedScope) return;
    if (!nearPortal(localAccount) || !canAct) return;
    if (host) {
      if (choice != null) _setDestination(choice);
      if (authority case final world?
          when (world.inThirdAct || world.inDesertEye) && destination == null) {
        _setDestination(world.biome);
      }
      _confirmed.add(localAccount);
      _advanceIfReady();
    } else {
      unawaited(
        _transmit({
          'kind': 'playVote',
          'stage': run!.stage,
          'arena': run!.inputArena,
          'destination': destination?.name,
        }),
      );
    }
  }

  void _setDestination(LiteBiome choice) {
    if (choice != destination) _confirmed.clear();
    destination = choice;
  }

  void _discardStalePortalConfirmations(LiteRun world) {
    _confirmed.removeWhere((account) {
      if (account == localAccount) {
        return !world.canActAsFighter() || !nearPortal(account);
      }
      final fighter = world.coopFighter(account);
      return fighter == null ||
          !fighter.connected ||
          !world.canActAsFighter(fighter) ||
          !nearPortal(account);
    });
  }

  void _advanceIfReady() {
    final world = authority;
    if (world == null) return;
    _discardStalePortalConfirmations(world);
    final next = destination;
    if (next == null || _confirmed.isEmpty || newRunDecision == true) return;
    if (world.canActAsFighter() && !_confirmed.contains(localAccount)) {
      return;
    }
    for (final fighter in world.coopFighters) {
      if (fighter.connected &&
          world.canActAsFighter(fighter) &&
          !_confirmed.contains(fighter.account)) {
        return;
      }
    }
    final advanced = !world.canActAsFighter() && world.canChooseActTwo
        ? world.enterSecondAct(world.seededRealm)
        : world.awaitsRestHub
        ? world.enterRestHub()
        : world.advanceCoop(next);
    if (advanced) {
      _syncAuthorityArena(world);
      _timeOfSend = -1;
    }
  }

  Future<bool> _transmit(Map<String, dynamic> packet) async {
    if (_closed) return false;
    final revision = _remoteArenaRevision;
    try {
      return await send({
        'runId': runId,
        'epoch': _epoch,
        if (onlineTct) 'mode': LiteTctOnlineRoster.roomKind,
        if (!host && !onlineTct) 'shortProjectileOrigins': true,
        if (!host && packet['arena'] != null && revision != null)
          'arenaRevision': revision,
        ...packet,
      });
    } on Exception {
      return false;
    }
  }

  Future<bool> _announce() => _transmit({'kind': 'playJoin'});

  void _watch(
    String account,
    String sessionId,
    Map<String, dynamic> packet,
    double now,
  ) {
    _watching[(account, sessionId)] = (
      seen: now,
      shortOrigins: packet['shortProjectileOrigins'] == true,
    );
  }

  void _tick() {
    final now = _clock.elapsedMilliseconds / 1000;
    if (!_transportReady) {
      _timeOfStep = now;
      return;
    }
    final world = authority;
    if (world != null) {
      _syncAuthorityArena(world);
      final target = aim;
      if (target != null) world.lookAt(target);
      final elapsed = (now - _timeOfStep).clamp(0.0, .12);
      if (onlineTct) {
        world.advanceTct(
          DateTime.now().toUtc(),
          seconds: elapsed,
          move: move,
          walk: slowed,
        );
      } else if (newRunDecision != true) {
        world.advanceFrame(elapsed, move: move, walk: slowed);
      }
      _syncAuthorityArena(world);
      if (!onlineTct) {
        _advanceIfReady();
        _finishNewRunVote(world, now);
        if (world.finished) _finishRetryVote(world, now);
      }
      _timeOfStep = now;
      _watching.removeWhere((_, watcher) => now - watcher.seen > 4);
      if (_watching.isNotEmpty && now - _timeOfSend >= .16) {
        _timeOfSend = now;
        _publish(world);
      }
      notifyListeners();
      return;
    }

    if (pausedByHost || newRunDecision == true) {
      if (!_waiting) {
        _waiting = true;
        _resetInputs();
      }
      if (now - _timeOfSend >= .85) {
        _timeOfSend = now;
        unawaited(_announce());
      }
      notifyListeners();
      return;
    }
    _waiting = false;
    _sendGuestInput(now);
    notifyListeners();
  }

  void _sendGuestInput(double now, {bool immediate = false}) {
    final hasInput =
        _pendingInput != null ||
        move.magnitude > 0 ||
        _fire ||
        _attackHeld ||
        _attackHeld != _lastAttackHeld ||
        _dodge ||
        _dash ||
        _assassinBox ||
        _reload ||
        _open ||
        _rifleSkill ||
        _weaponArt ||
        _bomb ||
        _blocking ||
        _rescuing ||
        _rescuing != _rescueSent ||
        _rest ||
        _ghostPossessionTaps > 0 ||
        _quickGhostChanged ||
        _restAction != null ||
        _blocking != _blockSent;
    final controlChanged =
        move != _lastMoveSent ||
        slowed != _lastSlowSent ||
        _blocking != _blockSent ||
        _attackHeld != _lastAttackHeld ||
        _rescuing != _rescueSent;
    final interval = controlChanged ? .04 : (hasInput ? .11 : .41);
    final releasing =
        _lastMoveSent != const Point<double>(0, 0) &&
            move == const Point<double>(0, 0) ||
        _blockSent && !_blocking ||
        _lastAttackHeld && !_attackHeld ||
        _rescueSent && !_rescuing;
    // Leave one slot for releasing a held input even at the normal cap.
    // Retries still carry the original one-shot action ID.
    final limit = !_usesInputAcks
        ? 1
        : releasing
        ? 4
        : controlChanged
        ? 3
        : 1;
    if (_inputPosts.length < limit &&
        (immediate || now - _timeOfSend >= interval)) {
      _timeOfSend = now;
      final state = run;
      final fighter = localFighter;
      if (state != null &&
          fighter != null &&
          !state.finished &&
          (!onlineTct || _tctCanFight(state, localAccount))) {
        final at = aim ?? fighter.position + const Point<double>(1, 0);
        final controls = <String, dynamic>{
          'control': ++_counter,
          'move': [move.x, move.y],
          'controlAim': [at.x, at.y],
          'holdAttack': _attackHeld,
          'block': _blocking,
          'rescue': _rescuing,
          'slow': slowed,
        };
        _lastMoveSent = move;
        _lastSlowSent = slowed;
        _blockSent = _blocking;
        _lastAttackHeld = _attackHeld;
        _rescueSent = _rescuing;
        if (_pendingInput case final pending?) {
          // Keep the action ID and target for retry, but refresh held controls.
          _postInput({...pending, ...controls});
          return;
        }
        final arena = state.inputArena;
        final ghostPossession = _ghostPossessionTaps > 0;
        final quickGhost = _quickGhostChanged && !ghostPossession
            ? _quickGhostSequence
            : null;
        final packet = <String, dynamic>{
          'kind': 'playInput',
          'stage': state.stage,
          'arena': arena,
          if (onlineTct) 'tctRound': LiteTctOnlineRoster.round(state),
          'input': _counter,
          ...controls,
          'aim': [at.x, at.y],
          'attack': _fire,
          'dodge': _dodge,
          'dash': _dash,
          if (_assassinBox) 'assassinBox': true,
          'reload': _reload,
          if (_open) 'open': true,
          if (_rifleSkill) 'rifleSkill': true,
          if (_weaponArt) 'weaponArt': true,
          if (_bomb) 'bomb': true,
          if (_rest) 'rest': true,
          if (ghostPossession) 'ghostPossession': true,
          if (quickGhost != null)
            'quickGhostPossession': [quickGhost.target, quickGhost.attempt, quickGhost.taps],
          if (_restAction case final action?) 'restAction': action,
        };
        if (_usesInputAcks &&
            (_fire ||
                _dodge ||
                _dash ||
                _assassinBox ||
                _reload ||
                _open ||
                _rifleSkill ||
                _weaponArt ||
                _bomb ||
                _rest ||
                ghostPossession ||
                quickGhost != null ||
                _restAction != null)) {
          _pendingInput = packet;
        }
        if (ghostPossession) _ghostPossessionTaps--;
        if (quickGhost != null) _quickGhostChanged = false;
        _restAction = null;
        _fire = _dodge = _dash = _reload = _open = _rifleSkill = _weaponArt =
            _bomb = _rest = _assassinBox = false;
        _postInput(packet);
      } else {
        unawaited(_announce());
      }
    }
  }

  void _postInput(Map<String, dynamic> packet) {
    final generation = _sendGeneration;
    final control = packet['control'] as int;
    _inputPosts.add(control);
    unawaited(
      _transmit(packet).whenComplete(() {
        if (_sendGeneration == generation) _inputPosts.remove(control);
      }),
    );
  }

  void _publish(LiteRun world) {
    if (_posting || _closed || !_transportReady) return;
    _syncAuthorityArena(world);
    _syncNewRunArena(world);
    _posting = true;
    final generation = _sendGeneration;
    final shortOrigins =
        !onlineTct &&
        _watching.isNotEmpty &&
        _watching.values.every((watcher) => watcher.shortOrigins);
    unawaited(
      _transmit({
        'kind': 'playState',
        'frame': ++_counter,
        'arenaRevision': _authorityArenaRevision,
        // An older client can ignore a compact packet received before its
        // first join is processed. Its join requests the original body.
        (shortOrigins ? 'worldWithShortOrigins' : 'world'): world.toJson(
          includeEffects: true,
          shortProjectileOrigins: shortOrigins,
        ),
        'destination': destination?.name,
        'confirmed': _confirmed.length,
        if (_retryVotes.isNotEmpty)
          'retryVotes': Map<String, bool>.of(_retryVotes),
        if (_retryDecision case final decided?) 'retryDecision': decided,
        if (_retryTied) 'retryTied': true,
        if (_newRunVote case final vote?)
          'newRunVote': vote.frame(_clock.elapsedMilliseconds / 1000),
        if (_newRunArenaRevision > 0)
          'newRunArenaRevision': _newRunArenaRevision,
        if (!onlineTct) 'quickGhostPossession': true,
        'acks': {
          for (final entry in _lastInput.entries)
            entry.key: [_satSession[entry.key], entry.value],
        },
        if (_lastControl.entries.any((e) => e.value != _lastInput[e.key]))
          'controlAcks': {
            for (final entry in _lastControl.entries)
              if (entry.value != _lastInput[entry.key]) entry.key: entry.value,
          },
      }).whenComplete(() {
        if (_sendGeneration == generation) _posting = false;
      }),
    );
  }

  void receive(
    Map<String, dynamic> packet, {
    required String account,
    required String sessionId,
    required bool verifiedMaster,
  }) {
    if (_closed ||
        !_transportReady ||
        packet['runId'] != runId ||
        !LiteTctOnlineRoster.matchesRoom(
          packet['mode'],
          onlineTct: onlineTct,
        )) {
      return;
    }
    if ((onlineTct || packet['kind'] != 'playJoin') &&
        (packet['epoch'] ?? 0) != _epoch) {
      return;
    }
    final world = authority;
    if (world == null) {
      final frame = packet['frame'];
      final body = packet['world'] ?? packet['worldWithShortOrigins'];
      if (!verifiedMaster ||
          packet['kind'] != 'playState' ||
          frame is! int ||
          frame <= _remoteFrame ||
          body is! Map) {
        return;
      }
      try {
        if (onlineTct != (body['tctMatch'] != null)) return;
        final restored = LiteRun.fromJson(
          Map<String, dynamic>.from(body),
          fromCoopFrame: true,
        );
        if (restored.playerCount < 2 ||
            restored.coopFighters.length >= restored.playerCount) {
          return;
        }
        if (onlineTct &&
            !tctRoster!.matches(restored.tctMatch, runId, account)) {
          return;
        }
        final previousHp = localFighter?.hp ?? 0;
        final revision = packet['arenaRevision'];
        final inputRevision = revision is int && revision >= 0 ? revision : null;
        if (_inputScope(run) != _inputScope(restored) ||
            _remoteArenaRevision != inputRevision ||
            previousHp > 0 &&
                (_fighter(restored, localAccount)?.hp ?? 0) <= 0) {
          _resetInputs();
        }
        _remoteArenaRevision = inputRevision;
        final acks = packet['acks'];
        _usesInputAcks = acks is Map;
        _supportsQuickGhostPossession =
            _usesInputAcks && packet['quickGhostPossession'] == true;
        final localAck = acks is Map ? acks[localAccount] : null;
        if (localAck case [final session, final int input]
            when (localSessionId == null || session == localSessionId) &&
                input > 0 &&
                input <= _counter) {
          if (_pendingInput?['input'] case final int pending
              when input >= pending) {
            _pendingInput = null;
          }
          final controlAcks = packet['controlAcks'];
          final held = controlAcks is Map ? controlAcks[localAccount] : null;
          final control = held is int && held >= input && held <= _counter
              ? held
              : input;
          // A world frame proves delivery even if the request has no reply.
          _inputPosts.removeWhere((sequence) => sequence <= control);
        }
        if (restored.finished) {
          _retryVotes.clear();
          if (packet['retryVotes'] case final Map votes) {
            for (final entry in votes.entries.take(LiteRun.maxCoopPlayers)) {
              if (entry.key is String && entry.value is bool) {
                _retryVotes[entry.key as String] = entry.value as bool;
              }
            }
          }
          _retryDecision = packet['retryDecision'] as bool?;
          _retryTied = packet['retryTied'] == true;
        }
        _newRunVote = _LiteNewRunVote.read(
          packet['newRunVote'],
          restored,
          _clock.elapsedMilliseconds / 1000,
        );
        final arenaRevision = packet['newRunArenaRevision'];
        _newRunArenaRevision = arenaRevision is int && arenaRevision >= 0
            ? arenaRevision
            : 0;
        run = restored;
        _remoteFrame = frame;
        final confirmed = packet['confirmed'];
        _remoteReadyCount = confirmed is int
            ? confirmed.clamp(0, restored.playerCount)
            : 0;
        _timeOfFrame = _clock.elapsedMilliseconds / 1000;
        destination = _biome(packet['destination']);
        notifyListeners();
      } on FormatException {
        return;
      } on TypeError {
        return;
      }
      return;
    }

    final now = _clock.elapsedMilliseconds / 1000;
    if (packet['kind'] == 'playJoin') {
      if (onlineTct && !tctRoster!.slotsByAccount.containsKey(account)) return;
      _watch(account, sessionId, packet, now);
      if (active) _publish(world);
      return;
    }
    if (newRunDecision == true) return;
    final fighter = _fighter(world, account);
    if (fighter == null || packet['stage'] != world.stage) return;
    if (onlineTct && packet['tctPurchase'] != null) {
      final match = world.tctMatch!;
      final shoppingRound = match.results.length;
      if (packet['kind'] != 'playInput' ||
          !match.isProtected(fighter.account) ||
          packet['tctRound'] != shoppingRound) {
        return;
      }
      if (packet['tctPurchase']
          case [final String shop, final String item, final int nonce]
          when shop.length <= 64 && item.length <= 100 && nonce > 0) {
        world.buyTctOffer(
          fighter.account,
          shop,
          item,
          '$sessionId-$shoppingRound-$nonce',
          DateTime.now().toUtc(),
        );
        _watch(account, sessionId, packet, now);
      }
      return;
    }
    if (onlineTct &&
        (packet['kind'] != 'playInput' ||
            packet['tctRound'] != LiteTctOnlineRoster.round(world) ||
            !_tctCanFight(world, account))) {
      return;
    }
    final arena = packet['arena'];
    if (arena != world.inputArena && !(arena == null && !world.usesSubArena)) {
      return;
    }
    _syncAuthorityArena(world);
    // The Eye can return to the same arena name after a client misses a frame.
    // Older guests can still use the arena name alone.
    final revision = packet['arenaRevision'];
    if (revision != null && revision != _authorityArenaRevision) return;
    final prior = _satSession[account];
    final wasConnected = fighter.connected;
    if (prior != sessionId) {
      if (prior != null &&
          wasConnected &&
          now - (_lastControlAt[account] ?? -10) <= 1.1) {
        return;
      }
      if (prior != null) _confirmed.remove(account);
      _satSession[account] = sessionId;
      _lastInput.remove(account);
      _lastControl.remove(account);
      _lastControlAt.remove(account);
      _lastRestAction.remove(account);
    }
    if (packet['kind'] == 'playVote') {
      _syncNewRunArena(world);
      final correctNewRunScope =
          arena == world.inputArena &&
          packet['newRunArenaRevision'] == _newRunArenaRevision;
      if (packet['newRunPropose'] == true) {
        if (correctNewRunScope && packet['newRunPrior'] == _newRunVote?.id) {
          _watch(account, sessionId, packet, now);
          _proposeNewRun(world, account);
        }
        return;
      }
      if (packet['newRunBallot'] case final String id) {
        final agree = packet['newRunChoice'];
        if (correctNewRunScope && agree is bool) {
          _watch(account, sessionId, packet, now);
          _recordNewRunVote(world, account, id, agree);
        }
        return;
      }
      if (packet['retry'] case final bool agree) {
        _watch(account, sessionId, packet, now);
        _recordRetryVote(world, account, agree);
        return;
      }
      if (packet['campaignAct'] case final String act) {
        // Combat input is frozen on victory. A rejoined player has no fresh
        // fighter input, but their authenticated session still sends playJoin.
        final watcher = _watching[(account, sessionId)];
        final present =
            fighter.connected || (watcher != null && now - watcher.seen <= 4);
        if (arena == world.inputArena && present && world.canActAsFighter(fighter)) {
          _enterCampaignAct(world, act);
        }
        return;
      }
      if (!fighter.connected || !world.canActAsFighter(fighter) ||
          !nearPortal(account)) {
        return;
      }
      final requested = packet['destination'];
      if (!world.canActAsFighter() && destination == null && requested == null) {
        _setDestination(
          world.inThirdAct || world.inDesertEye || world.nextActTwoRoom
              ? world.biome
              : world.routeBiomes.first,
        );
      }
      if (destination != null &&
          (requested == destination!.name ||
              world.hostDown && requested == null)) {
        _confirmed.add(account);
        _advanceIfReady();
        notifyListeners();
      }
      return;
    }
    final input = packet['input'];
    final control = packet['control'] ?? input;
    final direction = _vector(packet['move'], limit: 1.0);
    final aimLimit = max(100.0, max(world.width, world.height));
    final target = _vector(packet['aim'], limit: aimLimit);
    final controlTarget = _vector(
      packet['controlAim'] ?? packet['aim'],
      limit: aimLimit,
    );
    final lastInput = _lastInput[account] ?? 0;
    if (packet['kind'] != 'playInput' ||
        input is! int ||
        input < lastInput ||
        input <= 0 ||
        control is! int ||
        control < input ||
        control <= (_lastControl[account] ?? 0) ||
        direction == null ||
        target == null ||
        controlTarget == null) {
      return;
    }
    final newInput = input > lastInput;
    // A valid input makes the fighter connected again before the next tick
    // can discard an old portal confirmation.
    if (!wasConnected) _confirmed.remove(account);
    _lastInput[account] = input;
    _lastControl[account] = control;
    _lastControlAt[account] = now;
    _watch(account, sessionId, packet, now);
    world.setCoopControls(
      fighter.account,
      direction,
      newInput ? target : controlTarget,
      attack: newInput && packet['attack'] == true,
      holdAttack: packet['holdAttack'] == true,
      dodge: newInput && packet['dodge'] == true,
      dash: newInput && packet['dash'] == true,
      assassinBox: newInput && packet['assassinBox'] == true,
      reload: newInput && packet['reload'] == true,
      slow: packet['slow'] == true,
      open: newInput && packet['open'] == true,
      rifleSkill: newInput && packet['rifleSkill'] == true,
      weaponArt: newInput && packet['weaponArt'] == true,
      bomb: newInput && packet['bomb'] == true,
      block: packet['block'] == true,
      rescue: !onlineTct && packet['rescue'] == true,
      rest: !onlineTct && newInput && packet['rest'] == true,
    );
    // An Art or scroll in this frame sees the block held or released by the
    // same input. The action ID still protects consumables and costs on retry.
    if (!newInput) return;
    if (!onlineTct) {
      final quick = packet['quickGhostPossession'];
      if (quick case [final int target, final int attempt, final int taps]) {
        world.applyQuickGhostPossession(fighter, target, attempt, taps);
      } else if (quick == null && packet['ghostPossession'] == true) {
        world.tapGhostPossession(fighter);
      }
    }
    if (packet['restAction'] case final Map action) {
      final id = action['id'];
      if (id is int && id > (_lastRestAction[account] ?? 0)) {
        _lastRestAction[account] = id;
        _applyRest(
          world,
          action['kind'],
          action['item'],
          fighter,
          target,
          fusionRevision: action['fusionRevision'],
          quotedPrice: action['quotedPrice'],
        );
      }
    }
  }

  static Point<double>? _vector(Object? data, {required double limit}) {
    if (data is! List || data.length != 2) return null;
    final x = data[0], y = data[1];
    if (x is! num ||
        y is! num ||
        !x.isFinite ||
        !y.isFinite ||
        x.abs() > limit ||
        y.abs() > limit) {
      return null;
    }
    return Point(x.toDouble(), y.toDouble());
  }

  static LiteBiome? _biome(Object? name) =>
      LiteBiome.values.where((value) => value.name == name).firstOrNull;

  @override
  void dispose() {
    _closed = true;
    stop();
    super.dispose();
  }
}
