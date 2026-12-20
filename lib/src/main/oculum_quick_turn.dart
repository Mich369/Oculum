part of '../../main.dart';

const _quickSeconds = 90;
const _quickModeEvent = 'eiva_turn_v1';
const _quickGuard = 'eivaPassGuard';
const _draftQuickGuard = '_eivaDraftParry';

// No device clock or countdown is saved to a character. A restarted app,
// a new Master or a new connection cannot run an old expiry callback.
typedef _QuickSession = ({
  String campaign,
  String scope,
  String? account,
  String? connection,
  String encounter,
  String fight,
  OculumRealtimeService? service,
});
typedef _QuickKey = ({
  String encounter,
  String fight,
  String actorFight,
  int round,
  int slot,
  int revision,
  String tag,
});
typedef _GuardKey = ({
  String? account,
  String campaign,
  String scope,
  String tag,
  String encounter,
  String mark,
});

final class _GuardDelivery {
  bool sending = false;
  int attempts = 0;
}

typedef _QuickReading = ({int seconds, bool paused});

final class _QuickClock {
  _QuickClock(this.session);
  final _QuickSession session;
  _QuickKey? key;
  Timer? timer;
  int lastTick = 0;
  bool enabled = true;
  int version = 0;
  final reading = ValueNotifier<_QuickReading>((
    seconds: _quickSeconds,
    paused: false,
  ));

  void stop() {
    enabled = false;
    timer?.cancel();
    timer = null;
    // A view listening to the old clock leaves the tree on the next frame.
    // The clock is otherwise unreachable. Allow removal even on a view pop.
  }
}

extension _OculumQuickTurn on _OculumHomePageState {
  Map<String, dynamic>? get _activeQuickGroup => masterInitiativeGroups
      .where(
        (group) =>
            group['id'] == selectedMasterInitiativeGroupId &&
            group['fightStarted'] == true &&
            group['combatEnded'] != true,
      )
      .firstOrNull;

  bool get _quickAuthority =>
      mounted &&
      realtimeIsMasterRole &&
      referenceUsesLocalTurnState &&
      (realtimeService == null || realtimeService!.isConnected);

  _QuickSession? get _quickSession {
    if (!_quickAuthority) return null;
    final g = _activeQuickGroup;
    if (g == null || masterInitiativeTokens.isEmpty) return null;
    final id =
        '${g['fightInstanceId'] ?? masterInitiativeTokens.first['fightInstanceId'] ?? ''}';
    if (id.isEmpty) return null;
    return _quickSessionFor(selectedMasterInitiativeGroupId, id);
  }

  _QuickSession _quickSessionFor(String encounter, String id) {
    return (
      campaign: activeCampaignId,
      scope: permissionScope,
      account: OculumAuthService.instance.state.userId,
      connection: realtimeService?.roomSessionId,
      encounter: encounter,
      fight: id,
      service: realtimeService,
    );
  }

  _QuickKey? _quickKey(Map<String, dynamic> group, {required bool local}) {
    if (group['fightStarted'] != true || group['combatEnded'] == true) {
      return null;
    }
    final raw = local ? masterInitiativeTokens : group['tokens'];
    final index = local
        ? masterInitiativeActiveIndex
        : readIntValue(group['activeIndex'], fallback: -1);
    if (raw is! List ||
        index < 0 ||
        index >= raw.length ||
        raw[index] is! Map) {
      return null;
    }
    final token = Map<String, dynamic>.from(raw[index] as Map);
    final id =
        '${group['fightInstanceId'] ?? (raw.first is Map ? raw.first['fightInstanceId'] : null) ?? ''}';
    final actorFight = '${token['fightInstanceId'] ?? id}';
    // Merging preserves each token's original instance, including its
    // pending attacks. Keep binding the clock to the destination Fight.
    final aliases = group['mergedEncounterIds'];
    final origins = group['eyeMemoryMergedFightIds'];
    if (actorFight.isEmpty ||
        (actorFight != id &&
            (aliases is! List ||
                aliases.isEmpty ||
                (local &&
                    (origins is! List || !origins.contains(actorFight)))))) {
      return null;
    }
    final tag = onlineCombatTokenTag(token);
    final encounter = '${(local ? group['id'] : group['encounterId']) ?? ''}';
    if (id.isEmpty ||
        tag.isEmpty ||
        encounter.isEmpty ||
        !_canIssueFightCommand(token) ||
        !masterInitiativeTokenCanAct(token) ||
        readBoolValue(token['actionUsed']) ||
        masterInitiativeActionUsed(token) ||
        (local && !masterInitiativeCanToggleAction(index))) {
      return null;
    }
    // Missing version identifies an older Master that cannot acknowledge Pass.
    if (!local && group['passVersion'] != 1) return null;
    return (
      encounter: encounter,
      fight: id,
      actorFight: actorFight,
      round: local ? masterInitiativeRound : readIntValue(group['round']),
      slot: index,
      revision: readIntValue(group['passRevision']),
      tag: tag,
    );
  }

  _QuickKey? get _masterQuickKey {
    final g = _activeQuickGroup;
    return _quickAuthority && g != null ? _quickKey(g, local: true) : null;
  }

  bool _quickBusy(_QuickKey key) {
    bool reaction(Map m) =>
        m['activityComplete'] != true &&
        const {
          'reazione',
          'reazione_veloce',
        }.contains(m['activityResource'] ?? m['resource']);
    bool interrupt(Map r) {
      final spends = r['turnResourceSpends'];
      return reaction(r) ||
          (spends is List &&
              spends.whereType<Map>().any(
                (m) =>
                    m['sheetTag'] == r['sourceTag'] &&
                    (m['encounterId'] == null ||
                        m['encounterId'] == key.encounter) &&
                    reaction(m),
              ));
    }

    // Don't forfeit someone's turn during an interrupt, roll review or a
    // pending opposed roll. These actions have a separate resolution path.
    if (_activeOpposedAttackReviews.values.any(
          (review) => review.requests.values.any(
            (r) =>
                r['encounterId'] == key.encounter &&
                r['scope'] == permissionScope &&
                _onlineCombatFightIsCurrent(r),
          ),
        ) ||
        sheetRollReview != null ||
        pendingOnlineCombatTurnResourceSpends.any(
          (m) =>
              (m['sheetTag'] == key.tag || reaction(m)) &&
              m['encounterId'] == key.encounter &&
              m['activityResource'] != null &&
              m['activityComplete'] != true &&
              (m[_turnSpendRetryScopeField] == null ||
                  m[_turnSpendRetryScopeField] ==
                      _turnSpendRetryScope(key.encounter)),
        )) {
      return true;
    }
    return onlineCombatRequests.values.any(
      (r) =>
          r['encounterId'] == key.encounter &&
          r['scope'] == permissionScope &&
          r['status'] == 'pending' &&
          // Older saves can still list instant escape receipts as pending.
          !(r['escapeEvent'] == true &&
              const {'answer', 'return'}.contains(r['stage'])) &&
          r['closedForFightRestart'] != true &&
          (r['targetTag'] == key.tag ||
              r['sourceTag'] == key.tag ||
              interrupt(r)) &&
          (r['fightInstanceId'] == null || r['fightInstanceId'] == key.fight) &&
          _onlineCombatFightIsCurrent(r),
    );
  }

  void _markTurnBoundary({bool reset = false}) {
    final g = _activeQuickGroup;
    if (g == null) return;
    g['passRevision'] = readIntValue(g['passRevision']) + 1;
    if (reset) {
      for (final token in masterInitiativeTokens) {
        token.remove(_quickGuard);
      }
    } else if (masterInitiativeActiveIndex >= 0 &&
        masterInitiativeActiveIndex < masterInitiativeTokens.length) {
      final actor = masterInitiativeTokens[masterInitiativeActiveIndex];
      if (!masterInitiativeTokenIsTemporary(actor)) actor.remove(_quickGuard);
    }
    // An event can temporarily select another published Fight.
    if (_quickClock?.session.encounter == selectedMasterInitiativeGroupId) {
      _refreshQuickClock(wake: false);
    }
  }

  void _detachQuickClock() {
    _quickClock?.stop();
    _quickClock = null;
  }

  void _toggleQuickClock(_EivaAnchor anchor) {
    if (!anchor.local ||
        !anchor.master ||
        _eivaAnchor(anchor.encounter) != anchor) {
      return;
    }
    final current = _quickSession;
    if (current == null || anchor.instance != current.fight) return;
    final disable = _quickClock?.session == current;
    _detachQuickClock();
    if (!disable) {
      final clock = _QuickClock(current);
      _quickClock = clock;
      _refreshQuickClock(wake: false);
    }
    aggiungiLog(
      disable
          ? t('[FIGHT] Modalità rapida disattivata.', '[FIGHT] Quick mode off.')
          : t(
              '[FIGHT] Modalità rapida · 90 secondi per Azione.',
              '[FIGHT] Quick mode · 90 seconds per Action.',
            ),
    );
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  // Every new turn and every resume has its own one-second phase.
  // Reusing the previous ticker could forfeit an Action almost a second early.
  void _armQuickClock(_QuickClock clock) {
    clock.timer?.cancel();
    clock.lastTick = 0;
    clock.timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!identical(_quickClock, clock) ||
          !identical(timer, clock.timer) ||
          !clock.enabled ||
          !mounted) {
        timer.cancel();
        return;
      }
      final ticks = timer.tick - clock.lastTick;
      clock.lastTick = timer.tick;
      _refreshQuickClock(elapsed: ticks);
    });
  }

  void _refreshQuickClock({int elapsed = 0, bool wake = true}) {
    final clock = _quickClock;
    if (clock == null || !clock.enabled) return;
    if (_quickSession != clock.session) {
      _detachQuickClock();
      return;
    }
    final key = _masterQuickKey;
    final changed = key != clock.key;
    final old = clock.reading.value;
    final blocked = key == null || appOculumInBackground || _quickBusy(key);
    final transition = changed || old.paused != blocked;
    final remaining = changed
        ? _quickSeconds
        : old.seconds - (transition || blocked ? 0 : elapsed);
    clock.key = key;
    if (transition) clock.version++;
    if (clock.timer == null || (transition && !blocked)) {
      _armQuickClock(clock);
    }
    clock.reading.value = (seconds: max(0, remaining), paused: blocked);
    if (remaining <= 0 && key != null && !blocked) {
      if (_passLocally(key, expiration: clock)) return;
    }
    if (transition && wake && mounted) {
      _eivaRevision.value++;
      sendRealtimeInitiativeSnapshotIfPublished();
    }
  }

  Map<String, dynamic> _publicTurnOptions(
    Map<String, dynamic> group,
    String fight,
  ) {
    if (fight.isEmpty ||
        group['fightStarted'] != true ||
        group['combatEnded'] == true) {
      return const {};
    }
    final clock = _quickClock;
    final active =
        clock != null &&
        clock.enabled &&
        clock.session.encounter == group['id'] &&
        clock.session.fight == fight &&
        _quickAuthority &&
        clock.session == _quickSessionFor(clock.session.encounter, fight);
    return {
      'passVersion': 1,
      'passRevision': readIntValue(group['passRevision']),
      if (active)
        'quickMode': {
          'remaining': clock.reading.value.seconds,
          'paused': clock.reading.value.paused,
          'revision': clock.version,
        },
    };
  }

  // Never transmit a hidden token's identity or the source of a private roll.
  String? _currentGuard(Map token) {
    final value = token[_quickGuard];
    return value is String &&
            value.isNotEmpty &&
            value.length <= 80 &&
            token['fightInstanceId'] != null &&
            value.startsWith('${token['fightInstanceId']}:')
        ? value
        : null;
  }

  bool _passLocally(_QuickKey key, {_QuickClock? expiration}) {
    final session = _quickSession;
    if (session == null ||
        session.fight != key.fight ||
        _masterQuickKey != key ||
        _quickBusy(key) ||
        appOculumInBackground) {
      return false;
    }
    if (expiration != null &&
        (!identical(expiration, _quickClock) ||
            expiration.session != session ||
            expiration.key != key ||
            expiration.reading.value.seconds != 0 ||
            expiration.reading.value.paused)) {
      return false;
    }
    final actor = masterInitiativeTokens[key.slot];
    // Participants can arrive from an unstarted roster without an instance.
    // Bind only missing IDs, after validating the exact turn and sender.
    actor['fightInstanceId'] ??= key.actorFight;
    final guard = '${key.actorFight}:${key.round}:${key.revision}';
    actor['actionUsed'] = true;
    actor[_quickGuard] = guard;
    final action = expiration == null
        ? t('Passo', 'Pass')
        : t('Tempo scaduto', 'Time up');
    aggiungiLog(
      '[FIGHT] ${oculumReferenceEncounterTokenName(actor)} · $action · ${t('prima parata +25% CM', 'first parry +25% CM')}.',
    );
    // Keep death saves, the campaign clock and all existing resource rules in
    // one authoritative transition. A Reaction never enters this function.
    nextMasterInitiativeTurn();
    return true;
  }

  void _receiveTurnIntent(Map<String, dynamic> data) {
    if (!_quickAuthority ||
        realtimeService?.isConnected != true ||
        !masterInitiativePublished ||
        activeMasterOnlyDraft ||
        _quickSession == null ||
        data['kind'] != 'help' ||
        (data['encounterFightInstance'] ?? data['sourceFightInstance']) !=
            _quickSession?.fight ||
        data['helpMode'] != _quickModeEvent ||
        data.containsKey('turnResourceSpends') ||
        (data['id'] is! String ||
            !('${data['id']}').startsWith('eiva-turn:') ||
            ('${data['id']}').length > 160) ||
        data['encounterId'] != selectedMasterInitiativeGroupId ||
        !validPermissionSender(data)) {
      return;
    }
    final tag = '${data['senderTag'] ?? ''}';
    if (tag.isEmpty ||
        data['sourceTag'] != tag ||
        data['targetTag'] != tag ||
        data['sourceFightInstance'] != data['targetFightInstance']) {
      return;
    }
    if (data['intent'] == 'guard') {
      final idx = masterInitiativeTokens.indexWhere(
        (t) =>
            publicInitiativeSourceTag(t) == tag &&
            t['fightInstanceId'] == data['targetFightInstance'] &&
            !masterInitiativeTokenIsTemporary(t),
      );
      if (idx < 0) return;
      final guard = _currentGuard(masterInitiativeTokens[idx]);
      if (guard == null || guard != data['guard']) return;
      _removeGuard(masterInitiativeTokens[idx]);
      return;
    }
    final key = _masterQuickKey;
    if (key == null ||
        data['intent'] != 'pass' ||
        tag != key.tag ||
        data['sourceFightInstance'] != key.actorFight ||
        data['round'] != key.round ||
        data['activeIndex'] != key.slot ||
        data['passRevision'] != key.revision) {
      return;
    }
    _passLocally(key);
  }

  Future<bool> _sendTurnIntent(
    String tag,
    String encounter,
    String fight,
    Map<String, dynamic> body,
  ) async {
    final service = realtimeService;
    if (service == null ||
        !service.isConnected ||
        !controlsOnlineCombatSheet(tag) ||
        tag != sheetTagAt(schedaCorrente) ||
        realtimeIsMasterRole ||
        fight.isEmpty) {
      return false;
    }
    final destination = _eivaGroup(encounter)?['fightInstanceId'];
    try {
      return await service.sendCombatEvent(
        'combat_help',
        permissionEnvelope({
          'id': 'eiva-turn:${DateTime.now().microsecondsSinceEpoch}:$tag',
          'helpMode': _quickModeEvent,
          'kind': 'help',
          'encounterId': encounter,
          'sourceTag': tag,
          'targetTag': tag,
          'sourceFightInstance': fight,
          'targetFightInstance': fight,
          if (destination != null && destination != fight)
            'encounterFightInstance': destination,
          ...body,
        }),
      );
    } catch (_) {
      return false;
    }
  }

  void _removeGuard(Map<String, dynamic> token) {
    if (token.remove(_quickGuard) == null) return;
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  _GuardKey _guardKey(String tag, String encounter, String mark) => (
    account: OculumAuthService.instance.state.userId,
    campaign: activeCampaignId,
    scope: permissionScope,
    tag: tag,
    encounter: encounter,
    mark: mark,
  );

  String? _guardFor(String tag, String encounter) {
    if (tag.isEmpty || onlineCombatEncounterId != encounter) return null;
    final tokens = onlineCombatTokens().where(
      (t) =>
          onlineCombatTokenTag(t) == tag &&
          !masterInitiativeTokenIsTemporary(t) &&
          t['outsideFight'] != true &&
          !masterInitiativeTokenIsDead(t),
    );
    if (tokens.length != 1) return null;
    final mark = _currentGuard(tokens.single);
    if (mark == null ||
        _spentGuards.containsKey(_guardKey(tag, encounter, mark))) {
      return null;
    }
    // A proposed attack can disappear before it becomes a real attack.
    // Reserve its bonus until confirmation, without spending it on cancel.
    if (onlineCombatRequests.values.any(
      (r) =>
          r[_draftQuickGuard] == mark &&
          r['opposedRollDraft'] == true &&
          r['status'] == 'pending' &&
          r['targetTag'] == tag &&
          r['scope'] == permissionScope &&
          r['encounterId'] == encounter &&
          _onlineCombatFightIsCurrent(r),
    )) {
      return null;
    }
    return mark;
  }

  void _useGuard(String tag, String encounter, String mark) {
    if (_guardFor(tag, encounter) != mark) return;
    _spentGuards[_guardKey(tag, encounter, mark)] = _GuardDelivery();
    if (_spentGuards.length > 256) _spentGuards.remove(_spentGuards.keys.first);
    aggiungiLog(
      t(
        '[PARATA] Prima parata con +25% alla CM.',
        '[PARRY] First parry with +25% CM.',
      ),
    );
    if (_quickAuthority && selectedMasterInitiativeGroupId == encounter) {
      final match = masterInitiativeTokens
          .where(
            (t) =>
                publicInitiativeSourceTag(t) == tag && _currentGuard(t) == mark,
          )
          .firstOrNull;
      if (match != null) _removeGuard(match);
    } else {
      unawaited(_retryGuardDelivery());
    }
  }

  // Reuse the game's normal reconnect/replay cycle. A receipt can only
  // clear the very same guard on the owner's current sheet. A new marker,
  // another campaign or a missing guard automatically ends retries.
  Future<void> _retryGuardDelivery() async {
    if (!mounted ||
        _spentGuards.isEmpty ||
        realtimeService?.isConnected != true ||
        realtimeIsMasterRole) {
      return;
    }
    final tag = sheetTagAt(schedaCorrente);
    final encounter = onlineCombatEncounterId;
    if (tag.isEmpty || encounter.isEmpty) return;
    final matches = onlineCombatTokens().where(
      (t) =>
          onlineCombatTokenTag(t) == tag &&
          !masterInitiativeTokenIsTemporary(t) &&
          t['outsideFight'] != true &&
          _currentGuard(t) != null,
    );
    if (matches.length != 1) return;
    final token = matches.single;
    final mark = _currentGuard(token)!;
    final record = _spentGuards[_guardKey(tag, encounter, mark)];
    if (record == null || record.sending || record.attempts >= 6) return;
    record.sending = true;
    record.attempts++;
    try {
      await _sendTurnIntent(tag, encounter, '${token['fightInstanceId']}', {
        'intent': 'guard',
        'guard': mark,
      });
    } finally {
      record.sending = false;
    }
  }
}

// The client only counts down a copy of the value supplied by the Master.
// Reaching zero on this ticker never ends a turn, emits a packet or grants CM.
class _RemoteTurnTime extends StatefulWidget {
  const _RemoteTurnTime({
    super.key,
    required this.remaining,
    required this.paused,
  });
  final int remaining;
  final bool paused;
  @override
  State<_RemoteTurnTime> createState() => _RemoteTurnTimeState();
}

class _RemoteTurnTimeState extends State<_RemoteTurnTime> {
  Timer? timer;
  late int seconds;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    timer?.cancel();
    seconds = widget.remaining.clamp(0, _quickSeconds);
    if (widget.paused || seconds == 0) return;
    final start = seconds;
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => seconds = max(0, start - t.tick));
      if (seconds == 0) t.cancel();
    });
  }

  @override
  void didUpdateWidget(_RemoteTurnTime old) {
    super.didUpdateWidget(old);
    if (old.paused != widget.paused ||
        widget.remaining < seconds ||
        old.remaining != widget.remaining && widget.paused) {
      _load();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _TurnDigits((seconds: seconds, paused: widget.paused));
}

class _TurnDigits extends StatelessWidget {
  const _TurnDigits(this.reading);
  final _QuickReading reading;
  @override
  Widget build(BuildContext context) {
    final remaining = reading.seconds;
    final urgent = remaining <= 15 && !reading.paused;
    final color = urgent ? const Color(0xffffa68c) : const Color(0xff9bf4d8);
    final digits =
        '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}';
    return Semantics(
      label: reading.paused
          ? 'Tempo in pausa'
          : 'Tempo restante $remaining secondi',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            reading.paused ? Icons.pause_circle_outline : Icons.timer_outlined,
            color: color,
            size: 17,
          ),
          const SizedBox(width: 4),
          Text(
            digits,
            key: const ValueKey('eiva_quick_time'),
            style: TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

extension _EivaTurnStrip on _EivaViewState {
  Future<void> _confirmPass(_QuickKey key, String name) async {
    if (!valid || _passing == key) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) {
        if (!_panels.track(dialog)) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: updates,
          builder: (context, _) {
            final current = valid ? h._eivaGroup(a.encounter) : null;
            if (current == null ||
                h._quickKey(current, local: a.local) != key ||
                !_canPass(key) ||
                h._quickBusy(key)) {
              final route = ModalRoute.of(dialog);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (route != null && route.isActive) {
                  route.navigator?.removeRoute(route);
                }
              });
              return const SizedBox.shrink();
            }
            return AlertDialog(
              scrollable: true,
              title: Text(
                h.t('Passare il turno di $name?', 'Pass the turn for $name?'),
              ),
              content: Text(
                h.t(
                  'Rinunci all’Azione. Solo la prima parata prima del prossimo turno ha +25% alla CM. Il bonus non si accumula.',
                  'Give up this Action for +25% CM on the first parry before the next turn. This bonus does not stack.',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog, false),
                  child: Text(h.t('Annulla', 'Cancel')),
                ),
                FilledButton(
                  key: const ValueKey('eiva_pass_confirm'),
                  style: oculumFightActionStyle(),
                  onPressed: () => Navigator.pop(dialog, true),
                  child: Text(h.t('Passa', 'Pass')),
                ),
              ],
            );
          },
        );
      },
    );
    if (accepted != true || !valid || _passing == key) return;
    final group = h._eivaGroup(a.encounter);
    if (group == null ||
        h._quickKey(group, local: a.local) != key ||
        !_canPass(key) ||
        h._quickBusy(key)) {
      return;
    }
    if (a.local) {
      h._passLocally(key);
      return;
    }
    _markPendingPass(key);
    final delivered = await h
        ._sendTurnIntent(key.tag, key.encounter, key.actorFight, {
          'intent': 'pass',
          'round': key.round,
          'activeIndex': key.slot,
          'passRevision': key.revision,
        });
    if (!mounted || !valid || _passing != key) return;
    if (!delivered) {
      _markPendingPass(null);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            h.t(
              'Richiesta non consegnata. Il tuo turno resta invariato.',
              'The request was not delivered. Your turn is unchanged.',
            ),
          ),
        ),
      );
    }
  }

  bool _canPass(_QuickKey key) {
    if (key.encounter != a.encounter || key.fight != a.instance) return false;
    if (a.local) {
      if (!a.master || !h._quickAuthority) return false;
      final t = h.masterInitiativeTokens[key.slot];
      final own =
          oculumSameSheetIdentity(key.tag, a.owner) &&
          h.controlsOnlineCombatSheet(key.tag);
      // A Master may use local creatures, not pass for a remote player.
      final sheet = h.localSheetIndexForOculumTag(key.tag);
      final localCreature =
          sheet >= 0 &&
          !readBoolValue(h.schedePersonaggio[sheet]['realtimeSharedSheet']) &&
          (h.faunaTokenIsMonster(t) ||
              const {'npc', 'png'}.contains('${t['type']}'.toLowerCase()));
      return own || localCreature;
    }
    return key.tag == a.owner &&
        h.sheetIsOwnLocalSheetAt(h.schedaCorrente) &&
        h.controlsOnlineCombatSheet(a.owner) &&
        h.realtimeService?.isConnected == true;
  }

  Widget? _pace(
    Map<String, dynamic> group,
    Map<String, Map<String, dynamic>> visible,
  ) {
    final key = h._quickKey(group, local: a.local);
    final canPass =
        key != null &&
        visible.containsKey(key.tag) &&
        _canPass(key) &&
        !h._quickBusy(key);
    final master = a.master && a.local && h._quickSession?.fight == a.instance;
    final clock = master && h._quickClock?.session == h._quickSession
        ? h._quickClock
        : null;
    final remote = (!a.local && group['quickMode'] is Map)
        ? group['quickMode'] as Map
        : null;
    final guard =
        visible.containsKey(a.owner) &&
        h._guardFor(a.owner, a.encounter) != null;
    if (!master && !canPass && remote == null && !guard) return null;
    final waiting = _passing == key && _passing != null;
    final on = clock != null || remote != null;
    Widget fit(Widget child) => Flexible(
      child: FittedBox(fit: BoxFit.scaleDown, child: child),
    );
    final controls = SizedBox(
        height: 40,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (master)
              fit(
                TextButton.icon(
                  key: const ValueKey('eiva_quick_toggle'),
                  style: TextButton.styleFrom(
                    foregroundColor: on
                        ? const Color(0xff9bf4d8)
                        : const Color(0xffe6c982),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () {
                    if (valid) h._toggleQuickClock(a);
                  },
                  icon: Icon(
                    on ? Icons.timer_off_outlined : Icons.timer_outlined,
                    size: 17,
                  ),
                  label: Text(
                    on
                        ? h.t('Disattiva', 'Turn off')
                        : h.t('Rapida · 90 s', 'Quick · 90 s'),
                  ),
                ),
              ),
            if (master)
              fit(h._monsterSwitch(a, group)),
            if (master)
              fit(_monsterPilot.control(group)),
            if (clock != null)
              fit(
                ValueListenableBuilder<_QuickReading>(
                  valueListenable: clock.reading,
                  builder: (_, reading, _) => _TurnDigits(reading),
                ),
              ),
            if (remote != null)
              fit(
                _RemoteTurnTime(
                  key: ValueKey((
                    a.instance,
                    group['round'],
                    group['activeIndex'],
                    group['passRevision'],
                    remote['revision'],
                  )),
                  remaining: readIntValue(remote['remaining']),
                  paused: remote['paused'] == true,
                ),
              ),
            if (guard)
              fit(
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Tooltip(
                    message: h.t(
                      'Prima parata prima del prossimo turno',
                      'First parry before your next turn',
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          color: Color(0xff97dafa),
                          size: 17,
                        ),
                        Text(
                          ' +25% CM',
                          key: ValueKey('eiva_pass_guard'),
                          style: TextStyle(
                            color: Color(0xff97dafa),
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (canPass)
              fit(
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: OutlinedButton.icon(
                    key: const ValueKey('eiva_pass'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xfff0d7a1),
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      side: const BorderSide(color: Color(0xff867446)),
                    ),
                    onPressed: waiting
                        ? null
                        : () => _confirmPass(
                            key,
                            project(visible[key.tag]!, group).name,
                          ),
                    icon: Icon(
                      waiting
                          ? Icons.hourglass_empty
                          : Icons.last_page_outlined,
                      size: 17,
                    ),
                    label: Text(
                      waiting
                          ? h.t('In attesa', 'Pending')
                          : h.t('Passa', 'Pass'),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    return Material(
      color: const Color(0xff061d25),
      child: master ? h._monsterDecision(controls) : controls,
    );
  }
}
