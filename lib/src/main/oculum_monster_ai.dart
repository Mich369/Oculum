part of '../../main.dart';

extension _OculumMonsterMind on _OculumHomePageState {
  MonsterTactics _monsterMind(
    Map<String, dynamic> actor,
    Iterable<Map<String, dynamic>> rivals,
  ) {
    final pt =
        oculumTokenDisplayTotalPower(actor) ??
        scoutPowerReserveForActiveSheet().total;
    return MonsterTactics.read(
      power: pt,
      normalizeElement: oculumNormalizeElementId,
      scope: permissionScope,
      encounter: selectedMasterInitiativeGroupId,
      actor: publicInitiativeSourceTag(actor),
      instance: '${actor['fightInstanceId'] ?? ''}',
      rivals: {
        for (final rival in rivals)
          if (_monsterVisibleTarget(rival) &&
              _attackTokenIsOpponent(rival, combatParticipantTeamId(actor)))
            onlineCombatTokenTag(rival): '${rival['fightInstanceId']}',
      },
      events: onlineCombatRequests.entries
          .where((e) => e.key == e.value['id'])
          .map((e) => e.value),
    );
  }

  int _monsterCostShare(Map<String, int> cost) {
    var pressure = 0;
    for (final entry in cost.entries) {
      final left = artSkillCostResourceAvailable(entry.key);
      pressure = max(pressure, entry.value * 100 ~/ max(1, left));
    }
    return pressure;
  }

  bool _monsterRecentlyApplied(
    String actor,
    String target,
    OculumStructuredEffect effect,
    int duration,
  ) {
    if (effect.id.isEmpty) return false;
    return onlineCombatRequests.values.any(
      (r) =>
          r['sourceTag'] == actor &&
          r['targetTag'] == target &&
          r['scope'] == permissionScope &&
          r['encounterId'] == selectedMasterInitiativeGroupId &&
          r['status'] == 'resolved' &&
          const {'reduced', 'full'}.contains(r['outcome']) &&
          r['closedForFightRestart'] != true &&
          r['focusRound'] is int &&
          masterInitiativeRound >= r['focusRound'] &&
          masterInitiativeRound - r['focusRound'] < duration &&
          r['sourceFightInstance'] != null &&
          r['targetFightInstance'] != null &&
          _onlineCombatFightIsCurrent(r) &&
          r['effects'] is List &&
          (r['effects'] as List).whereType<Map>().any(
            (e) => e['id'] == effect.id,
          ),
    );
  }
}

// The order is scoped to the live Master view. It is intentionally not a
// campaign flag, network command or controller on any player's sheet.
typedef _MonsterTask = ({
  String actor,
  String instance,
  String? defense,
  String? source,
  String? sourceInstance,
  _QuickKey? action,
  bool draft,
  bool finalRoll,
  int round,
  int slot,
  int revision,
});

class _MonsterControl {
  _MonsterControl(this.anchor, this.task);
  final _EivaAnchor anchor;
  final _MonsterTask task;
  final done = Completer<void>();
}

final _monsterControl = Expando<_MonsterControl>();

extension _MonsterOrders on _OculumHomePageState {
  // A defense may save its receipt before the damage animation has finished.
  // Persist the user's selected sheet index, not the temporary defender.
  int get _monsterSelectedSheet {
    final work = _monsterControl[this];
    if (work == null ||
        work.anchor.campaignTransition != _campaignTransitionToken ||
        work.anchor.campaign != activeCampaignId ||
        sheetTagAt(schedaCorrente) != work.task.actor) {
      return schedaCorrente;
    }
    final original = localSheetIndexForOculumTag(work.anchor.owner);
    return original >= 0 ? original : schedaCorrente;
  }

  // A local, started Creator training is still marked Master-only until
  // published. Never treat a connected draft, a recovered turn order or
  // an ordinary private preparation as a shared, playable encounter.
  bool get _controlsMonsterOrders {
    final group = _activeQuickGroup;
    if (group == null) return false;
    if (!_isPrivateTurnOrder(group)) return _controlsMonsterTurn;
    return !_hasCampaignRoom &&
        _quickAuthority &&
        !realtimeUsesSameAccountMaster &&
        !appOculumInBackground &&
        isMasterOnlyDraft(group) &&
        group[_recoveredPrivate] != true &&
        group['trainingMode'] == true;
  }

  bool _monsterSession(_EivaAnchor anchor, {String? actingAs}) {
    final g = _activeQuickGroup;
    return mounted &&
        anchor.local &&
        anchor.master &&
        anchor.staff &&
        _controlsMonsterOrders &&
        _quickSession?.fight == anchor.instance &&
        g != null &&
        g['id'] == anchor.encounter &&
        sheetTagAt(schedaCorrente) == (actingAs ?? anchor.owner) &&
        _eivaIdentity(
              anchor.encounter,
              g,
              masterInitiativeTokens,
              anchor.owner,
            ) ==
            anchor;
  }

  Map<String, dynamic>? _monsterToken(String tag) => masterInitiativeTokens
      .where((t) => onlineCombatTokenTag(t) == tag)
      .singleOrNull;

  bool _monsterDefenseIsCurrent(Map<String, dynamic> request) {
    final work = _monsterControl[this];
    return work != null &&
        work.task.source == request['sourceTag'] &&
        work.task.actor == request['targetTag'] &&
        work.task.sourceInstance == request['sourceFightInstance'] &&
        work.task.instance == request['targetFightInstance'] &&
        work.task.defense == request['id'] &&
        _monsterSession(work.anchor, actingAs: work.task.actor) &&
        _monsterIncoming(work.anchor, request);
  }

  bool _monsterIncoming(_EivaAnchor anchor, Map<String, dynamic> request) {
    final tag = request['targetTag'];
    final id = request['id'];
    if (tag is! String ||
        tag.isEmpty ||
        id is! String ||
        id.isEmpty ||
        !identical(onlineCombatRequests[id], request) ||
        request['sourceTag'] is! String ||
        request['sourceFightInstance'] is! String ||
        request['targetFightInstance'] is! String ||
        !_pendingMonsterDefense(anchor, tag, request) ||
        request['closedForFightRestart'] == true ||
        request['historicalFx'] == true ||
        request['suppressFx'] == true ||
        !const {null, 'attack'}.contains(request['kind']) ||
        request['attack'] is! int ||
        request['firstDefense'] != null ||
        request['defenseRetryApproved'] == true ||
        request['opposedRollDraft'] == true &&
            request['opposedRollDefenseReply'] != null) {
      return false;
    }
    final actor = _monsterToken(tag);
    final source = _monsterToken('${request['sourceTag'] ?? ''}');
    return actor != null &&
        source != null &&
        _controlledMonster(actor) &&
        _monsterVisibleTarget(source) &&
        _attackTokenIsOpponent(source, combatParticipantTeamId(actor)) &&
        request['sourceFightInstance'] == source['fightInstanceId'] &&
        request['targetFightInstance'] == actor['fightInstanceId'] &&
        '${actor['fightInstanceId'] ?? ''}'.isNotEmpty;
  }

  _MonsterTask? _monsterNext(_EivaAnchor anchor) {
    if (!_monsterSession(anchor) ||
        _monsterControl[this] != null ||
        _piovraRemoteDamage[this] != null ||
        _activeOpposedAttackReviews.isNotEmpty ||
        sheetRollReview != null ||
        _executionInProgressForMonster ||
        !sheetIsOwnLocalSheetAt(schedaCorrente)) {
      return null;
    }
    final round = masterInitiativeRound;
    final slot = masterInitiativeActiveIndex;
    final revision = readIntValue(_activeQuickGroup?['passRevision']);
    // Resolve outstanding attacks before offering a new Action. Never answer
    // a review, retake a roll or resolve a player decision on their behalf.
    var pending = false;
    for (final request in onlineCombatRequests.values) {
      if (request['scope'] != anchor.scope ||
          request['encounterId'] != anchor.encounter ||
          request['status'] != 'pending' ||
          request['closedForFightRestart'] == true ||
          !_onlineCombatFightIsCurrent(request)) {
        continue;
      }
      if (_monsterIncoming(anchor, request)) {
        return (
          actor: request['targetTag'] as String,
          instance: request['targetFightInstance'] as String,
          defense: request['id'] as String,
          source: request['sourceTag'] as String,
          sourceInstance: request['sourceFightInstance'] as String,
          action: null,
          round: round,
          slot: slot,
          revision: revision,
          draft: request['opposedRollDraft'] == true,
          finalRoll: request['opposedRollFinal'] == true,
        );
      }
      if (request['attack'] != null ||
          request['opposedRollDraft'] == true ||
          request['kind'] == 'attack' ||
          _pendingEscape(request)) {
        pending = true;
      }
    }
    final key = _masterQuickKey;
    if (pending || key == null || _quickBusy(key)) return null;
    final actor = masterInitiativeTokens[key.slot];
    if (!_controlledMonster(actor) ||
        actor['fightInstanceId'] != key.actorFight ||
        !masterInitiativeTokens.any(
          (t) =>
              _monsterVisibleTarget(t) &&
              _attackTokenIsOpponent(t, combatParticipantTeamId(actor)),
        )) {
      return null;
    }
    return (
      actor: key.tag,
      instance: key.actorFight,
      defense: null,
      source: null,
      sourceInstance: null,
      action: key,
      round: round,
      slot: slot,
      revision: revision,
      draft: false,
      finalRoll: false,
    );
  }

  bool get _executionInProgressForMonster =>
      onlineCombatResolving.isNotEmpty ||
      pawnPendingDamage.isNotEmpty ||
      executingCombatCommand != null ||
      combatSupportTargeting;

  bool _playMonsterAction(_QuickKey key) {
    final stamp = '${key.actorFight}:${key.round}:${key.revision}';
    final id = '$_monsterReactionId$stamp:${key.tag}:azione';
    if (_masterQuickKey != key ||
        id.length > 160 ||
        onlineCombatRequests.containsKey(id) ||
        _quickBusy(key) ||
        !_controlledMonster(masterInitiativeTokens[key.slot])) {
      return false;
    }
    final result = _monsterPlay(key.slot, stamp, action: key);
    if (result == null) return false;
    if (result.guard) return _passLocally(key);
    _finishMonsterReactions(result, action: true);
    advanceMasterInitiativeAfterAction(key.tag);
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
    return true;
  }

  String? _monsterDefenseChoice(
    Map<String, dynamic> actor,
    Map<String, dynamic> request,
  ) {
    final mental =
        request['referenceMadnessWave'] == true || isLusierDerision(request);
    final tag = publicInitiativeSourceTag(actor);
    final parry = cm();
    final ready = _guardFor(tag, selectedMasterInitiativeGroupId) != null;
    final options = <String, int>{
      if (!mental)
        'cm':
            parry -
            fractureRollPenalty('CM') +
            (ready ? max(0, parry) ~/ 4 : 0) +
            max(0, readIntValue(request['posteaCmBonus'])),
      if (mental) 'volonta': volontaTotale(),
      for (final stat in hiddenEyeStats)
        if (combatDefenseRollIds.contains(stat.id) &&
            oculumCombatSubtraitSelectable(stat) &&
            const {'riflessi', 'strategia', 'resistenza'}.contains(stat.id) &&
            (!mental || stat.id == 'resistenza'))
          stat.id:
              hiddenEyeTotal(stat) +
              hiddenEyeStatRollQuickBonus(stat) +
              tiroGlobaleBonus(),
    };
    return _monsterMind(actor, masterInitiativeTokens).defense(
      options,
      rival: '${request['sourceTag']}',
      attack: '${request['choice'] ?? ''}',
      element:
          request['element'] is String &&
              (request['element'] as String).isNotEmpty
          ? oculumNormalizeElementId(request['element'] as String)
          : '',
    );
  }

  Future<bool> _playMonsterDefense(_MonsterControl work) async {
    final task = work.task;
    final anchor = work.anchor;
    final id = task.defense!;
    final tag = task.actor;
    final index = localSheetIndexForOculumTag(tag);
    if (index < 0 ||
        !sheetIsOwnLocalSheetAt(index) ||
        _monsterControl[this] != null ||
        _monsterNext(anchor) != task) {
      return false;
    }
    _monsterControl[this] = work;
    final switchSheet = index != schedaCorrente;
    try {
      if (switchSheet) {
        salvaSchedaCorrenteInMemoria();
        final global = catturaImpostazioniGlobali();
        schedaCorrente = index;
        caricaStatoDaJson(schedePersonaggio[index]);
        ripristinaImpostazioniGlobali(global);
      }
      final request = onlineCombatRequests[id];
      final actor = _monsterToken(tag);
      bool authorized() =>
          _monsterSession(anchor, actingAs: tag) &&
          _eivaRoute?.isActive == true &&
          actor != null &&
          _controlledMonster(actor) &&
          request != null &&
          _pendingDefenseHere(request) &&
          request['sourceTag'] == task.source &&
          request['sourceFightInstance'] == task.sourceInstance &&
          request['targetFightInstance'] == task.instance;
      if (actor == null ||
          request == null ||
          !authorized() ||
          !_monsterIncoming(anchor, request) ||
          !_monsterCanSpend() ||
          _necthrallDefenseOffer(request) > 0) {
        return false;
      }
      if (task.finalRoll && request['opposedRollDefenseReply'] != null) {
        await _finishOpposedDefense(request);
      } else {
        final choice = _monsterDefenseChoice(actor, request);
        if (choice == null || aculotideDodgeBonus(choice) > 0) return false;
        await defendOnlineAttack(request, choice, automaticMonster: true);
      }
      // The first defense is free. Do not silently spend a second reaction
      // or decide a reroll for a player. Keep the actual first result.
      if (request['firstDefense'] is int &&
          authorized() &&
          request['defenseRetryApproved'] != true &&
          onlineCombatResolving.add(id)) {
        try {
          await applyResolvedOnlineDefense(
            request,
            '${request['firstDefenseChoice']}',
            readIntValue(request['firstDefense']),
            defenseNatural: readIntValue(request['firstDefenseNatural']),
          );
        } finally {
          onlineCombatResolving.remove(id);
        }
      }
      return request['status'] == 'resolved' ||
          request['opposedRollDefenseReply'] != null;
    } finally {
      try {
        if (switchSheet &&
            mounted &&
            anchor.campaignTransition == _campaignTransitionToken &&
            anchor.campaign == activeCampaignId &&
            sheetTagAt(schedaCorrente) == tag) {
          salvaSchedaCorrenteInMemoria();
          final owner = localSheetIndexForOculumTag(anchor.owner);
          if (owner >= 0 && sheetIsOwnLocalSheetAt(owner)) {
            final global = catturaImpostazioniGlobali();
            schedaCorrente = owner;
            caricaStatoDaJson(schedePersonaggio[owner]);
            ripristinaImpostazioniGlobali(global);
          }
        }
      } finally {
        if (identical(_monsterControl[this], work)) {
          _monsterControl[this] = null;
        }
        work.done.complete();
        if (mounted) notifyActiveSheetSummaryChanged();
      }
    }
  }
}

/// The Master can request a single decision or enable a driver for this
/// view only. Nothing here survives closing the fight or changing role.
class _MonsterPilot {
  _MonsterPilot(this.view);
  final _EivaViewState view;
  _OculumHomePageState get h => view.h;
  _EivaAnchor get a => view.a;
  bool enabled = false;
  bool busy = false;
  Timer? _timer;
  _MonsterTask? _planned;
  _MonsterTask? _attempted;
  Widget? _field;

  void dispose() {
    enabled = false;
    _timer?.cancel();
    _field = null;
  }

  bool get _eligible => view.valid && h._monsterSession(a);
  bool get _front =>
      _eligible && ModalRoute.of(view.context)?.isCurrent == true;
  void _update() {
    if (view.mounted && h.mounted) h._eivaRevision.value++;
  }

  // Keep the stage mounted while the official damage engine briefly owns
  // a different controller set. Refuse this exception for any other change.
  Widget? get held {
    final active = _monsterControl[h];
    if (!busy ||
        active == null ||
        active.anchor != a ||
        _field == null ||
        !h._monsterSession(a, actingAs: active.task.actor)) {
      return null;
    }
    return _wrap(_field!);
  }

  Widget _wrap(Widget child) => PopScope(
    canPop: !busy,
    child: AbsorbPointer(absorbing: busy, child: child),
  );

  Widget display(Widget child) {
    if (!a.local || !a.master || !a.staff) return child;
    _field = child;
    if (enabled && !busy) _schedule();
    return _wrap(child);
  }

  void _schedule() {
    if (!_eligible || !enabled || busy) return;
    final step = h._monsterNext(a);
    if (step == _planned && _timer?.isActive == true) return;
    _timer?.cancel();
    _planned = step;
    if (step == null || step == _attempted) return;
    _timer = Timer(const Duration(milliseconds: 1100), () {
      _planned = null;
      if (!enabled || !_eligible || busy) return;
      if (_front && h._monsterNext(a) == step) {
        unawaited(_perform(step));
      } else {
        _schedule();
      }
    });
  }

  Future<void> _perform(_MonsterTask step) async {
    if (busy || !_front || h._monsterNext(a) != step) return;
    _timer?.cancel();
    busy = true;
    _attempted = step;
    final displayContext = view.context;
    _update();
    try {
      final success = step.action != null
          ? h._playMonsterAction(step.action!)
          : await h._playMonsterDefense(_MonsterControl(a, step));
      if (!success && _eligible && displayContext.mounted) {
        ScaffoldMessenger.maybeOf(displayContext)?.showSnackBar(
          SnackBar(
            content: Text(
              h.t(
                'Serve una scelta del Master.',
                'A Master decision is required.',
              ),
            ),
          ),
        );
      }
    } finally {
      busy = false;
      _update();
    }
  }

  Widget control(Map<String, dynamic> group) {
    final training = group['trainingMode'] == true;
    final available = _eligible;
    return PopupMenuButton<({bool toggle, _MonsterTask? step})>(
      enabled: available && !busy,
      key: const ValueKey('eiva_monster_mind'),
      tooltip: h.t('Strategia dei mostri', 'Monster tactics'),
      onSelected: (order) {
        if (!_front || busy) return;
        if (order.toggle) {
          enabled = !enabled;
          _attempted = null;
          _timer?.cancel();
          _update();
        } else if (order.step != null) {
          unawaited(_perform(order.step!));
        }
      },
      itemBuilder: (_) {
        final next = _eligible ? h._monsterNext(a) : null;
        return [
          PopupMenuItem(
            key: const ValueKey('monster_mind_once'),
            enabled: next != null,
            value: (toggle: false, step: next),
            child: Text(
              next == null
                  ? h.t('Nessuna mossa disponibile', 'No available move')
                  : next.defense != null
                  ? h.t(
                      'Scegli e tira una difesa',
                      'Choose and roll one defense',
                    )
                  : h.t('Gioca una sola Azione', 'Play one Action'),
            ),
          ),
          PopupMenuItem(
            key: const ValueKey('monster_mind_toggle'),
            value: (toggle: true, step: null),
            child: Text(
              enabled
                  ? h.t('Riprendi il controllo', 'Resume manual control')
                  : training
                  ? h.t(
                      'Allena i mostri in automatico',
                      'Train monsters automatically',
                    )
                  : h.t(
                      'Attiva Azioni e Difese dei mostri',
                      'Enable monster Actions and Defenses',
                    ),
            ),
          ),
          PopupMenuItem(
            enabled: false,
            child: Text(
              training
                  ? h.t(
                      'Solo i mostri del Master. L’allenamento usa e aggiorna le schede selezionate.',
                      'Only the Master’s monsters. Training uses and updates the selected sheets.',
                    )
                  : h.t(
                      'Solo i mostri del Master, finché la visuale resta aperta. I PG decidono sempre per sé.',
                      'Only the Master’s monsters, while this view is open. Players always choose their own moves.',
                    ),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ];
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.psychology_outlined,
              size: 19,
              color: enabled
                  ? const Color(0xff9bf4d8)
                  : const Color(0xffe6c982),
            ),
            Text(
              enabled ? h.t(' IA attiva', ' AI on') : h.t(' IA', ' AI'),
              style: TextStyle(
                color: enabled
                    ? const Color(0xff9bf4d8)
                    : const Color(0xffe6c982),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
