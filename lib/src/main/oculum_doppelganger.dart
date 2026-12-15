part of '../../main.dart';

const _doppelKey = 'doppelgangerForm';

int oculumDoppelgangerDifficulty(int level, int targetLevel) =>
    min(20, 5 + max(0, targetLevel - level));

int oculumDoppelgangerReturnHp(int savedHp, {required bool broken}) =>
    max(1, broken ? savedHp * 3 ~/ 4 : savedHp);

int? oculumDoppelgangerMaximum(Object? runtime) {
  final form = runtime is Map ? runtime[_doppelKey] : null;
  if (form is! Map ||
      form['active'] != true ||
      readIntValue(form['previousHp']) < 1 ||
      readIntValue(form['previousMax']) < 1) {
    return null;
  }
  final maximum = readIntValue(form['copiedMax']);
  return maximum > 0 ? maximum : null;
}

typedef _DoppelTarget = ({
  String tag,
  String name,
  int hp,
  int maximum,
  int dc,
});

extension _OculumDoppelganger on _OculumHomePageState {
  Map? _doppelFormAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return null;
    final runtime = schedePersonaggio[index]['planarRuntime'];
    final form = runtime is Map ? runtime[_doppelKey] : null;
    return form is Map ? form : null;
  }

  String? _doppelFight() {
    if (!fantasyLineages.contains('doppelganger') ||
        outsideFight ||
        !currentCombatIsActive() ||
        hpCorrenti() <= 0 ||
        _sharedTurnReconnecting ||
        isMountedInMecha ||
        personaggioSvenuto ||
        personaggioCaduto ||
        _doppelFormAt(schedaCorrente)?['active'] == true) {
      return null;
    }
    final owner = sheetTagAt(schedaCorrente);
    if (!controlsOnlineCombatSheet(owner)) return null;
    final board = referenceTurnEncounter();
    final tokens = onlineCombatTokens();
    final active = readIntValue(board['activeIndex'], fallback: -1);
    if (active < 0 || active >= tokens.length) return null;
    final source = tokens[active];
    if (!combatTokenMatchesSheet(source, owner) ||
        source['outsideFight'] == true ||
        !masterInitiativeTokenCanAct(source)) {
      return null;
    }
    final instance = '${source['fightInstanceId'] ?? ''}';
    return instance.isEmpty ||
            _doppelFormAt(schedaCorrente)?['fight'] == instance
        ? null
        : instance;
  }

  Iterable<_DoppelTarget> _doppelTargets(String fight) sync* {
    final owner = sheetTagAt(schedaCorrente);
    final seen = <String>{};
    for (final token in onlineCombatTokens()) {
      final tag = onlineCombatTokenTag(token);
      if (tag.isEmpty ||
          combatTokenMatchesSheet(token, owner) ||
          token['fightInstanceId'] != fight ||
          token['outsideFight'] == true ||
          token['encounterObject'] == true ||
          token['pawnId'] != null ||
          !masterInitiativeTokenCanAct(token)) {
        continue;
      }
      final local = masterInitiativeSheetIndexForToken(token);
      final index = local >= 0 ? local : localSheetIndexForOculumTag(tag);
      if (index == schedaCorrente) continue;
      if (index >= 0 &&
          readBoolValue(
            schedePersonaggio[index]['realtimeRestrictedByMaster'],
          )) {
        continue;
      }
      // Do not infer hidden enemy health from a public initiative token.
      if (index < 0 && token['level'] == null && token['livello'] == null) {
        continue;
      }
      final hp = index >= 0
          ? sheetCurrentHpForDeathAt(index)
          : readIntValue(token['currentHp']);
      final maximum = index >= 0
          ? sheetMaxHpForDeathAt(index)
          : readIntValue(token['maxHp']);
      if (hp < 1 || maximum < hp || !seen.add(tag)) continue;
      final level = index >= 0
          ? sheetCriticalLevelAt(index)
          : masterInitiativeTokenLevel(token);
      yield (
        tag: tag,
        name: oculumReferenceEncounterTokenName(token),
        hp: hp,
        maximum: maximum,
        dc: oculumDoppelgangerDifficulty(activeCriticalLevel(), level),
      );
    }
  }

  Widget doppelgangerPanel() => ListenableBuilder(
    listenable: Listenable.merge([
      activeSheetSummaryRevision,
      diceOverlayRevision,
    ]),
    builder: (_, _) => _doppelPanelBody(),
  );

  Widget _doppelPanelBody() {
    final form = _doppelFormAt(schedaCorrente);
    if (oculumDoppelgangerMaximum(planarState) != null) {
      return Text(
        form?['broken'] == true
            ? 'Doppelganger · Riemergerai al prossimo avanzamento con il 75% della Vita precedente.'
            : 'Doppelganger · Vita copiata da ${form?['name']} · Vita al ritorno ${form?['previousHp']}',
      );
    }
    if (!fantasyLineages.contains('doppelganger')) {
      return const SizedBox.shrink();
    }
    final fight = _doppelFight();
    final owner = sheetTagAt(schedaCorrente);
    final current = onlineCombatTokens()
        .where((t) => combatTokenMatchesSheet(t, owner))
        .firstOrNull;
    final spent =
        form != null &&
        currentCombatIsActive() &&
        current?['fightInstanceId'] != null &&
        form['fight'] == current?['fightInstanceId'];
    if (spent) {
      return Text(
        'Copia Vita · tentativo usato in questa Fight'
        '${form['roll'] == null ? "" : " · ${form['roll']} + ${form['bonus']} contro ${form['dc']}"}',
      );
    }
    return OutlinedButton.icon(
      key: const ValueKey('doppelganger_copy'),
      onPressed: fight == null ? null : () => _copyDoppelganger(fight),
      icon: const Icon(Icons.copy_all),
      label: Text(
        fight == null
            ? 'Copia Vita · una volta per Fight nel tuo turno'
            : 'Copia Vita · d20 + ${max(0, materiaTotale()) ~/ 4}',
      ),
    );
  }

  Future<void> _copyDoppelganger(String fight) async {
    final scope = permissionScope;
    final owner = sheetTagAt(schedaCorrente);
    final encounter = onlineCombatEncounterId;
    if (_doppelFight() != fight) return;
    final round = referenceTurnEncounter()['round'];
    final turn = playerReportedTurn;
    final targets = _doppelTargets(fight).toList();
    final choice = await oculumShowDialogUntilClosed<_DoppelTarget>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Copia la Vita'),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Un tentativo per Fight. A fine Fight recuperi la Vita precedente. Se la copia cade, riemergi dopo un turno con il 75% della Vita precedente.',
            ),
          ),
          if (targets.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nessun bersaglio con Vita e livello visibili.'),
            ),
          for (final target in targets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, target),
              child: Text(
                '${target.name} · ${target.hp}/${target.maximum} Vita · CD ${target.dc}',
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(t('Annulla', 'Cancel')),
          ),
        ],
      ),
    );
    bool valid() =>
        mounted &&
        scope == permissionScope &&
        owner == sheetTagAt(schedaCorrente) &&
        encounter == onlineCombatEncounterId &&
        fight == _doppelFight() &&
        round == referenceTurnEncounter()['round'] &&
        turn == playerReportedTurn &&
        _doppelTargets(fight).contains(choice);
    if (choice == null ||
        !valid() ||
        !await requestUtilitySpend('azione_gratuita') ||
        !valid()) {
      return;
    }
    final roll = Random.secure().nextInt(20) + 1;
    final bonus = max(0, materiaTotale()) ~/ 4;
    final success = roll + bonus >= choice.dc;
    updateOculumHomeUi(() {
      planarState[_doppelKey] = {
        'fight': fight,
        'encounter': encounter,
        'active': success,
        'roll': roll,
        'bonus': bonus,
        'dc': choice.dc,
        if (success) ...{
          'name': choice.name,
          'previousHp': hpCorrenti(),
          'previousMax': maxHp(),
          'copiedMax': choice.maximum,
        },
      };
      if (success) currentHpController.text = '${choice.hp}';
      risultato =
          '[Doppelganger] $roll + $bonus contro ${choice.dc} · ${success ? "Vita copiata" : "Tentativo fallito"}';
      aggiungiLog(risultato);
    });
    salvaSchedaCorrenteInMemoria();
    syncCurrentSheetDeathStateToInitiative();
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
    sendRealtimeHpChanged();
    shareOwnedEncounterSheetsToStaff();
  }

  bool _breakDoppelganger() {
    if (oculumDoppelgangerMaximum(planarState) == null || hpCorrenti() > 0) {
      return false;
    }
    final form = _doppelFormAt(schedaCorrente)!;
    if (form['broken'] != true) {
      form['broken'] = true;
      aggiungiLog('[Doppelganger] La copia cede. Riemergerai dopo un turno.');
      personaggioCaduto = true;
      salvaSchedaCorrenteInMemoria();
      syncCurrentSheetDeathStateToInitiative();
      programmaSalvataggio();
      shareOwnedEncounterSheetsToStaff();
    }
    return true;
  }

  bool _restoreDoppelganger(int index, String fight, {bool turn = false}) {
    final form = _doppelFormAt(index);
    if (form == null ||
        fight.isEmpty ||
        form['fight'] != fight ||
        form['active'] != true) {
      return false;
    }
    final sheet = schedePersonaggio[index];
    if (oculumDoppelgangerMaximum(sheet['planarRuntime']) == null) return false;
    final broken =
        form['broken'] == true || sheetCurrentHpForDeathAt(index) == 0;
    if (turn && !broken) return false;
    final hp = oculumDoppelgangerReturnHp(
      readIntValue(form['previousHp']),
      broken: broken,
    );
    form['active'] = false;
    sheet['derivedMaxHp'] = readIntValue(form['previousMax']);
    sheet['currentHp'] = '$hp';
    sheet['personaggioCaduto'] = false;
    if (index == schedaCorrente) {
      currentHpController.text = '$hp';
      personaggioCaduto = false;
    }
    combatLogFor(
      sheetTagAt(index),
      broken
          ? '[Doppelganger] Riemergi dalle viscere della copia con $hp Vita.'
          : '[Doppelganger] Fine Fight. Recuperi $hp Vita.',
    );
    syncMasterInitiativeTokenDeathFromSheet(index);
    if (index == schedaCorrente) {
      notifyActiveSheetSummaryChanged();
      sendRealtimeHpChanged();
    }
    programmaSalvataggio();
    return true;
  }

  bool _doppelForToken(Map<String, dynamic> token, {bool turn = false}) {
    final fight = '${token['fightInstanceId'] ?? ''}';
    if (fight.isEmpty) return false;
    final index = masterInitiativeSheetIndexForToken(token);
    if (!_restoreDoppelganger(index, fight, turn: turn)) return false;
    if (turn) token['doppelgangerReturned'] = fight;
    return true;
  }

  void _doppelEnd(Map reward) {
    final participants = reward['subtraitFightInstanceIds'];
    if (participants is! Map || '${reward['endedEncounterId'] ?? ''}'.isEmpty) {
      return;
    }
    for (final entry in participants.entries) {
      if (entry.key is! String || entry.value is! String) continue;
      final index = localSheetIndexForOculumTag(entry.key);
      if (_doppelFormAt(index)?['encounter'] == reward['endedEncounterId']) {
        _restoreDoppelganger(index, entry.value);
      }
    }
  }
}

@visibleForTesting
extension OculumDoppelgangerProbe on OculumPerformanceProbe {
  Widget doppelgangerCapabilities() => _state.racialCapabilitiesPanel();
}
