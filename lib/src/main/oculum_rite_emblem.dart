part of '../../main.dart';

// The authoritative turn ledger stays on the participant. It is not a
// reported-turn field, which the player or Master can edit independently.
const _emblemLedgerKey = 'emblemTurnLedger';
const _emblemCyclesKey = 'personalTurnCycles';
const _emblemReceiptsKey = 'emblemRecoveryReceipts';

Map _emblemLedger(Map token) {
  final raw = token[_emblemLedgerKey];
  return raw is Map && raw['fight'] == token['fightInstanceId']
      ? raw
      : const {};
}

int _emblemInitiativeBonus(Map token) =>
    max(0, readIntValue(_emblemLedger(token)['initiative']));

int? _publicEmblemCycles(Map token) {
  if (token['hidden'] == true ||
      token['visible'] == false ||
      token['forgottenByBalena'] == true) {
    return null;
  }
  final ledger = _emblemLedger(token);
  final cycles = readIntValue(ledger['cycles']);
  return ledger['shared'] == true && cycles > 0 ? cycles : null;
}

// A return starts counting at zero. Keep the delivery watermark through
// Role so an owner who missed the final packet can receive the last recovery.
void _clearEmblemTurn(Map token, {Map? group, bool restart = false}) {
  final ledger = _emblemLedger(token);
  final bonus = _emblemInitiativeBonus(token);
  if (bonus > 0) {
    token['initiativeTotal'] = readIntValue(token['initiativeTotal']) - bonus;
    group?['woundedInitiativeOrderPending'] = true;
  }
  token.remove(_emblemLedgerKey);
  if (!restart && readIntValue(ledger['cycles']) > 0) {
    token[_emblemLedgerKey] = {
      'fight': ledger['fight'],
      'cycles': ledger['cycles'],
      if (ledger['shared'] == true) 'shared': true,
    };
  }
}

extension _EmblemArtTurns on _OculumHomePageState {
  bool _hasEmblemAt(int index) {
    if (index == schedaCorrente) return oculumRiteHasEmblem(arti);
    final raw = schedePersonaggio[index]['arti'];
    if (raw is! List) return false;
    return oculumRiteHasEmblem(
      raw.whereType<Map>().map(
        (art) => CharacterArt.fromJson(Map<String, dynamic>.from(art)),
      ),
    );
  }

  void _completeEmblemTurn(Map? group, Map<String, dynamic> token) {
    final fight = '${token['fightInstanceId'] ?? ''}';
    if (group == null ||
        (realtimeService?.isConnected == true &&
            !realtimeIsMasterRole &&
            !_isPrivateTurnOrder(group)) ||
        group['fightStarted'] != true ||
        group['combatEnded'] == true ||
        fight.isEmpty ||
        token['outsideFight'] == true ||
        token['pawnId'] != null ||
        token['meccanioReactionsOnly'] == true ||
        masterInitiativeTokenIsTemporary(token) ||
        !masterInitiativeTokenCanAct(token)) {
      return;
    }
    final before = _emblemLedger(token);
    if (before['board'] == selectedMasterInitiativeGroupId &&
        readIntValue(before['round'], fallback: -1) >= masterInitiativeRound) {
      return;
    }
    final index = masterInitiativeSheetIndexForToken(token);
    if (index < 0) return;
    final shared = readBoolValue(
      schedePersonaggio[index]['realtimeSharedSheet'],
    );
    final eligible = _hasEmblemAt(index);
    // A mirrored sheet may be stale. Announce only a cumulative number of
    // completed six-turn cycles, never Art details, level, HP or Oculum.
    // The owner checks the live Art and applies its own recovery.
    if (!eligible && !shared) return;
    final turns = readIntValue(before['turns']) + 1;
    final bonus = _emblemInitiativeBonus(token);
    final increase = eligible && turns % 3 == 0;
    final reward = turns % 6 == 0;
    final cycles = readIntValue(before['cycles']) + (reward ? 1 : 0);
    token[_emblemLedgerKey] = {
      'fight': fight,
      'board': selectedMasterInitiativeGroupId,
      'round': masterInitiativeRound,
      'turns': turns,
      'cycles': cycles,
      'initiative': bonus + (increase ? 1 : 0),
      if (shared) 'shared': true,
    };
    if (reward && !shared) {
      _applyEmblemCycles(index, fight, cycles);
      syncMasterInitiativeTokenDeathFromSheet(index, participant: token);
    }
    if (increase) {
      // The usual wound refresh preserves the rolled value and queues the
      // sort at the end of the round. Never move the current participant.
      refreshWoundedInitiativeToken(token, sheetIndex: index);
    }
  }

  void _receiveEmblemCycles(Iterable<Map> fights) {
    if (realtimeService?.isConnected != true || realtimeIsMasterRole) return;
    for (final encounter in fights) {
      if (_isPrivateTurnOrder(encounter) ||
          (encounter['campaignId'] != null &&
              encounter['campaignId'] != permissionCampaignId) ||
          (encounter['fightStarted'] != true &&
              encounter['combatEnded'] != true)) {
        continue;
      }
      final tokens = encounter['tokens'];
      if (tokens is! List) continue;
      for (final token in tokens.whereType<Map>()) {
        final cycles = token[_emblemCyclesKey];
        final fight = token['fightInstanceId'];
        final tag = token['sheetTag'] ?? token['id'];
        if (cycles is! int ||
            cycles <= 0 ||
            tag is! String ||
            tag.isEmpty ||
            fight is! String ||
            fight.isEmpty ||
            token['hidden'] == true ||
            token['visible'] == false ||
            !controlsOnlineCombatSheet(tag)) {
          continue;
        }
        final index = localSheetIndexForOculumTag(tag);
        if (index < 0 ||
            readBoolValue(schedePersonaggio[index]['realtimeSharedSheet'])) {
          continue;
        }
        if (_applyEmblemCycles(index, fight, cycles) &&
            index != schedaCorrente) {
          unawaited(
            sendRealtimeSheetToStaffAt(
              index,
              force: true,
              ensureMasterReceipt: true,
            ),
          );
        }
      }
    }
  }

  bool _applyEmblemCycles(int index, String fight, int cycles) {
    final sheet = schedePersonaggio[index];
    final runtime = sheet['planarRuntime'];
    final receipts = runtime is Map ? runtime[_emblemReceiptsKey] : null;
    final seen = receipts is Map ? readIntValue(receipts[fight]) : 0;
    if (cycles <= seen) return false;
    // The receipt belongs to this sheet, including a full-resource pulse.
    // Reloading a snapshot after spending points must not pay it again.
    final active = _hasEmblemAt(index) && sheetCurrentHpForDeathAt(index) > 0;
    if (!active) {
      sheet['planarRuntime'] = <String, dynamic>{
        if (runtime is Map) ...Map<String, dynamic>.from(runtime),
        _emblemReceiptsKey: <String, dynamic>{
          if (receipts is Map) ...Map<String, dynamic>.from(receipts),
          fight: cycles,
        },
      };
      programmaSalvataggio();
      return false;
    }

    final original = schedaCorrente;
    final switching = index != original;
    if (switching) salvaSchedaCorrenteInMemoria();
    final globals = switching ? catturaImpostazioniGlobali() : null;
    try {
      if (switching) {
        schedaCorrente = index;
        caricaStatoDaJson(sheet);
        ripristinaImpostazioniGlobali(globals!);
      }
      planarState[_emblemReceiptsKey] = <String, dynamic>{
        if (receipts is Map) ...Map<String, dynamic>.from(receipts),
        fight: cycles,
      };
      final level = max(0, leggiNumero(livelloController));
      final missing = cycles - seen;
      final beforeHp = hpCorrenti();
      if (beforeHp > 0 && beforeHp < maxHp()) {
        final life = applyConditionHealingAmount(30 + 2 * level);
        writeHealedLife(min(maxHp(), beforeHp + life * missing));
      }
      final beforeOculum = oculumTotale();
      _recoverEmblemOculum(3 + 2 * level, missing);
      aggiungiLog(
        '[EMBLEM ART] Vita +${max(0, hpCorrenti() - beforeHp)} · '
        'Oculum +${max(0, oculumTotale() - beforeOculum)}.',
      );
      if (switching) salvaSchedaCorrenteInMemoria();
    } finally {
      if (switching) {
        schedaCorrente = original;
        caricaStatoDaJson(schedePersonaggio[original]);
        ripristinaImpostazioniGlobali(globals!);
      }
    }
    programmaSalvataggio();
    return true;
  }

  void _recoverEmblemOculum(int perCycle, int cycles) {
    if (isMeccanio || isThunderBot) return;
    final limit = oculumMassimo();
    final stored = currentOculum();
    final sleeping = oculumAddormentato;
    // Apply each missed pulse's own rounding before limiting the total.
    final gain = oculumGainWhileSleeping(perCycle, sleeping: sleeping);
    var high = min(gain * cycles, _currentOculumCapacity - stored);
    if (high <= 0) return;
    // The projected visible value includes bonuses such as the lunar Open.
    // These can make the next point worth more than one, so testing only
    // the raw deficit could exceed the cap. Keep any existing excess intact.
    bool fits(int delta) =>
        oculumTotale(
          storedCurrent: stored + delta,
          ignoreTemporarySuppression: sleeping,
        ) <=
        limit;
    if (!fits(high)) {
      var low = 0;
      while (low < high) {
        final mid = (low + high + 1) ~/ 2;
        if (fits(mid)) {
          low = mid;
        } else {
          high = mid - 1;
        }
      }
    }
    if (high <= 0) return;
    // addOculum performs the sleep reduction itself and checks Vuoto.
    addOculum(sleeping ? high * 2 : high, scheduleSave: false);
    recordCurrentOculumProgress();
  }
}
