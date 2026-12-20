part of '../../main.dart';

// La mod ha Vita, progressi e dadi propri. Un secondo documento Oculus
// inattivo non impedisce di usare la scheda Oculum selezionata dal tavolo.
bool _requiresOculusIIRules(Object? sheet) =>
    sheet is Map &&
    oculusIsV2(sheet['oculusModData']) &&
    '${sheet['activeGameMod'] ?? ''}'.trim().toLowerCase() == 'oculus';

final _rebirthConfirmationOpen = Expando<bool>('rebirth-confirmation');

int oculumPredoneOrbitReducedDamage(int damage, int reduction) =>
    max(0, damage - max(0, reduction));

// ignore_for_file: invalid_use_of_protected_member, unused_element

double oculumAddIncomingDamagePercent(
  double configuredMultiplier,
  int additivePercent,
) => configuredMultiplier + additivePercent / 100;

int oculumAshReactionLossChance(int ash, int level) =>
    ash > max(0, level) + 3 ? (20 + ash).clamp(0, 100) : 0;

bool oculumVcCmInflictsDisadvantage(
  String choice,
  int winningTotal,
  int opposingTotal,
) =>
    const {'vc', 'cm'}.contains(choice.toLowerCase()) &&
    opposingTotal > 0 &&
    winningTotal > opposingTotal &&
    (winningTotal - opposingTotal) * 3 >= opposingTotal * 2;

String oculumCombatExchangeLog({
  required String attacker,
  required String technique,
  String defender = 'te',
  required int attack,
  required String defenseChoice,
  required int defense,
  int defenseHelp = 0,
  required bool avoided,
}) {
  final target = defender == 'te' ? 'Tu' : defender;
  final help = defenseHelp == 0 ? '' : ' + aiuto $defenseHelp';
  return '$attacker → $target · $technique $attack. '
      '$target: $defenseChoice ${defense - defenseHelp}$help = $defense. '
      '${avoided ? '$target si difende' : '$attacker colpisce $target'}'
      '${attack == defense && avoided ? ' (parità: vince la difesa)' : ''}.';
}

/// Receives resolved totals: sheet DT has already been subtracted by the roll.
String oculumResolvedRollLog({
  required String label,
  required int total,
  int? opposingTotal,
  bool? succeeded,
}) {
  final success =
      succeeded ??
      (opposingTotal == null ? total >= 0 : total >= opposingTotal);
  return '$label · ${success ? 'Riuscito' : 'Fallito'}: $total${opposingTotal == null ? '' : ' contro $opposingTotal'}.';
}

final RegExp _oculumIncomingDamageRulePattern = RegExp(
  r'@([A-Za-zÀ-ÿ]+)\s*([+-]\s*\d+\s*%?)?\s*([^@\n,;]*)',
);
final RegExp _oculumSafeHpCommandPattern = RegExp(
  r'@safehp\b',
  caseSensitive: false,
);
final RegExp _oculumSaveShieldCommandPattern = RegExp(
  r'@saveShield\s*\+?(\d+)',
  caseSensitive: false,
);
final RegExp _oculumConsumeSafeHpPattern = RegExp(
  r'\s*@safehp\b',
  caseSensitive: false,
);
final RegExp _oculumConsumeSaveShieldPattern = RegExp(
  r'\s*@saveShield\s*\+?\d+',
  caseSensitive: false,
);

typedef _OpposedSheetRollReview =
    Future<_ReviewedSheetRoll?> Function(
      int natural,
      int faces,
      int total,
      int Function(int natural) totalForNatural,
      bool chaosAtRoll,
    );

String oculumRollZeroOutcomeText({
  required int total,
  required int difficulty,
}) {
  return difficulty != 0 && total == 0 ? '\nRiesci ma...' : '';
}

@visibleForTesting
bool oculumReflexCriticalAwardsDodge({
  required String subtraitId,
  required int naturalRoll,
  required int percentileRoll,
}) =>
    subtraitId == 'riflessi' &&
    naturalRoll == 20 &&
    percentileRoll >= 0 &&
    percentileRoll < 25;

extension _OculumHomeCombatProgression on _OculumHomePageState {
  int get rebirthPartyRollExperienceBonusPercent {
    final currentTag = sheetTagAt(schedaCorrente);
    var otherRebirths = 0;
    for (final index in masterPartyIndexes()) {
      if (index < 0 ||
          index >= schedePersonaggio.length ||
          isEnemySheetAt(index)) {
        continue;
      }
      final sheet = schedePersonaggio[index];
      final tag = '${sheet['sheetTag'] ?? ''}';
      if (tag.isNotEmpty && oculumSameSheetIdentity(tag, currentTag)) continue;
      final runtime = sheet['planarRuntime'] as Map? ?? const {};
      final temporarySummon =
          readBoolValue(sheet['isSummon']) ||
          readBoolValue(sheet['temporarySummon']) ||
          readBoolValue(sheet['summoned']) ||
          '${sheet['summonInstanceId'] ?? ''}'.isNotEmpty ||
          '${sheet['summonKind'] ?? ''}'.isNotEmpty;
      final clone =
          readBoolValue(sheet['isClone']) ||
          readBoolValue(sheet['clone']) ||
          readBoolValue(runtime['doppioneCopy']);
      if (temporarySummon || clone) continue;
      if (readBoolValue(sheet['rebirthato'])) otherRebirths++;
    }
    return oculumRebirthPartyRollExperiencePercent(
      rebirthed: rebirthato,
      otherRebirthedMembers: otherRebirths,
    );
  }

  int applyRebirthPartyRollExperience(int baseGain, {required String barId}) {
    if (baseGain <= 0 || barId.isEmpty) return max(0, baseGain);
    final percent = rebirthPartyRollExperienceBonusPercent;
    if (percent <= 0) return baseGain;
    final remainders = Map<String, dynamic>.from(
      planarState['rebirthPartyRollExperienceRemainders'] as Map? ?? const {},
    );
    final result = oculumRebirthPartyRollExperienceGain(
      baseGain: baseGain,
      bonusPercent: percent,
      previousRemainder: readIntValue(remainders[barId]),
    );
    remainders[barId] = result.remainder;
    planarState['rebirthPartyRollExperienceRemainders'] = remainders;
    return result.gain;
  }

  int get highRollDefenseWear =>
      max(0, readIntValue(planarState['highRollDefenseWear']));

  int get highRollDamageWear =>
      max(0, readIntValue(planarState['highRollDamageWear']));

  void applyHighRollWear({
    required int natural,
    required int faces,
    required bool critical,
    required bool shieldActive,
  }) {
    if (faces != 20 || natural < 18 || natural > 20) return;
    final wear = oculumHighRollWear(
      natural: natural,
      faces: faces,
      hit: true,
      critical: critical,
      shieldActive: shieldActive,
      difficulty: normalizedCampaignDifficulty(),
      percentile: shieldActive ? Random.secure().nextInt(100) : 0,
    );
    if (wear.defense == 0) return;
    planarState['highRollDefenseWear'] = highRollDefenseWear + wear.defense;
    planarState['highRollDamageWear'] = highRollDamageWear + wear.damage;
    final loss = wear.damage == 0 ? '' : ' · Danni −${wear.damage}';
    aggiungiLog(
      '[DADO $natural] Difesa −${wear.defense}$loss fino al Riposo Breve.',
    );
    programmaSalvataggio();
  }

  void recoverHighRollWear() {
    planarState.remove('highRollDefenseWear');
    planarState.remove('highRollDamageWear');
  }

  int get oculumShieldBreakDefensePenalty =>
      planarState['oculumShieldBreakDefensePending'] == true ? 3 : 0;

  int takeOculumShieldBreakDefensePenalty() {
    final penalty = oculumShieldBreakDefensePenalty;
    if (penalty > 0) {
      planarState.remove('oculumShieldBreakDefensePending');
      programmaSalvataggio();
    }
    return penalty;
  }

  OculumFeedbackTarget get sheetFeedbackTarget =>
      (scope: permissionScope, sheet: currentSheetScrollId());

  bool get sheetFeedbackEnabled =>
      oculumGraphicsEnabled.value &&
      !modalitaLeggera &&
      !modalitaVeloce &&
      !oculusModActive &&
      oculumThemePresentation.value.motion == OculumThemeMotion.complete &&
      MediaQuery.maybeOf(context)?.disableAnimations != true;

  Widget sheetFeedbackLayer() =>
      ValueListenableBuilder<OculumThemePresentation>(
        valueListenable: oculumThemePresentation,
        builder: (_, _, _) => sheetFeedbackEnabled
            ? OculumSheetFeedbackLayer(
                events: sheetFeedback,
                target: sheetFeedbackTarget,
              )
            : const SizedBox.shrink(),
      );

  void showSheetFeedback(
    OculumFeedbackKind kind, {
    int amount = 1,
    OculumFeedbackTarget? origin,
    Color? tint,
  }) {
    if (amount <= 0 ||
        !mounted ||
        !datiCaricati ||
        appOculumInBackground ||
        appOculumFocusTransition ||
        !sheetFeedbackEnabled) {
      return;
    }
    final target = sheetFeedbackTarget;
    if (origin != null && origin != target) return;
    final lifeCapacity = kind == OculumFeedbackKind.lifeDamage ? maxHp() : null;
    sheetFeedback.value = OculumSheetFeedback(
      kind,
      target,
      amount: amount,
      tint: tint,
      showSkulls: lifeCapacity != null && hpCorrenti() * 4 < lifeCapacity,
      lifeCapacity: lifeCapacity,
    );
  }

  void showSheetStatGain(String stat, int amount) {
    if (amount <= 0) return;
    switch (stat) {
      case 'oculum':
        showSheetFeedback(
          OculumFeedbackKind.oculum,
          amount: amount,
          tint: oculumStatFormulaColor,
        );
      case 'volonta':
        final karma = karmaTotale();
        showSheetFeedback(
          OculumFeedbackKind.will,
          amount: amount,
          tint: switch (karma.sign) {
            -1 => const Color(0xFF430E24),
            1 => const Color(0xFF941836),
            _ => const Color(0xFFD04751),
          },
        );
      case 'materia':
        showSheetFeedback(OculumFeedbackKind.matter, amount: amount);
    }
  }

  void ensureMasterInitiativeGroups() {
    if (masterInitiativeGroups.isEmpty) {
      masterInitiativeGroups.add(<String, dynamic>{
        'id': 'encounter_1',
        'name': t('Scontro 1', 'Encounter 1'),
        'tokens': masterInitiativeTokens
            .map((token) => Map<String, dynamic>.from(token))
            .toList(growable: false),
        'round': masterInitiativeRound,
        'activeIndex': masterInitiativeActiveIndex,
        'manualOrder': masterInitiativeManualOrder,
        'published': masterInitiativePublished,
        'manualCounter': masterInitiativeManualCounter,
        'fightStarted': false,
      });
    }
    while (masterInitiativeGroups.length < 5) {
      final number = masterInitiativeGroups.length + 1;
      var id = 'encounter_$number';
      if (masterInitiativeGroups.any((group) => group['id'] == id)) {
        id = '${id}_${DateTime.now().microsecondsSinceEpoch}';
      }
      masterInitiativeGroups.add({
        'id': id,
        'name': 'Scontro $number',
        'tokens': <Map<String, dynamic>>[],
        'round': 0,
        'activeIndex': 0,
        'manualOrder': false,
        'published': false,
        'manualCounter': 0,
        'fightStarted': false,
      });
    }
  }

  void captureActiveMasterInitiativeGroup() {
    ensureMasterInitiativeGroups();
    final index = masterInitiativeGroups.indexWhere(
      (group) => '${group['id'] ?? ''}' == selectedMasterInitiativeGroupId,
    );
    _syncPosteaWolves();
    final group = masterInitiativeGroups[index < 0 ? 0 : index];
    group
      ..['tokens'] = masterInitiativeTokens
          .map((token) => Map<String, dynamic>.from(token))
          .toList(growable: false)
      ..['round'] = masterInitiativeRound
      ..['activeIndex'] = masterInitiativeActiveIndex
      ..['manualOrder'] = masterInitiativeManualOrder
      ..['published'] = masterInitiativePublished && !_isPrivateTurnOrder(group)
      ..['manualCounter'] = masterInitiativeManualCounter;
  }

  void loadSelectedMasterInitiativeGroup() {
    ensureMasterInitiativeGroups();
    final group = masterInitiativeGroups.firstWhere(
      (item) => '${item['id'] ?? ''}' == selectedMasterInitiativeGroupId,
      orElse: () => masterInitiativeGroups.first,
    );
    selectedMasterInitiativeGroupId = '${group['id']}';
    masterInitiativeTokens
      ..clear()
      ..addAll(
        ((group['tokens'] is List ? group['tokens'] as List : const <dynamic>[])
            .whereType<Map>()
            .map((token) => Map<String, dynamic>.from(token))),
      );
    masterInitiativeRound = max(0, readIntValue(group['round'], fallback: 1));
    masterInitiativeActiveIndex = max(0, readIntValue(group['activeIndex']));
    masterInitiativeManualOrder = readBoolValue(group['manualOrder']);
    masterInitiativePublished =
        !_isPrivateTurnOrder(group) && readBoolValue(group['published']);
    masterInitiativeManualCounter = max(
      0,
      readIntValue(group['manualCounter']),
    );
    normalizeMasterInitiativeTokens();
  }

  void selectMasterInitiativeGroup(String id) {
    captureActiveMasterInitiativeGroup();
    selectedMasterInitiativeGroupId = id;
    loadSelectedMasterInitiativeGroup();
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
  }

  void claimLevelMilestoneRewards() {
    if (schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length ||
        applyingRealtimeRemoteSheet ||
        schedePersonaggio[schedaCorrente]['realtimeSharedSheet'] == true) {
      return;
    }
    final rewards = oculumLevelMilestoneRewards(
      max(0, leggiNumero(livelloController)),
      levelMilestoneClaims,
    );
    if (rewards.isEmpty) {
      return;
    }
    for (final e in rewards.entries) {
      levelMilestoneClaims.add(e.key);
      levelMilestoneReserve += e.value;
      aggiungiLog(
        '[TRAGUARDO LIVELLO ${e.key}] +${e.value} punti statistica nella riserva da distribuire.',
      );
    }
    programmaSalvataggio(invalidateCaches: false);
  }

  Widget levelMilestoneReservePanel() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Riserva traguardi: $levelMilestoneReserve punti',
        style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.bold),
      ),
      const Text(
        'Livelli 5, 15, 25, 50, 100 e 200: un quarto del livello per eccesso, una sola volta per soglia.',
      ),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final stat in const {
            'resilienza': 'Resilienza',
            'volonta': 'Volontà',
            'materia': 'Materia',
            'oculum': 'Oculum',
          }.entries)
            OutlinedButton(
              onPressed:
                  levelMilestoneReserve <= 0 ||
                      (stat.key == 'oculum' && oculumMassimoNaturale() <= 0)
                  ? null
                  : () {
                      setState(() {
                        levelMilestoneReserve--;
                        aumentaStatBaseEAttuale(stat.key, 1);
                      });
                      aggiungiLog(
                        '[RISERVA TRAGUARDI] +1 ${stat.value}; restano $levelMilestoneReserve punti.',
                      );
                      notifyExperienceChanged();
                      programmaSalvataggio();
                    },
              child: Text('+1 ${stat.value}'),
            ),
        ],
      ),
    ],
  );

  int chainedFateExperienceMultiplier() {
    final onlinePlayer =
        realtimeService?.isConnected == true && !realtimeIsMasterRole;
    final group = onlinePlayer
        ? realtimeVisibleInitiativeSnapshot
        : masterInitiativeGroups
              .where((g) => g['id'] == selectedMasterInitiativeGroupId)
              .firstOrNull;
    final run = group?['chainedFate'];
    if (run is! Map ||
        run['status'] != 'active' ||
        !(run['participants'] as List? ?? []).contains(
          sheetTagAt(schedaCorrente),
        )) {
      return 1;
    }
    return chainedFateCompletedIds.length >= 3 ? 3 : 2;
  }

  void applyChainedFateCompletion(Map<String, dynamic> group) {
    final run = group['chainedFate'];
    if (run is! Map || run['status'] != 'completed') {
      return;
    }
    final id = '${run['id'] ?? ''}';
    if (id.isEmpty) {
      return;
    }
    final participants = (run['participants'] as List? ?? [])
        .whereType<String>()
        .toSet();
    for (var i = 0; i < schedePersonaggio.length; i++) {
      if (schedePersonaggio[i]['realtimeSharedSheet'] == true ||
          !participants.contains(sheetTagAt(i))) {
        continue;
      }
      final completed = i == schedaCorrente
          ? chainedFateCompletedIds
          : (schedePersonaggio[i]['chainedFateCompletedIds'] as List? ?? [])
                .whereType<String>()
                .toSet();
      if (!completed.add(id)) {
        continue;
      }
      schedePersonaggio[i]['chainedFateCompletedIds'] = completed.toList();
      combatLogFor(
        sheetTagAt(i),
        '[CHAINED FATE COMPLETATO] ${run['name'] ?? 'Dungeon del Fato'} · ${completed.length <= 3 ? 'ottenuto uno slot Titolo del Fato' : 'nessuno slot aggiuntivo; nei prossimi Chained Fate EXP ×3'}.',
      );
    }
    programmaSalvataggio();
  }

  Future<void> manageChainedFate(String encounterId) async {
    if (realtimeService?.isConnected == true && !realtimeIsMasterRole) {
      return;
    }
    captureActiveMasterInitiativeGroup();
    final group = masterInitiativeGroups
        .where((g) => g['id'] == encounterId)
        .firstOrNull;
    if (group == null) {
      return;
    }
    final running =
        group['chainedFate'] is Map &&
        (group['chainedFate'] as Map)['status'] == 'active';
    final tokens = (group['tokens'] as List? ?? []).whereType<Map>().toList();
    final selected = tokens
        .map((t) => '${t['sheetTag'] ?? t['id']}')
        .where((s) => s.isNotEmpty)
        .toSet();
    final action = await showDialog<String>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Chained Fate'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    running
                        ? 'Dungeon in corso. Completare assegna il premio una sola volta a ogni partecipante.'
                        : 'Avvia il dungeon per questi partecipanti: EXP ×2 nei primi tre, poi ×3. I primi tre completamenti danno uno slot Fato ciascuno.',
                  ),
                  if (!running)
                    for (final token in tokens)
                      CheckboxListTile(
                        title: Text(oculumReferenceEncounterTokenName(token)),
                        value: selected.contains(
                          '${token['sheetTag'] ?? token['id']}',
                        ),
                        onChanged: (value) => update(() {
                          final tag = '${token['sheetTag'] ?? token['id']}';
                          if (value == true) {
                            selected.add(tag);
                          } else {
                            selected.remove(tag);
                          }
                        }),
                      ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Chiudi'),
            ),
            if (running)
              TextButton(
                onPressed: () => Navigator.pop(dialog, 'cancelled'),
                child: const Text('Termina senza premio'),
              ),
            FilledButton(
              onPressed: selected.isEmpty && !running
                  ? null
                  : () =>
                        Navigator.pop(dialog, running ? 'completed' : 'active'),
              child: Text(running ? 'Completa dungeon' : 'Avvia dungeon'),
            ),
          ],
        ),
      ),
    );
    if (!mounted ||
        action == null ||
        !masterInitiativeGroups.contains(group) ||
        realtimeService?.isConnected == true && !realtimeIsMasterRole) {
      return;
    }
    if (action == 'active') {
      group['chainedFate'] = {
        'id': 'fate:${DateTime.now().microsecondsSinceEpoch}',
        'status': 'active',
        'name': '${group['name']}',
        'participants': selected.toList(),
      };
    } else if (group['chainedFate'] is Map) {
      (group['chainedFate'] as Map)['status'] = action;
    }
    applyChainedFateCompletion(group);
    if (realtimeService?.isConnected == true) {
      group['published'] = true;
    }
    aggiungiLog('[CHAINED FATE] ${group['name']}: $action.');
    sendRealtimeInitiativeSnapshotIfPublished();
    programmaSalvataggio();
    setState(() {});
  }

  bool _rejectVentusRosterChange() {
    risultato = _ventusSoloMessage;
    aggiungiLog(risultato);
    return false;
  }

  bool _allowVentusLiveSide(
    Iterable<Map<String, dynamic>> participants,
    String side, {
    Map<String, dynamic>? token,
  }) {
    if (!participants.any((t) => t['ventusInitializedFor'] != null)) {
      return true;
    }
    final belongsToBoss =
        token != null &&
        (token['ventusInitializedFor'] != null || isVentusCoreToken(token));
    final team = side == 'party' ? 'ally' : side;
    if (team == (belongsToBoss ? 'enemy' : 'ally')) return true;
    return _rejectVentusRosterChange();
  }

  // An owner tag alone does not turn a regular sheet into a summon.
  String? _initiativeSummonerTagAt(int index) {
    final sheet = schedePersonaggio[index];
    if (!readBoolValue(sheet['isSummon']) &&
        !oculumNormalizeText(tipoSchedaPersonaggio(index)).contains('evocaz') &&
        !readBoolValue(sheet['oculumShadowClone'])) {
      return null;
    }
    return '${sheet['summonerTag'] ?? sheet['shadowCloneOwnerTag'] ?? ''}';
  }

  Map<String, dynamic>? _initiativeSummoner(String? tag) {
    if (tag == null || tag.isEmpty) return null;
    return masterInitiativeTokens
        .where((participant) => combatTokenMatchesSheet(participant, tag))
        .firstOrNull;
  }

  bool _allowVentusSheetJoin(int index) {
    final sheet = schedePersonaggio[index];
    if (isVentusCoreToken(sheet)) return _rejectVentusRosterChange();
    final tokens = masterInitiativeTokens;
    final activeBoss = tokens
        .where((token) => token['ventusInitializedFor'] != null)
        .firstOrNull;
    if (sheet['monsterBookSourceId'] == oculumVentusId) {
      // Adding the boss mid-Fight would bypass the four-core setup.
      if (activeBoss == null) {
        return !encounterFightStarted(selectedMasterInitiativeGroupId) ||
            _rejectVentusRosterChange();
      }
      return combatTokenMatchesSheet(activeBoss, sheetTagAt(index)) ||
          _rejectVentusRosterChange();
    }
    if (activeBoss == null) return true;
    final existing = tokens
        .where((token) => combatTokenMatchesSheet(token, sheetTagAt(index)))
        .firstOrNull;
    final owner = _initiativeSummoner(_initiativeSummonerTagAt(index));
    final team = owner != null
        ? combatParticipantTeamId({
            'fightTeamId': owner['fightTeamId'],
            'side': owner['side'] ?? sheetSideAt(index),
          })
        : existing?['fightTeamId'] ?? sheetSideAt(index);
    return _allowVentusLiveSide(tokens, '$team', token: existing);
  }

  Future<void> mergeMasterEncounters(String destinationId) async {
    if (realtimeService?.isConnected == true && !realtimeIsMasterRole) {
      return;
    }
    captureActiveMasterInitiativeGroup();
    final destination = masterInitiativeGroups
        .where((g) => g['id'] == destinationId)
        .firstOrNull;
    if (destination == null) {
      return;
    }
    final selected = <String>{};
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Unisci turnistiche'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'I partecipanti confluiscono nello scontro scelto, mantenendo risorse e azioni già usate. Gli scontri di origine vengono svuotati.',
                  ),
                  for (final group in masterInitiativeGroups.where(
                    (g) =>
                        g['id'] != destinationId &&
                        (g['tokens'] as List? ?? []).isNotEmpty,
                  ))
                    CheckboxListTile(
                      title: Text('${group['name']}'),
                      value: selected.contains('${group['id']}'),
                      onChanged: (value) => update(() {
                        if (value == true) {
                          selected.add('${group['id']}');
                        } else {
                          selected.remove('${group['id']}');
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(dialog, true),
              child: const Text('Unisci'),
            ),
          ],
        ),
      ),
    );
    if (!mounted ||
        accepted != true ||
        !masterInitiativeGroups.contains(destination) ||
        realtimeService?.isConnected == true && !realtimeIsMasterRole) {
      return;
    }
    captureActiveMasterInitiativeGroup();
    final tokens = [
      for (final raw in (destination['tokens'] as List? ?? []).whereType<Map>())
        Map<String, dynamic>.from(raw),
    ];
    final tags = tokens.map((t) => '${t['sheetTag'] ?? t['id']}').toSet();
    // Validate the combined roster before changing team metadata or clearing
    // any source group. A started Fight cannot acquire an uninitialized boss.
    final incoming = masterInitiativeGroups.where(
      (g) => selected.contains('${g['id']}'),
    );
    if (destination['combatEnded'] == true &&
        incoming.any(
          (g) => g['fightStarted'] == true && g['combatEnded'] != true,
        )) {
      risultato = t(
        'La destinazione è conclusa. Scegli come destinazione la Fight ancora in corso.',
        'The destination has ended. Select the ongoing fight as the destination.',
      );
      aggiungiLog(risultato);
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(risultato)));
      return;
    }
    // Build the exact destination-first roster once, without mutating groups.
    // Keep each token's original instance for pending actions and power samples.
    // The destination may be reordered before settlement.
    final memoryInstances = <String>{};
    void rememberInstance(Map group, Map token) {
      if (group['fightStarted'] != true || group['combatEnded'] == true) {
        token.remove('eyeMemoryEscapeFightId');
        return;
      }
      final instance = token['fightInstanceId'];
      if (instance is String && instance.isNotEmpty) {
        memoryInstances.add(instance);
      }
    }

    for (final token in tokens) {
      rememberInstance(destination, token);
    }
    for (final group in incoming) {
      for (final raw in (group['tokens'] as List? ?? []).whereType<Map>()) {
        final token = Map<String, dynamic>.from(raw);
        if (tags.add('${token['sheetTag'] ?? token['id']}')) {
          rememberInstance(group, token);
          tokens.add(token);
        } else if (token['ventusInitializedFor'] != null &&
            _isVentusBoss(token)) {
          // A live duplicate would leave a second set of cores behind.
          _rejectVentusRosterChange();
          return;
        }
      }
    }
    final bosses = tokens.where(_isVentusBoss);
    if (bosses.isNotEmpty &&
        (bosses.length != 1 ||
            combatParticipantTeamId(bosses.first) != 'enemy' ||
            (destination['fightStarted'] == true) !=
                (bosses.first['ventusInitializedFor'] != null) ||
            tokens.any(
              (token) =>
                  !identical(token, bosses.first) &&
                  !masterInitiativeTokenIsTemporary(token) &&
                  !isVentusCoreToken(token) &&
                  combatParticipantTeamId(token) != 'ally',
            ))) {
      _rejectVentusRosterChange();
      return;
    }
    _mergeFirstKills(destination, incoming);
    final aliases = <String>{
      ...List<String>.from(
        (destination['mergedEncounterIds'] as List? ?? []).whereType<String>(),
      ),
      ...selected,
    };
    for (final group in incoming) {
      aliases.addAll(
        (group['mergedEncounterIds'] as List? ?? []).whereType<String>(),
      );
      final sourceTeams = group['fightTeams'];
      if (sourceTeams is List) {
        final existing = (destination['fightTeams'] as List? ?? const [])
            .whereType<Map>()
            .toList();
        final teamIds = existing.map((team) => team['id']).toSet();
        destination['fightTeams'] = [
          ...existing,
          for (final team in sourceTeams.whereType<Map>())
            if ('${team['id']}'.startsWith('team:') && teamIds.add(team['id']))
              team,
        ];
      }
      group['tokens'] = <Map<String, dynamic>>[];
      group.remove('eyeMemoryMergedFightIds');
      group['published'] = false;
      group['activeIndex'] = 0;
    }
    destination['tokens'] = tokens;
    destination['eyeMemoryMergedFightIds'] = memoryInstances.toList();
    destination['mergedEncounterIds'] = aliases.toList();
    mergeCombatDiscoveries(aliases, destinationId);
    destination['published'] = realtimeService?.isConnected == true;
    // Load directly: selectMasterInitiativeGroup would overwrite the merged data.
    selectedMasterInitiativeGroupId = destinationId;
    loadSelectedMasterInitiativeGroup();
    for (final request in onlineCombatRequests.values) {
      if (aliases.contains('${request['encounterId']}') &&
          tags.contains('${request['sourceTag']}') &&
          tags.contains('${request['targetTag']}')) {
        request['encounterId'] = destinationId;
      }
    }
    aggiungiLog(
      '[TURNISTICHE UNITE] ${destination['name']}: ${tokens.length} partecipanti.',
    );
    setState(() {});
    sendRealtimeInitiativeSnapshotIfPublished();
    programmaSalvataggio();
  }

  void addMasterInitiativeGroup({bool masterOnlyDraft = false}) {
    captureActiveMasterInitiativeGroup();
    final id = 'encounter_${DateTime.now().microsecondsSinceEpoch}';
    masterInitiativeGroups.add(<String, dynamic>{
      'id': id,
      if (masterOnlyDraft) _oculumMasterOnlyDraft: true,
      'name':
          '${t('Scontro', 'Encounter')} ${masterInitiativeGroups.length + 1}',
      'tokens': <Map<String, dynamic>>[],
      'round': 0,
      'activeIndex': 0,
      'manualOrder': false,
      'published': false,
      'manualCounter': 0,
    });
    selectedMasterInitiativeGroupId = id;
    loadSelectedMasterInitiativeGroup();
    programmaSalvataggio();
  }

  Future<void> removeMasterInitiativeGroup(String id) async {
    ensureMasterInitiativeGroups();
    final index = masterInitiativeGroups.indexWhere(
      (group) => '${group['id'] ?? ''}' == id,
    );
    if (index < 0) return;
    final name =
        '${masterInitiativeGroups[index]['name'] ?? t('Scontro', 'Encounter')}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('Eliminare lo scontro?', 'Delete encounter?')),
        content: Text(
          t(
            '“$name” e la sua turnistica saranno eliminati definitivamente. Le schede personaggio non verranno toccate.',
            '“$name” and its initiative tracker will be permanently deleted. Character sheets will not be changed.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t('Annulla', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t('Elimina per sempre', 'Delete permanently')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      for (final token in masterParticipantTokens(id)) {
        _doppelForToken(token);
      }
      expireVentusCores(participants: masterParticipantTokens(id));
      masterInitiativeGroups.removeAt(index);
      if (masterInitiativeGroups.isEmpty) {
        masterInitiativeTokens.clear();
        masterInitiativeRound = 0;
        masterInitiativeActiveIndex = 0;
        masterInitiativeManualOrder = false;
        masterInitiativePublished = false;
        masterInitiativeManualCounter = 0;
        selectedMasterInitiativeGroupId = 'encounter_1';
        // Il tracker richiede sempre un contenitore attivo: questo e' nuovo e
        // vuoto, non conserva dati dello scontro eliminato.
        ensureMasterInitiativeGroups();
      } else {
        selectedMasterInitiativeGroupId =
            '${masterInitiativeGroups[max(0, index - 1)]['id']}';
        loadSelectedMasterInitiativeGroup();
      }
      risultato = t(
        'Scontro eliminato definitivamente: $name.',
        'Encounter permanently deleted: $name.',
      );
      aggiungiLog(risultato);
    });
    await salvaDati();
  }

  bool currentTurnTrackerIsActive() =>
      onlineCombatTokens().isNotEmpty || _sharedTurnReconnecting;

  bool encounterFightStarted(String id) =>
      masterInitiativeGroups
          .where((g) => g['id'] == id)
          .firstOrNull?['fightStarted'] ==
      true;

  void startEncounterFight(String id) {
    if (realtimeService?.isConnected == true && !realtimeIsMasterRole) return;
    selectMasterInitiativeGroup(id);
    final group = masterInitiativeGroups
        .where((g) => g['id'] == id)
        .firstOrNull;
    if (group == null || masterInitiativeTokens.isEmpty) return;
    if (!canStartVentusEncounter(group)) return;
    _detachQuickClock();
    group.remove('passRevision');
    group['fightStarted'] = true;
    group['escapeLedger'] = <String, dynamic>{};
    group.remove('escapeExperience');
    group.remove('escapeFinishing');
    group.remove('enemyEscapeFinishing');
    for (final key in const [
      'eyeMemoryMergedFightIds',
      'rewardFightInstanceId',
      'pendingRewardSettlementId',
      'rewardSettlementState',
      'rewardOutcome',
      'rewardSupportHistory',
      'rewardSettlementSequence',
    ]) {
      group.remove(key);
    }
    group['rewardPreexistingDeadTokenIds'] = masterInitiativeTokens
        .where((token) => masterInitiativeTokenIsDead(token))
        .map((token) => '${token['id'] ?? token['sheetTag'] ?? ''}')
        .where((id) => id.isNotEmpty)
        .toList();
    for (final request in onlineCombatRequests.values) {
      if (request['encounterId'] != id) continue;
      request['closedForFightRestart'] = true;
      if (request['status'] == 'pending' || request['kind'] == 'escape') {
        request['status'] = 'closed';
      }
    }
    if (pawnPendingDamage.isNotEmpty &&
        !_pawnDamageFightIsCurrent(pawnPendingDamage)) {
      _discardStalePawnDamage(pawnPendingDamage);
    }
    final fightInstanceId = DateTime.now().microsecondsSinceEpoch.toString();
    // A re-opened encounter can still carry the previous public id.
    if (group.containsKey('fightInstanceId')) {
      group['fightInstanceId'] = fightInstanceId;
    }
    group['combatEnded'] = false;
    _startFirstKill(group, fightInstanceId);
    snapshotCombatFightPlane();
    for (final token in masterInitiativeTokens) {
      _doppelForToken(token);
      token.remove('doppelgangerReturned');
      token.remove('cycleGoblinGiftClaimed');
      token.remove('opposingChaosStats');
      token.remove('opposingChaosTurn');
      token.remove('opposingOblivionExposed');
      for (final key in [
        'outsideFight',
        'outsideFirstPending',
        'outsideCritical',
        'outsideNormal',
        'outsideFast',
        'escapeReturnFastTurns',
        'provokerChance',
        'provokerShield',
        'provokerTurns',
      ]) {
        token.remove(key);
      }
      _clearEmblemTurn(token, restart: true);
      token['fightInstanceId'] = fightInstanceId;
      token.remove(_quickGuard);
      token.remove('eyeMemoryEscapeFightId');
      resetCynervailPhaseForToken(token);
      for (final key in const [
        'rewardPowerTurnMaxima',
        'rewardPowerTurnSerial',
        'rewardPowerHasPersonalTurn',
        'rewardPowerFightInstanceId',
        'rewardPowerTurnReceipts',
      ]) {
        token.remove(key);
      }
      if (token['status'] == 'fled') token['status'] = 'ready';
      for (final key in [
        'extraNormalReactionCurrent',
        'extraNormalReactionQueued',
        'extraFastReactionCurrent',
        'pendingReactionCarryBonus',
      ]) {
        token[key] = 0;
      }
    }
    beginVentusEncounter(fightInstanceId);
    synchronizeStoneguardFightStart(masterInitiativeTokens);
    if (!_privateTurnOrderActive || realtimeService?.isConnected != true) {
      rememberEncounterCreatureArtwork(masterInitiativeTokens);
    }
    rollMasterInitiativeTokens();
    for (final token in masterInitiativeTokens) {
      sampleFightRewardPowerToken(token);
    }
    if (masterInitiativeTokens.isNotEmpty) {
      beginFightRewardPowerTurn(
        masterInitiativeTokens[masterInitiativeActiveIndex],
      );
    }
    captureActiveMasterInitiativeGroup();
    if (masterInitiativeTokens.isNotEmpty) {
      advanceLamaOrbitaForActiveToken(
        masterInitiativeTokens[masterInitiativeActiveIndex],
      );
    }
    for (final token in masterInitiativeTokens) {
      if (monsterBookIdForCombatToken(token) == 'golem_carne') {
        faunaForOwnedSheet(onlineCombatTokenTag(token), beginFleshGolemFight);
      }
    }
    // A preparation can arm a fresh clock once. Do not revive a timer on
    // reconnect, restore, or a later restart of the already played encounter.
    if (group.remove('eivaQuickAtStart') == true && canUseFightCreator) {
      final session = _quickSession;
      if (session != null &&
          session.encounter == id &&
          session.fight == fightInstanceId) {
        _quickClock = _QuickClock(session);
        _refreshQuickClock(wake: false);
      }
    }
    sendRealtimeInitiativeSnapshotIfPublished();
    aggiungiLog(
      '[INIZIA FIGHT] Iniziative ritirate per tutti. La turnistica resta disponibile anche nel roleplay.',
    );
    programmaSalvataggio();
  }

  bool currentCombatIsActive() {
    final realtimeTokens = realtimeVisibleInitiativeSnapshot['tokens'];
    if (realtimeService?.isConnected == true && !realtimeIsMasterRole) {
      if (realtimeVisibleInitiativeSnapshot.containsKey('fightStarted')) {
        return realtimeVisibleInitiativeSnapshot['fightStarted'] == true &&
            realtimeTokens is List &&
            realtimeTokens.isNotEmpty;
      }
      return realtimeVisibleInitiativeSnapshot['combatEnded'] != true &&
          realtimeTokens is List &&
          realtimeTokens.isNotEmpty;
    }
    final group = masterInitiativeGroups
        .where((g) => g['id'] == selectedMasterInitiativeGroupId)
        .firstOrNull;
    if (group != null && group.containsKey('fightStarted')) {
      return group['fightStarted'] == true && masterInitiativeTokens.isNotEmpty;
    }
    if (group?['combatEnded'] == true &&
        !masterInitiativeTokens.any(
          (token) =>
              token['side'] == 'enemy' &&
              !const {'dead', 'fled', 'expired'}.contains('${token['status']}'),
        )) {
      return false;
    }
    return masterInitiativePublished ||
        masterInitiativeTokens.isNotEmpty ||
        (realtimeTokens is List && realtimeTokens.isNotEmpty);
  }

  String currentTemporaryResistanceOwnerSheetId() {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return '';
    }
    final sheet = schedePersonaggio[schedaCorrente];
    final id = '${sheet['sheetTag'] ?? sheet['id'] ?? ''}'.trim();
    return id.isNotEmpty ? id : 'local_sheet_$schedaCorrente';
  }

  bool currentSheetHasAdaptationTemporaryResistance() {
    final ownerSheetId = currentTemporaryResistanceOwnerSheetId();
    if (ownerSheetId.isEmpty || !currentCombatIsActive()) return false;
    return temporaryCombatResistanceEffects.any(
      (effect) =>
          effect.ownerSheetId == ownerSheetId &&
          effect.isAdaptationAllDamageCurrentCombat,
    );
  }

  void clearTemporaryCombatResistanceEffects({
    Iterable<Map> endedWingTokens = const [],
    String? wingEncounterId,
  }) {
    resetOwnedPlanarFightEffects(
      wingParticipants: {
        for (final token in endedWingTokens)
          normalizeOculumFriendTag(
            onlineCombatTokenTag(Map<String, dynamic>.from(token)),
          ),
      }..remove(''),
      wingEncounterId: wingEncounterId,
    );
    forgetCombatDiscoveries(onlineCombatEncounterId);
    oculumRemoveCurrentCombatTemporaryEffects(temporaryCombatResistanceEffects);
  }

  // DADO / TIRI
  // =====================================================

  String combatSubtraitExperienceFightId(
    String encounterId, {
    String? ownerTag,
  }) {
    final owner = ownerTag ?? sheetTagAt(schedaCorrente);
    final groups = referenceUsesLocalTurnState
        ? masterInitiativeGroups
        : realtimeEncounterSnapshots;
    final group = groups
        .where((g) => '${g['encounterId'] ?? g['id'] ?? ''}' == encounterId)
        .firstOrNull;
    final encounter = group ?? referenceTurnEncounter();
    final tokens =
        encounterId == selectedMasterInitiativeGroupId &&
            referenceUsesLocalTurnState
        ? masterInitiativeTokens
        : (encounter['tokens'] as List? ?? const []).whereType<Map>();
    final token = tokens
        .where(
          (t) => combatTokenMatchesSheet(Map<String, dynamic>.from(t), owner),
        )
        .firstOrNull;
    final instance = '${token?['fightInstanceId'] ?? ''}';
    return instance.isNotEmpty
        ? instance
        : 'legacy:$encounterId:${readIntValue(encounter['completedFightCount'])}';
  }

  Map<String, dynamic>? currentCombatSubtraitExperienceContext() {
    if (schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length ||
        schedePersonaggio[schedaCorrente]['realtimeSharedSheet'] == true) {
      return null;
    }
    final encounter = referenceTurnEncounter();
    if (encounter['combatEnded'] == true ||
        encounter['fightStarted'] == false) {
      return null;
    }
    final owner = sheetTagAt(schedaCorrente);
    if (!(encounter['tokens'] as List? ?? const []).whereType<Map>().any(
      (t) => combatTokenMatchesSheet(Map<String, dynamic>.from(t), owner),
    )) {
      return null;
    }
    final id = '${encounter['encounterId'] ?? encounter['id'] ?? ''}';
    if (id.isEmpty) return null;
    return {
      'encounterId': id,
      'fightInstanceId': combatSubtraitExperienceFightId(id, ownerTag: owner),
      'ownerTag': owner,
    };
  }

  Map<String, dynamic>? combatSubtraitExperienceEntry({
    required String encounterId,
    required String fightInstanceId,
    String? ownerTag,
    bool create = false,
  }) {
    final owner = ownerTag ?? sheetTagAt(schedaCorrente);
    final index = localSheetIndexForOculumTag(owner);
    if (index < 0 || schedePersonaggio[index]['realtimeSharedSheet'] == true) {
      return null;
    }
    final runtime = index == schedaCorrente
        ? planarState
        : Map<String, dynamic>.from(
            schedePersonaggio[index]['planarRuntime'] as Map? ?? {},
          );
    final ledger = Map<String, dynamic>.from(
      runtime['combatSubtraitExperienceLedger'] as Map? ?? {},
    );
    var key = fightInstanceId.isNotEmpty
        ? fightInstanceId
        : combatSubtraitExperienceFightId(encounterId, ownerTag: owner);
    // Old anonymous counters must not share earned XP across distinct boards.
    if (RegExp(r'^legacy:\d+$').hasMatch(key)) {
      key = 'legacy:$encounterId:${key.substring('legacy:'.length)}';
    }
    if (ledger[key] is! Map && key.startsWith('legacy:')) {
      final alias = 'legacy:${key.substring(key.lastIndexOf(':') + 1)}';
      final previous = ledger[alias];
      if (previous is Map &&
          '${previous['encounterId'] ?? ''}' == encounterId) {
        ledger[key] = Map<String, dynamic>.from(previous)
          ..['fightInstanceId'] = key;
        ledger.remove(alias);
      }
    }
    if (ledger[key] is! Map && !create) return null;
    final entry = Map<String, dynamic>.from(
      ledger[key] as Map? ??
          {
            'encounterId': encounterId,
            'fightInstanceId': key,
            'earned': <String, dynamic>{},
            'receipts': <String>[],
            'bonusClaims': <String>[],
          },
    );
    ledger[key] = entry;
    runtime['combatSubtraitExperienceLedger'] = ledger;
    if (index != schedaCorrente) {
      schedePersonaggio[index]['planarRuntime'] = runtime;
    }
    return entry;
  }

  void recordCombatSubtraitExperience(
    String traitId,
    int amount, {
    required String receiptId,
    Map<String, dynamic>? context,
  }) {
    if (amount <= 0 || receiptId.isEmpty || traitId.isEmpty) return;
    final battle = context ?? currentCombatSubtraitExperienceContext();
    if (battle == null) return;
    final entry = combatSubtraitExperienceEntry(
      encounterId: '${battle['encounterId']}',
      fightInstanceId: '${battle['fightInstanceId']}',
      ownerTag: '${battle['ownerTag']}',
      create: true,
    );
    if (entry == null) return;
    final receipts = (entry['receipts'] as List? ?? const [])
        .map((id) => '$id')
        .toSet();
    if (!receipts.add(receiptId)) return;
    final earned = Map<String, dynamic>.from(entry['earned'] as Map? ?? {});
    earned[traitId] = max(0, readIntValue(earned[traitId])) + amount;
    entry['earned'] = earned;
    entry['receipts'] = receipts.toList();
  }

  Map<String, int> combatSubtraitExperienceSnapshot({
    required String encounterId,
    required String fightInstanceId,
  }) {
    final entry = combatSubtraitExperienceEntry(
      encounterId: encounterId,
      fightInstanceId: fightInstanceId,
    );
    return {
      for (final e in (entry?['earned'] as Map? ?? const {}).entries)
        '${e.key}': max(0, readIntValue(e.value)),
    };
  }

  void recordCombatOculumSpent(int amount, {String? ownerTag}) {
    recordCombatStatSpent('oculum', amount, ownerTag: ownerTag);
  }

  void recordCombatStatSpent(String stat, int amount, {String? ownerTag}) {
    if (!const {'resilienza', 'volonta', 'materia', 'oculum'}.contains(stat)) {
      return;
    }
    if (amount <= 0) return;
    Map<String, dynamic>? battle = currentCombatSubtraitExperienceContext();
    if (ownerTag != null && ownerTag != sheetTagAt(schedaCorrente)) {
      final groups = referenceUsesLocalTurnState
          ? masterInitiativeGroups
          : realtimeEncounterSnapshots;
      final group = groups
          .where(
            (group) =>
                group['combatEnded'] != true &&
                group['fightStarted'] != false &&
                (group['tokens'] as List? ?? const []).whereType<Map>().any(
                  (token) => combatTokenMatchesSheet(
                    Map<String, dynamic>.from(token),
                    ownerTag,
                  ),
                ),
          )
          .firstOrNull;
      final id = '${group?['encounterId'] ?? group?['id'] ?? ''}';
      battle = id.isEmpty
          ? null
          : <String, dynamic>{
              'encounterId': id,
              'fightInstanceId': combatSubtraitExperienceFightId(
                id,
                ownerTag: ownerTag,
              ),
              'ownerTag': ownerTag,
            };
    }
    if (battle == null) return;
    final entry = combatSubtraitExperienceEntry(
      encounterId: '${battle['encounterId']}',
      fightInstanceId: '${battle['fightInstanceId']}',
      ownerTag: '${battle['ownerTag']}',
      create: true,
    );
    if (entry == null) return;
    final spent = Map<String, dynamic>.from(
      entry['statsSpentByResource'] as Map? ?? const {},
    );
    spent[stat] = max(0, readIntValue(spent[stat])) + amount;
    entry['statsSpentByResource'] = spent;
    if (stat == 'oculum') {
      entry['oculumSpent'] =
          max(0, readIntValue(entry['oculumSpent'])) + amount;
    }
  }

  void recordCombatHpLost(int amount) {
    if (amount <= 0) return;
    final battle = currentCombatSubtraitExperienceContext();
    if (battle == null) return;
    final entry = combatSubtraitExperienceEntry(
      encounterId: '${battle['encounterId']}',
      fightInstanceId: '${battle['fightInstanceId']}',
      ownerTag: '${battle['ownerTag']}',
      create: true,
    );
    if (entry != null) {
      entry['hpLost'] = max(0, readIntValue(entry['hpLost'])) + amount;
    }
  }

  Map<String, int> combatResourceExperienceSnapshot({
    required String encounterId,
    required String fightInstanceId,
  }) {
    final entry = combatSubtraitExperienceEntry(
      encounterId: encounterId,
      fightInstanceId: fightInstanceId,
    );
    final saved = planarState['escapeHpLoss'] as Map? ?? const {};
    final hpKey = '$encounterId:$fightInstanceId';
    final own = sheetTagAt(schedaCorrente);
    final group = masterInitiativeGroups
        .where((g) => '${g['id']}' == encounterId)
        .firstOrNull;
    final damage =
        ((group?['escapeLedger'] as Map?)?['damage'] as Map? ?? const {}).values
            .whereType<Map>();
    final recordedHp = damage
        .where((d) => d['target'] == own)
        .fold<int>(0, (n, d) => n + max(0, readIntValue(d['hp'])));
    return {
      'oculumSpent': max(0, readIntValue(entry?['oculumSpent'])),
      'statsSpent': (entry?['statsSpentByResource'] as Map? ?? const {}).values
          .fold<int>(0, (sum, value) => sum + max(0, readIntValue(value))),
      for (final stat in const ['resilienza', 'volonta', 'materia', 'oculum'])
        'statsSpent_$stat': max(
          0,
          readIntValue((entry?['statsSpentByResource'] as Map?)?[stat]),
        ),
      'hpLost': max(
        max(0, readIntValue(entry?['hpLost'])),
        max(
          recordedHp,
          saved['fight'] == hpKey ||
                  fightInstanceId.isNotEmpty &&
                      '${saved['fight'] ?? ''}'.endsWith(':$fightInstanceId')
              ? max(0, readIntValue(saved['amount']))
              : 0,
        ),
      ),
    };
  }

  void recordCombatSuccessfulEscapeTrait(Map<String, dynamic> escape) {
    final owner = '${escape['sourceTag'] ?? ''}';
    final trait =
        '${escape['subtraitId'] ?? (escape['stealth'] == true ? 'velo' : 'riflessi')}';
    if (!const {'velo', 'riflessi'}.contains(trait)) return;
    final encounterId = '${escape['encounterId'] ?? ''}';
    final entry = combatSubtraitExperienceEntry(
      encounterId: encounterId,
      fightInstanceId: '${escape['fightInstanceId'] ?? ''}',
      ownerTag: owner,
      create: true,
    );
    if (entry == null) return;
    entry['escapeTraits'] = <String>{
      ...(entry['escapeTraits'] as List? ?? const []).map((id) => '$id'),
      trait,
    }.toList();
  }

  Set<String> combatEscapeSubtraitsSnapshot({
    required String encounterId,
    required String fightInstanceId,
  }) =>
      (combatSubtraitExperienceEntry(
                    encounterId: encounterId,
                    fightInstanceId: fightInstanceId,
                  )?['escapeTraits']
                  as List? ??
              const [])
          .map((id) => '$id')
          .toSet();

  Map<String, int> grantCombatSubtraitExperienceBonus({
    required String settlementId,
    required String encounterId,
    required String fightInstanceId,
    double multiplier = 1.3,
    Set<String> escapeBonusTraits = const {},
  }) {
    if (settlementId.isEmpty || !multiplier.isFinite) return const {};
    final entry = combatSubtraitExperienceEntry(
      encounterId: encounterId,
      fightInstanceId: fightInstanceId,
    );
    if (entry == null) return const {};
    final claims = (entry['bonusClaims'] as List? ?? const [])
        .map((id) => '$id')
        .toSet();
    if (claims.isNotEmpty) return const {};
    claims.add(settlementId);
    final extraBasis = max(0, (multiplier * 1000).round() - 1000);
    final awarded = <String, int>{};
    final earned = entry['earned'] as Map? ?? const {};
    for (final stat in hiddenEyeStats) {
      final baseEarned = max(0, readIntValue(earned[stat.id]));
      var bonus = baseEarned * extraBasis ~/ 1000;
      if (escapeBonusTraits.contains(stat.id)) {
        bonus += (baseEarned + bonus) ~/ 4;
      }
      if (bonus <= 0) continue;
      oculusSubtraitMasteryApplyGain(stat, bonus);
      notifyHiddenEyeStatChanged(stat);
      awarded[stat.id] = bonus;
    }
    entry['bonusClaims'] = claims.toList();
    if (awarded.isNotEmpty) {
      aggiungiLog(
        '[EXP SOTTOTRATTI] Bonus fine fight: ${awarded.entries.map((e) => '${e.key} +${e.value}').join(', ')}.',
      );
    }
    programmaSalvataggio();
    return awarded;
  }

  int tiraDado(int faces, {bool countsAsCooldownRoll = true}) {
    final safeFaces = max(2, faces);
    if (countsAsCooldownRoll) {
      tickStructuredAbilityCooldowns('tiri');
    }
    final rolled = (sheetRollNaturalRandom ?? Random()).nextInt(safeFaces) + 1;
    // A Fate Katana turns a negative critical into an ordinary low roll.
    return rolled == 1 && hasFateKatana ? 2 : rolled;
  }

  int tiraD20({bool countsAsCooldownRoll = true}) {
    return tiraDado(20, countsAsCooldownRoll: countsAsCooldownRoll);
  }

  int esperienzaCriticaCore({
    required int dado,
    required int totale,
    int faces = 20,
  }) => oculumCoreRollExperienceGain(
    naturalRoll: dado,
    faces: faces,
    rollSucceeded: totale > 0,
    difficulty: normalizedCampaignDifficulty(),
  );

  String? chiaveEsperienzaCriticaStat(String label) {
    final normalized = label.trim().toLowerCase();
    if (normalized.startsWith('resil')) return 'resilienza';
    if (normalized.startsWith('vol') || normalized.startsWith('will')) {
      return 'volonta';
    }
    if (normalized.startsWith('mater')) return 'materia';
    if (normalized.startsWith('oculum')) return 'oculum';
    return null;
  }

  String registraEsperienzaCriticaStat({
    required String key,
    required int dado,
    required int totale,
    int faces = 20,
  }) {
    final gain = applyRebirthPartyRollExperience(
      esperienzaCriticaCore(dado: dado, totale: totale, faces: faces),
      barId: 'critical-stat:$key',
    );
    if (gain <= 0) return '';
    esperienzaCriticaStatistiche[key] =
        max(0, esperienzaCriticaStatistiche[key] ?? 0) + gain;
    programmaSalvataggio();
    var earned = 0;
    if (const {'vc', 'cm', 'iniziativa', 'aiuta_compagno'}.contains(key)) {
      while ((esperienzaCriticaStatistiche[key] ?? 0) >=
          oculumCoreRollExperienceTarget(
            key: key,
            difficulty: normalizedCampaignDifficulty(),
            earnedPoints: coreMasteryPoints[key] ?? 0,
          )) {
        final target = oculumCoreRollExperienceTarget(
          key: key,
          difficulty: normalizedCampaignDifficulty(),
          earnedPoints: coreMasteryPoints[key] ?? 0,
        );
        esperienzaCriticaStatistiche[key] =
            esperienzaCriticaStatistiche[key]! - target;
        coreMasteryPoints[key] = (coreMasteryPoints[key] ?? 0) + 1;
        earned++;
      }
      if (earned > 0) {
        invalidateDerivedDataCaches();
        aggiungiLog('[MAESTRIA] $key +$earned permanente.');
      }
    }
    notifyActiveSheetSummaryChanged();
    return ' EXP $key +$gain${earned > 0 ? ' · Maestria +$earned' : ''}';
  }

  void applyAutomaticAshForTurnProgress(int previous, int next) {
    if (next < previous) {
      automaticAshLastCheckedTurn = next;
      return;
    }
    final level = max(0, leggiNumero(livelloController));
    final firstAshTurn = oculumAutomaticAshFreeTurns(level) + 1;
    final firstTurn = max(
      firstAshTurn,
      max(previous + 1, automaticAshLastCheckedTurn + 1),
    );
    if (firstTurn > next) return;
    final random = Random.secure();
    for (var checkedTurn = firstTurn; checkedTurn <= next; checkedTurn++) {
      final chance = oculumAutomaticAshChancePercent(
        turn: checkedTurn,
        difficulty: campaignDifficulty,
        level: level,
        underStress: sottoStress,
      );
      final roll = random.nextInt(100) + 1;
      automaticAshLastCheckedTurn = checkedTurn;
      if (roll > chance) continue;
      final fainting = modificaCenereControllata(1);
      final message = t(
        'Cenere +1 automatica al turno $checkedTurn: '
            '$roll su 100, probabilita $chance% '
            '(${campaignDifficultyLabel()}).',
        'Automatic Ash +1 on turn $checkedTurn: '
            '$roll out of 100, $chance% chance '
            '(${campaignDifficultyLabel()}).',
      );
      aggiungiLog(fainting == null ? message : '$message\n$fainting');
    }
  }

  void checkAutomaticAshFromHpLoss(
    int before,
    int after, {
    String source = '',
  }) {
    final thresholds = oculumCrossedHpQuarterThresholds(
      before: before,
      after: after,
      maximum: maxHp(),
    );
    if (thresholds.isEmpty) return;
    final random = Random.secure();
    for (final remainingPercent in thresholds) {
      final chance = oculumHpLossAshChancePercent(
        remainingPercent: remainingPercent,
        difficulty: campaignDifficulty,
        underStress: sottoStress,
      );
      final roll = random.nextInt(100) + 1;
      final success = roll <= chance;
      final fainting = success ? modificaCenereControllata(1) : null;
      final sourceText = source.trim().isEmpty ? '' : ' ($source)';
      final message = t(
        'Soglia Vita $remainingPercent%$sourceText: $roll su 100, '
            'Cenere ${success ? "+1" : "non ottenuta"} '
            '(probabilita $chance%, ${campaignDifficultyLabel()}'
            '${sottoStress ? ", Sotto stress" : ""}).',
        'Life threshold $remainingPercent%$sourceText: $roll out of 100, '
            'Ash ${success ? "+1" : "not gained"} '
            '($chance% chance, ${campaignDifficultyLabel()}'
            '${sottoStress ? ", Under stress" : ""}).',
      );
      aggiungiLog(fainting == null ? message : '$message\n$fainting');
    }
  }

  void setPlayerReportedTurn(
    int value, {
    bool broadcast = true,
    bool advanceArt = true,
  }) {
    synchronizeFightStartCooldowns();
    ensurePartyQuests();
    if (broadcast &&
        realtimeService?.isConnected == true &&
        !realtimeIsMasterRole) {
      aggiungiLog(
        '[TURNISTICA] Il turno online segue quello condiviso dal Master.',
      );
      return;
    }
    final safe = max(0, value);
    if (safe == playerReportedTurn) return;
    final previous = playerReportedTurn;
    setState(() {
      playerReportedTurn = safe;
      final tag = sheetTagAt(schedaCorrente);
      final localTokenIndex = masterInitiativeTokens.indexWhere(
        (token) => '${token['sheetTag'] ?? token['id'] ?? ''}'.trim() == tag,
      );
      if (localTokenIndex >= 0) {
        masterInitiativeTokens[localTokenIndex]['reportedTurn'] = safe;
      }
    });
    if (safe > previous) {
      if (_doppelFormAt(schedaCorrente)?['active'] == true) {
        _restoreDoppelganger(schedaCorrente,
          combatSubtraitExperienceFightId(onlineCombatEncounterId), turn: true);
      }
      for (var turn = previous; turn < safe; turn++) {
        if (advanceArt) advanceArtSwitchTurn();
        processConditionTick(OculumConditionTickTrigger.endTurn);
        processConditionTick(OculumConditionTickTrigger.startTurn);
        tickStructuredAbilityCooldowns('turni', scheduleSave: false);
        tickPlanarTurn();
        advanceSmokingHerbs('turn');
      }
    }
    applyAutomaticAshForTurnProgress(previous, safe);
    if (safe > previous) {
      advanceCorruptionPersonalTurn(safe);
      advanceNecromancySummons(safe);
      final owner = sheetTagAt(schedaCorrente);
      unawaited(
        Future<void>.microtask(() => advanceWeldSpiderBeamTurn(owner, safe)),
      );
    }
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio(invalidateCaches: false);
    if (broadcast) {
      sendRealtimeReportedTurn(
        sheetTag: sheetTagAt(schedaCorrente),
        turn: safe,
        senderRole: realtimeIsMasterRole ? 'master' : 'player',
      );
      if (realtimeIsMasterRole) sendRealtimeInitiativeSnapshotIfPublished();
    }
  }

  void setMasterTokenReportedTurn(int index, int value) {
    if (index < 0 || index >= masterInitiativeTokens.length) return;
    final safe = max(0, value);
    final token = masterInitiativeTokens[index];
    if ('${token['sheetTag'] ?? token['id'] ?? ''}' ==
        sheetTagAt(schedaCorrente)) {
      setPlayerReportedTurn(safe, broadcast: false);
    }
    setState(() {
      token['reportedTurn'] = safe;
      token['updatedAt'] = DateTime.now().toIso8601String();
      if ('${token['sheetTag'] ?? token['id'] ?? ''}'.trim() ==
          sheetTagAt(schedaCorrente)) {
        playerReportedTurn = safe;
      }
    });
    programmaSalvataggio(invalidateCaches: false);
    sendRealtimeReportedTurn(
      sheetTag: '${token['sheetTag'] ?? token['id'] ?? ''}',
      turn: safe,
      senderRole: 'master',
    );
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  int activeCriticalLevel() {
    return max(0, leggiNumero(livelloController) + rebirthLevelBonus());
  }

  int activeCriticalGrade() {
    return max(0, leggiNumero(gradoController));
  }

  int criticalDieModifier(int roll, int faces, {int? level, int? grade}) {
    if (faces <= 1) return 0;
    final criticalLevel = max(0, level ?? activeCriticalLevel());
    final criticalGrade = max(0, grade ?? activeCriticalGrade());
    final halfDie = faces ~/ 2;
    if (roll == faces) return halfDie + criticalLevel + criticalGrade * 6;
    if (roll == 1) return -(halfDie + criticalLevel + criticalGrade * 3);
    return 0;
  }

  String signedRollPart(int value) {
    if (value > 0) return '+$value';
    return '$value';
  }

  int rollTotalWithCritical(
    int roll,
    int faces,
    Iterable<int> bonuses, {
    int? level,
    int? grade,
    int? difficulty,
  }) {
    return roll +
        criticalDieModifier(roll, faces, level: level, grade: grade) +
        bonuses.fold<int>(0, (a, b) => a + b) +
        consumeParasiteControllerPenalty() +
        modificatoreDifficoltaTiro(difficulty: difficulty);
  }

  String rollFormulaWithCritical({
    required int roll,
    required int faces,
    Iterable<int> bonuses = const <int>[],
    int? level,
    int? grade,
    int? difficulty,
    int? resolvedTotal,
  }) {
    final parts = <String>['$roll'];
    final critical = criticalDieModifier(
      roll,
      faces,
      level: level,
      grade: grade,
    );
    if (critical != 0) parts.add(signedRollPart(critical));
    for (final bonus in bonuses) {
      if (bonus != 0) parts.add(signedRollPart(bonus));
    }
    final difficultyModifier = modificatoreDifficoltaTiro(
      difficulty: difficulty,
    );
    if (difficultyModifier != 0) parts.add(signedRollPart(difficultyModifier));
    final total =
        resolvedTotal ??
        rollTotalWithCritical(
          roll,
          faces,
          bonuses,
          level: level,
          grade: grade,
          difficulty: difficulty,
        );
    final resolvedDifficulty = difficulty ?? difficoltaTiro();
    final difficultyText = resolvedDifficulty == 0
        ? ''
        : ' (DT ${signedRollPart(resolvedDifficulty)})';
    final zeroOutcome = oculumRollZeroOutcomeText(
      total: total,
      difficulty: resolvedDifficulty,
    );
    return '${parts.join()}=$total$difficultyText$zeroOutcome';
  }

  bool isEnemySheetAt(int index) {
    if (index >= 0 && index < schedePersonaggio.length) {
      final side = '${schedePersonaggio[index]['masterSideOverride'] ?? ''}'
          .trim()
          .toLowerCase();
      if (side == 'enemy' || side == 'ally' || side == 'neutral') {
        return side == 'enemy';
      }
    }
    return _sheetTypeIsEnemy(index);
  }

  bool _sheetTypeIsEnemy(int index) {
    final tipo = tipoSchedaPersonaggio(index).trim().toLowerCase();
    return tipo.contains('mostro') ||
        tipo.contains('boss') ||
        tipo.contains('nemic');
  }

  String sheetSideAt(int index) {
    if (index >= 0 && index < schedePersonaggio.length) {
      final override = '${schedePersonaggio[index]['masterSideOverride'] ?? ''}'
          .trim()
          .toLowerCase();
      if (override == 'enemy' || override == 'ally' || override == 'neutral') {
        return override;
      }
    }
    return isEnemySheetAt(index) ? 'enemy' : 'ally';
  }

  Future<void> setSheetSideOverride(int index, String side) async {
    if (index < 0 || index >= schedePersonaggio.length) return;

    final normalized = side.trim().toLowerCase();
    final allowed =
        normalized == 'enemy' ||
        normalized == 'ally' ||
        normalized == 'neutral';
    final value = allowed ? normalized : '';
    final tag = sheetTagAt(index);
    for (final token in masterInitiativeTokens) {
      if ('${token['sheetTag'] ?? token['sheetId'] ?? ''}' != tag) continue;
      if (!_allowVentusLiveSide(
        masterInitiativeTokens,
        value.isNotEmpty
            ? value
            : (_sheetTypeIsEnemy(index) ? 'enemy' : 'ally'),
        token: token,
      )) {
        return;
      }
    }

    salvaSchedaCorrenteInMemoria();

    setState(() {
      schedePersonaggio[index]['masterSideOverride'] = value;
      for (final token in masterInitiativeTokens) {
        if ('${token['sheetTag'] ?? token['sheetId'] ?? ''}' == tag) {
          token['side'] = sheetSideAt(index);
        }
      }
      risultato = value.isEmpty
          ? t(
              'Lato token automatico per ${nomeSchedaPersonaggio(index)}.',
              'Automatic token side for ${nomeSchedaPersonaggio(index)}.',
            )
          : t(
              '${nomeSchedaPersonaggio(index)} segnato come ${masterInitiativeSideLabel(value)}.',
              '${nomeSchedaPersonaggio(index)} marked as ${masterInitiativeSideLabel(value)}.',
            );
      aggiungiLog(risultato);
    });

    await salvaDati();
    if (sheetInMasterPartyAt(index)) {
      sendRealtimeSharedSheetAt(index);
    }
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  String sheetImageBase64At(int index) {
    if (index == schedaCorrente && immaginePersonaggio != null) {
      return base64Encode(immaginePersonaggio!);
    }

    if (index < 0 || index >= schedePersonaggio.length) return '';
    return '${schedePersonaggio[index]['immaginePersonaggioBase64'] ?? ''}';
  }

  bool sheetIsOwnLocalSheetAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return false;
    return !readBoolValue(schedePersonaggio[index]['realtimeSharedSheet']);
  }

  bool canUseSharedSheetsForMasterInitiative() {
    return modalitaMaster ||
        isMasterHost ||
        sonoCoMaster ||
        realtimeCanBrowseOtherSheets;
  }

  bool _usesOculusIIAt(int index) => index == schedaCorrente
      ? oculusModActive && oculusIsV2(oculusModData)
      : _requiresOculusIIRules(schedePersonaggio[index]);

  bool sheetCanBeAddedToMasterInitiative(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return false;
    if (_isPosteaWolf(schedePersonaggio[index])) return false;
    if (_usesOculusIIAt(index)) return false;
    return sheetIsOwnLocalSheetAt(index) ||
        canUseSharedSheetsForMasterInitiative();
  }

  List<int> masterInitiativeAddableLocalSheetIndexes() {
    assicuraTagSchede();
    final indexes = <int>[];
    for (int i = 0; i < schedePersonaggio.length; i++) {
      if (sheetCanBeAddedToMasterInitiative(i)) indexes.add(i);
    }
    return indexes;
  }

  int ensureRealtimeSharedSheetForInitiative(int remoteIndex) {
    if (!canUseSharedSheetsForMasterInitiative()) return -1;
    if (remoteIndex < 0 || remoteIndex >= realtimeSharedSheets.length) {
      return -1;
    }

    final record = realtimeSharedSheets[remoteIndex];
    if (_requiresOculusIIRules(record['sheet'])) return -1;
    final key = '${record['key'] ?? ''}';
    if (key.isEmpty) return -1;

    var localIndex = realtimeLocalSheetIndexForKey(key);
    if (localIndex < 0) {
      localIndex = storeRealtimeSheetForLocal(record);
      schedePersonaggio[localIndex]['inMasterParty'] = true;
    } else if (!readBoolValue(
      schedePersonaggio[localIndex]['realtimeDirtyLocal'],
    )) {
      storeRealtimeSheetForLocal(record, existingIndex: localIndex);
    }

    return localIndex;
  }

  void mostraDadoCentrale({
    required String valore,
    required bool criticoUno,
    required bool criticoVenti,
    int facce = 20,
  }) {
    dadoOverlayTimer?.cancel();
    dadoOverlayRevealTimer?.cancel();
    final reduceEffects = MediaQuery.disableAnimationsOf(context);

    final slotValue = slotMachineRollsEnabled
        ? criticoUno
              ? 'PERICOLO | PERICOLO | PERICOLO'
              : criticoVenti
              ? 'SUCCESSO CRITICO | SUCCESSO CRITICO | SUCCESSO CRITICO'
              : slotMachineLastSucceeded
              ? 'PRESO | PRESO | PRESO'
              : 'MANCATO | ${Random.secure().nextBool() ? 'PRESO' : 'MANCATO'} | MANCATO'
        : valore;
    _applyDadoCentraleOverlayState(
      valore: slotValue,
      criticoUno: criticoUno,
      criticoVenti: criticoVenti,
      facce: facce,
      reduceEffects: reduceEffects,
    );
    notifyDiceOverlayChanged();

    _scheduleDadoCentraleOverlayTimers(reduceEffects: reduceEffects);
  }

  bool resolveSlotMachineSuccess({
    required int naturalRoll,
    int naturalMaximum = 20,
  }) {
    if (!slotMachineRollsEnabled) return true;
    if (naturalRoll == 1) return false;
    if (naturalRoll == naturalMaximum) return true;
    return Random.secure().nextInt(100) < slotMachineSuccessChance;
  }

  void _applyDadoCentraleOverlayState({
    required String valore,
    required bool criticoUno,
    required bool criticoVenti,
    required int facce,
    required bool reduceEffects,
  }) {
    dadoOverlay = valore;
    dadoOverlayFacce = facce;
    dadoOverlaySpinSeed++;
    overlayCriticoUno = criticoUno;
    overlayCriticoVenti = criticoVenti;
    mostraOverlayDado = true;
    dadoOverlayMostraRisultato = reduceEffects;
    dadoOverlayDismissibile = false;
    showDiceAboveCurrentRoute();
  }

  void _scheduleDadoCentraleOverlayTimers({required bool reduceEffects}) {
    if (!reduceEffects) {
      dadoOverlayRevealTimer = Timer(const Duration(milliseconds: 900), () {
        if (!mounted) return;

        dadoOverlayMostraRisultato = true;
        notifyDiceOverlayChanged();
      });
    }

    dadoOverlayTimer = Timer(
      Duration(milliseconds: reduceEffects ? 300 : 900),
      () {
        if (!mounted) return;

        dadoOverlayDismissibile = true;
        notifyDiceOverlayChanged();
      },
    );
  }

  void scheduleCombatRollSave() {
    programmaSalvataggio(
      invalidateCaches: false,
      delay: const Duration(milliseconds: 2600),
    );
  }

  Future<_ReviewedSheetRoll?> _reviewInteractiveSheetRoll({
    required String label,
    required int natural,
    required int faces,
    required int total,
    required int Function(int natural) totalForNatural,
    required bool reviewFailure,
    required bool Function(int natural, int total) succeeds,
    int reservedFortune = 0,
    bool Function()? canCommit,
    _OpposedSheetRollReview? reviewOpposed,
  }) async {
    if (reviewOpposed == null && reviewFailure && !succeeds(natural, total)) {
      return reviewFailedSheetRoll(
        label: label,
        natural: natural,
        faces: faces,
        total: total,
        totalForNatural: totalForNatural,
        succeeds: succeeds,
        reservedFortune: reservedFortune,
        canCommit: canCommit,
      );
    }
    // Keep the identity that rolled, even while waiting for Luck or defenses.
    final chaosAtRoll = identityIsChaos;
    final fortune =
        canOfferMagicalLuckOnRoll(schedaCorrente, reserved: reservedFortune)
        ? await offerMagicalLuckOnRoll(
            label: label,
            natural: '$natural',
            total: total,
            reserved: reservedFortune,
            canCommit: canCommit,
          )
        : 0;
    if (!mounted || fortune == null || canCommit?.call() == false) return null;
    if (reviewOpposed == null) {
      return (
        natural: natural,
        total: total + fortune,
        fortune: fortune,
        note: '',
      );
    }
    final revised = await reviewOpposed(
      natural,
      faces,
      total + fortune,
      (replacement) => totalForNatural(replacement) + fortune,
      chaosAtRoll,
    );
    if (!mounted || revised == null || canCommit?.call() == false) return null;
    return (
      natural: revised.natural,
      total: revised.total,
      fortune: fortune + revised.fortune,
      note: revised.note,
    );
  }

  String _reviewedSheetRollNote(String note) => note.isEmpty ? '' : '\n$note';

  ({
    int level,
    int grade,
    int difficulty,
    int parasitePenalty,
    int Function(int) totalForNatural,
  })
  _captureSheetRollMath(int faces, int bonus) {
    final level = activeCriticalLevel();
    final grade = activeCriticalGrade();
    final difficulty = difficoltaTiro();
    final parasitePenalty = consumeParasiteControllerPenalty();
    final fixedBonus =
        bonus +
        parasitePenalty +
        modificatoreDifficoltaTiro(difficulty: difficulty);
    return (
      level: level,
      grade: grade,
      difficulty: difficulty,
      parasitePenalty: parasitePenalty,
      totalForNatural: (natural) =>
          fixedBonus +
          natural +
          criticalDieModifier(natural, faces, level: level, grade: grade),
    );
  }

  Future<void> rollSheetValue(
    String name,
    int bonus, {
    bool applyGlobalRollModifier = true,
  }) => tiraValoreSpeciale(
    name,
    bonus,
    applyGlobalRollModifier: applyGlobalRollModifier,
    reviewFailure: true,
  );

  Future<void> rollSheetStat(String name, int value) =>
      tiraStat(name, value, reviewFailure: true);

  Future<void> rollSheetSubtrait(HiddenEyeStat stat) =>
      tiraSottotrattoOcchio(stat, reviewFailure: true);

  Future<void> tiraStat(
    String nome,
    int valore, {
    bool reviewFailure = false,
    void Function(int naturalRoll, int total)? onResolved,
  }) async {
    if (sheetRollReview != null) return;
    oculumProfileMark('roll_stat');
    final natural = tiraD20();
    final oculumSpend = consumaOculumTiro();
    final bonus =
        consumeCombatHelp() +
        oculumStatRollBonus(
          statValue: valore,
          levelGradeBonus: bonusLivelloGrado(),
          quickBonus: statRollQuickBonus(nome),
          extraBonus:
              oculumSpend.bonus +
              (oculumStatKey(nome) == 'oculum' && hasCondition('anima_staccata')
                  ? -12
                  : 0),
        );
    final calculation = _captureSheetRollMath(20, bonus);
    final totalForNatural = calculation.totalForNatural;
    final review = await _reviewInteractiveSheetRoll(
      label: nome,
      natural: natural,
      faces: 20,
      total: totalForNatural(natural),
      totalForNatural: totalForNatural,
      reviewFailure: reviewFailure,
      succeeds: (_, total) => total >= 0,
    );
    if (!mounted || review == null) return;
    final dado = review.natural;
    final magicalLuck = review.fortune;
    final totale = review.total;
    final reviewNote = _reviewedSheetRollNote(review.note);
    final formula = rollFormulaWithCritical(
      roll: dado,
      faces: 20,
      bonuses: [bonus, calculation.parasitePenalty],
      level: calculation.level,
      grade: calculation.grade,
      difficulty: calculation.difficulty,
      resolvedTotal: totalForNatural(dado),
    );
    final testoDado = magicalLuckRollFormula(formula, magicalLuck, totale);
    slotMachineLastSucceeded = resolveSlotMachineSuccess(naturalRoll: dado);
    final baseRollExperience = oculumRollExperienceGain(
      naturalRoll: dado,
      faces: 20,
      rollSucceeded: slotMachineRollsEnabled
          ? slotMachineLastSucceeded
          : totale > 0,
    );
    final expGuadagnata = applyRebirthPartyRollExperience(
      baseRollExperience,
      barId: 'character-roll-exp',
    );

    final statConsumata = consumoElevatoStatKey(nome);
    final statoForzaLog = registraTiroStatoForza();
    final expText = applicaEsperienzaFlat(
      expGuadagnata,
      motivo: t('Tiro superato', 'Successful roll'),
    );
    final coreKey = chiaveEsperienzaCriticaStat(nome);
    final coreExpText = coreKey == null
        ? ''
        : registraEsperienzaCriticaStat(
            key: coreKey,
            dado: dado,
            totale: totale,
          );
    dadoMostrato = testoDado;
    dadoMostratoFacce = 20;
    tiroCriticoUno = dado == 1;
    tiroCriticoVenti = dado == 20;
    risultato =
        '$nome: $testoDado$reviewNote$statoForzaLog$expText$coreExpText';
    aggiungiLog(
      '${oculumResolvedRollLog(label: nome, total: totale)}$reviewNote$statoForzaLog$expText$coreExpText',
    );
    registerValidRoll(consumoStatKey: statConsumata);
    if (oculumStatKey(nome) == 'oculum' && hasCondition('anima_staccata')) {
      processConditionTick(OculumConditionTickTrigger.action);
    }
    notifyDiceResultChanged();
    if (statoForzaLog.isNotEmpty ||
        (consumoElevato && statConsumata.isNotEmpty)) {
      scheduleCombatRollSave();
    }

    mostraDadoCentrale(
      valore: testoDado,
      criticoUno: dado == 1,
      criticoVenti: dado == 20,
    );
    scheduleCombatRollRealtime(
      label: nome,
      roll: dado,
      bonus: totale - dado,
      total: totale,
    );
    onResolved?.call(dado, totale);
  }

  Future<void> tiraValoreSpeciale(
    String nome,
    int bonus, {
    int rollFaces = 20,
    bool applyGlobalRollModifier = true,
    bool resourceAlreadySpent = false,
    bool defenseRoll = false,
    bool attackRoll = false,
    bool consumePreparedAttackEffects = true,
    bool oculumPowered = false,
    String? actionLabel,
    void Function(int damageBonus)? onOculumDamageBonus,
    void Function(int naturalRoll, int total)? onResolved,
    bool Function()? canCommitFortuneRoll,
    bool reviewFailure = false,
    bool Function(int natural, int total)? reviewSucceeded,
    _OpposedSheetRollReview? reviewOpposed,
  }) async {
    if (sheetRollReview != null) return;
    oculumProfileMark('roll_special');
    final rollName = nome.trim().toLowerCase();
    defenseRoll =
        defenseRoll || const {'cm', 'difesa', 'defense'}.contains(rollName);
    final defenseOrigin = defenseRoll
        ? (sheetFeedbackTarget, onlineCombatEncounterId)
        : null;
    final standaloneTurnRoll =
        actionLabel == null &&
        onResolved == null &&
        rollName != 'iniziativa' &&
        rollName != 'initiative';
    if (!resourceAlreadySpent &&
        standaloneTurnRoll &&
        !await spendCombatRollResource()) {
      return;
    }
    if (!mounted ||
        defenseRoll &&
            defenseOrigin != (sheetFeedbackTarget, onlineCombatEncounterId)) {
      return;
    }
    final attack = {
      'vc',
      'danno',
      'damage',
    }.contains(nome.trim().toLowerCase());
    final initiativeRoll = const {
      'iniziativa',
      'initiative',
    }.contains(nome.trim().toLowerCase());
    final preparedDamage =
        attack &&
            activeStructuredEffects.any(
              (effect) => effect['mode'] == 'prossima_azione',
            )
        ? dannoTotale()
        : null;
    final faces = max(2, rollFaces);
    final natural = tiraDado(faces);
    final oculumSpend = consumaOculumTiro(forAttack: attack);
    final reactionRollBonus = consumePendingReactionRollBonus(
      opposedAttack: reviewOpposed != null,
    );
    final bonusTotale =
        bonus +
        (initiativeRoll ? iniziativaNonFerita() - iniziativa() : 0) -
        fractureRollPenalty(nome) +
        consumeCombatHelp() +
        (applyGlobalRollModifier ? tiroGlobaleBonus() : 0) +
        oculumSpend.bonus +
        dustInfusionRollBonus(
          usesOculum: oculumSpend.spent > 0 || oculumPowered,
          attack: attack || attackRoll,
          defense: defenseRoll,
        ) +
        (attack || attackRoll ? posteaHomingPlasmaAttackBonus : 0) +
        reactionRollBonus;
    final calculation = _captureSheetRollMath(faces, bonusTotale);
    final rawTotalForNatural = calculation.totalForNatural;
    final woundPercent = initiativeRoll
        ? oculumWoundedInitiativePercent(hp: hpCorrenti(), maxHp: maxHp())
        : 100;
    final previewShieldPenalty = defenseRoll
        ? oculumShieldBreakDefensePenalty
        : 0;
    int totalForNatural(int value) {
      final raw = rawTotalForNatural(value);
      return (raw <= 0 ? raw : raw * woundPercent ~/ 100) -
          previewShieldPenalty;
    }

    final review = await _reviewInteractiveSheetRoll(
      label: actionLabel ?? nome,
      natural: natural,
      faces: faces,
      total: totalForNatural(natural),
      totalForNatural: totalForNatural,
      reviewFailure: reviewFailure,
      succeeds: reviewSucceeded ?? (_, total) => total >= 0,
      canCommit: canCommitFortuneRoll,
      reviewOpposed: reviewOpposed,
    );
    if (!mounted ||
        review == null ||
        defenseRoll &&
            (defenseOrigin != (sheetFeedbackTarget, onlineCombatEncounterId) ||
                canCommitFortuneRoll?.call() == false)) {
      return;
    }
    final shieldPenalty = defenseRoll
        ? takeOculumShieldBreakDefensePenalty()
        : 0;
    final dado = review.natural;
    final magicalLuck = review.fortune;
    final totale = review.total + previewShieldPenalty - shieldPenalty;
    final reviewNote = _reviewedSheetRollNote(review.note);
    final rawFormula = rollFormulaWithCritical(
      roll: dado,
      faces: faces,
      bonuses: [
        bonusTotale - (woundPercent == 100 ? shieldPenalty : 0),
        calculation.parasitePenalty,
      ],
      level: calculation.level,
      grade: calculation.grade,
      difficulty: calculation.difficulty,
      resolvedTotal:
          rawTotalForNatural(dado) - (woundPercent == 100 ? shieldPenalty : 0),
    );
    final formula = woundPercent == 100
        ? rawFormula
        : '$rawFormula ×$woundPercent%${shieldPenalty == 0 ? '' : ' −$shieldPenalty'} = ${totale - magicalLuck}';
    final testoDado = magicalLuckRollFormula(formula, magicalLuck, totale);
    var gerinResonanceText = '';
    if ((nome.trim().toLowerCase() == 'danno' ||
            nome.trim().toLowerCase() == 'damage' ||
            nome.trim().toLowerCase() == 'vc') &&
        totale > 20) {
      final resonanceWeapons =
          inventario
              .where(
                (item) =>
                    item.arma &&
                    item.equipaggiata &&
                    canEquipInventoryItem(item) &&
                    item.craftData['gerinResonanceGrade'] != null &&
                    readIntValue(item.craftData['gerinResonanceTriggers']) < 3,
              )
              .toList()
            ..sort(
              (a, b) => readIntValue(
                b.craftData['gerinResonanceGrade'],
              ).compareTo(readIntValue(a.craftData['gerinResonanceGrade'])),
            );
      for (final weapon in resonanceWeapons) {
        final grade = max(
          0,
          readIntValue(weapon.craftData['gerinResonanceGrade']),
        );
        final previous = max(
          0,
          readIntValue(weapon.craftData['gerinResonanceTriggers']),
        );
        final gain = oculumGerinResonanceGain(
          grade: grade,
          attackTotal: totale,
          previousTriggers: previous,
        );
        if (gain <= 0 || oculumTotale() >= oculumMassimo()) continue;
        final applied = addOculum(gain, scheduleSave: false);
        if (applied <= 0) continue;
        weapon.craftData = {
          ...weapon.craftData,
          'gerinResonanceTriggers': previous + 1,
        };
        gerinResonanceText = t(
          '\nRisonanza di Gerin: +$applied Oculum ($previous/3 scariche, resa decrescente; si ricarica al Riposo Lungo).',
          '\nGerin resonance: +$applied Oculum ($previous/3 charges, diminishing yield; recharges on Long Rest).',
        );
        break;
      }
    }
    slotMachineLastSucceeded = resolveSlotMachineSuccess(
      naturalRoll: dado,
      naturalMaximum: faces,
    );
    final baseRollExperience = oculumRollExperienceGain(
      naturalRoll: dado,
      faces: faces,
      rollSucceeded: slotMachineRollsEnabled
          ? slotMachineLastSucceeded
          : totale > 0,
    );
    final expGuadagnata = applyRebirthPartyRollExperience(
      baseRollExperience,
      barId: 'character-roll-exp',
    );

    final statoForzaLog = registraTiroStatoForza();
    final expText = applicaEsperienzaFlat(
      expGuadagnata,
      motivo: t('Tiro superato', 'Successful roll'),
    );
    final coreExpText = nome == 'VC' || nome == 'CM' || nome == 'Iniziativa'
        ? registraEsperienzaCriticaStat(
            key: nome.toLowerCase(),
            dado: dado,
            totale: totale,
            faces: faces,
          )
        : '';
    final preparedDamageText =
        consumePreparedAttackEffects &&
            preparedDamage != null &&
            consumeNextAttackStructuredEffects()
        ? t(
            '\nDanno inflitto nell’azione precedente: $preparedDamage. Bonus consumato con questo attacco.',
            '\nDamage from the previous action: $preparedDamage. Bonus consumed by this attack.',
          )
        : '';
    dadoMostrato = testoDado;
    dadoMostratoFacce = faces;
    tiroCriticoUno = dado == 1;
    tiroCriticoVenti = dado == faces;
    risultato =
        '${actionLabel ?? nome}: $testoDado$reviewNote$statoForzaLog$expText$coreExpText$gerinResonanceText$preparedDamageText';
    aggiungiLog(
      '${oculumResolvedRollLog(label: actionLabel ?? nome, total: totale)}$reviewNote$statoForzaLog$expText$coreExpText$gerinResonanceText$preparedDamageText',
    );
    registerValidRoll(consumoStatKey: consumoElevatoStatKey(nome));
    notifyDiceResultChanged();
    if (statoForzaLog.isNotEmpty || gerinResonanceText.isNotEmpty) {
      scheduleCombatRollSave();
    }

    mostraDadoCentrale(
      valore: testoDado,
      criticoUno: dado == 1,
      criticoVenti: dado == faces,
      facce: faces,
    );
    scheduleCombatRollRealtime(
      label: preparedDamageText.isEmpty
          ? actionLabel ?? nome
          : '${actionLabel ?? nome} · Danno azione precedente $preparedDamage',
      roll: dado,
      bonus: totale - dado,
      total: totale,
    );
    onOculumDamageBonus?.call(oculumSpend.damageBonus);
    if (dado == faces) recoverPlanePressureCritical();
    onResolved?.call(dado, totale);
    if (standaloneTurnRoll) await flushPendingCombatTurnResources();
  }

  Future<void> tiraSottotrattoOcchio(
    HiddenEyeStat stat, {
    int rollFaces = 20,
    String? actionLabel,
    bool resourceAlreadySpent = false,
    bool defenseRoll = false,
    int? opposingTotal,
    int logPenalty = 0,
    bool appliesAttackDamageBonus = false,
    bool oculumPowered = false,
    bool consumeRollStats = true,
    void Function(int damageBonus)? onOculumDamageBonus,
    void Function(int naturalRoll, int total)? onResolved,
    bool Function()? canCommitFortuneRoll,
    bool reviewFailure = false,
    bool Function(int natural, int total)? reviewSucceeded,
    _OpposedSheetRollReview? reviewOpposed,
  }) async {
    if (sheetRollReview != null) return;
    oculumProfileMark('roll_subtrait');
    final defenseOrigin = defenseRoll
        ? (sheetFeedbackTarget, onlineCombatEncounterId)
        : null;
    if (oculumScoutReadingStatIds.contains(stat.id) &&
        actionLabel == null &&
        onResolved == null) {
      await scoutCombatTarget(requestedStat: stat);
      return;
    }
    final standaloneTurnRoll =
        actionLabel == null && onResolved == null && stat.id != 'iniziativa';
    if (!resourceAlreadySpent &&
        standaloneTurnRoll &&
        !await spendCombatRollResource()) {
      return;
    }
    if (!mounted ||
        defenseRoll &&
            defenseOrigin != (sheetFeedbackTarget, onlineCombatEncounterId)) {
      return;
    }
    if (consumeRollStats && stat.id == 'manifestazione_potere') {
      final consumptionRoll = Random.secure().nextInt(100);
      final consumed = oculumManifestationConsumesOculum(consumptionRoll)
          ? spendOculum(1, scheduleSave: false)
          : 0;
      aggiungiLog(
        'Manifestazione del Potere · controllo unico 13%: ${consumptionRoll + 1}/100. ${consumed > 0 ? '-1 Oculum.' : 'Nessun consumo${oculumTotale() <= 0 ? ': riserva esaurita' : ''}.'}',
      );
      if (consumed > 0) {
        recordCurrentOculumProgress();
        scheduleRealtimeOculumChanged();
        scheduleCombatRollSave();
      }
    }
    final combatXpContext = currentCombatSubtraitExperienceContext();
    final combatXpReceipt =
        'subtrait:${sheetTagAt(schedaCorrente)}:${DateTime.now().microsecondsSinceEpoch}:${stat.id}';
    final faces = max(2, rollFaces);
    final natural = tiraDado(faces);
    final oculumSpend = consumeRollStats
        ? consumaOculumTiro(forAttack: appliesAttackDamageBonus)
        : (spent: 0, bonus: 0, damageBonus: 0);
    final reactionRollBonus = consumePendingReactionRollBonus(
      opposedAttack: reviewOpposed != null,
    );
    final bonus =
        hiddenEyeTotal(stat) -
        artWeakPointRollPenalty(actionLabel ?? '') -
        fractureRollPenalty(stat.id) +
        consumeCombatHelp() +
        hiddenEyeStatRollQuickBonus(stat) +
        racialSubtraitRollBonus(stat.id) +
        tiroGlobaleBonus() +
        oculumSpend.bonus +
        dustInfusionRollBonus(
          usesOculum: oculumSpend.spent > 0 || oculumPowered,
          attack: appliesAttackDamageBonus,
          defense: defenseRoll,
        ) +
        (appliesAttackDamageBonus ? posteaHomingPlasmaAttackBonus : 0) +
        reactionRollBonus +
        (stat.id == 'drop'
            ? oculumDropDifficultyBonus(normalizedCampaignDifficulty())
            : 0);
    final label = actionLabel == null
        ? '${stat.nome} (${hiddenEyeGroupLabel(hiddenEyeStatGroup(stat.id))})'
        : '$actionLabel · ${stat.nome}';
    final usaFortuna = stat.id == 'fortuna';
    final reservedLuck = usaFortuna ? 1 : 0;
    final calculation = _captureSheetRollMath(faces, bonus);
    final previewShieldPenalty = defenseRoll
        ? oculumShieldBreakDefensePenalty
        : 0;
    int totalForNatural(int value) =>
        calculation.totalForNatural(value) - previewShieldPenalty;
    final review = await _reviewInteractiveSheetRoll(
      label: label,
      natural: natural,
      faces: faces,
      total: totalForNatural(natural),
      totalForNatural: totalForNatural,
      reviewFailure: reviewFailure,
      succeeds:
          reviewSucceeded ??
          (_, total) => total - logPenalty >= (opposingTotal ?? 0),
      reservedFortune: reservedLuck,
      canCommit: canCommitFortuneRoll,
      reviewOpposed: reviewOpposed,
    );
    if (!mounted ||
        review == null ||
        defenseRoll &&
            (defenseOrigin != (sheetFeedbackTarget, onlineCombatEncounterId) ||
                canCommitFortuneRoll?.call() == false)) {
      return;
    }
    final shieldPenalty = defenseRoll
        ? takeOculumShieldBreakDefensePenalty()
        : 0;
    final dado = review.natural;
    final magicalLuck = review.fortune;
    final totale = review.total + previewShieldPenalty - shieldPenalty;
    final reviewNote = _reviewedSheetRollNote(review.note);
    final schivataOculumOttenuta =
        stat.id == 'riflessi' &&
        dado == 20 &&
        oculumReflexCriticalAwardsDodge(
          subtraitId: stat.id,
          naturalRoll: dado,
          percentileRoll: Random.secure().nextInt(100),
        );
    if (schivataOculumOttenuta) {
      setState(() => schivateOculumBonus++);
      programmaSalvataggio();
    }
    final baseFormula = rollFormulaWithCritical(
      roll: dado,
      faces: faces,
      bonuses: [bonus - shieldPenalty, calculation.parasitePenalty],
      level: calculation.level,
      grade: calculation.grade,
      difficulty: calculation.difficulty,
      resolvedTotal: totale - magicalLuck,
    );
    final testoDado = magicalLuckRollFormula(baseFormula, magicalLuck, totale);
    if (schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length) {
      final usageSheet = schedePersonaggio[schedaCorrente];
      final usageRaw = usageSheet['subtraitRollUseCounts'];
      final usage = usageRaw is Map
          ? Map<String, dynamic>.from(usageRaw)
          : <String, dynamic>{};
      usage[stat.id] = max(0, readIntValue(usage[stat.id])) + 1;
      usageSheet['subtraitRollUseCounts'] = usage;
      if (combatXpContext != null) {
        _recordFirstKillRoll(combatXpContext, stat.id, combatXpReceipt);
      }
    }
    final utilityCombat =
        actionLabel?.toLowerCase().contains('utility') ?? false;
    if (utilityCombat &&
        currentCombatIsActive() &&
        hiddenEyeTotal(stat) >= 10 &&
        dado > 10) {
      final sheet = schedePersonaggio[schedaCorrente];
      if (stat.id == 'concentrazione') {
        if (sheet['combatConcentrationPending'] != true) {
          balenaRayPreparation?['balenaFocusTurn'] = playerReportedTurn;
        }
        sheet['combatConcentrationPending'] = true;
        focusWeldSpiderBeam(playerReportedTurn);
        aggiungiLog(
          '[CONCENTRAZIONE] Tiro $dado: attivata per la prossima azione di combattimento (+10% Danni se attacchi, +12% Difesa se ti difendi).',
        );
        programmaSalvataggio();
      } else if (stat.id == 'adattamento') {
        final reduction = 1 + (dado - 10);
        sheet['combatAdaptationReductionPending'] = max(
          reduction,
          readIntValue(sheet['combatAdaptationReductionPending']),
        );
        aggiungiLog(
          '[ADATTAMENTO] Tiro $dado: il prossimo danno ricevuto è ridotto di $reduction.',
        );
        programmaSalvataggio();
      }
    }
    onOculumDamageBonus?.call(oculumSpend.damageBonus);
    if (dado == faces) recoverPlanePressureCritical();
    onResolved?.call(dado, totale);
    final karmaNonConsumabile = stat.id == 'nodo';
    final consumptionGroup = stat.id == 'investigazione'
        ? oculumInvestigationEffectiveStat(
            materia: materiaTotale(),
            volonta: volontaTotale(),
          )
        : hiddenEyeStatGroup(stat.id);
    final statConsumata = !consumeRollStats || usaFortuna || karmaNonConsumabile
        ? ''
        : consumoElevatoStatKey(stat.nome, subtraitGroup: consumptionGroup);
    final consumoFortuna = usaFortuna ? consumeFortunaForRoll() : 0;
    final consumoBaseLog = karmaNonConsumabile
        ? t(' Karma non si consuma.', ' Karma is not consumed.')
        : consumoFortuna > 0
        ? t(
            ' Fortuna ${fortuna + consumoFortuna} -> $fortuna (-1, eccezione speciale).',
            ' Luck ${fortuna + consumoFortuna} -> $fortuna (-1, special exception).',
          )
        : usaFortuna
        ? t(
            ' Nessun punto Fortuna disponibile.',
            ' No Fortune point available.',
          )
        : '';
    final baseMasteryGain = oculusSubtraitMasteryGainForDieAndGrade(
      dado,
      leggiNumero(gradoController),
    );
    final masteryGain = applyRebirthPartyRollExperience(
      baseMasteryGain,
      barId: 'subtrait:${stat.id}',
    );
    slotMachineLastSucceeded = resolveSlotMachineSuccess(
      naturalRoll: dado,
      naturalMaximum: faces,
    );
    final expGuadagnata = oculumRollExperienceGain(
      naturalRoll: dado,
      faces: faces,
      rollSucceeded: slotMachineRollsEnabled
          ? slotMachineLastSucceeded
          : totale > 0,
    );
    var masteryCompletedLevels = 0;
    final reduceDiceEffects = MediaQuery.disableAnimationsOf(context);
    var statoForzaLog = '';

    dadoOverlayTimer?.cancel();
    dadoOverlayRevealTimer?.cancel();
    if (masteryGain > 0) {
      masteryCompletedLevels = oculusSubtraitMasteryApplyGain(
        stat,
        masteryGain,
      );
      if (combatXpContext != null) {
        recordCombatSubtraitExperience(
          stat.id,
          masteryGain,
          receiptId: combatXpReceipt,
          context: combatXpContext,
        );
      }
      notifyHiddenEyeStatChanged(stat);
      programmaSalvataggio();
    }
    final masteryText = masteryGain <= 0
        ? ''
        : masteryCompletedLevels > 1
        ? ' ${t('Maestria piena: +$masteryCompletedLevels sottotratti.', 'Mastery full: +$masteryCompletedLevels subtraits.')}'
        : masteryCompletedLevels == 1
        ? ' ${t('Maestria piena: +1 sottotratto.', 'Mastery full: +1 subtrait.')}'
        : ' ${t('Maestria avanzata.', 'Mastery advanced.')}';
    statoForzaLog = registraTiroStatoForza();
    final expText = applicaEsperienzaFlat(
      expGuadagnata,
      motivo: t('Tiro superato', 'Successful roll'),
    );
    var adaptationCriticalText = '';
    if (stat.id == 'adattamento') {
      final outcome = oculumApplyAdaptationCritical(
        naturalRoll: dado,
        combatActive: currentCombatIsActive(),
        ownerSheetId: currentTemporaryResistanceOwnerSheetId(),
        effects: temporaryCombatResistanceEffects,
      );
      if (outcome.isNaturalCritical) {
        adaptationCriticalText = outcome.applied || outcome.alreadyActive
            ? '\n${t('CRITICO DI ADATTAMENTO: Resistenza Temporanea a tutti i danni ottenuta fino alla fine del combattimento.', 'ADAPTATION CRITICAL: Temporary Resistance to all damage gained until the end of combat.')}'
            : '\n${t('CRITICO DI ADATTAMENTO: nessun combattimento attivo, effetto temporaneo non applicato.', 'ADAPTATION CRITICAL: no active combat, temporary effect not applied.')}';
      }
    }
    final dustAwarded = oculumCanReceiveDustFromDrop(
      subtraitId: stat.id,
      naturalRoll: dado,
      earnedSinceLongRest: ascensionDustDropSinceLongRest,
    );
    if (dustAwarded) {
      ascensionDustDropSinceLongRest++;
      ascensionDustController.text =
          '${max(0, leggiNumero(ascensionDustController)) + 1}';
    }
    final dustText = dustAwarded
        ? '\nDrop: +1 Ascension Dust ($ascensionDustDropSinceLongRest/3 fino al Riposo Lungo).'
        : stat.id == 'drop' && dado >= 18 && ascensionDustDropSinceLongRest >= 3
        ? '\nDrop: limite di 3 Ascension Dust raggiunto; si rinnova al Riposo Lungo.'
        : '';
    final dropGem = oculumCreateTemporaryDropGem(
      subtraitId: stat.id,
      naturalRoll: dado,
      usesOculum: oculumTotale() > 0,
      stats: {
        for (final key in oculumStatGemNames.keys)
          key: merchantGemStatValue(key),
      },
      random: Random.secure(),
    );
    if (dropGem != null) {
      inventario.add(dropGem);
      invalidateDerivedDataCaches();
    }
    final dropGemText = dropGem == null
        ? ''
        : '\nDrop $dado naturale: ottenuta ${dropGem.nome} (1d${dropGem.statGemDieFaces}). Resta nell’inventario fino all’uso; solo l’eccesso termina al riposo lungo.';
    final dropObser = oculumDropObserReward(
      subtraitId: stat.id,
      rollTotal: totale,
      level: leggiNumero(livelloController),
      dropBonus: hiddenEyeTotal(stat) + hiddenEyeStatRollQuickBonus(stat),
      random: Random.secure(),
    );
    if (dropObser > 0) {
      obserController.text = '${leggiNumero(obserController) + dropObser}';
    }
    final dropObserText = dropObser > 0 ? '\nDrop: +$dropObser Obser.' : '';
    final scrollGrade = oculumScrollDropGrade(stat.id, totale);
    InventoryItem? dropScroll;
    if (scrollGrade != null) {
      final elements = allDamageElementIds();
      final random = Random.secure();
      final element = elements[random.nextInt(elements.length)];
      dropScroll = oculumScrollItem(
        element,
        elementDisplayName(element),
        scrollGrade,
        'auto',
      );
      if (oculumTechniqueScrolls.isNotEmpty && random.nextInt(5) != 0) {
        dropScroll = oculumTechniqueScrollItem(
          oculumTechniqueScrolls[Random.secure().nextInt(
            oculumTechniqueScrolls.length,
          )],
          scrollGrade,
        );
      }
      inventario.add(dropScroll);
      invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
    }
    final dropScrollText = dropScroll == null
        ? ''
        : '\nDrop: ottenuta ${dropScroll.nome}, valore ${oculumScrollValue(scrollGrade!)} Obser.';
    final dodgeText = schivataOculumOttenuta
        ? '\nCRITICO RIFLESSI: +1 Schivata Oculum.'
        : '';
    dadoMostrato = testoDado;
    dadoMostratoFacce = faces;
    tiroCriticoUno = dado == 1;
    tiroCriticoVenti = dado == faces;
    risultato =
        '$label: $testoDado$reviewNote$consumoBaseLog$masteryText$statoForzaLog$adaptationCriticalText$expText$dustText$dropGemText$dropObserText$dropScrollText$dodgeText';
    _applyDadoCentraleOverlayState(
      valore: testoDado,
      criticoUno: dado == 1,
      criticoVenti: dado == faces,
      facce: faces,
      reduceEffects: reduceDiceEffects,
    );
    aggiungiLog(
      '${oculumResolvedRollLog(label: label, total: totale - logPenalty, opposingTotal: opposingTotal)}$reviewNote$consumoBaseLog$masteryText$statoForzaLog$adaptationCriticalText$expText$dustText$dropGemText$dropObserText$dropScrollText$dodgeText',
    );
    registerValidRoll(consumoStatKey: statConsumata);
    notifyDiceResultChanged();
    if (onResolved == null &&
        dado != 1 &&
        totale - logPenalty >= (opposingTotal ?? 20)) {
      ogorCoreSuccessfulRoll(
        'utility:${stat.id}:${DateTime.now().microsecondsSinceEpoch}',
      );
    }
    notifyDiceOverlayChanged();
    _scheduleDadoCentraleOverlayTimers(reduceEffects: reduceDiceEffects);

    if (oculumFallenEyeDropCreatesOnNaturalTwenty(
      subtraitId: stat.id,
      naturalRoll: dado,
    )) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showCreateFallenEyeDialog();
      });
    }

    // Il mantenimento non genera un secondo sistema di dadi: usa il tiro che
    // il giocatore ha appena scelto. Oculum/Manifestazione tengono le
    // evocazioni pagate in Oculum; Resistenza o Eco saldano i debiti nati dai
    // danni alla Vita quando l'evocazione è stata pagata in Volontà.
    unawaited(
      processFallenEyeMaintenanceRoll(
        subtraitId: stat.id,
        naturalRoll: dado,
        total: totale,
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (dustAwarded ||
          dropObser > 0 ||
          dropGem != null ||
          dropScroll != null ||
          schivataOculumOttenuta ||
          masteryGain > 0 ||
          statoForzaLog.isNotEmpty ||
          consumoFortuna > 0 ||
          (consumoElevato && statConsumata.isNotEmpty)) {
        scheduleCombatRollSave();
      }
      scheduleCombatRollRealtime(
        label: label,
        roll: dado,
        bonus: totale - dado,
        total: totale,
        afterCurrentFrame: false,
      );
    });
    if (standaloneTurnRoll) await flushPendingCombatTurnResources();
  }

  void scheduleCombatRollRealtime({
    required String label,
    required int roll,
    required int bonus,
    required int total,
    bool afterCurrentFrame = true,
  }) {
    void enqueueAfterUiSettles() {
      Future<void>.delayed(const Duration(milliseconds: 120), () {
        if (!mounted) return;
        unawaited(
          sendRealtimeDiceRollWithMasterConsent(
            label: label,
            roll: roll,
            bonus: bonus,
            total: total,
          ),
        );
      });
    }

    if (!afterCurrentFrame) {
      enqueueAfterUiSettles();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      enqueueAfterUiSettles();
    });
  }

  Future<void> tiraAiutaCompagno() async {
    final origin = currentSheetScrollId();
    final target = await chooseHelpTarget();
    if (!mounted || currentSheetScrollId() != origin) return;
    if (target == null &&
        (realtimeService?.isConnected == true ||
            schedePersonaggio.length > 1)) {
      return;
    }
    if (!await spendCombatRollResource()) return;
    if (!mounted || currentSheetScrollId() != origin) return;
    final dado = tiraDado(10);
    final livello = max(0, leggiNumero(livelloController));
    final grado = max(0, leggiNumero(gradoController));
    final bonusGlobale =
        tiroGlobaleBonus() +
        (coreMasteryPoints['aiuta_compagno'] ?? 0) +
        consumeCombatHelp() +
        consumePendingReactionRollBonus();
    final bonus = livello + grado * 6 + bonusGlobale;
    final totale = rollTotalWithCritical(dado, 10, [
      livello,
      grado * 6,
      bonusGlobale,
    ]);
    final testoDado = rollFormulaWithCritical(
      roll: dado,
      faces: 10,
      bonuses: [livello, grado * 6, bonusGlobale],
    );
    final label = t('Aiuta compagno', 'Help ally');
    final masteryText = registraEsperienzaCriticaStat(
      key: 'aiuta_compagno',
      dado: dado,
      totale: totale,
      faces: 10,
    );

    var statoForzaLog = '';
    setState(() {
      statoForzaLog = registraTiroStatoForza();
      dadoMostrato = testoDado;
      dadoMostratoFacce = 10;
      tiroCriticoUno = dado == 1;
      tiroCriticoVenti = dado == 10;
      risultato = '$label: $testoDado$statoForzaLog$masteryText';
      aggiungiLog('Tiro $label: $testoDado.$statoForzaLog$masteryText');
    });
    registerValidRoll();
    if (statoForzaLog.isNotEmpty) {
      programmaSalvataggio();
    }

    mostraDadoCentrale(
      valore: testoDado,
      criticoUno: dado == 1,
      criticoVenti: dado == 10,
      facce: 10,
    );
    if (target != null) await deliverCombatHelp(target, totale);
    await sendRealtimeDiceRollWithMasterConsent(
      label: label,
      roll: dado,
      bonus:
          bonus + criticalDieModifier(dado, 10) + modificatoreDifficoltaTiro(),
      total: totale,
    );
  }

  int sheetIntValueAt(
    int index,
    String key, {
    int fallback = 0,
    bool includeOpposingChaos = true,
  }) {
    if (index < 0 || index >= schedePersonaggio.length) return fallback;

    if (index == schedaCorrente) {
      switch (key) {
        case 'livello':
          return leggiNumero(livelloController);
        case 'grado':
          return leggiNumero(gradoController);
        case 'resilienza':
          return resilienzaTotale(includeOpposingChaos: includeOpposingChaos);
        case 'volonta':
          return volontaTotale(includeOpposingChaos: includeOpposingChaos);
        case 'materia':
          return materiaTotale(includeOpposingChaos: includeOpposingChaos);
        case 'oculum':
          return includeOpposingChaos
              ? oculumCombatStatTotal()
              : oculumTotale();
      }
    }

    final json = schedePersonaggio[index];
    final currentKey = switch (key) {
      'resilienza' => 'currentResilienza',
      'volonta' => 'currentVolonta',
      'materia' => 'currentMateria',
      'oculum' => 'currentOculum',
      _ => key,
    };

    final savedValue = readIntValue(
      json[currentKey],
      fallback: readIntValue(json[key], fallback: fallback),
    );
    return savedValue +
        (const ['resilienza', 'volonta', 'materia', 'oculum'].contains(key)
            ? OculumProgressionSurge.fromJson(
                json['progressionSurge'],
              ).statBonus
            : 0);
  }

  int sheetBonusLivelloGradoAt(int index) {
    final livello = max(0, sheetIntValueAt(index, 'livello'));
    final grado = max(0, sheetIntValueAt(index, 'grado'));
    return livello + grado * 6 + sheetRebirthLevelBonusAt(index);
  }

  int sheetRebirthLevelBonusAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return 0;
    final rebirthed = index == schedaCorrente
        ? rebirthato
        : readBoolValue(schedePersonaggio[index]['rebirthato']);
    if (!rebirthed) return 0;
    return max(0, sheetIntValueAt(index, 'livello')) * 2;
  }

  int sheetCriticalLevelAt(int index) {
    return max(
      0,
      sheetIntValueAt(index, 'livello') + sheetRebirthLevelBonusAt(index),
    );
  }

  int sheetDifficoltaTiroAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return 0;
    if (index == schedaCorrente) return difficoltaTiro();
    return readIntValue(schedePersonaggio[index]['difficoltaTiro']);
  }

  int sheetAttaccoRapidoAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return 0;
    if (index == schedaCorrente) return bonusAttaccoRapido();
    return readIntValue(schedePersonaggio[index]['attaccoRapido']) +
        OculumDustCombatBoost.fromJson(
          schedePersonaggio[index]['ascensionDustCombat'],
        ).attackBonus;
  }

  int sheetCmRapidoAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return 0;
    if (index == schedaCorrente) return bonusCmRapido();
    return readIntValue(schedePersonaggio[index]['cmRapido']);
  }

  int sheetReazioniAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return 1;
    if (index == schedaCorrente) return reazioniTotali();
    final derived = readIntValue(
      schedePersonaggio[index]['derivedReazioni'],
      fallback: -1,
    );
    if (derived >= 0) return derived;
    final grado = max(0, sheetIntValueAt(index, 'grado'));
    return max(
      0,
      readIntValue(schedePersonaggio[index]['reazioni'], fallback: 1) +
          (grado ~/ 6),
    );
  }

  int sheetReazioniVelociAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return 0;
    if (index == schedaCorrente) return reazioniVelociTotali();
    final derived = readIntValue(
      schedePersonaggio[index]['derivedReazioniVeloci'],
      fallback: -1,
    );
    if (derived >= 0) return derived;
    return max(0, readIntValue(schedePersonaggio[index]['reazioniVeloci']));
  }

  int? sheetDerivedRollBonusAt(int index, String key) {
    if (index < 0 || index >= schedePersonaggio.length) return null;
    if (index == schedaCorrente) return null;

    final field = switch (key) {
      'vc' => 'derivedVC',
      'cm' => 'derivedCM',
      'iniziativa' => 'derivedIniziativa',
      _ => '',
    };
    if (field.isEmpty || !schedePersonaggio[index].containsKey(field)) {
      return null;
    }
    return readIntValue(schedePersonaggio[index][field]);
  }

  int sheetRollBonusAt(int index, String key) {
    if (index == schedaCorrente) {
      if (key == 'vc') return vc();
      if (key == 'cm') return cm();
      if (key == 'iniziativa') return iniziativaNonFerita();
    }
    if (key == 'iniziativa') return sheetUnwoundedInitiativeAt(index);
    final derived = sheetDerivedRollBonusAt(index, key);
    if (derived != null) {
      return key == 'iniziativa' ? max(0, derived) : derived;
    }

    final levelGrade = sheetBonusLivelloGradoAt(index);
    final savedMastery = schedePersonaggio[index]['coreMasteryPoints'];
    final mastery = savedMastery is Map
        ? max(0, readIntValue(savedMastery[key]))
        : 0;

    switch (key) {
      case 'vc':
        return mastery +
            levelGrade +
            sheetIntValueAt(index, 'volonta') ~/ 3 +
            readIntValue(schedePersonaggio[index]['vcRapido']);
      case 'cm':
        return mastery +
            levelGrade +
            sheetIntValueAt(index, 'materia') ~/ 2 +
            sheetCmRapidoAt(index);
      case 'iniziativa':
        return max(
          0,
          mastery + levelGrade + sheetIntValueAt(index, 'materia') ~/ 5,
        );
      default:
        return sheetIntValueAt(index, key) ~/ 2 + levelGrade;
    }
  }

  int sheetReflexesAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return 0;
    if (index == schedaCorrente) {
      for (final stat in hiddenEyeStats) {
        if (stat.id == 'riflessi') return hiddenEyeTotal(stat);
      }
      return 0;
    }
    final sheet = schedePersonaggio[index];
    if (sheet.containsKey('derivedRiflessi')) {
      return readIntValue(sheet['derivedRiflessi']);
    }
    final level = readIntValue(sheet['livello']);
    var allocated = 0;
    for (final stat
        in (sheet['hiddenEyeStats'] as List? ?? const []).whereType<Map>()) {
      if (stat['id'] == 'riflessi') allocated = readIntValue(stat['valore']);
    }
    return allocated +
        oculumHiddenEyeDerivedBonusFor(
          level: level,
          id: 'riflessi',
          resilienza: sheetIntValueAt(index, 'resilienza'),
          volonta: sheetIntValueAt(index, 'volonta'),
          materia: sheetIntValueAt(index, 'materia'),
          oculum: sheetIntValueAt(index, 'oculum'),
          karma: readIntValue(sheet['karma']),
        ) +
        (oculumRoleSubtraitBonuses(
              '${sheet['humanoidRole'] ?? ''}',
              level,
            )['riflessi'] ??
            0);
  }

  String sheetRollLabel(String key) {
    switch (key) {
      case 'resilienza':
        return t('Resilienza', 'Resilience');
      case 'volonta':
        return t('Volontà', 'Will');
      case 'materia':
        return 'Materia';
      case 'oculum':
        return 'Oculum';
      case 'iniziativa':
        return t('Iniziativa', 'Initiative');
      case 'vc':
        return 'VC';
      case 'cm':
        return 'CM';
      default:
        return key.toUpperCase();
    }
  }

  String masterInitiativeSideFromType(String type) {
    final lower = type.toLowerCase();
    if (lower.contains('boss') ||
        lower.contains('mostro') ||
        lower.contains('monster') ||
        lower.contains('nemic') ||
        lower.contains('enemy')) {
      return 'enemy';
    }
    if (lower.contains('neutral') || lower.contains('neutr')) {
      return 'neutral';
    }
    return 'ally';
  }

  String masterInitiativeSideLabel(String side) {
    switch (side) {
      case 'enemy':
        return t('Nemico', 'Enemy');
      case 'neutral':
        return t('Neutrale', 'Neutral');
      default:
        return t('Alleato', 'Ally');
    }
  }

  String masterInitiativeSideEyeLabel(String side) {
    switch (side) {
      case 'enemy':
        return t('Occhio rosso · Nemico', 'Red eye · Enemy');
      case 'neutral':
        return t('Occhio ambra · Neutrale', 'Amber eye · Neutral');
      default:
        return t('Occhio verde · Alleato', 'Green eye · Ally');
    }
  }

  Future<void> setMasterInitiativeTokenSide(int index, String side) async {
    if (!haPermessiMaster ||
        index < 0 ||
        index >= masterInitiativeTokens.length) {
      return;
    }

    final normalized = side.trim().toLowerCase();
    if (!const {'ally', 'enemy', 'neutral'}.contains(normalized)) return;
    final token = masterInitiativeTokens[index];
    if ('${token['side'] ?? 'ally'}' == normalized) return;
    if (!_allowVentusLiveSide(
      masterInitiativeTokens,
      normalized,
      token: token,
    )) {
      return;
    }

    setState(() {
      token['side'] = normalized;
      token['updatedAt'] = DateTime.now().toIso8601String();
      risultato = t(
        '${token['name'] ?? 'Partecipante'}: ${masterInitiativeSideEyeLabel(normalized)}.',
        '${token['name'] ?? 'Participant'}: ${masterInitiativeSideEyeLabel(normalized)}.',
      );
      aggiungiLog('[TURNISTICA] $risultato');
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  String masterInitiativeStatusLabel(String status) {
    switch (status) {
      case 'active':
        return t('Attivo', 'Active');
      case 'acted':
        return t('Agito', 'Acted');
      case 'skipped':
        return t('Saltato', 'Skipped');
      case 'downed':
        return t('A terra', 'Downed');
      case 'dead':
        return t('Morto', 'Dead');
      case 'fled':
        return t('Fuori fight', 'Outside fight');
      case 'expired':
        return t('Dissolto', 'Dissolved');
      default:
        return t('Da agire', 'Ready');
    }
  }

  Color masterInitiativeStatusColor(String status) {
    switch (status) {
      case 'active':
        return tertiaryColor;
      case 'acted':
        return Colors.greenAccent;
      case 'skipped':
        return Colors.orangeAccent;
      case 'downed':
        return Colors.deepOrangeAccent;
      case 'dead':
        return Colors.redAccent;
      case 'expired':
        return Colors.blueGrey;
      default:
        return primaryColor;
    }
  }

  bool masterInitiativeTokenIsTemporary(Map<String, dynamic> token) {
    return readBoolValue(token['temporaryTurn']) ||
        readBoolValue(token['duplicateAction']);
  }

  bool masterInitiativeTokenIsDead(Map<String, dynamic> token) {
    return '${token['status'] ?? ''}' == 'dead';
  }

  int masterInitiativeTokenSize(Map<String, dynamic> token) {
    return readIntValue(token['tokenSize'], fallback: 54).clamp(36, 96).toInt();
  }

  bool masterInitiativeTokenUsesHex(Map<String, dynamic> token) {
    final side = '${token['side'] ?? 'ally'}'.toLowerCase();
    final type = '${token['type'] ?? ''}'.toLowerCase();
    return side == 'enemy' ||
        type.contains('mostro') ||
        type.contains('monster') ||
        type.contains('boss') ||
        type.contains('nemic') ||
        type.contains('enemy');
  }

  bool _isGambioToken(Map<String, dynamic> token) {
    final id = monsterBookIdForCombatToken(token);
    return id == 'orea_gambio' ||
        (id.isEmpty &&
            oculumNormalizeText('${token['name'] ?? ''}') == 'gambio');
  }

  bool _isStockGambioTokenArtwork(String asset) =>
      asset ==
          'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_c_83871ed0.webp' ||
      asset == OculumMonsterTheme.desktopIllustrationForId('orea_gambio') ||
      asset ==
          OculumMonsterTheme.desktopIllustrationForId('orea_gambio', grade: 2);

  String _gambioTokenArtwork(Map<String, dynamic> token) {
    final index = localSheetIndexForOculumTag(onlineCombatTokenTag(token));
    var grade = readIntValue(
      token['grade'],
      fallback: readIntValue(token['grado'], fallback: -1),
    );
    if (index >= 0) {
      final sheet = schedePersonaggio[index];
      grade = sheetIntValueAt(
        index,
        'grado',
        fallback: oculumGradeForLevel(
          sheetIntValueAt(index, 'livello'),
          rebirth: readBoolValue(sheet['rebirthato']),
        ),
      );
    }
    if (grade < 0) {
      // The public encounter sends the resolved sprite but hides the Grade.
      final published = '${token['spriteAssetPath'] ?? ''}'.trim();
      if (_isStockGambioTokenArtwork(published)) {
        return published ==
                'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_c_83871ed0.webp'
            ? OculumMonsterTheme.desktopIllustrationForId('orea_gambio')!
            : published;
      }
      grade = oculumGradeForLevel(
        masterInitiativeTokenLevel(token),
        rebirth: readBoolValue(token['rebirthato']),
      );
    }
    return OculumMonsterTheme.desktopIllustrationForId(
          'orea_gambio',
          grade: grade,
        ) ??
        '';
  }

  String masterInitiativeTokenBackgroundAsset(Map<String, dynamic> token) {
    if (!masterInitiativeTokenUsesHex(token)) return '';
    final sourceId = monsterBookIdForCombatToken(token);
    MonsterBookEntry? entry = sourceId.isEmpty
        ? null
        : monsterBookEntryById(sourceId);
    if (entry == null) {
      final name = oculumNormalizeText('${token['name'] ?? ''}');
      if (name.isNotEmpty) {
        entry = monsterBookEntries.where((candidate) {
          return oculumMonsterNameSearchAliases(
            candidate,
          ).any((alias) => oculumNormalizeText(alias) == name);
        }).firstOrNull;
      }
    }
    if (entry == null) return '';
    if (entry.id == 'orea_gambio') return _gambioTokenArtwork(token);
    final theme = oculumCreatureRecognitionTheme(entry);
    return theme.illustration ?? theme.illustrationMobile ?? '';
  }

  String masterInitiativeTokenSpriteAsset(Map<String, dynamic> token) {
    final existing = '${token['spriteAssetPath'] ?? ''}'.trim();
    if (existing.isNotEmpty &&
        (!_isStockGambioTokenArtwork(existing) || !_isGambioToken(token))) {
      return existing;
    }
    if (!masterInitiativeTokenUsesHex(token)) return '';

    final background = masterInitiativeTokenBackgroundAsset(token);
    if (background.isNotEmpty) return background;

    final matched = monsterBookSpriteAssetForText(
      '${token['name'] ?? ''} ${token['type'] ?? ''} ${token['notes'] ?? ''}',
      variantSeed: monsterSpriteStableSeed('${token['id'] ?? ''}'),
    );
    if (matched.isNotEmpty) return matched;

    return '';
  }

  void setMasterInitiativeTokenSize(int index, int value) {
    if (index < 0 || index >= masterInitiativeTokens.length) return;
    setState(() {
      final token = masterInitiativeTokens[index];
      token['tokenSize'] = value.clamp(36, 96).toInt();
      token['updatedAt'] = DateTime.now().toIso8601String();
    });
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void adjustMasterInitiativeTokenSize(int index, int delta) {
    if (index < 0 || index >= masterInitiativeTokens.length) return;
    final current = masterInitiativeTokenSize(masterInitiativeTokens[index]);
    setMasterInitiativeTokenSize(index, current + delta);
  }

  int masterInitiativeReactionMax(Map<String, dynamic> token) {
    if (isVentusCoreToken(token)) return 0;
    if (totalPowerTokenExhausted(token)) return 0;
    if (token['senkaClone'] == true) return 1;
    if (token['outsideFight'] == true) {
      return max(0, readIntValue(token['outsideNormal']));
    }
    if (token['mechaCriticalOnly'] == true) return 0;
    if (token['ashReactionExhausted'] == true ||
        token['oblivionMemoryReactionLost'] == true) {
      return 0;
    }
    if (_isGoblinRoyalGuard(token) || _isMutantRatPup(token)) return 1;
    return max(1, readIntValue(token['reactionMax'], fallback: 1)) +
        max(0, readIntValue(token['extraNormalReactionCurrent']));
  }

  int masterInitiativeFastReactionMax(Map<String, dynamic> token) {
    if (isVentusCoreToken(token)) return 0;
    if (totalPowerTokenExhausted(token) ||
        _isGoblinRoyalGuard(token) ||
        _isMutantRatPup(token)) {
      return 0;
    }
    if (token['senkaClone'] == true) {
      return token['senkaCloneFirstTurn'] == true ? 1 : 0;
    }
    if (token['outsideFight'] == true) {
      return max(0, readIntValue(token['outsideFast']));
    }
    final extra = max(0, readIntValue(token['extraFastReactionCurrent']));
    if (token['mechaCriticalOnly'] == true) return 1 + extra;
    if (token['mechaReactionOnly'] == true) return extra;
    if (token['initialFastReactionExpired'] == true) return extra;
    return max(1, readIntValue(token['reactionFastMax'], fallback: 1)) + extra;
  }

  String masterInitiativeTurnKey() {
    return '$masterInitiativeRound';
  }

  int masterInitiativeReactionUsed(Map<String, dynamic> token, {int? round}) {
    final currentRound = readIntValue(
      token['reactionPoolRound'],
      fallback: round ?? masterInitiativeRound,
    );
    final maxReactions = masterInitiativeReactionMax(token);
    final usedRound = readIntValue(
      token['reactionUsedRound'],
      fallback: currentRound,
    );
    if (usedRound != currentRound) return 0;
    final legacyUsed = !token.containsKey('reactionUsed') ? 1 : 0;
    final used = max(readIntValue(token['reactionUsed']), legacyUsed);
    return used.clamp(0, maxReactions).toInt();
  }

  int masterInitiativeFastReactionUsedThisTurn(
    Map<String, dynamic> token, {
    String? turnKey,
  }) {
    final maxFast = masterInitiativeFastReactionMax(token);
    return readIntValue(token['reactionFastUsed']).clamp(0, maxFast).toInt();
  }

  int masterInitiativeReactionCapacity(Map<String, dynamic> token) {
    return masterInitiativeReactionMax(token) +
        masterInitiativeFastReactionMax(token);
  }

  int masterInitiativeNormalReactionRemaining(
    Map<String, dynamic> token, {
    int? round,
  }) {
    if (totalPowerTokenExhausted(token)) return 0;
    final currentRound = round ?? masterInitiativeRound;
    final poolInitialized = readBoolValue(token['reactionPoolInitialized']);
    final poolRound = readIntValue(token['reactionPoolRound']);
    if (!poolInitialized) return 0;
    if (token['senkaClone'] == true && token['senkaCloneFirstTurn'] == true) {
      return 0;
    }
    if (poolRound == 0 &&
        token['mechaReactionOnly'] != true &&
        readBoolValue(token['reactionNormalFirstRoundLocked'])) {
      return max(
        0,
        readIntValue(token['extraNormalReactionCurrent']) -
            readIntValue(token['reactionUsed']),
      );
    }
    final used = masterInitiativeReactionUsed(token, round: currentRound);
    return max(0, masterInitiativeReactionMax(token) - used);
  }

  int masterInitiativeReactionAvailable(
    Map<String, dynamic> token, {
    int? round,
    String? turnKey,
  }) {
    final currentRound = round ?? masterInitiativeRound;
    final normalUnused = masterInitiativeNormalReactionRemaining(
      token,
      round: currentRound,
    );
    final fastUnused = max(
      0,
      masterInitiativeFastReactionMax(token) -
          masterInitiativeFastReactionUsedThisTurn(token, turnKey: turnKey),
    );
    return max(
      0,
      normalUnused + fastUnused - artDebtForToken(token, 'reaction'),
    );
  }

  int masterInitiativeReactionUsedTotal(Map<String, dynamic> token) {
    return masterInitiativeReactionUsed(token) +
        masterInitiativeFastReactionUsedThisTurn(token);
  }

  bool masterInitiativeReactionUsedThisRound(Map<String, dynamic> token) {
    return masterInitiativeReactionUsedTotal(token) > 0;
  }

  void _grantUnusedReactionRollBonus(
    Map<String, dynamic> token,
    int unusedReactions, {
    bool fast = false,
  }) {
    if (totalPowerTokenExhausted(token) || unusedReactions <= 0) return;
    final previous = readIntValue(
      token['pendingReactionRollBonus'],
    ).clamp(0, 12);
    final next = oculumReactionRefreshRollBonus(
      pendingBonus: previous,
      normalMaximum: fast ? 0 : unusedReactions,
      normalUsed: 0,
      fastMaximum: fast ? unusedReactions : 0,
      fastUsed: 0,
    );
    final added = next - previous;
    if (added <= 0) return;
    token['pendingReactionRollBonus'] = next;
    token['reactionRollBonusUpdatedAt'] = DateTime.now().toIso8601String();
    aggiungiLog(
      '[TURNISTICA] ${oculumReferenceEncounterTokenName(token)} conserva $unusedReactions reazioni inutilizzate: +$added al prossimo tiro (bonus in attesa +$next, massimo +12).',
    );
  }

  void restoreMasterInitiativeFastReactionsForToken(
    Map<String, dynamic> token,
  ) {
    if (totalPowerTokenExhausted(token)) {
      clearExhaustedTokenReactions(token);
      return;
    }
    final previous = readIntValue(
      token['fastReactionPersonalTurnRound'],
      fallback: -1,
    );
    if (previous == masterInitiativeRound) return;
    if (masterInitiativeRound > 0 &&
        token['initialFastReactionExpired'] != true &&
        masterInitiativeFastReactionMax(token) > 0) {
      final fastMaximum = max(
        1,
        readIntValue(token['reactionFastMax'], fallback: 1),
      );
      final fastUsed = masterInitiativeFastReactionUsedThisTurn(token);
      final unusedFast = max(
        0,
        fastMaximum - fastUsed - artDebtForToken(token, 'reaction'),
      );
      if (unusedFast > 0) {
        _grantUnusedReactionRollBonus(token, unusedFast, fast: true);
        token['pendingFastReactionConsequenceBonus'] =
            readIntValue(token['pendingFastReactionConsequenceBonus']) +
            5 * unusedFast;
        aggiungiLog(
          '[REAZIONE VELOCE INUTILIZZATA] +${5 * unusedFast} ai Danni o alla Difesa del prossimo tiro pertinente; resta disponibile dopo Utility o Percezione.',
        );
      }
    }
    if (masterInitiativeRound > 0) {
      token['initialFastReactionExpired'] = true;
      token['reactionFastUsed'] = 0;
    }
    token['reactionFastTurnKey'] = '$masterInitiativeRound';
    token['fastReactionPersonalTurnRound'] = masterInitiativeRound;
    token['pendingFastReactionRollBonus'] = 0;
    if (previous >= 0 || masterInitiativeRound > 0) {
      token['extraFastReactionCurrent'] = 0;
    }
    token['updatedAt'] = DateTime.now().toIso8601String();
  }

  void convertUnusedNormalReactionForToken(Map<String, dynamic> token) {
    if (_isGoblinRoyalGuard(token) || _isMutantRatPup(token)) return;
    if (!readBoolValue(token['reactionPoolInitialized'])) return;
    final poolRound = readIntValue(token['reactionPoolRound']);
    if (poolRound == 0 &&
        readBoolValue(token['reactionNormalFirstRoundLocked'])) {
      return;
    }
    final normalMaximum = masterInitiativeReactionMax(token);
    final normalUsed = masterInitiativeReactionUsed(token, round: poolRound);
    final unusedNormal = max(
      0,
      normalMaximum - normalUsed - artDebtForToken(token, 'reaction'),
    );
    _grantUnusedReactionRollBonus(token, unusedNormal);
  }

  void restoreMasterInitiativeTokenReactions(Map<String, dynamic> token) {
    if (totalPowerTokenExhausted(token)) {
      clearExhaustedTokenReactions(token);
      return;
    }
    final poolInitialized = readBoolValue(token['reactionPoolInitialized']);
    final poolRound = readIntValue(token['reactionPoolRound']);
    if (poolInitialized && poolRound == masterInitiativeRound) return;
    convertUnusedNormalReactionForToken(token);
    token['extraNormalReactionCurrent'] = readIntValue(
      token['extraNormalReactionQueued'],
    );
    token['extraNormalReactionQueued'] = 0;
    token['reactionUsed'] = 0;
    token['reactionUsedRound'] = 0;
    token['reactionPoolInitialized'] = true;
    token['reactionPoolRound'] = masterInitiativeRound;
    token['reactionNormalFirstRoundLocked'] =
        masterInitiativeRound == 0 &&
        !_isGoblinRoyalGuard(token) &&
        !_isMutantRatPup(token);
    token.remove('reactionAt');
    token['updatedAt'] = DateTime.now().toIso8601String();
  }

  void restoreMasterInitiativeTurnResources(Map<String, dynamic> token) {
    refreshBottledCloudTokenFight(token);
    restoreMasterInitiativeFastReactionsForToken(token);
    restoreMasterInitiativeTokenReactions(token);
    if (readIntValue(token['actionTurnRound'], fallback: -1) !=
        masterInitiativeRound) {
      token['kiExtraActions'] = 0;
      if (readIntValue(token['extraNormalReactionQueued']) > 0) {
        token['extraNormalReactionCurrent'] =
            readIntValue(token['extraNormalReactionCurrent']) +
            readIntValue(token['extraNormalReactionQueued']);
        token['extraNormalReactionQueued'] = 0;
      }
      token['actionUsed'] =
          readIntValue(token['actionAnticipatedRound'], fallback: -1) ==
              masterInitiativeRound ||
          (token['posteaFirstRoundReactionOnly'] == true &&
              masterInitiativeRound == 0) ||
          _isGoblinRoyalGuard(token) ||
          _isMutantRatPup(token) ||
          token['meccanioReactionsOnly'] == true;
      if (token['mechaPilotExtra'] == true) {
        final field = token['mechaPilotCritical'] == true
            ? 'extraFastReactionCurrent'
            : 'extraNormalReactionCurrent';
        token[field] = readIntValue(token[field]) + 1;
      }
      token['actionTurnRound'] = masterInitiativeRound;
      oculumConsumeBottledCloudPendingActions(token);
      cycleTurnReactions(token);
      if (token['senkaClone'] == true) {
        token['senkaCloneFirstTurn'] = false;
        token['reactionNormalFirstRoundLocked'] = false;
        token['reactionUsed'] = 0;
        token['reactionUsedRound'] = masterInitiativeRound;
        token['reactionFastUsed'] = 1;
        token['actionUsed'] = true;
      }
      refreshEscapeTurn(token);
      if (totalPowerTokenExhausted(token)) clearExhaustedTokenReactions(token);
      final tag = publicInitiativeSourceTag(token);
      final index = localSheetIndexForOculumTag(tag);
      resolveOblivionMemoryTurn(token);
      final ash = index < 0
          ? readIntValue(token['ash'])
          : index == schedaCorrente
          ? leggiNumero(cenereController)
          : sheetIntValueAt(index, 'cenere');
      final level = max(0, readIntValue(token['level']));
      final chance = oculumAshReactionLossChance(ash, level);
      final roll = Random.secure().nextInt(100);
      token['ashReactionExhausted'] = roll < chance;
      if (chance > 0) {
        aggiungiLog(
          '[ESAURIMENTO] ${token['name']}: Cenere $ash > Livello $level +3; tiro ${roll + 1}/100, probabilità $chance%. ${roll < chance ? 'Reazione normale non disponibile per questo turno.' : 'Reazione mantenuta.'}',
        );
      }
    }
    referenceCreatureTurn(token);
    startMutantRatPupTurn(token);
    resetLocalMapMovementForInitiativeToken(token);
  }

  bool masterInitiativeActionUsed(Map<String, dynamic> token) {
    return readBoolValue(token['actionUsed']) &&
        readIntValue(token['kiExtraActions']) <= 0;
  }

  bool masterInitiativeCanToggleAction(int index) {
    if (index < 0 || index >= masterInitiativeTokens.length) return false;
    if (!masterInitiativeActionUsed(masterInitiativeTokens[index]) &&
        index != masterInitiativeActiveIndex) {
      return false;
    }
    return masterInitiativeTokenCanAct(masterInitiativeTokens[index]) &&
        artDebtForToken(masterInitiativeTokens[index], 'action') < 1;
  }

  bool masterInitiativeCanUseReaction(int index) {
    if (index < 0 || index >= masterInitiativeTokens.length) return false;
    final token = masterInitiativeTokens[index];
    return masterInitiativeTokenCanAct(token) &&
        masterInitiativeReactionAvailable(token) > 0 &&
        artDebtForToken(token, 'reaction') == 0 &&
        !masterInitiativeTokenIsTemporary(token);
  }

  bool consumeMasterReactionForSheetTag(String sheetTag) {
    if (!realtimeIsMasterRole || sheetTag.isEmpty) return false;
    final index = masterInitiativeTokens.indexWhere(
      (token) => publicInitiativeSourceTag(token) == sheetTag,
    );
    if (index < 0 || !masterInitiativeCanUseReaction(index)) return false;
    final token = masterInitiativeTokens[index];
    final normalUsed = masterInitiativeReactionUsed(token);
    final normalAvailable = masterInitiativeNormalReactionRemaining(token) > 0;
    final fastMax = masterInitiativeFastReactionMax(token);
    final fastUsed = masterInitiativeFastReactionUsedThisTurn(token);
    final usedFastReaction = !normalAvailable && fastMax > fastUsed;
    if (normalAvailable) {
      token['reactionUsed'] = normalUsed + 1;
      token['reactionUsedRound'] = masterInitiativeRound;
    } else if (fastMax > fastUsed) {
      token['reactionFastUsed'] = fastUsed + 1;
      token['reactionFastTurnKey'] = masterInitiativeTurnKey();
    } else {
      return false;
    }
    token['reactionAt'] = DateTime.now().toIso8601String();
    token['updatedAt'] = DateTime.now().toIso8601String();
    final activeName = masterInitiativeTokens.isEmpty
        ? 'turno attivo'
        : oculumReferenceEncounterTokenName(
            masterInitiativeTokens[masterInitiativeActiveIndex.clamp(
              0,
              masterInitiativeTokens.length - 1,
            )],
          );
    aggiungiLog(
      '[TURNISTICA] Reazione ${usedFastReaction ? 'veloce ' : 'normale '}usata da ${oculumReferenceEncounterTokenName(token)}; resta il turno di $activeName.',
    );
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
    return true;
  }

  bool masterInitiativeCanDuplicateAction(int index) {
    if (index < 0 || index >= masterInitiativeTokens.length) return false;
    final token = masterInitiativeTokens[index];
    if (masterInitiativeTokenIsDead(token) ||
        _isMutantRatPup(token) ||
        masterInitiativeTokenIsTemporary(token)) {
      return false;
    }

    return masterInitiativeDuplicateActionsUsedThisRound(token) <
        masterInitiativeReactionCapacity(token);
  }

  int masterInitiativeDuplicateActionsUsedThisRound(
    Map<String, dynamic> token,
  ) {
    final fallbackSourceId = '${token['id'] ?? token['sheetTag'] ?? ''}';
    final sourceId = '${token['sourceTokenId'] ?? fallbackSourceId}';
    return masterInitiativeTokens.where((item) {
      if (!masterInitiativeTokenIsTemporary(item)) return false;
      final sameSource = '${item['sourceTokenId'] ?? ''}' == sourceId;
      final sameRound =
          readIntValue(item['expiresRound'], fallback: masterInitiativeRound) ==
          masterInitiativeRound;
      return sameSource && sameRound;
    }).length;
  }

  void reindexMasterInitiativeTokens() {
    for (int i = 0; i < masterInitiativeTokens.length; i++) {
      masterInitiativeTokens[i]['manualOrder'] = i;
    }
  }

  int firstAliveMasterInitiativeIndex() {
    return masterInitiativeTokens.indexWhere(masterInitiativeTokenCanAct);
  }

  String activeMasterInitiativeTokenId() {
    if (masterInitiativeTokens.isEmpty) return '';
    final safeIndex = masterInitiativeActiveIndex
        .clamp(0, masterInitiativeTokens.length - 1)
        .toInt();
    return '${masterInitiativeTokens[safeIndex]['id'] ?? ''}';
  }

  void removeExpiredTemporaryInitiativeTurns({bool all = false}) {
    if (masterInitiativeTokens.isEmpty) return;

    var removedBeforeActive = 0;
    for (var i = masterInitiativeTokens.length - 1; i >= 0; i--) {
      final token = masterInitiativeTokens[i];
      final isTemporary = masterInitiativeTokenIsTemporary(token);
      final expired =
          isTemporary &&
          (all ||
              readIntValue(
                    token['expiresRound'],
                    fallback: masterInitiativeRound,
                  ) <
                  masterInitiativeRound);
      if (!expired) continue;
      if (i < masterInitiativeActiveIndex) removedBeforeActive++;
      masterInitiativeTokens.removeAt(i);
    }

    if (removedBeforeActive > 0) {
      masterInitiativeActiveIndex -= removedBeforeActive;
    }
    reindexMasterInitiativeTokens();
  }

  void normalizeMasterInitiativeTokens() {
    removeExpiredTemporaryInitiativeTurns();
    final teamGroup = masterParticipantGroup(selectedMasterInitiativeGroupId);
    final sheetIndexesByTag = <String, int>{
      for (var i = 0; i < schedePersonaggio.length; i++)
        '${schedePersonaggio[i]['sheetTag'] ?? ''}': i,
    };
    late final rewardSheetIndexForToken = buildFightRewardSheetIndexLookup();
    int rewardSheetIndex(Map<String, dynamic> token) =>
        rewardSheetIndexForToken(token);

    for (int i = 0; i < masterInitiativeTokens.length; i++) {
      final token = masterInitiativeTokens[i];
      token['id'] = '${token['id'] ?? token['sheetTag'] ?? 'manual_$i'}';
      token['name'] = '${token['name'] ?? ''}'.trim();
      token['type'] = '${token['type'] ?? ''}'.trim();
      token['side'] =
          '${token['side'] ?? masterInitiativeSideFromType('${token['type']}')}';
      if (teamGroup != null) refreshFightTeamToken(teamGroup, token);
      token['status'] = '${token['status'] ?? 'ready'}';
      token['notes'] = '${token['notes'] ?? ''}';
      token['tokenSize'] = masterInitiativeTokenSize(token);
      token['initiativeRoll'] = readIntValue(token['initiativeRoll']);
      token['initiativeBase'] = readIntValue(token['initiativeBase']);
      token['initiativeTotal'] = readIntValue(token['initiativeTotal']);
      if (token['initiativeRoll'] == 0 &&
          token['initiativeBase'] == 0 &&
          token['initiativeTotal'] < 0) {
        token['initiativeTotal'] = 0;
      }
      token['tieBreaker'] = readIntValue(
        token['tieBreaker'],
        fallback: Random().nextInt(1 << 31),
      );
      token['manualOrder'] = readIntValue(token['manualOrder'], fallback: i);
      final sheetTag = '${token['sheetTag'] ?? ''}';
      final sheetIndex = sheetTag.isEmpty
          ? -1
          : sheetIndexesByTag[sheetTag] ?? -1;
      if ((token['name'] as String).isEmpty || token['name'] == '???') {
        token['name'] = sheetIndex >= 0
            ? nomeSchedaPersonaggio(sheetIndex)
            : '${token['id']}';
      }
      if ((token['type'] as String).isEmpty || token['type'] == '???') {
        token['type'] = sheetIndex >= 0
            ? tipoSchedaPersonaggio(sheetIndex)
            : 'Partecipante';
      }
      refreshAuraPowerRevision(token, sheetIndex);
      sampleFightRewardPowerToken(token, sheetIndexForToken: rewardSheetIndex);
      if (sheetIndex >= 0) token['reflexes'] = sheetReflexesAt(sheetIndex);
      if (sheetIndex >= 0 &&
          isMeccanioBookId(
            '${schedePersonaggio[sheetIndex]['monsterBookSourceId'] ?? ''}',
          )) {
        token['meccanioReactionsOnly'] = true;
      }
      token['level'] = sheetIndex >= 0
          ? sheetCriticalLevelAt(sheetIndex)
          : max(0, readIntValue(token['level']));
      if (sheetIndex >= 0) {
        token['grade'] = max(0, sheetIntValueAt(sheetIndex, 'grado'));
      } else if (_isGambioToken(token)) {
        if (token['grade'] != null || token['grado'] != null) {
          token['grade'] = masterInitiativeTokenGrade(token);
        }
      } else {
        token['grade'] = max(0, readIntValue(token['grade']));
      }
      token['spriteAssetPath'] = masterInitiativeTokenSpriteAsset(token);
      final reactionManual = readBoolValue(token['reactionManual']);
      final reactionFastManual = readBoolValue(token['reactionFastManual']);
      token['reactionManual'] = reactionManual;
      token['reactionFastManual'] = reactionFastManual;
      final reactionsOnly =
          _isGoblinRoyalGuard(token) || _isMutantRatPup(token);
      token['reactionMax'] = reactionsOnly
          ? 1
          : reactionManual || sheetIndex < 0
          ? max(1, readIntValue(token['reactionMax'], fallback: 1))
          : max(1, sheetReazioniAt(sheetIndex));
      token['reactionFastMax'] = reactionsOnly
          ? 0
          : reactionFastManual || sheetIndex < 0
          ? max(1, readIntValue(token['reactionFastMax'], fallback: 1))
          : max(1, sheetReazioniVelociAt(sheetIndex));
      if (reactionsOnly) {
        token['actionUsed'] = true;
        token['kiExtraActions'] = 0;
      }
      final legacyUsedRound = readIntValue(token['reactionUsedRound']);
      final legacyUsed =
          !token.containsKey('reactionUsed') &&
              masterInitiativeRound > 0 &&
              legacyUsedRound == masterInitiativeRound
          ? 1
          : 0;
      token['reactionUsed'] = max(
        0,
        max(readIntValue(token['reactionUsed']), legacyUsed),
      ).clamp(0, masterInitiativeReactionMax(token));
      token['reactionUsedRound'] = readIntValue(
        token['reactionUsedRound'],
        fallback: readIntValue(token['reactionUsed']) > 0
            ? masterInitiativeRound
            : 0,
      );
      token['reactionFastUsed'] = max(
        0,
        readIntValue(token['reactionFastUsed']),
      ).clamp(0, masterInitiativeFastReactionMax(token));
      token['reactionFastTurnKey'] = '${token['reactionFastTurnKey'] ?? ''}';
      if (!token.containsKey('reactionPoolInitialized')) {
        // Older saved encounters had a normal reaction available immediately.
        // Migrate that current pool once; newly created tokens set this field
        // explicitly and follow the first-round fast-reaction rule.
        token['reactionPoolInitialized'] = true;
        token['reactionPoolRound'] = masterInitiativeRound;
        token['reactionNormalFirstRoundLocked'] =
            masterInitiativeRound == 0 && !reactionsOnly;
      } else {
        token['reactionPoolInitialized'] = readBoolValue(
          token['reactionPoolInitialized'],
        );
        token['reactionPoolRound'] = readIntValue(
          token['reactionPoolRound'],
          fallback: masterInitiativeRound,
        );
        token['reactionNormalFirstRoundLocked'] = readBoolValue(
          token['reactionNormalFirstRoundLocked'],
          fallback: masterInitiativeRound == 0,
        );
      }
      token['pendingReactionRollBonus'] = readIntValue(
        token['pendingReactionRollBonus'],
      ).clamp(0, 12);
      token['pendingFastReactionRollBonus'] = readIntValue(
        token['pendingFastReactionRollBonus'],
      ).clamp(0, 6);
      token['actionTurnRound'] = readIntValue(
        token['actionTurnRound'],
        fallback: -1,
      );
      token['actionUsed'] = readBoolValue(token['actionUsed']);
      if (isVentusCoreToken(token)) {
        token['reactionMax'] = token['reactionFastMax'] = 0;
        token['actionUsed'] = true;
      }
      normalizeMasterInitiativeDeathState(token);
      refreshWoundedInitiativeToken(token, sheetIndex: sheetIndex);
      final isTemporary = masterInitiativeTokenIsTemporary(token);
      token['temporaryTurn'] = isTemporary;
      token['duplicateAction'] = readBoolValue(
        token['duplicateAction'],
        fallback: isTemporary,
      );
      if (isTemporary) {
        token['sourceTokenId'] =
            '${token['sourceTokenId'] ?? token['id'] ?? token['sheetTag'] ?? ''}';
        token['expiresRound'] = max(
          0,
          readIntValue(token['expiresRound'], fallback: masterInitiativeRound),
        );
      } else {
        token['temporaryTurn'] = false;
        token['duplicateAction'] = false;
      }
    }

    _syncPosteaWolves();
    if (masterInitiativeTokens.isEmpty) {
      masterInitiativeActiveIndex = 0;
    } else {
      masterInitiativeActiveIndex = masterInitiativeActiveIndex
          .clamp(0, masterInitiativeTokens.length - 1)
          .toInt();
    }
  }

  void sortMasterInitiativeTokens({
    bool forceInitiative = false,
    bool allowWoundedOrderUpdate = false,
  }) {
    normalizeMasterInitiativeTokens();
    final group = masterInitiativeGroups
        .where((group) => '${group['id']}' == selectedMasterInitiativeGroupId)
        .firstOrNull;
    if (!allowWoundedOrderUpdate &&
        group?['fightStarted'] == true &&
        group?['woundedInitiativeOrderPending'] == true) {
      return;
    }
    final selected = masterInitiativeTokens.isEmpty
        ? null
        : masterInitiativeTokens[masterInitiativeActiveIndex];
    final activeId =
        selected?['outsideFight'] == true && selected?['status'] == 'fled'
        ? activeMasterInitiativeTokenId()
        : masterInitiativeTokens
              .where((token) => token['status'] == 'active')
              .map((token) => '${token['id']}')
              .firstOrNull;
    void preserveActiveParticipant() {
      final index = masterInitiativeTokens.indexWhere(
        (token) => '${token['id']}' == activeId,
      );
      masterInitiativeActiveIndex = index >= 0 ? index : 0;
    }

    if (masterInitiativeManualOrder && !forceInitiative) {
      masterInitiativeTokens.sort(
        (a, b) => readIntValue(
          a['manualOrder'],
        ).compareTo(readIntValue(b['manualOrder'])),
      );
      preserveActiveParticipant();
      return;
    }

    masterInitiativeTokens.sort((a, b) {
      if (isVentusCoreToken(a) != isVentusCoreToken(b)) {
        return isVentusCoreToken(a) ? 1 : -1;
      }
      final totalCompare = readIntValue(
        b['initiativeTotal'],
      ).compareTo(readIntValue(a['initiativeTotal']));
      if (totalCompare != 0) return totalCompare;

      final reflexCompare = readIntValue(
        b['reflexes'],
      ).compareTo(readIntValue(a['reflexes']));
      if (reflexCompare != 0) return reflexCompare;

      final stableOrder = readIntValue(
        a['manualOrder'],
      ).compareTo(readIntValue(b['manualOrder']));
      return stableOrder != 0
          ? stableOrder
          : '${a['id'] ?? ''}'.compareTo('${b['id'] ?? ''}');
    });

    for (int i = 0; i < masterInitiativeTokens.length; i++) {
      masterInitiativeTokens[i]['manualOrder'] = i;
    }
    masterInitiativeManualOrder = false;
    preserveActiveParticipant();
    awardInitiativeReflexExperience();
  }

  void awardInitiativeReflexExperience() {
    final contests = <int, List<Map<String, dynamic>>>{};
    for (final token in masterInitiativeTokens) {
      if (isVentusCoreToken(token)) continue;
      if (readBoolValue(token['temporaryTurn'])) continue;
      contests
          .putIfAbsent(readIntValue(token['initiativeTotal']), () => [])
          .add(token);
    }
    for (final tied in contests.values) {
      if (tied.length < 2) continue;
      final winner = tied.first;
      if (readIntValue(winner['reflexes']) <=
          readIntValue(tied[1]['reflexes'])) {
        continue;
      }
      final parts =
          tied
              .map(
                (token) =>
                    '${token['id']}:${token['initiativeRevision'] ?? ''}:${token['initiativeRoll']}:${token['initiativeTotal']}',
              )
              .toList()
            ..sort();
      final awardKey = '$selectedMasterInitiativeGroupId:${parts.join('|')}';
      if (tied.any((token) => token['reflexTieAwardKey'] == awardKey)) continue;
      for (final token in tied) {
        token['reflexTieAwardKey'] = awardKey;
      }
      final gain = 6 * max(0, readIntValue(winner['grade'])).toInt();
      if (gain == 0) continue;
      winner['reflexExperience'] =
          readIntValue(winner['reflexExperience']) + gain;
      final tag = '${winner['sheetTag'] ?? ''}';
      final index = schedePersonaggio.indexWhere(
        (sheet) => '${sheet['sheetTag'] ?? sheet['id'] ?? ''}' == tag,
      );
      if (tag.isNotEmpty && index >= 0) {
        if (index == schedaCorrente) {
          for (final stat in hiddenEyeStats) {
            if (stat.id == 'riflessi') {
              oculusSubtraitMasteryApplyGain(stat, gain);
              notifyHiddenEyeStatChanged(stat);
              break;
            }
          }
        } else {
          final sheet = schedePersonaggio[index];
          final stats = (sheet['hiddenEyeStats'] as List? ?? const [])
              .whereType<Map>()
              .map((stat) => Map<String, dynamic>.from(stat))
              .toList();
          var row = stats.indexWhere((stat) => stat['id'] == 'riflessi');
          if (row < 0) {
            stats.add(
              HiddenEyeStat(
                id: 'riflessi',
                nome: 'Riflessi',
                descrizione: '',
              ).toJson(),
            );
            row = stats.length - 1;
          }
          final stat = HiddenEyeStat.fromJson(stats[row]);
          final levels = oculusSubtraitMasteryApplyGain(stat, gain);
          stats[row] = {...stats[row], ...stat.toJson()};
          sheet['hiddenEyeStats'] = stats;
          if (sheet.containsKey('derivedRiflessi')) {
            sheet['derivedRiflessi'] =
                readIntValue(sheet['derivedRiflessi']) + levels;
          }
        }
        if (readBoolValue(schedePersonaggio[index]['realtimeSharedSheet'])) {
          schedePersonaggio[index]['realtimeDirtyLocal'] = true;
          unawaited(_sendRealtimeEditedSharedSheetBack(sheetIndex: index));
        }
      }
      aggiungiLog(
        '${winner['name']}: spareggio vinto con Riflessi, +$gain EXP Riflessi (3 × grado × 2).',
      );
      programmaSalvataggio();
    }
  }

  String monsterBookSpriteAssetForText(String raw, {int variantSeed = 0}) {
    // Le immagini scelte manualmente restano nei dati. Non assegnare più
    // sprite automatici in base a nome, tipo o descrizione del mostro.
    return '';
  }

  void updateMasterInitiativeToken({
    required int index,
    required int roll,
    required int base,
    required int total,
  }) {
    if (!_allowVentusSheetJoin(index)) return;
    final tag = sheetTagAt(index);
    final summoner = _initiativeSummonerTagAt(index);
    final sheetNotes = index == schedaCorrente
        ? notePersonaggioController.text.trim()
        : '${schedePersonaggio[index]['notePersonaggio'] ?? schedePersonaggio[index]['background'] ?? ''}'
              .trim();
    final storedSprite = '${schedePersonaggio[index]['spriteAssetPath'] ?? ''}'
        .trim();
    final titoloPubblico = titoloSempreVisibileSchedaAt(index);
    final token = <String, dynamic>{
      'id': tag,
      'sheetTag': tag,
      'name':
          monsterBookEntryById(
            '${schedePersonaggio[index]['monsterBookSourceId'] ?? ''}',
          )?.encounterRules['initiativeName'] ??
          nomeSchedaPersonaggio(index),
      'type': tipoSchedaPersonaggio(index),
      'precisionBodyParts':
          schedaJsonAt(index)['precisionBodyParts'] ?? const [],
      'isSummon': summoner != null,
      if (summoner != null) ...{
        'summonInstanceId':
            '${schedePersonaggio[index]['summonInstanceId'] ?? tag}',
        'summonerTag': summoner,
        if (_isPosteaWolf(schedePersonaggio[index]))
          _posteaWolfTurns: schedePersonaggio[index][_posteaWolfTurns],
        if (schedePersonaggio[index]['summonKind'] != null)
          'summonKind': schedePersonaggio[index]['summonKind'],
        'fateAllowsExp': readBoolValue(
          schedePersonaggio[index]['fateAllowsExp'],
        ),
        'summonExpMultiplier': readIntValue(
          schedePersonaggio[index]['summonExpMultiplier'],
          fallback: 1,
        ).clamp(1, 10),
      },
      'side': sheetSideAt(index),
      'imageBase64': sheetImageBase64At(index),
      'spriteAssetPath': storedSprite.isNotEmpty
          ? storedSprite
          : monsterBookSpriteAssetForText(
              '${nomeSchedaPersonaggio(index)} ${tipoSchedaPersonaggio(index)} $sheetNotes',
              variantSeed: monsterSpriteStableSeed('$tag $sheetNotes'),
            ),
      'tokenSize': 54,
      'ash': sheetIntValueAt(index, 'cenere'),
      'level': sheetCriticalLevelAt(index),
      'grade': max(0, sheetIntValueAt(index, 'grado')),
      'derivedDanno': index == schedaCorrente
          ? dannoTotale()
          : readIntValue(schedePersonaggio[index]['derivedDanno']),
      'derivedDifesa': index == schedaCorrente
          ? difesa()
          : readIntValue(schedePersonaggio[index]['derivedDifesa']),
      'rollDifficulty': sheetDifficoltaTiroAt(index),
      'initiativeRoll': roll,
      'initiativeBase': base,
      'initiativeTotal': total,
      'initiativeUnwoundedTotal': total,
      'initiativeRevision': DateTime.now().microsecondsSinceEpoch.toString(),
      'tieBreaker': Random().nextInt(1 << 31),
      'status': 'ready',
      'notes': sheetNotes,
      'senkaMoonSource': index == schedaCorrente
          ? senkaMoonOpenActive
          : oculumSenkaMoonActiveInSheet(schedePersonaggio[index]),
      'visibleTitleName': titoloPubblico?.nome ?? '',
      'visibleTitleLegend': titoloPubblico?.leggenda ?? '',
      if (schedePersonaggio[index]['planarRuntime'] is Map &&
          (schedePersonaggio[index]['planarRuntime'] as Map)['mechaFrame']
              is Map) ...{
        'meccanioReactionsOnly': true,
        'mechaReactionOnly': true,
        'mechaCriticalOnly':
            ((schedePersonaggio[index]['planarRuntime'] as Map)['mechaFrame']
                as Map)['critical'] ==
            true,
        'mechaOccupied':
            '${((schedePersonaggio[index]['planarRuntime'] as Map)['mechaFrame'] as Map)['occupiedBy'] ?? ''}'
                .isNotEmpty,
      },
      if (schedePersonaggio[index]['planarRuntime'] is Map &&
          (schedePersonaggio[index]['planarRuntime'] as Map)['mountedMecha']
              is Map) ...{
        'mechaPilotExtra': true,
        'mechaPilotCritical':
            ((schedePersonaggio[index]['planarRuntime'] as Map)['mountedMecha']
                as Map)['critical'] ==
            true,
      },
      'reactionMax': sheetReazioniAt(index),
      'reactionFastMax': sheetReazioniVelociAt(index),
      'reactionUsed': 0,
      'reactionFastUsed': 0,
      'reactionFastTurnKey': '',
      'actionUsed': false,
      if (_isGoblinRoyalGuard(schedePersonaggio[index]) ||
          _isMutantRatPup(schedePersonaggio[index])) ...{
        'actionUsed': true,
        'reactionMax': 1,
        'reactionFastMax': 0,
        'reactionPoolInitialized': true,
        'reactionPoolRound': masterInitiativeRound,
        'reactionNormalFirstRoundLocked': false,
      },
      if ((schedePersonaggio[index]['planarRuntime'] as Map? ??
              {})['senkaClone'] ==
          true) ...{
        'senkaClone': true,
        'senkaCloneFirstTurn': true,
        'meccanioReactionsOnly': true,
        'actionUsed': true,
        'reactionUsed': 1,
      },
      ..._fightVitalsAt(index),
      if (readBoolValue(schedePersonaggio[index]['oculumShadowClone'])) ...{
        'oculumShadowClone': true,
        'shadowCloneTurnsRemaining': readIntValue(
          schedePersonaggio[index]['shadowCloneTurnsRemaining'],
        ),
        'shadowCloneExpired': readBoolValue(
          schedePersonaggio[index]['shadowCloneExpired'],
        ),
        'shadowCloneOwnerTag':
            '${schedePersonaggio[index]['shadowCloneOwnerTag'] ?? ''}',
      },
      'currentOculum': sheetCurrentOculumForDeathAt(index),
      'maxOculum': sheetMaxOculumForDeathAt(index),
      'will': sheetWillForDeathAt(index),
      'materia': sheetMateriaForDeathAt(index),
      'deathWounds': index == schedaCorrente
          ? feriteMorte
          : readIntValue(schedePersonaggio[index]['feriteMorte']),
      'friendlyFireDowned':
          sheetCurrentHpForDeathAt(index) <= 0 &&
          schedePersonaggio[index]['friendlyFireDowned'] == true,
      'vitalWills': index == schedaCorrente
          ? volontaVitale
          : readIntValue(schedePersonaggio[index]['volontaVitale']),
      'downed': index == schedaCorrente
          ? schedaAttivaCaduta
          : readBoolValue(schedePersonaggio[index]['personaggioCaduto']) ||
                sheetCurrentHpForDeathAt(index) <= 0,
      'reportedTurn': index == schedaCorrente
          ? playerReportedTurn
          : max(
              0,
              readIntValue(schedePersonaggio[index]['playerReportedTurn']),
            ),
      'manualOrder': masterInitiativeManualCounter++,
      'updatedAt': DateTime.now().toIso8601String(),
    };

    final existingIndex = masterInitiativeTokens.indexWhere(
      (item) => '${item['sheetTag'] ?? ''}' == tag,
    );
    // A Fallen Eye has a separate lifetime and reward model. Inherit its
    // owner's Fight team without turning it into a generic timed summon.
    final eye = readBoolValue(schedePersonaggio[index]['occhioCaduto'])
        ? fallenEyeForId('${schedePersonaggio[index]['occhioCadutoId'] ?? ''}')
        : null;
    final owner = _initiativeSummoner(
      eye?['active'] == true && eye?['summonedSheetTag'] == tag
          ? '${eye?['ownerSheetId'] ?? ''}'
          : summoner,
    );
    if (owner != null &&
        (existingIndex < 0 ||
            masterInitiativeTokens.any(
              (t) => t['ventusInitializedFor'] != null,
            ))) {
      // A repeated roll during Ventus must not reset a summon to its sheet side.
      token['side'] = owner['side'] ?? token['side'];
      for (final key in [
        'fightTeamId',
        'fightTeamColorArgb',
        'teamName',
        'fightInstanceId',
      ]) {
        if (owner.containsKey(key)) token[key] = owner[key];
      }
    }
    if (existingIndex >= 0) {
      final previous = masterInitiativeTokens[existingIndex];
      token['tieBreaker'] = previous['tieBreaker'];
      token['status'] = previous['status'] ?? 'ready';
      token['tokenSize'] = previous['tokenSize'] ?? token['tokenSize'];
      token['spriteAssetPath'] =
          '${previous['spriteAssetPath'] ?? ''}'.trim().isEmpty
          ? token['spriteAssetPath']
          : previous['spriteAssetPath'];
      token['notes'] = '${previous['notes'] ?? ''}'.trim().isEmpty
          ? sheetNotes
          : previous['notes'];
      token['manualOrder'] = previous['manualOrder'] ?? existingIndex;
      token['reactionManual'] = previous['reactionManual'] ?? false;
      token['reactionFastManual'] = previous['reactionFastManual'] ?? false;
      token['reactionMax'] = readBoolValue(previous['reactionManual'])
          ? previous['reactionMax']
          : token['reactionMax'];
      token['reactionFastMax'] = readBoolValue(previous['reactionFastManual'])
          ? previous['reactionFastMax']
          : token['reactionFastMax'];
      token['reactionUsed'] = previous['reactionUsed'] ?? 0;
      token['reactionUsedRound'] = previous['reactionUsedRound'] ?? 0;
      token['reactionFastUsed'] = previous['reactionFastUsed'] ?? 0;
      token['reactionFastTurnKey'] = previous['reactionFastTurnKey'] ?? '';
      token['reactionAt'] = previous['reactionAt'];
      token['actionUsed'] = previous['actionUsed'] ?? false;
      token['deathWounds'] = previous['deathWounds'] ?? token['deathWounds'];
      if (readIntValue(token['currentHp']) <= 0) {
        token['friendlyFireDowned'] =
            previous['friendlyFireDowned'] ?? token['friendlyFireDowned'];
      }
      token['vitalWills'] = previous['vitalWills'] ?? token['vitalWills'];
      token['downed'] = previous['downed'] ?? token['downed'];
      token['reportedTurn'] = previous['reportedTurn'] ?? token['reportedTurn'];
      if (previous.containsKey('scostuFocusTarget')) {
        token['scostuFocusTarget'] = previous['scostuFocusTarget'];
        token['scostuFocusTurn'] = previous['scostuFocusTurn'];
      }
      for (final key in ['scostuDeferredDefeat', 'scostuNonLethalDowned']) {
        if (previous.containsKey(key)) token[key] = previous[key];
      }
      token['reflexExperience'] = previous['reflexExperience'] ?? 0;
      token['reflexTieAwardKey'] = previous['reflexTieAwardKey'];
      if (readBoolValue(previous['oculumShadowClone'])) {
        token['oculumShadowClone'] = true;
        token['shadowCloneTurnsRemaining'] = readIntValue(
          previous['shadowCloneTurnsRemaining'],
          fallback: readIntValue(token['shadowCloneTurnsRemaining']),
        );
        token['shadowCloneExpired'] = readBoolValue(
          previous['shadowCloneExpired'],
        );
      }
      masterInitiativeTokens[existingIndex] = {...previous, ...token};
    } else {
      // A late join belongs to the running Fight, not to the next start.
      if (encounterFightStarted(selectedMasterInitiativeGroupId) &&
          token['fightInstanceId'] == null) {
        final instances = masterInitiativeTokens
            .map((t) => t['fightInstanceId'])
            .whereType<String>()
            .where((id) => id.isNotEmpty)
            .toSet();
        if (instances.length == 1) token['fightInstanceId'] = instances.single;
      }
      masterInitiativeTokens.add(token);
    }

    sortMasterInitiativeTokens(forceInitiative: true);
    masterInitiativeActiveIndex = masterInitiativeTokens.isEmpty
        ? 0
        : masterInitiativeActiveIndex
              .clamp(0, masterInitiativeTokens.length - 1)
              .toInt();
  }

  void syncMasterInitiativeVisibleTitle(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return;
    final tokenIndex = masterInitiativeTokens.indexWhere(
      (token) => '${token['sheetTag'] ?? ''}' == sheetTagAt(index),
    );
    if (tokenIndex < 0) return;
    final title = titoloSempreVisibileSchedaAt(index);
    final token = masterInitiativeTokens[tokenIndex];
    token['visibleTitleName'] = title?.nome ?? '';
    token['visibleTitleLegend'] = title?.leggenda ?? '';
    token['updatedAt'] = DateTime.now().toIso8601String();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void addSheetToMasterInitiative(
    int index, {
    bool rollInitiative = true,
    bool includeGuardians = true,
    bool shareToRealtime = true,
  }) {
    if (index < 0 || index >= schedePersonaggio.length) return;
    if (!sheetCanBeAddedToMasterInitiative(index)) {
      setState(() {
        risultato = _usesOculusIIAt(index)
            ? t(
                'Gioca questo PG in Oculus II. La sua Vita segue le regole della mod.',
                'Play this character in Oculus II. Their Life follows the mod rules.',
              )
            : t(
                'Puoi aggiungere solo le tue schede. Master e Co-Master possono aggiungere anche le schede online accessibili.',
                'You can add only your own sheets. Masters and Co-Masters can also add accessible online sheets.',
              );
        aggiungiLog(risultato);
      });
      return;
    }

    if (!_allowVentusSheetJoin(index)) return;
    final roll = rollInitiative ? tiraD20(countsAsCooldownRoll: false) : 0;
    final base = sheetRollBonusAt(index, 'iniziativa');
    final level = sheetCriticalLevelAt(index);
    final grade = max(0, sheetIntValueAt(index, 'grado'));
    final difficulty = sheetDifficoltaTiroAt(index);
    final total = rollInitiative
        ? rollTotalWithCritical(
            roll,
            20,
            [base],
            level: level,
            grade: grade,
            difficulty: difficulty,
          )
        : base;
    final rollText = rollInitiative
        ? rollFormulaWithCritical(
            roll: roll,
            faces: 20,
            bonuses: [base],
            level: level,
            grade: grade,
            difficulty: difficulty,
          )
        : '';
    final name = nomeSchedaPersonaggio(index);

    setState(() {
      updateMasterInitiativeToken(
        index: index,
        roll: roll,
        base: base,
        total: total,
      );
      schedePersonaggio[index]['inMasterParty'] = true;
      risultato = rollInitiative
          ? t(
              'Scheda aggiunta in iniziativa: $name ($rollText).',
              'Sheet added to initiative: $name ($rollText).',
            )
          : t(
              'Scheda aggiunta in iniziativa: $name (base $base).',
              'Sheet added to initiative: $name (base $base).',
            );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    if (shareToRealtime) sendRealtimeMasterVisibleTokenAt(index);
    for (final pawn in pawnGuardians.where(
      (pawn) =>
          includeGuardians &&
          pawn.ownerTag == sheetTagAt(index) &&
          pawn.alive &&
          !pawn.pendingRegistration,
    )) {
      final alreadyAssigned = masterInitiativeGroups.any(
        (group) => (group['tokens'] as List? ?? const []).whereType<Map>().any(
          (token) => token['pawnId'] == pawn.id,
        ),
      );
      if (!alreadyAssigned) addPawnToInitiative(pawn);
    }
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void addManualMasterInitiativeToken() {
    final name = cleanUiText(masterInitiativeNameController.text).trim();
    if (name.isEmpty) return;
    final type = cleanUiText(masterInitiativeTypeController.text).trim().isEmpty
        ? t('Partecipante', 'Participant')
        : cleanUiText(masterInitiativeTypeController.text).trim();
    if (!_allowVentusLiveSide(
      masterInitiativeTokens,
      masterInitiativeSideFromType(type),
    )) {
      return;
    }
    final bonus = readIntValue(masterInitiativeBonusController.text);
    final roll = tiraD20(countsAsCooldownRoll: false);
    final level = activeCriticalLevel();
    final grade = activeCriticalGrade();
    final difficulty = difficoltaTiro();
    final total = rollTotalWithCritical(
      roll,
      20,
      [bonus],
      level: level,
      grade: grade,
      difficulty: difficulty,
    );

    setState(() {
      masterInitiativeTokens.add({
        'id':
            'manual_${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(999999)}',
        'name': name,
        'type': type,
        'isSummon':
            oculumNormalizeText(type).contains('evocaz') ||
            oculumNormalizeText(type).contains('summon'),
        if (oculumNormalizeText(type).contains('evocaz') ||
            oculumNormalizeText(type).contains('summon')) ...{
          'summonInstanceId': 'manual_${DateTime.now().microsecondsSinceEpoch}',
          'summonerTag': '',
          'fateAllowsExp': false,
          'summonExpMultiplier': 1,
        },
        'side': masterInitiativeSideFromType(type),
        'imageBase64': '',
        'spriteAssetPath': monsterBookSpriteAssetForText(
          '$name $type ${masterInitiativeNotesController.text}',
          variantSeed: monsterSpriteStableSeed('$name $type'),
        ),
        'tokenSize': 54,
        'level': level,
        'grade': grade,
        'rollDifficulty': difficulty,
        'initiativeRoll': roll,
        'initiativeBase': bonus,
        'initiativeTotal': total,
        'tieBreaker': Random().nextInt(1 << 31),
        'status': 'ready',
        'notes': cleanUiText(masterInitiativeNotesController.text).trim(),
        'reactionMax': 1,
        'reactionFastMax': 1,
        'reactionManual': true,
        'reactionFastManual': true,
        'reactionUsed': 0,
        'reactionUsedRound': 0,
        'reactionFastUsed': 0,
        'reactionFastTurnKey': '',
        'reactionPoolInitialized': false,
        'reactionPoolRound': -1,
        'reactionNormalFirstRoundLocked': false,
        'reactionFastBonusConvertedTurnKey': '',
        'pendingReactionRollBonus': 0,
        'pendingFastReactionRollBonus': 0,
        'pendingFastReactionConsequenceBonus': 0,
        'fastReactionPersonalTurnRound': -1,
        'initialFastReactionExpired': false,
        'actionAnticipatedRound': -1,
        'actionTurnRound': -1,
        'actionUsed': false,
        'currentHp': 1,
        'maxHp': 1,
        'currentOculum': 0,
        'maxOculum': 0,
        'shield': 0,
        'will': 0,
        'materia': 0,
        'deathWounds': 0,
        'vitalWills': 0,
        'downed': false,
        'temporaryTurn': false,
        'duplicateAction': false,
        'manualOrder': masterInitiativeManualCounter++,
        'updatedAt': DateTime.now().toIso8601String(),
      });
      masterInitiativeNameController.clear();
      masterInitiativeNotesController.clear();
      sortMasterInitiativeTokens(forceInitiative: true);
      risultato = t(
        'Partecipante aggiunto in iniziativa: $name ($roll+$bonus=$total).',
        'Participant added to initiative: $name ($roll+$bonus=$total).',
      );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  // A turn outside the Fight grants reactions and a chance to return.
  // Selecting or rerolling that turn is not itself a return.
  void _setInitiativePhase(Map<String, dynamic> token, String phase) {
    token['status'] = token['outsideFight'] == true ? 'fled' : phase;
  }

  void rollMasterInitiativeTokens({bool npcOnly = false}) {
    if (masterInitiativeTokens.isEmpty) {
      for (final index in masterPartyIndexes()) {
        if (_usesOculusIIAt(index)) continue;
        final type = tipoSchedaPersonaggio(index);
        if (npcOnly && sheetSideAt(index) == 'ally' && !type.contains('NPC')) {
          continue;
        }
        final base = sheetRollBonusAt(index, 'iniziativa');
        updateMasterInitiativeToken(
          index: index,
          roll: 0,
          base: base,
          total: base,
        );
      }
    }

    setState(() {
      normalizeMasterInitiativeTokens();
      removeExpiredTemporaryInitiativeTurns(all: true);
      for (final token in masterInitiativeTokens) {
        convertUnusedNormalReactionForToken(token);
      }
      var rolled = 0;
      for (final token in masterInitiativeTokens) {
        if (isVentusCoreToken(token)) continue;
        final side = '${token['side'] ?? ''}';
        final type = '${token['type'] ?? ''}'.toLowerCase();
        final isNpcOrMonster =
            side == 'enemy' || type.contains('npc') || type.contains('neutral');
        if (npcOnly && !isNpcOrMonster) continue;

        final roll = tiraD20(countsAsCooldownRoll: false);
        final base = readIntValue(token['initiativeBase']);
        final level = readIntValue(token['level']);
        final grade = readIntValue(token['grade']);
        final difficulty = readIntValue(token['rollDifficulty']);
        token['initiativeRoll'] = roll;
        token['initiativeRevision'] = DateTime.now().microsecondsSinceEpoch
            .toString();
        token['initiativeTotal'] = rollTotalWithCritical(
          roll,
          20,
          [base],
          level: level,
          grade: grade,
          difficulty: difficulty,
        );
        token['initiativeUnwoundedTotal'] = token['initiativeTotal'];
        refreshWoundedInitiativeToken(token);
        _setInitiativePhase(token, 'ready');
        token['reactionUsed'] = 0;
        token['reactionUsedRound'] = 0;
        token['reactionFastUsed'] = 0;
        token['reactionFastTurnKey'] = '0';
        token['pendingFastReactionRollBonus'] = 0;
        token['pendingFastReactionConsequenceBonus'] = 0;
        token['fastReactionPersonalTurnRound'] = -1;
        token['initialFastReactionExpired'] = false;
        token['actionAnticipatedRound'] = -1;
        token['reactionFastBonusConvertedTurnKey'] = '';
        token['reactionPoolInitialized'] = true;
        token['reactionPoolRound'] = 0;
        token['reactionNormalFirstRoundLocked'] =
            !_isGoblinRoyalGuard(token) && !_isMutantRatPup(token);
        token['actionTurnRound'] = -1;
        token['actionUsed'] =
            _isGoblinRoyalGuard(token) || _isMutantRatPup(token);
        token['tieBreaker'] = token['tieBreaker'] ?? Random().nextInt(1 << 31);
        token['updatedAt'] = DateTime.now().toIso8601String();
        rolled++;
      }
      sortMasterInitiativeTokens(
        forceInitiative: true,
        allowWoundedOrderUpdate: true,
      );
      masterInitiativeRound = 0;
      masterInitiativeActiveIndex = masterInitiativeTokens.isEmpty ? 0 : 0;
      if (masterInitiativeTokens.isNotEmpty) {
        _setInitiativePhase(masterInitiativeTokens.first, 'active');
        restoreMasterInitiativeTurnResources(masterInitiativeTokens.first);
        if (publicInitiativeSourceTag(masterInitiativeTokens.first) ==
            sheetTagAt(schedaCorrente)) {
          aggiungiLog(
            '[TURNISTICA] È il tuo turno: ${oculumReferenceEncounterTokenName(masterInitiativeTokens.first)}. Azione disponibile e 1 reazione veloce; la reazione normale si sblocca dal prossimo giro.',
          );
        }
      }
      risultato = npcOnly
          ? t(
              'Iniziativa tirata per $rolled mostri/NPC.',
              'Initiative rolled for $rolled monsters/NPCs.',
            )
          : t(
              'Iniziativa tirata per $rolled partecipanti.',
              'Initiative rolled for $rolled participants.',
            );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void moveMasterInitiativeToken(int index, int delta) {
    if (index < 0 || index >= masterInitiativeTokens.length) return;
    final next = index + delta;
    if (next < 0 || next >= masterInitiativeTokens.length) return;

    setState(() {
      normalizeMasterInitiativeTokens();
      final activeId = activeMasterInitiativeTokenId();
      final item = masterInitiativeTokens.removeAt(index);
      masterInitiativeTokens.insert(next, item);
      reindexMasterInitiativeTokens();
      masterInitiativeManualOrder = true;
      final activeIndex = masterInitiativeTokens.indexWhere(
        (token) => '${token['id'] ?? ''}' == activeId,
      );
      masterInitiativeActiveIndex = activeIndex >= 0
          ? activeIndex
          : next.clamp(0, masterInitiativeTokens.length - 1).toInt();
      risultato = t(
        'Ordine iniziativa modificato.',
        'Initiative order changed.',
      );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void removeMasterInitiativeTokenAt(int index) {
    if (index < 0 || index >= masterInitiativeTokens.length) return;

    setState(() {
      normalizeMasterInitiativeTokens();
      if (index >= masterInitiativeTokens.length) return;

      final activeId = activeMasterInitiativeTokenId();
      final removedId = '${masterInitiativeTokens[index]['id'] ?? ''}';
      final removed = masterInitiativeTokens[index];
      if (removed['ventusInitializedFor'] != null) {
        expireVentusCores();
      } else if (isVentusCoreToken(removed)) {
        expireVentusCores(participants: [removed]);
      }
      if (_isPosteaWolf(removed) && !masterInitiativeTokenIsTemporary(removed)) {
        _retirePosteaWolf(removed);
      }
      masterInitiativeTokens.removeAt(index);
      _syncPosteaWolves();
      if (removed['ventusInitializedFor'] != null) {
        masterInitiativeTokens.removeWhere(isVentusCoreToken);
      } else if (isVentusCoreToken(removed)) {
        refreshVentusProtection();
      }
      reindexMasterInitiativeTokens();

      if (masterInitiativeTokens.isEmpty) {
        masterInitiativeActiveIndex = 0;
      } else if (removedId == activeId) {
        final fallback = min(index, masterInitiativeTokens.length - 1);
        final alive = firstAliveMasterInitiativeIndex();
        masterInitiativeActiveIndex = alive >= 0 ? alive : fallback;
        for (final token in masterInitiativeTokens) {
          if (token['status'] == 'active') {
            _setInitiativePhase(token, 'ready');
          }
        }
        if (masterInitiativeTokenCanAct(
          masterInitiativeTokens[masterInitiativeActiveIndex],
        )) {
          _setInitiativePhase(
            masterInitiativeTokens[masterInitiativeActiveIndex],
            'active',
          );
          restoreMasterInitiativeTurnResources(
            masterInitiativeTokens[masterInitiativeActiveIndex],
          );
        }
      } else {
        final activeIndex = masterInitiativeTokens.indexWhere(
          (token) => '${token['id'] ?? ''}' == activeId,
        );
        masterInitiativeActiveIndex = activeIndex >= 0
            ? activeIndex
            : masterInitiativeActiveIndex
                  .clamp(0, masterInitiativeTokens.length - 1)
                  .toInt();
      }

      risultato = t(
        "Partecipante rimosso dall'iniziativa.",
        'Participant removed from initiative.',
      );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void setMasterInitiativeActiveIndex(int index) {
    if (index < 0 || index >= masterInitiativeTokens.length) return;
    setState(() {
      normalizeMasterInitiativeTokens();
      if (index >= masterInitiativeTokens.length) return;
      if (index == masterInitiativeActiveIndex &&
          masterInitiativeTokens[index]['status'] == 'active') {
        return;
      }
      if (!masterInitiativeTokenCanAct(masterInitiativeTokens[index])) {
        risultato = t(
          'Un partecipante a terra o morto non puo ricevere il turno attivo.',
          'A downed or dead participant cannot receive the active turn.',
        );
        aggiungiLog(risultato);
        return;
      }
      for (final token in masterInitiativeTokens) {
        if (token['status'] == 'active') {
          _setInitiativePhase(token, 'ready');
        }
      }
      masterInitiativeActiveIndex = index;
      _setInitiativePhase(masterInitiativeTokens[index], 'active');
      // Selecting the active participant is an administrative correction,
      // not a new personal turn. Preserve marked A/R/RV, movement and fauna
      // effects, including on legacy tokens with no action-turn epoch.
      masterInitiativeTokens[index]['actionTurnRound'] = masterInitiativeRound;
      risultato =
          '${t('Turno attivo', 'Active turn')}: ${masterInitiativeTokens[index]['name']}.';
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void setMasterInitiativeTurn({required int round, int? activeIndex}) {
    if (masterInitiativeTokens.isEmpty) return;
    setState(() {
      normalizeMasterInitiativeTokens();
      final requestedIndex = activeIndex ?? masterInitiativeActiveIndex;
      final requestedSafeIndex = requestedIndex
          .clamp(0, masterInitiativeTokens.length - 1)
          .toInt();
      masterInitiativeRound = max(0, round);
      final safeIndex = requestedSafeIndex;
      if (masterInitiativeTokenCanAct(masterInitiativeTokens[safeIndex])) {
        for (final token in masterInitiativeTokens) {
          if (token['status'] == 'active') {
            _setInitiativePhase(token, 'ready');
          }
        }
        masterInitiativeActiveIndex = safeIndex;
        _setInitiativePhase(masterInitiativeTokens[safeIndex], 'active');
        restoreMasterInitiativeTurnResources(masterInitiativeTokens[safeIndex]);
      }
      risultato = t(
        'Turnistica aggiornata: round $masterInitiativeRound.',
        'Initiative updated: round $masterInitiativeRound.',
      );
      aggiungiLog(risultato);
      captureActiveMasterInitiativeGroup();
    });
    _markTurnBoundary();
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  Future<void> showMasterInitiativeTurnEditor() async {
    if (masterInitiativeTokens.isEmpty) return;
    final roundController = TextEditingController(
      text: '$masterInitiativeRound',
    );
    final eligible = <int>[
      for (var i = 0; i < masterInitiativeTokens.length; i++)
        if (masterInitiativeTokenCanAct(masterInitiativeTokens[i])) i,
    ];
    var activeIndex = eligible.contains(masterInitiativeActiveIndex)
        ? masterInitiativeActiveIndex
        : eligible.firstOrNull ?? 0;
    final result = await showDialog<Map<String, int>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(t('Imposta turno dello scontro', 'Set encounter turn')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: roundController,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: t('Round', 'Round'),
                  helperText: t(
                    'Il conteggio parte da 0.',
                    'Counting starts at 0.',
                  ),
                ),
              ),
              if (eligible.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: activeIndex,
                  decoration: InputDecoration(
                    labelText: t('Partecipante attivo', 'Active participant'),
                  ),
                  items: [
                    for (final index in eligible)
                      DropdownMenuItem(
                        value: index,
                        child: Text(
                          '${masterInitiativeTokens[index]['name'] ?? '???'}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => activeIndex = value);
                    }
                  },
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('Annulla', 'Cancel')),
            ),
            FilledButton.icon(
              onPressed: () {
                final round = int.tryParse(roundController.text.trim());
                if (round == null || round < 0) return;
                Navigator.pop(dialogContext, {
                  'round': round,
                  'activeIndex': activeIndex,
                });
              },
              icon: const Icon(Icons.check),
              label: Text(t('Applica', 'Apply')),
            ),
          ],
        ),
      ),
    );
    roundController.dispose();
    if (result == null || !mounted) return;
    setMasterInitiativeTurn(
      round: result['round'] ?? masterInitiativeRound,
      activeIndex: result['activeIndex'],
    );
  }

  void modificaSchivateOculumRapide(int delta) {
    if (!puoModificareSchivateOculum || delta == 0) return;
    final next = BigInt.from(schivateOculumDisponibili()) + BigInt.from(delta);
    if (next > _oculumMaxDodgeInt ||
        !impostaSchivateOculumDisponibili(max(0, next.toInt()))) {
      _dodgeNotice(
        t(
          'Quantità di Schivate fuori intervallo.',
          'Dodge amount out of range.',
        ),
      );
    }
  }

  bool get puoModificareSchivateOculum {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return false;
    }
    final sheet = schedePersonaggio[schedaCorrente];
    return !readBoolValue(sheet['realtimeReadOnlyByMaster']) &&
        !readBoolValue(sheet['realtimeRestrictedByMaster']);
  }

  bool impostaSchivateOculumDisponibili(int value) {
    if (!mounted || !puoModificareSchivateOculum) return false;
    final target = max(0, value);
    if (target == schivateOculumDisponibili()) return true;
    // Work from the unclamped grant balance, including old saves whose spent
    // charges exceed their current grants. Manual edits never refund usage.
    final desired = BigInt.from(schivateOculumConsumate) + BigInt.from(target);
    if (desired > _oculumMaxDodgeInt) return false;
    final delta = desired - _schivateOculumConferite();
    final oldBonus = BigInt.from(schivateOculumBonus);
    final adjustedBonus = oldBonus + delta;
    final removed = BigInt.from(schivateOculumRimosseManualmente);
    final nextRemoved = adjustedBonus.isNegative
        ? removed - adjustedBonus
        : removed;
    if (adjustedBonus > _oculumMaxDodgeInt ||
        nextRemoved > _oculumMaxDodgeInt) {
      return false;
    }
    setState(() {
      schivateOculumBonus = adjustedBonus.isNegative
          ? 0
          : adjustedBonus.toInt();
      schivateOculumRimosseManualmente = nextRemoved.toInt();
    });
    programmaSalvataggio();
    return true;
  }

  bool advanceMasterInitiativeAfterAction(String sheetTag) {
    final connectedNonMaster =
        realtimeService?.isConnected == true && !realtimeIsMasterRole;
    final offlineNonMaster =
        realtimeService?.isConnected != true &&
        !(modalitaMaster || isMasterHost || sonoCoMaster);
    if (connectedNonMaster ||
        offlineNonMaster ||
        sheetTag.isEmpty ||
        masterInitiativeTokens.isEmpty) {
      return false;
    }
    final activeIndex = masterInitiativeActiveIndex.clamp(
      0,
      masterInitiativeTokens.length - 1,
    );
    final active = masterInitiativeTokens[activeIndex];
    if (publicInitiativeSourceTag(active) != sheetTag ||
        !masterInitiativeActionUsed(active)) {
      return false;
    }
    nextMasterInitiativeTurn();
    return true;
  }

  void nextMasterInitiativeTurn({int delta = 1}) {
    if (realtimeUsesSameAccountMaster) {
      unawaited(requestVisibleEncounterStep(delta));
      return;
    }
    if (masterInitiativeTokens.isEmpty) return;
    final oldRound = masterInitiativeRound;
    final oldToken =
        masterInitiativeTokens[masterInitiativeActiveIndex
            .clamp(0, masterInitiativeTokens.length - 1)
            .toInt()];
    final oldActiveTag = publicInitiativeSourceTag(oldToken);
    final fightInstanceId = '${oldToken['fightInstanceId'] ?? ''}';
    var advanced = false;
    final reactBeforeRenewal = delta > 0 && _activeQuickGroup != null;
    _MonsterResponse? response;
    if (delta > 0) maskedAnyTurnEnded();
    final group = masterInitiativeGroups
        .where((g) => g['id'] == selectedMasterInitiativeGroupId)
        .firstOrNull;
    group?['combatEnded'] = false;
    setState(() {
      normalizeMasterInitiativeTokens();
      if (delta > 0) {
        for (final token in masterInitiativeTokens) {
          if (_doppelForToken(token, turn: true)) continue;
          if (masterInitiativeTokenIsDowned(token)) {
            resolveMasterInitiativeDeathSaveInPlace(token);
          }
        }
        normalizeMasterInitiativeTokens();
      }
      if (firstAliveMasterInitiativeIndex() < 0) {
        risultato = t(
          'Nessun partecipante in piedi: i caduti hanno effettuato il tiro contro la morte.',
          'Nobody is standing: downed participants made their death save.',
        );
        aggiungiLog(risultato);
        return;
      }
      final current = masterInitiativeActiveIndex
          .clamp(0, masterInitiativeTokens.length - 1)
          .toInt();
      if (delta > 0) {
        sampleFightRewardPowerToken(masterInitiativeTokens[current]);
        advanceEncounterParticipantTurn(current);
        _completeEmblemTurn(group, masterInitiativeTokens[current]);
      }
      if (masterInitiativeTokenCanAct(masterInitiativeTokens[current])) {
        masterInitiativeTokens[current]['status'] =
            masterInitiativeTokens[current]['outsideFight'] == true
            ? 'fled'
            : delta > 0
            ? 'acted'
            : 'ready';
      }

      var next = current;
      for (int step = 0; step < masterInitiativeTokens.length; step++) {
        next = (next + delta) % masterInitiativeTokens.length;
        if (next < 0) next += masterInitiativeTokens.length;
        if (masterInitiativeTokenCanAct(masterInitiativeTokens[next])) break;
      }

      if (delta > 0 && next <= current) {
        masterInitiativeRound++;
        unawaited(Future<void>.microtask(tickLavastrelloNests));
        removeExpiredTemporaryInitiativeTurns();
        for (final token in masterInitiativeTokens) {
          if (masterInitiativeTokenCanAct(token)) {
            token['status'] = token['outsideFight'] == true ? 'fled' : 'ready';
          }
        }
        if (group?['woundedInitiativeOrderPending'] == true) {
          group?.remove('woundedInitiativeOrderPending');
          if (!masterInitiativeManualOrder) {
            sortMasterInitiativeTokens(
              forceInitiative: true,
              allowWoundedOrderUpdate: true,
            );
          }
        }
        next = 0;
        for (int step = 0; step < masterInitiativeTokens.length; step++) {
          if (masterInitiativeTokenCanAct(masterInitiativeTokens[next])) break;
          next = (next + 1) % masterInitiativeTokens.length;
        }
      }

      if (masterInitiativeTokens.isEmpty) {
        masterInitiativeActiveIndex = 0;
        risultato = t(
          'Turnistica selezionata svuotata.',
          'Selected initiative cleared.',
        );
        captureActiveMasterInitiativeGroup();
        aggiungiLog(risultato);
        return;
      }

      // Resolve the previous pool before granting the new personal turn.
      if (reactBeforeRenewal) response = _monsterBeforeTurn(next);
      masterInitiativeActiveIndex = next;
      masterInitiativeTokens[next]['status'] =
          masterInitiativeTokens[next]['outsideFight'] == true
          ? 'fled'
          : 'active';
      if (delta > 0) advanceArtSwitchForToken(masterInitiativeTokens[next]);
      restoreMasterInitiativeTurnResources(masterInitiativeTokens[next]);
      if (delta > 0) {
        clearNecthrallControl(masterInitiativeTokens[next]);
        beginFightRewardPowerTurn(masterInitiativeTokens[next]);
        advanced = true;
      }
      risultato =
          '${t('Turno', 'Turn')} $masterInitiativeRound: ${oculumReferenceEncounterTokenName(masterInitiativeTokens[next])}.';
      aggiungiLog(risultato);
      if (publicInitiativeSourceTag(masterInitiativeTokens[next]) ==
          sheetTagAt(schedaCorrente)) {
        aggiungiLog(
          '[TURNISTICA] È il tuo turno: ${oculumReferenceEncounterTokenName(masterInitiativeTokens[next])}. Azione e reazione normale disponibili; la reazione veloce si rinnova a inizio giro.',
        );
      }
    });
    if (advanced || (delta < 0 && masterInitiativeTokens.isNotEmpty)) {
      _markTurnBoundary();
      if (advanced && response != null) _finishMonsterReactions(response!);
    }
    if (delta > 0 &&
        advanced &&
        group?['fightStarted'] == true &&
        fightInstanceId.isNotEmpty) {
      unawaited(
        advanceWeldSpiderBeamTurn(
          oldActiveTag,
          readIntValue(oldToken['reportedTurn']),
        ),
      );
      final newTag = publicInitiativeSourceTag(
        masterInitiativeTokens[masterInitiativeActiveIndex],
      );
      advanceWorldClockTurn(
        selectedMasterInitiativeGroupId,
        '$fightInstanceId:$oldRound:$oldActiveTag:$newTag',
      );
      startOculiathScratchTurn(
        masterInitiativeTokens[masterInitiativeActiveIndex],
        masterInitiativeRound,
      );
      startPiovraGripTurn(
        masterInitiativeTokens[masterInitiativeActiveIndex],
        masterInitiativeRound,
      );
      advanceLamaOrbitaForActiveToken(
        masterInitiativeTokens[masterInitiativeActiveIndex],
      );
    }
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void resetMasterInitiativeRound({bool increment = false}) {
    setState(() {
      normalizeMasterInitiativeTokens();
      if (increment) {
        if (masterInitiativeTokens.isNotEmpty) {
          sampleFightRewardPowerToken(
            masterInitiativeTokens[masterInitiativeActiveIndex
                .clamp(0, masterInitiativeTokens.length - 1)
                .toInt()],
          );
        }
        masterInitiativeRound++;
      } else {
        for (final token in masterInitiativeTokens) {
          convertUnusedNormalReactionForToken(token);
        }
        masterInitiativeRound = 0;
        for (final token in masterInitiativeTokens) {
          token['reactionUsed'] = 0;
          token['reactionUsedRound'] = 0;
          token['reactionFastUsed'] = 0;
          token['reactionFastTurnKey'] = '0';
          token['fastReactionPersonalTurnRound'] = -1;
          token['initialFastReactionExpired'] = false;
          token['pendingFastReactionRollBonus'] = 0;
          token['pendingFastReactionConsequenceBonus'] = 0;
          token['reactionPoolInitialized'] = true;
          token['reactionPoolRound'] = 0;
          token['reactionNormalFirstRoundLocked'] =
              !_isGoblinRoyalGuard(token) && !_isMutantRatPup(token);
          token['actionUsed'] =
              _isGoblinRoyalGuard(token) || _isMutantRatPup(token);
          token['actionTurnRound'] = -1;
        }
        playerReportedTurn = 0;
        for (final token in masterInitiativeTokens) {
          token['reportedTurn'] = 0;
          final tag = '${token['sheetTag'] ?? token['id'] ?? ''}';
          final sheet = schedePersonaggio
              .where((s) => s['sheetTag'] == tag)
              .firstOrNull;
          if (sheet != null) sheet['playerReportedTurn'] = 0;
        }
      }
      removeExpiredTemporaryInitiativeTurns(all: !increment);
      for (final token in masterInitiativeTokens) {
        if (masterInitiativeTokenCanAct(token)) {
          _setInitiativePhase(token, 'ready');
        }
      }
      final alive = firstAliveMasterInitiativeIndex();
      masterInitiativeActiveIndex = alive >= 0 ? alive : 0;
      if (alive >= 0) {
        _setInitiativePhase(masterInitiativeTokens[alive], 'active');
        restoreMasterInitiativeTurnResources(masterInitiativeTokens[alive]);
        if (increment) beginFightRewardPowerTurn(masterInitiativeTokens[alive]);
      }
      risultato = increment
          ? t('Nuovo round iniziativa.', 'New initiative round.')
          : t('Round iniziativa resettato.', 'Initiative round reset.');
      aggiungiLog(risultato);
    });
    _markTurnBoundary(reset: !increment);
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void toggleMasterInitiativeReaction(int index) {
    if (index < 0 || index >= masterInitiativeTokens.length) return;

    setState(() {
      normalizeMasterInitiativeTokens();
      if (index >= masterInitiativeTokens.length) return;

      final token = masterInitiativeTokens[index];
      if (!masterInitiativeCanUseReaction(index)) {
        risultato = t(
          'Questo turno non puo usare reazioni.',
          'This turn cannot use reactions.',
        );
        aggiungiLog(risultato);
        return;
      }

      final normalUsed = masterInitiativeReactionUsed(token);
      final fastMax = masterInitiativeFastReactionMax(token);
      final fastUsed = masterInitiativeFastReactionUsedThisTurn(token);
      final normalAvailable = masterInitiativeNormalReactionRemaining(token);
      final fastAvailable = max(0, fastMax - fastUsed);
      final available = normalAvailable + fastAvailable;

      if (available <= 0) {
        risultato = t(
          'Non restano reazioni disponibili.',
          'No reactions remain available.',
        );
      } else if (normalAvailable > 0) {
        final nextUsed = normalUsed + 1;
        token['reactionUsed'] = nextUsed;
        token['reactionUsedRound'] = nextUsed > 0 ? masterInitiativeRound : 0;
        token['reactionPoolInitialized'] = true;
        token['reactionPoolRound'] = masterInitiativeRound;
        token['reactionAt'] = DateTime.now().toIso8601String();
        risultato =
            '${t('Reazione normale usata', 'Normal reaction used')}: ${oculumReferenceEncounterTokenName(token)}.';
      } else {
        final nextFastUsed = fastUsed + 1;
        token['reactionFastUsed'] = nextFastUsed;
        token['reactionFastTurnKey'] = masterInitiativeTurnKey();
        token['reactionAt'] = DateTime.now().toIso8601String();
        risultato =
            '${t('Reazione veloce usata', 'Fast reaction used')}: ${oculumReferenceEncounterTokenName(token)}.';
      }
      token['updatedAt'] = DateTime.now().toIso8601String();
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void modificaMasterInitiativeReactionMax(
    int index,
    int delta, {
    bool fast = false,
  }) {
    if (index < 0 || index >= masterInitiativeTokens.length || delta == 0) {
      return;
    }

    setState(() {
      normalizeMasterInitiativeTokens();
      if (index >= masterInitiativeTokens.length) return;

      final token = masterInitiativeTokens[index];
      final key = fast ? 'reactionFastMax' : 'reactionMax';
      final manualKey = fast ? 'reactionFastManual' : 'reactionManual';
      final usedKey = fast ? 'reactionFastUsed' : 'reactionUsed';
      final current = fast
          ? masterInitiativeFastReactionMax(token)
          : masterInitiativeReactionMax(token);
      final next = max(0, current + delta);
      token[key] = next;
      token[manualKey] = true;
      token[usedKey] = readIntValue(token[usedKey]).clamp(0, next).toInt();
      if (!fast) {
        token['reactionUsedRound'] = readIntValue(token['reactionUsed']) > 0
            ? masterInitiativeRound
            : 0;
      }
      token['updatedAt'] = DateTime.now().toIso8601String();
      risultato =
          '${fast ? t('Reazioni veloci', 'Fast reactions') : t('Reazioni', 'Reactions')}: ${token['name']} $next.';
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void toggleMasterInitiativeActionUsed(int index) {
    if (index < 0 || index >= masterInitiativeTokens.length) return;

    var advanceTurn = false;
    var sheetTag = '';
    setState(() {
      normalizeMasterInitiativeTokens();
      if (!masterInitiativeCanToggleAction(index)) {
        risultato = t(
          'Questo partecipante non puo usare azioni.',
          'This participant cannot use actions.',
        );
        aggiungiLog(risultato);
        return;
      }
      final token = masterInitiativeTokens[index];
      final next = !masterInitiativeActionUsed(token);
      token['actionUsed'] = next;
      sheetTag = publicInitiativeSourceTag(token);
      advanceTurn = next && index == masterInitiativeActiveIndex;
      if (next &&
          '${token['sheetTag'] ?? token['id']}' == sheetTagAt(schedaCorrente)) {
        planarState.remove('fuocherelliWaterSuppressedActions');
        tickStructuredAbilityCooldowns('azioni');
        planarState.remove('artWeakPointPenalties');
        processConditionTick(OculumConditionTickTrigger.action);
      }
      token['updatedAt'] = DateTime.now().toIso8601String();
      risultato = next
          ? '${t('Azione usata', 'Action used')}: ${token['name']}.'
          : '${t('Azione ripristinata', 'Action restored')}: ${token['name']}.';
      aggiungiLog(risultato);
    });

    final autoAdvanced =
        advanceTurn && advanceMasterInitiativeAfterAction(sheetTag);
    if (autoAdvanced) return;

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void resetMasterInitiativeActions() {
    setState(() {
      normalizeMasterInitiativeTokens();
      for (final token in masterInitiativeTokens) {
        if (masterInitiativeTokenCanAct(token)) {
          token['actionUsed'] = false;
          token['updatedAt'] = DateTime.now().toIso8601String();
        }
      }
      risultato = t(
        'Azioni della turnistica ripristinate.',
        'Initiative actions restored.',
      );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void duplicateMasterInitiativeActionNow(int index) {
    if (index < 0 || index >= masterInitiativeTokens.length) return;

    setState(() {
      normalizeMasterInitiativeTokens();
      if (index >= masterInitiativeTokens.length) return;

      if (!masterInitiativeCanDuplicateAction(index)) {
        risultato = t(
          'Azione gia duplicata per questo round o token non valido.',
          'Action already duplicated this round or invalid token.',
        );
        aggiungiLog(risultato);
        return;
      }

      final source = masterInitiativeTokens[index];
      final sourceId =
          '${source['sourceTokenId'] ?? source['id'] ?? source['sheetTag'] ?? index}';
      final active = masterInitiativeTokens.isEmpty
          ? 0
          : masterInitiativeActiveIndex
                .clamp(0, masterInitiativeTokens.length - 1)
                .toInt();
      final insertAt = min(active + 1, masterInitiativeTokens.length);
      final name = '${source['name'] ?? '???'}';

      masterInitiativeTokens.insert(insertAt, {
        'id':
            'duplicate_${sourceId}_${masterInitiativeRound}_${DateTime.now().microsecondsSinceEpoch}',
        'sourceTokenId': sourceId,
        'sheetTag': '${source['sheetTag'] ?? ''}',
        'name': '$name + ${t('azione extra', 'extra action')}',
        'type': '${source['type'] ?? t('Partecipante', 'Participant')}',
        'side': '${source['side'] ?? 'ally'}',
        if (source.containsKey('fightTeamId'))
          'fightTeamId': source['fightTeamId'],
        'imageBase64': '${source['imageBase64'] ?? ''}',
        'spriteAssetPath': masterInitiativeTokenSpriteAsset(source),
        'tokenSize': masterInitiativeTokenSize(source),
        'initiativeRoll': source['initiativeRoll'] ?? 0,
        'initiativeBase': source['initiativeBase'] ?? 0,
        'initiativeTotal': source['initiativeTotal'] ?? 0,
        'rollDifficulty': source['rollDifficulty'] ?? 0,
        'tieBreaker': source['tieBreaker'] ?? Random().nextInt(1 << 31),
        'status': 'ready',
        'notes': t(
          'Turno extra generato per duplicare una azione nel round $masterInitiativeRound.',
          'Extra turn generated to duplicate an action in round $masterInitiativeRound.',
        ),
        'reactionMax': source['reactionMax'] ?? 0,
        'reactionFastMax': source['reactionFastMax'] ?? 0,
        'reactionUsed': 0,
        'reactionUsedRound': 0,
        'reactionFastUsed': 0,
        'reactionFastTurnKey': '',
        'actionUsed': false,
        'temporaryTurn': true,
        'duplicateAction': true,
        'expiresRound': masterInitiativeRound,
        'manualOrder': insertAt,
        'updatedAt': DateTime.now().toIso8601String(),
      });

      reindexMasterInitiativeTokens();
      masterInitiativeManualOrder = true;
      final duplicatesUsed = masterInitiativeDuplicateActionsUsedThisRound(
        source,
      );
      final duplicateCapacity = masterInitiativeReactionCapacity(source);
      risultato =
          '${t('Azione duplicata', 'Action duplicated')}: $name, ${t('subito dopo il turno attivo', 'right after the active turn')} ($duplicatesUsed/$duplicateCapacity).';
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void clearMasterInitiativeTokens() {
    if (realtimeService?.isConnected == true &&
        !realtimeIsMasterRole &&
        !realtimeIsCoMasterRole) {
      return;
    }
    setState(() {
      expireBoneGoatAphoniaAtFightEnd(selectedMasterInitiativeGroupId);
      expireOculiathHolds(selectedMasterInitiativeGroupId);
      expirePiovraGrips(selectedMasterInitiativeGroupId);
      expireVentusCores();
      _closePosteaPacks(selectedMasterInitiativeGroupId);
      final endingTokens = masterInitiativeTokens.toList();
      masterInitiativeTokens.clear();
      clearTemporaryCombatResistanceEffects(
        endedWingTokens: endingTokens,
        wingEncounterId: selectedMasterInitiativeGroupId,
      );
      masterInitiativeRound = 0;
      masterInitiativeActiveIndex = 0;
      masterInitiativeManualOrder = false;
      risultato = t('Iniziativa pulita.', 'Initiative cleared.');
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  Future<bool> confirmMasterPublicDiceRoll() async {
    if (!(modalitaMaster || isMasterHost)) return true;
    if (!masterPublicDiceVisible) return false;
    if (!masterAskPublicDiceConfirmation) return true;
    if (!mounted) return false;

    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF10121A),
          title: Text(
            t('Dadi visibili a tutti?', 'Dice visible to everyone?'),
            style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.bold),
          ),
          content: Text(
            t(
              'Sei sicuro che vuoi che tutti vedano i dadi?',
              'Are you sure you want everyone to see the dice?',
            ),
            style: const TextStyle(color: Colors.white),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'no'),
              child: Text(t('No', 'No')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'yes'),
              child: Text(t('Si', 'Yes')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, 'never'),
              child: Text(t('Non chiedere piu', 'Do not ask again')),
            ),
          ],
        );
      },
    );

    if (choice == 'never') {
      setState(() => masterAskPublicDiceConfirmation = false);
      unawaited(salvaDatiSoloLocale());
      return true;
    }

    return choice == 'yes';
  }

  Future<void> tiraSchedaMasterParty(int index, String key) async {
    if (index < 0 || index >= schedePersonaggio.length) return;
    if (key == 'iniziativa' &&
        _usesOculusIIAt(index) &&
        !masterInitiativeTokens.any((t) => t['sheetTag'] == sheetTagAt(index))) {
      return;
    }
    final dado = tiraD20();
    final baseBonus = sheetRollBonusAt(index, key);
    final aid = max(
      0,
      readIntValue(schedePersonaggio[index]['companionAidPending']),
    );
    final directedHelp = _pendingCombatHelpAt(index);
    final bonus = baseBonus + aid + directedHelp;
    final level = sheetCriticalLevelAt(index);
    final grade = max(0, sheetIntValueAt(index, 'grado'));
    final difficulty = sheetDifficoltaTiroAt(index);
    final baseTotal = rollTotalWithCritical(
      dado,
      20,
      [bonus],
      level: level,
      grade: grade,
      difficulty: difficulty,
    );
    final formula = rollFormulaWithCritical(
      roll: dado,
      faces: 20,
      bonuses: [bonus],
      level: level,
      grade: grade,
      difficulty: difficulty,
    );
    final label = sheetRollLabel(key);
    final nome = nomeSchedaPersonaggio(index);
    final magicalLuck = canOfferMagicalLuckOnRoll(index)
        ? await offerMagicalLuckOnRoll(
            label: '$nome · $label',
            natural: '$dado',
            total: baseTotal,
            sheetIndex: index,
          )
        : 0;
    if (magicalLuck == null) return;
    final totale = baseTotal + magicalLuck;
    final testoDado = magicalLuckRollFormula(formula, magicalLuck, totale);
    consumeCombatHelp(sheetIndex: index);
    schedePersonaggio[index]['companionAidPending'] = 0;
    final tipo = tipoSchedaPersonaggio(index).toLowerCase();
    final eliteProgress = oculumEliteMonsterRollProgress(
      boss: tipo.contains('boss') && !tipo.contains('mini'),
      miniBoss: tipo.contains('mini') && tipo.contains('boss'),
      naturalRoll: dado,
    );

    setState(() {
      if (eliteProgress.levels > 0) {
        final sheet = schedePersonaggio[index];
        sheet['livello'] =
            (readIntValue(sheet['livello']) + eliteProgress.levels).toString();
        sheet['monsterStatPoints'] =
            readIntValue(sheet['monsterStatPoints']) +
            eliteProgress.levels * oculumMonsterStatPointsPerLevel(tipo);
      }
      if (eliteProgress.experience > 0) {
        final sheet = schedePersonaggio[index];
        sheet['exp'] = (readIntValue(sheet['exp']) + eliteProgress.experience)
            .toString();
      }
      dadoMostrato = testoDado;
      dadoMostratoFacce = 20;
      tiroCriticoUno = dado == 1;
      tiroCriticoVenti = dado == 20;
      final eliteText = eliteProgress.levels > 0
          ? ' • Boss: critico, +${eliteProgress.levels} livello e +${eliteProgress.levels * oculumMonsterStatPointsPerLevel(tipo)} punti mostro.'
          : eliteProgress.experience > 0
          ? ' • EXP élite +${eliteProgress.experience}.'
          : '';
      risultato =
          '$nome • $label: $testoDado${aid > 0 ? ' · aiuto compagno +$aid' : ''}$eliteText';

      aggiungiLog(
        'Tiro party $nome [$label]: $testoDado${aid > 0 ? ' · aiuto compagno +$aid' : ''}.$eliteText',
      );
      if (key == 'iniziativa') {
        updateMasterInitiativeToken(
          index: index,
          roll: dado,
          base: bonus + magicalLuck,
          total: totale,
        );
      }
    });

    mostraDadoCentrale(
      valore: testoDado,
      criticoUno: dado == 1,
      criticoVenti: dado == 20,
    );

    if (key == 'iniziativa') {
      sendRealtimeMasterVisibleTokenAt(index);
      notifyActiveSheetSummaryChanged();
      sendRealtimeInitiativeSnapshotIfPublished();
      await salvaDatiSoloLocale();
      return;
    }

    await sendRealtimeDiceRollWithMasterConsent(
      label: '$nome $label',
      roll: dado,
      bonus:
          bonus +
          magicalLuck +
          criticalDieModifier(dado, 20, level: level, grade: grade) +
          modificatoreDifficoltaTiro(difficulty: difficulty),
      total: totale,
    );
  }

  Future<void> tiraMasterInitiativeHelp(
    int tokenIndex, {
    bool reaction = false,
  }) async {
    if (tokenIndex < 0 || tokenIndex >= masterInitiativeTokens.length) {
      return;
    }
    final sourceToken = masterInitiativeTokens[tokenIndex];
    final sourceTag = '${sourceToken['sheetTag'] ?? sourceToken['id'] ?? ''}';
    final helpTarget = await chooseHelpTarget(sourceTag: sourceTag);
    if (!mounted ||
        helpTarget == null ||
        tokenIndex >= masterInitiativeTokens.length ||
        !identical(masterInitiativeTokens[tokenIndex], sourceToken)) {
      return;
    }
    String label = t('Aiuta compagno', 'Help ally');
    String name = '???';
    String testoDado = '';
    int dado = 0;
    int bonus = 0;
    int totale = 0;
    int difficultyForSend = 0;
    var ok = false;
    var consumedAction = false;

    setState(() {
      normalizeMasterInitiativeTokens();
      if (tokenIndex >= masterInitiativeTokens.length) return;
      final token = masterInitiativeTokens[tokenIndex];
      name = '${token['name'] ?? '???'}';
      if (!masterInitiativeTokenCanAct(token)) {
        risultato = t(
          'Questo partecipante non puo aiutare ora.',
          'This participant cannot help now.',
        );
        aggiungiLog(risultato);
        return;
      }

      if (reaction) {
        if (!masterInitiativeCanUseReaction(tokenIndex)) {
          risultato = t(
            'Questo partecipante non puo usare reazioni.',
            'This participant cannot use reactions.',
          );
          aggiungiLog(risultato);
          return;
        }
        final normalUsed = masterInitiativeReactionUsed(token);
        final fastMax = masterInitiativeFastReactionMax(token);
        final fastUsed = masterInitiativeFastReactionUsedThisTurn(token);
        final normalAvailable = masterInitiativeNormalReactionRemaining(token);
        final fastAvailable = max(0, fastMax - fastUsed);
        if (normalAvailable + fastAvailable <= 0) {
          risultato = t(
            'Nessuna reazione disponibile per aiutare.',
            'No reaction available to help.',
          );
          aggiungiLog(risultato);
          return;
        }
        if (normalAvailable > 0) {
          token['reactionUsed'] = normalUsed + 1;
          token['reactionUsedRound'] = masterInitiativeRound;
        } else {
          token['reactionFastUsed'] = fastUsed + 1;
          token['reactionFastTurnKey'] = masterInitiativeTurnKey();
        }
        token['reactionAt'] = DateTime.now().toIso8601String();
        label = t('Aiuta con reazione', 'Help with reaction');
      } else {
        if (tokenIndex != masterInitiativeActiveIndex) {
          risultato = t(
            'L’Azione si usa soltanto nel proprio turno.',
            'An Action can only be used during its owner’s turn.',
          );
          aggiungiLog(risultato);
          return;
        }
        if (masterInitiativeActionUsed(token)) {
          risultato = t(
            'Azione gia usata: puoi aiutare con una reazione se disponibile.',
            'Action already used: you can help with a reaction if available.',
          );
          aggiungiLog(risultato);
          return;
        }
        token['actionUsed'] = true;
        consumedAction = true;
      }

      final sheetTag = '${token['sheetTag'] ?? ''}';
      final sheetIndex = sheetTag.isEmpty
          ? -1
          : schedePersonaggio.indexWhere(
              (sheet) => '${sheet['sheetTag'] ?? ''}' == sheetTag,
            );
      final level = sheetIndex >= 0
          ? max(0, sheetIntValueAt(sheetIndex, 'livello'))
          : max(0, readIntValue(token['level']));
      final grade = sheetIndex >= 0
          ? max(0, sheetIntValueAt(sheetIndex, 'grado'))
          : max(0, readIntValue(token['grade']));
      final difficulty = sheetIndex >= 0
          ? sheetDifficoltaTiroAt(sheetIndex)
          : readIntValue(token['rollDifficulty']);
      difficultyForSend = difficulty;
      dado = tiraDado(10);
      bonus = level + grade * 6;
      totale = rollTotalWithCritical(dado, 10, [
        level,
        grade * 6,
      ], difficulty: difficulty);
      testoDado = rollFormulaWithCritical(
        roll: dado,
        faces: 10,
        bonuses: [level, grade * 6],
        difficulty: difficulty,
      );
      dadoMostrato = testoDado;
      dadoMostratoFacce = 10;
      tiroCriticoUno = dado == 1;
      tiroCriticoVenti = dado == 10;
      token['updatedAt'] = DateTime.now().toIso8601String();
      risultato = '$name - $label: $testoDado';
      aggiungiLog(risultato);
      ok = true;
    });

    final autoAdvanced =
        ok && consumedAction && advanceMasterInitiativeAfterAction(sourceTag);

    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    if (!autoAdvanced) sendRealtimeInitiativeSnapshotIfPublished();
    if (!ok) return;

    if (helpTarget.isNotEmpty) {
      await deliverCombatHelp(
        helpTarget,
        totale,
        sourceTag: sourceTag,
        sourceName: name,
      );
    }
    mostraDadoCentrale(
      valore: testoDado,
      criticoUno: dado == 1,
      criticoVenti: dado == 10,
      facce: 10,
    );
    await sendRealtimeDiceRollWithMasterConsent(
      label: '$name $label',
      roll: dado,
      bonus:
          bonus +
          criticalDieModifier(dado, 10) +
          modificatoreDifficoltaTiro(difficulty: difficultyForSend),
      total: totale,
    );
  }

  Future<void> tiraMasterInitiativeTokenQuickRoll(
    int tokenIndex,
    String key,
  ) async {
    if (tokenIndex < 0 || tokenIndex >= masterInitiativeTokens.length) {
      return;
    }
    normalizeMasterInitiativeTokens();
    final token = masterInitiativeTokens[tokenIndex];
    final sheetTag = '${token['sheetTag'] ?? ''}';
    final sheetIndex = sheetTag.isEmpty
        ? -1
        : schedePersonaggio.indexWhere(
            (sheet) => '${sheet['sheetTag'] ?? ''}' == sheetTag,
          );
    if (sheetIndex >= 0) {
      await tiraSchedaMasterParty(sheetIndex, key);
      return;
    }

    final dado = tiraD20();
    final level = readIntValue(token['level']);
    final grade = readIntValue(token['grade']);
    final difficulty = readIntValue(token['rollDifficulty']);
    final bonus = readIntValue(
      token[key],
      fallback: readIntValue(token['initiativeBase']),
    );
    final totale = rollTotalWithCritical(
      dado,
      20,
      [bonus],
      level: level,
      grade: grade,
      difficulty: difficulty,
    );
    final testoDado = rollFormulaWithCritical(
      roll: dado,
      faces: 20,
      bonuses: [bonus],
      level: level,
      grade: grade,
      difficulty: difficulty,
    );
    final label = sheetRollLabel(key);
    final name = '${token['name'] ?? '???'}';

    setState(() {
      dadoMostrato = testoDado;
      dadoMostratoFacce = 20;
      tiroCriticoUno = dado == 1;
      tiroCriticoVenti = dado == 20;
      risultato = '$name • $label: $testoDado';
      aggiungiLog('Tiro turnistica $name [$label]: $testoDado.');
    });

    mostraDadoCentrale(
      valore: testoDado,
      criticoUno: dado == 1,
      criticoVenti: dado == 20,
    );
    await sendRealtimeDiceRollWithMasterConsent(
      label: '$name $label',
      roll: dado,
      bonus:
          bonus +
          criticalDieModifier(dado, 20, level: level, grade: grade) +
          modificatoreDifficoltaTiro(difficulty: difficulty),
      total: totale,
    );
  }
  // =====================================================
  // DANNI / CURA / SCUDO CRITICO
  // =====================================================

  String canonicalDamageModifierName(String raw) {
    final value = cleanUiText(raw).trim().toLowerCase();

    const aliases = {
      'fragilita letale': 'Fragilità Letale',
      'fragilità letale': 'Fragilità Letale',
      'fragilita semi letale': 'Fragilità Semi Letale',
      'fragilità semi letale': 'Fragilità Semi Letale',
      'fragilita distruttiva': 'Fragilità Distruttiva',
      'fragilità distruttiva': 'Fragilità Distruttiva',
      'fragilita assoluta': 'Fragilità Assoluta',
      'fragilità assoluta': 'Fragilità Assoluta',
      'fragilita estrema': 'Fragilità Estrema',
      'fragilità estrema': 'Fragilità Estrema',
      'fragilita alta': 'Alta Fragilità',
      'fragilità alta': 'Alta Fragilità',
      'alta fragilita': 'Alta Fragilità',
      'alta fragilità': 'Alta Fragilità',
      'fragilita normale': 'Fragilità',
      'fragilità normale': 'Fragilità',
      'fragilita': 'Fragilità',
      'fragilità': 'Fragilità',
      'fragilita bassa': 'Bassa Fragilità',
      'fragilità bassa': 'Bassa Fragilità',
      'debolezza': 'Fragilità',
      'weakness': 'Fragilità',
      'vulnerabile': 'Fragilità',
      'bassa fragilita': 'Bassa Fragilità',
      'bassa fragilità': 'Bassa Fragilità',
      'normale': 'Normale',
      'resistenza leggera': 'Resistenza Leggera',
      'resistenza normale': 'Resistenza',
      'resistenza': 'Resistenza',
      'resistenza alta': 'Alta Resistenza',
      'alta resistenza': 'Alta Resistenza',
      'semi perfetta': 'Resistenza Semi Perfetta',
      'resistenza semi perfetta': 'Resistenza Semi Perfetta',
      'impenetrabile': 'Resistenza Impenetrabile',
      'resistenza impenetrabile': 'Resistenza Impenetrabile',
      'immunita': 'Immunità',
      'immunità': 'Immunità',
      'rigenerazione leggera': 'Rigenerazione Leggera',
      'rigenerazione normale': 'Rigenerazione',
      'rigenerazione': 'Rigenerazione',
      'rigenerazione alta': 'Alta Rigenerazione',
      'alta rigenerazione': 'Alta Rigenerazione',
      'rigenerazione molto forte': 'Rigenerazione Molto Forte',
      'rigenerazione semi perfetta': 'Rigenerazione Semi Perfetta',
      'rigenerazione perfetta': 'Rigenerazione Perfetta',
    };

    final aliased = aliases[value];
    if (aliased != null) return aliased;

    return modificatoriDanno
        .firstWhere(
          (x) => x.name.toLowerCase() == value,
          orElse: () =>
              modificatoriDanno.firstWhere((x) => x.name == 'Normale'),
        )
        .name;
  }

  DamageModifierOption modificatoreDannoAttuale() {
    final canonical = configuredIncomingDamagePreset();
    return modificatoriDanno.firstWhere(
      (x) => x.name == canonical,
      orElse: () => modificatoriDanno.firstWhere((x) => x.name == 'Normale'),
    );
  }

  DamageModifierOption modificatoreDannoDaNome(String nome) {
    final canonical = canonicalDamageModifierName(nome);
    return modificatoriDanno.firstWhere(
      (x) => x.name == canonical,
      orElse: () => modificatoriDanno.firstWhere((x) => x.name == 'Normale'),
    );
  }

  List<String> scalaCriticaDanno() {
    return const [
      'Rigenerazione Perfetta',
      'Rigenerazione Semi Perfetta',
      'Rigenerazione Molto Forte',
      'Alta Rigenerazione',
      'Rigenerazione',
      'Rigenerazione Leggera',
      'Immunità',
      'Resistenza Impenetrabile',
      'Resistenza Semi Perfetta',
      'Alta Resistenza',
      'Resistenza',
      'Resistenza Leggera',
      'Normale',
      'Bassa Fragilità',
      'Fragilità',
      'Alta Fragilità',
      'Fragilità Estrema',
      'Fragilità Assoluta',
      'Fragilità Distruttiva',
      'Fragilità Semi Letale',
      'Fragilità Letale',
    ];
  }

  String prossimoStadioCriticoDanno(String attuale) {
    final scala = scalaCriticaDanno();
    final indice = scala.indexOf(canonicalDamageModifierName(attuale));

    if (indice < 0) return 'Bassa Fragilità';
    if (indice >= scala.length - 1) return scala.last;

    return scala[indice + 1];
  }

  DamageModifierOption prossimoStadioCriticoPercentualeLibera(
    double multiplier,
  ) {
    final next = oculumNextCriticalDamageMultiplier(multiplier);
    return modificatoriDanno.firstWhere(
      (option) => (option.multiplier - next).abs() < 0.000001,
      orElse: () => modificatoriDanno.firstWhere(
        (option) => option.name == 'Fragilità Letale',
      ),
    );
  }

  String testoPercentualeDannoLibera(double multiplier) {
    final percent = ((multiplier - 1) * 100).round();
    return percent > 0 ? '+$percent%' : '$percent%';
  }

  int applicaModificatoreDannoCon(
    int dannoBase,
    DamageModifierOption modificatore,
  ) {
    if (dannoBase <= 0) return 0;

    final modificato = dannoBase * modificatore.multiplier;

    if (modificato > 0 && modificato < 1) {
      return 1;
    }

    return modificato.round();
  }

  int applicaModificatoreDanno(int dannoBase) {
    final damageType = elementoDannoDominante().trim().toLowerCase();
    final configuredPercent = configuredIncomingDamagePercentForType(
      damageType,
    );
    final percentMultiplier = oculumIncomingDamagePercentMultiplier(
      configuredPercent,
    );
    if (percentMultiplier != null) {
      return applicaModificatoreDannoPercentuale(dannoBase, percentMultiplier);
    }
    return applicaModificatoreDannoCon(dannoBase, modificatoreDannoAttuale());
  }

  /// Le vecchie schede avevano un solo campo percentuale. Appena esiste una
  /// configurazione per tipo, l'assenza di un tipo significa nessun bonus e
  /// non l'eredita' involontaria del valore di un altro elemento.
  String configuredIncomingDamagePercentForType(String damageType) {
    final normalized = oculumNormalizeElementId(damageType);
    if (dannoSubitoPercentPerTipo.isEmpty && incomingDamagePresets.isEmpty) {
      return dannoSubitoPercentController.text;
    }
    return dannoSubitoPercentPerTipo[normalized] ?? '';
  }

  int applicaModificatoreDannoPercentuale(int dannoBase, double multiplier) {
    if (dannoBase <= 0) return 0;
    final modified = dannoBase * multiplier;
    if (modified > 0 && modified < 1) return 1;
    return modified.round();
  }

  String normalizedDamageRuleText(String raw) {
    return cleanUiText(raw)
        .toLowerCase()
        .replaceAll(' ', '')
        .replaceAll('-', '')
        .replaceAll('_', '')
        .replaceAll('à', 'a')
        .replaceAll('è', 'e')
        .replaceAll('é', 'e')
        .replaceAll('ì', 'i')
        .replaceAll('ò', 'o')
        .replaceAll('ù', 'u');
  }

  double damageRuleMultiplierForCommand(String command) {
    switch (normalizedDamageRuleText(command)) {
      case 'resistenzaleggera':
        return 0.90;
      case 'resistenza':
      case 'resistenzanormale':
        return 0.75;
      case 'altaresistenza':
      case 'resistenzaalta':
        return 0.50;
      case 'resistenzasemiperfetta':
      case 'semiperfetta':
        return 0.25;
      case 'resistenzaimpenetrabile':
      case 'impenetrabile':
        return 0.10;
      case 'immunita':
        return 0.0;
      case 'fragilitabassa':
      case 'bassafragilita':
        return 1.10;
      case 'fragilita':
      case 'debolezza':
      case 'weakness':
      case 'vulnerabile':
        return 1.25;
      case 'fragilitavera':
      case 'altafragilita':
        return 1.50;
      case 'fragilitaestrema':
        return 1.75;
      case 'fragilitaassoluta':
        return 1.90;
      case 'fragilitadistruttiva':
        return 2.00;
      case 'fragilitasemiletale':
        return 3.50;
      case 'fragilitaletale':
        return 6.00;
      default:
        return 1.0;
    }
  }

  bool isIncomingDamageParserCommand(String command) {
    final normalized = normalizedDamageRuleText(command);
    return normalized.startsWith('resistenza') ||
        normalized.startsWith('fragilita') ||
        normalized == 'immunita' ||
        normalized == 'impenetrabile' ||
        normalized == 'dannisubiti';
  }

  String normalizeDamageElementKey(String raw) {
    final value = normalizedDamageRuleText(raw);
    switch (value) {
      case 'fisico':
      case 'physical':
      case 'normale':
      case 'neutral':
        return 'fisico';
      case 'fire':
        return 'fuoco';
      case 'water':
        return 'acqua';
      case 'lightning':
      case 'fulmine':
        return 'fulmine';
      default:
        return value;
    }
  }

  bool incomingDamageRuleMatchesElement(String ruleElement, String active) {
    final rule = normalizeDamageElementKey(ruleElement);
    if (rule.isEmpty || rule == 'tutto' || rule == 'all') return true;
    final activeKey = normalizeDamageElementKey(active);
    final activeName = normalizeDamageElementKey(elementDisplayName(active));
    return rule == activeKey || rule == activeName;
  }

  List<({String command, String value, String element})> incomingDamageRules() {
    final text = activeQuickCommandText();
    if (!text.contains('@')) return const [];
    final cached = incomingDamageRulesCache[text];
    if (cached != null) return cached;
    final matches = _oculumIncomingDamageRulePattern.allMatches(text);
    final rules = <({String command, String value, String element})>[];
    for (final match in matches) {
      final command = (match.group(1) ?? '').trim();
      if (!isIncomingDamageParserCommand(command)) continue;
      final value = (match.group(2) ?? '').replaceAll(' ', '').trim();
      final element = (match.group(3) ?? '').trim();
      rules.add((command: command, value: value, element: element));
    }
    final result =
        List<({String command, String value, String element})>.unmodifiable(
          rules,
        );
    if (incomingDamageRulesCache.length >= 32) {
      incomingDamageRulesCache.clear();
    }
    incomingDamageRulesCache[text] = result;
    return result;
  }

  List<({String command, String value, String element})>
  activeIncomingDamageRules(String element) {
    return incomingDamageRules()
        .where(
          (rule) => incomingDamageRuleMatchesElement(rule.element, element),
        )
        .toList();
  }

  int applicaParserDanniSubiti(int damage, String element) {
    if (damage <= 0) return damage;
    var result = damage;
    for (final rule in activeIncomingDamageRules(element)) {
      final command = normalizedDamageRuleText(rule.command);
      if (command == 'dannisubiti') {
        if (rule.value.endsWith('%')) {
          final raw = rule.value.substring(0, rule.value.length - 1);
          final percent = int.tryParse(raw) ?? 0;
          result = max(0, (result * (1 + percent / 100)).round());
        } else {
          final delta = int.tryParse(rule.value) ?? 0;
          result = max(0, result + delta);
        }
      } else {
        final multiplier = damageRuleMultiplierForCommand(rule.command);
        result = max(0, (result * multiplier).round());
      }
    }
    return result;
  }

  String incomingDamageRulesSummary([String? element]) {
    final rules = element == null
        ? incomingDamageRules()
        : activeIncomingDamageRules(element);
    if (rules.isEmpty) return '';
    return rules
        .map((rule) {
          final value = rule.value.isEmpty ? '' : rule.value;
          final elementText = rule.element.isEmpty ? 'Tutto' : rule.element;
          return '@${rule.command}$value $elementText';
        })
        .join(' • ');
  }

  int currentOculumDayValue() {
    return max(1, leggiNumero(oculumCurrentDayController));
  }

  Iterable<String> activeOneShotNonItemCommandTexts() sync* {
    for (final titolo in titoli) {
      if (!titolo.equipaggiato) continue;
      yield* activeTitleQuickTexts(titolo);
    }
    for (final art in arti) {
      if (!art.sbloccata) continue;
      yield* activeArtQuickTexts(art);
    }
    for (final skill in skills) {
      if (!skill.equipaggiata) continue;
      yield* skillQuickCommandTexts(skill);
    }
    yield buffMalusRapidiController.text;
  }

  bool textHasSafeHpParserCommand(String text) {
    return _oculumSafeHpCommandPattern.hasMatch(text);
  }

  int textSaveShieldParserValue(String text) {
    final match = _oculumSaveShieldCommandPattern.firstMatch(text);
    if (match == null) return 0;
    return max(0, int.tryParse(match.group(1) ?? '') ?? 0);
  }

  bool hasSafeHpParserCommand() {
    if (activeOneShotNonItemCommandTexts().any(textHasSafeHpParserCommand)) {
      return true;
    }

    final day = currentOculumDayValue();
    return inventario.any(
      (item) =>
          item.equipaggiata &&
          item.safeHpUsedDay != day &&
          textHasSafeHpParserCommand(item.buff),
    );
  }

  int saveShieldParserValue() {
    for (final text in activeOneShotNonItemCommandTexts()) {
      final value = textSaveShieldParserValue(text);
      if (value > 0) return value;
    }

    final day = currentOculumDayValue();
    for (final item in inventario) {
      if (!item.equipaggiata || item.saveShieldUsedDay == day) continue;
      final value = textSaveShieldParserValue(item.buff);
      if (value > 0) return value;
    }
    return 0;
  }

  void consumeOneShotParserCommand(String command) {
    final source = buffMalusRapidiController.text;
    final pattern = command.toLowerCase() == 'saveshield'
        ? _oculumConsumeSaveShieldPattern
        : _oculumConsumeSafeHpPattern;
    final nextSource = source.replaceFirst(pattern, '').trim();
    if (nextSource != source.trim()) {
      buffMalusRapidiController.text = nextSource;
      return;
    }

    final day = currentOculumDayValue();
    for (final item in inventario) {
      if (!item.equipaggiata) continue;
      if (command.toLowerCase() == 'saveshield') {
        if (item.saveShieldUsedDay == day ||
            textSaveShieldParserValue(item.buff) <= 0) {
          continue;
        }
        item.saveShieldUsedDay = day;
        return;
      }
      if (item.safeHpUsedDay == day || !textHasSafeHpParserCommand(item.buff)) {
        continue;
      }
      item.safeHpUsedDay = day;
      return;
    }
  }

  int? leggiValoreDannoCura() {
    final raw = dannoSubitoController.text.trim();
    if (raw.isEmpty) return null;

    try {
      // Resolve against current real HP at the click, before Defense/Shields.
      // Explicit damage packets keep their automatic amount and bypass flags.
      return oculumEvaluateDamageHealingInput(
        raw,
        formulaValueContext(),
        currentHp: hpCorrenti(),
        maximumHp: maxHp(),
      );
    } catch (error) {
      setState(() {
        risultato = t(
          'Formula danno/cura non valida: $raw.',
          'Invalid damage/healing formula: $raw.',
        );
        aggiungiLog('$risultato ($error)');
      });
      return null;
    }
  }

  int applicaRiduzioneSchivataOculum(int danno) {
    final reduction = schivataOculumRiduzionePronta.clamp(0, 100).toInt();
    if (danno <= 0 || reduction <= 0) return danno;
    if (reduction >= 100) return 0;
    return max(0, (danno * (100 - reduction) / 100).ceil());
  }

  bool schivataOculumPronta() => schivataOculumRiduzionePronta > 0;

  String schivataOculumProntaLabel() {
    final label = schivataOculumEtichettaPronta.trim();
    final prefix = label.isEmpty ? '' : '$label, ';
    return '$prefix${schivataOculumRiduzionePronta.clamp(0, 100).toInt()}%';
  }

  void usaSchivataOculum({
    required String label,
    required int reductionPercent,
  }) {
    if (schivataOculumPronta()) {
      setState(() {
        risultato = t(
          'Schivata Oculum già pronta: ${schivataOculumProntaLabel()}. La carica è già stata consumata e non si rigenera.',
          'Oculum Dodge already ready: ${schivataOculumProntaLabel()}. The charge has already been consumed and does not regenerate.',
        );
        aggiungiLog(risultato);
      });
      return;
    }

    if (schivateOculumDisponibili() <= 0) {
      setState(() {
        risultato = t(
          'Nessuna Schivata Oculum disponibile.',
          'No Oculum Dodge available.',
        );
        aggiungiLog(risultato);
      });
      return;
    }

    setState(() {
      schivateOculumConsumate += 1;
      schivataOculumRiduzionePronta = reductionPercent.clamp(0, 100).toInt();
      schivataOculumEtichettaPronta = label;
      risultato = t(
        'Schivata Oculum consumata e pronta: $label, riduzione danni $schivataOculumRiduzionePronta%. Non si rigenera.',
        'Oculum Dodge consumed and ready: $label, $schivataOculumRiduzionePronta% damage reduction. It does not regenerate.',
      );
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  Future<void> mostraMenuSchivataOculum() async {
    if (!puoModificareSchivateOculum || _oculumDodgeDialogOpen) return;
    if (schivataOculumPronta()) {
      setState(() {
        risultato = t(
          'Schivata Oculum già pronta: ${schivataOculumProntaLabel()}. È un consumabile: verrà applicata al prossimo danno subito e non si rigenera.',
          'Oculum Dodge already ready: ${schivataOculumProntaLabel()}. It is a consumable: it will apply to the next damage taken and does not regenerate.',
        );
        aggiungiLog(risultato);
      });
      return;
    }

    if (schivateOculumDisponibili() <= 0) {
      setState(() {
        risultato = t(
          'Nessuna Schivata Oculum disponibile. Ne ottieni una ai gradi III, VI, IX, XII e cosi via, oppure con @SchivataOculum+1.',
          'No Oculum Dodge available. You gain one at grades III, VI, IX, XII and so on, or with @SchivataOculum+1.',
        );
        aggiungiLog(risultato);
      });
      return;
    }

    final origin = _dodgeSheet;
    final available = schivateOculumDisponibili();
    final choice = await _openDodgeDialog<(String, int)>((dialogContext) {
      Widget option(String label, String description, int reduction) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: const Color(0xFF302331),
          shape: const BeveledRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(6)),
            side: BorderSide(color: _dodgeBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            title: Text(
              label,
              style: const TextStyle(
                color: _dodgePaper,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              description,
              style: const TextStyle(color: _dodgePaper),
            ),
            trailing: Text(
              '$reduction%',
              style: const TextStyle(
                color: _dodgeCopper,
                fontWeight: FontWeight.w800,
              ),
            ),
            onTap: () {
              if (ModalRoute.of(dialogContext)?.isCurrent == true) {
                Navigator.pop(dialogContext, (label, reduction));
              }
            },
          ),
        ),
      );

      return _OculumDodgeDialog(
        title: t('Schivata Oculum', 'Oculum Dodge'),
        subtitle: t('Disponibili: $available', 'Available: $available'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            option(
              'Inferiore',
              t('Grado inferiore al tuo', 'Lower grade'),
              100,
            ),
            option('Al tuo pari', t('Grado pari al tuo', 'Equal grade'), 90),
            option(
              'Forte',
              t('Fino a tre Gradi sopra di te', 'Up to three Grades higher'),
              75,
            ),
            option(
              'Impossibile',
              t('Oltre tre Gradi sopra di te', 'More than three Grades higher'),
              50,
            ),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: _dodgePaper),
            onPressed: () {
              if (ModalRoute.of(dialogContext)?.isCurrent == true) {
                Navigator.pop(dialogContext);
              }
            },
            child: Text(t('Annulla', 'Cancel')),
          ),
        ],
      );
    });
    if (choice == null || !_dodgeSheetStillCurrent(origin)) return;
    usaSchivataOculum(label: choice.$1, reductionPercent: choice.$2);
  }

  void attivaScudoSalvataggio() {
    setState(() {
      scudoSalvataggioAttivo = true;
      risultato = t(
        'Scudo di Salvataggio pronto: se il prossimo danno rompe il tuo ultimo scudo, il danno in eccesso non raggiunge HP temporanei o vita.',
        'Saving Shield ready: if the next damage breaks your last shield, overflow damage will not reach Temp HP or Life.',
      );
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  bool get hasPinepineExplosion =>
      nomeController.text.trim().toLowerCase() == 'pinepine' ||
      skills.any(
        (skill) => skill.nome.trim().toLowerCase() == 'pelle di pigna',
      ) ||
      arti.any(
        (art) =>
            art.sbloccata &&
            art.skills.any(
              (skill) => skill.nome.trim().toLowerCase() == 'pelle di pigna',
            ),
      );

  void applicaEsplosionePinepine() {
    if (!hasPinepineExplosion || hpCorrenti() <= 0) return;
    final damage = oculumPinepineExplosionDamage(
      remainingHp: hpCorrenti(),
      damage: dannoTotale(),
    );
    applicaDannoSubito(dannoEsplicito: damage);
    setState(() {
      final message = t(
        'Esplosione Pinepine: $damage danni (Vita rimanente + Danni). Autodanno risolto con le protezioni e il modificatore selezionati. Risolvi anche $damage danni su ogni creatura entro 2 metri, alleati inclusi.',
        'Pinepine explosion: $damage damage (remaining Life + Damage). Self-damage resolved using the selected protections and modifier. Also resolve $damage damage against every creature within 2 metres, including allies.',
      );
      risultato = '$message\n$risultato';
      aggiungiLog(message);
    });
    programmaSalvataggio();
  }

  Future<void> mostraCriticoControNemico() async {
    var enemyLevelText = '1';
    var difficulty = normalizedCampaignDifficulty();
    var opposedCritical = false;
    final profile = await showDialog<(String, int)>(
      context: context,
      builder: (dialogContext) => Theme(
        data: (_cachedAppTypographyTheme ?? Theme.of(context)).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: primaryColor,
            secondary: secondaryColor,
            surface: backgroundMidColor,
            onSurface: readableOnTheme(
              primaryColor,
              background: backgroundMidColor,
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(foregroundColor: primaryColor),
          ),
        ),
        child: StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: backgroundMidColor,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: tertiaryColor.withValues(alpha: .55)),
            ),
            title: Text(t('Critico contro nemico', 'Critical against enemy')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: difficulty,
                  dropdownColor: backgroundMidColor,
                  decoration: InputDecoration(
                    labelText: t('Difficoltà nemico', 'Enemy difficulty'),
                  ),
                  items: [
                    for (final value in const [
                      'facile',
                      'normale',
                      'difficile',
                      'oculum',
                    ])
                      DropdownMenuItem(
                        value: value,
                        child: Text(campaignDifficultyLabel(value)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => difficulty = value);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: enemyLevelText,
                  onChanged: (value) => enemyLevelText = value,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: t('Livello nemico', 'Enemy level'),
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: opposedCritical,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Critico da tiro doppio / reazione gratuita',
                  ),
                  subtitle: const Text(
                    'Raddoppia solo il bonus critico, non il danno base.',
                  ),
                  onChanged: (value) =>
                      setDialogState(() => opposedCritical = value == true),
                ),
                Text(
                  t(
                    'Bonus critico: Facile +3/livello, Normale +2, Difficile +1, Oculum +1 ogni 2 livelli.',
                    'Critical bonus: Easy +3/level, Normal +2, Hard +1, Oculum +1 per 2 levels.',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(t('Annulla', 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, (
                  difficulty,
                  max(0, int.tryParse(enemyLevelText) ?? 0),
                )),
                child: Text(t('Applica critico', 'Apply critical')),
              ),
            ],
          ),
        ),
      ),
    );
    if (profile == null) return;
    await applicaDannoSubito(
      critico: true,
      enemyDifficulty: profile.$1,
      enemyLevel: profile.$2,
      criticalBonusMultiplier: opposedCritical ? 2 : 1,
    );
  }

  bool get _ventusBodyProtectedNow =>
      schedaCorrente >= 0 &&
      schedaCorrente < schedePersonaggio.length &&
      isVentusBodyProtected(schedePersonaggio[schedaCorrente]);

  Future<void> applicaDannoSubito({
    bool critico = false,
    bool doubleCritical = false,
    bool suppressRegenerativeHit = false,
    int? sandLavaPercentile,
    int criticalBonusMultiplier = 1,
    double defenseMultiplier = 1,
    int additionalDefense = 0,
    int resistanceBypassDamage = 0,
    int? criticalDamageBonusOverride,
    int extraFragilityPercent = 0,
    double incomingDamageMultiplier = 1,
    int incomingPacketPercent = 100,
    int mantleProtectionPercent = 0,
    int magicShieldAbsorptionPercent = 0,
    bool bypassDefense = false,
    bool bypassPhysicalArmor = false,
    bool bypassShields = false,
    bool suppressDifficultyShieldBypass = false,
    int shieldDamageBonusPercent = 0,
    bool resolvedResistance = false,
    String? resistancePresetOverride,
    int incomingDamagePercentAdjustment = 0,
    int minimumDamageBeforeProtections = 0,
    bool? meleeAttack,
    int? dannoEsplicito,
    bool confirmedAttack = false,
    String? enemyDifficulty,
    int? enemyLevel,
    int? enemyGrade,
    String attackKind = '',
    String? hitBodyPart,
    String? damagePacketId,
    String? damageEncounterId,
    bool magicalAttack = false,
    bool canHitIntangible = false,
    bool allowPawnProtection = true,
    bool nonLethal = false,
    OculumHitIntent? hitIntent,
    bool friendlyFire = false,
    bool friendlyFireResisted = false,
    int nonLethalRobberyPercent = 75,
    String nonLethalBanditSourceId = '',
    bool criticalShieldAlreadyBroken = false,
    ValueChanged<_CombatLogImpact>? onImpact,
    bool Function()? damageIsCurrent,
    Map<String, dynamic>? combatFightContext,
  }) async {
    if (damageIsCurrent?.call() == false) return;
    final trainingDamage = isNonLethalTrainingForSheet(
      encounterId: damageEncounterId,
    );
    final intent = hitIntent ?? _damageRule(
      combatFightContext,
      fallback: nonLethalBanditSourceId,
      friendly: friendlyFire,
      training: trainingDamage,
      declared: nonLethal ||
          (dannoEsplicito == null && !confirmedAttack &&
            combatFightContext == null && _savedDamageIntent(manual: true)),
    );
    if (parasiteHiddenInHost) {
      aggiungiLog(
        '[PARASSITA] Dentro l’ospite non può essere colpito separatamente.',
      );
      return;
    }
    if (pawnPendingDamage.isNotEmpty) {
      risultato =
          'Danno precedente in attesa del Master: Pawn sta risolvendo la protezione.';
      notifyDiceResultChanged();
      return;
    }
    var dannoInserito = dannoEsplicito ?? leggiValoreDannoCura();

    if (dannoInserito == null || dannoInserito <= 0) return;
    // The core phase prevents contact before any shield or on-hit mechanic,
    // even for attacks that normally pierce intangible targets.
    if (_ventusBodyProtectedNow) {
      aggiungiLog('[VENTUS] Il colpo attraversa il corpo intangibile.');
      reportIncomingCombatImpact(const _CombatLogImpact(), onImpact);
      return;
    }
    final originalDamage = dannoInserito;
    if (!referenceAnatomicalTargetAvailable(hitBodyPart)) {
      aggiungiLog('[ANATOMIA] La parte mirata è nascosta o non più presente.');
      return;
    }
    final incomingElement = selectedIncomingDamageElement();
    if (maskedShadowAvoidsPhysicalDamage(incomingElement)) {
      aggiungiLog('[L’OMBRA] Il colpo fisico attraversa la sagoma.');
      reportIncomingCombatImpact(const _CombatLogImpact(), onImpact);
      return;
    }
    if (sandLavaPacketAlreadyResolved(damagePacketId)) return;
    final feedbackOrigin = sheetFeedbackTarget;
    if (isConstructCharacter &&
        (hitBodyPart != null || attackKind.isNotEmpty)) {
      constructCore['lastAttackCore'] = hitBodyPart == 'core';
    }
    if (isMeccanio) {
      final percent = meccanioElementPercent(activeCriticalLevel());
      if (incomingElement == 'fulmine') {
        if (suppressRegenerativeHit) return;
        final hpBefore = hpCorrenti();
        regenerateMeccanio(
          (dannoInserito * percent / 100).ceil(),
          form: min(3, 1 + activeCriticalLevel() ~/ 3),
          logRepair: false,
        );
        reportIncomingCombatImpact(
          _CombatLogImpact(hpGained: max(0, hpCorrenti() - hpBefore)),
          onImpact,
        );
        return;
      }
      if (incomingElement == 'taglio') {
        dannoInserito = (dannoInserito * (100 - percent) / 100).floor();
        if (dannoInserito <= 0) {
          aggiungiLog('[MECCANIO] Immunità al Taglio.');
          return;
        }
      }
    }
    ensureHiddenEyeDefaults();
    final sheet =
        schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length
        ? schedePersonaggio[schedaCorrente]
        : <String, dynamic>{};
    if (hpCorrenti() > 0) sheet.remove('friendlyFireDowned');
    final sheetKind = tipoSchedaPersonaggio(
      schedaCorrente,
    ).trim().toLowerCase();
    final monsterSourceId = '${sheet['monsterBookSourceId'] ?? ''}'.trim();
    final sourceMonster = monsterSourceId.isEmpty
        ? null
        : monsterBookEntryById(monsterSourceId);
    final isMiniBoss =
        (sourceMonster?.isMiniBoss ?? false) ||
        (sheetKind.contains('mini') && sheetKind.contains('boss'));
    final isBoss =
        (sourceMonster?.isBoss ?? false) ||
        (sheetKind.contains('boss') && !isMiniBoss);
    dannoInserito = applyStat35ResImmunity(
      dannoInserito,
      attackerGrade: enemyGrade,
    );
    if (dannoInserito > 0) {
      final percent =
          cynervailIncomingDamagePercent(
            element: incomingElement,
            magicalAttack: magicalAttack,
            attackKind: attackKind,
            hitBodyPart: hitBodyPart,
            canHitIntangible: canHitIntangible,
          ) ??
          consumeMateria35ImmaterialeHit(
            element: incomingElement,
            magicalAttack: magicalAttack,
            attackKind: attackKind,
          );
      dannoInserito = dannoInserito * percent ~/ 100;
    }
    if (dannoInserito <= 0) {
      reportIncomingCombatImpact(const _CombatLogImpact(), onImpact);
      return;
    }
    var remainingMinimum =
        minimumDamageBeforeProtections * dannoInserito ~/ originalDamage;
    final previousElementalAdaptation = sheet['combatElementalAdaptation'];
    final elementalAdaptation =
        (isMiniBoss || isBoss) &&
            !(sourceMonster?.id == 'feralis' &&
                incomingElement == sourceMonster?.elementId)
        ? oculumPrepareMonsterElementalAdaptation(
            isMiniBoss: isMiniBoss,
            isBoss: isBoss,
            incomingElement: incomingElement,
            previousState: previousElementalAdaptation is Map
                ? Map<String, dynamic>.from(previousElementalAdaptation)
                : const <String, dynamic>{},
          )
        : null;
    final adaptationReduction = max(
      0,
      readIntValue(sheet['combatAdaptationReductionPending']),
    );
    if (adaptationReduction > 0) {
      final reduced = min(dannoInserito, adaptationReduction);
      dannoInserito -= reduced;
      remainingMinimum = max(0, remainingMinimum - reduced);
      sheet['combatAdaptationReductionPending'] = 0;
      programmaSalvataggio();
      if (dannoInserito <= 0) {
        reportIncomingCombatImpact(
          const _CombatLogImpact(),
          onImpact,
          empty: t('Colpo assorbito', 'Hit absorbed'),
        );
        notifyDiceResultChanged();
        return;
      }
    }

    int subtraitTotal(String id) {
      for (final stat in hiddenEyeStats) {
        if (stat.id == id && stat.unlocked) return max(0, hiddenEyeTotal(stat));
      }
      return 0;
    }

    final fortunaTotale = subtraitTotal('fortuna');
    final riflessiTotali = subtraitTotal('riflessi');
    final resistenzaTotale = subtraitTotal('resistenza');
    final fortunaSchivataChance =
        oculumLuckDodgeChancePercent(
          reflexes: riflessiTotali,
          luck: fortunaTotale,
        ) *
        (posteaPerfectShield != null ? 2 : 1);
    final fortunaSchivataRoll = Random.secure().nextInt(10000);
    if (!resolvedResistance &&
        fortunaTotale > 0 &&
        oculumPercentRollSucceeds(
          chancePercent: fortunaSchivataChance,
          rollBasisPoints: fortunaSchivataRoll,
        )) {
      final fortunaOttenuta = oculumFortuneDodgeResourceReward(
        Random.secure().nextInt(3),
      );
      final withShield = protezioniEquipaggiate().any(
        (item) =>
            oculumWearProtectionKind(item) == OculumWearProtectionKind.shield ||
            item.craftData['wearProtectionKind'] == 'shield',
      );
      final dodgeText = withShield
          ? t(
              "Ti pari con lo scudo all'ultimo istante",
              'You raise your shield at the last moment',
            )
          : t('Colpo schivato', 'Hit dodged');
      setState(() {
        fortuna += fortunaOttenuta;
        dannoSubitoController.clear();
        if (remainingMinimum > 0) {
          aggiungiLog('$dodgeText · resta il danno minimo dell’Eco.');
        } else {
          reportIncomingCombatImpact(
            const _CombatLogImpact(),
            onImpact,
            empty: dodgeText,
          );
          if (withShield && onImpact != null) aggiungiLog(dodgeText);
        }
      });
      programmaSalvataggio();
      oculumCombatTheme.react(
        'dodge',
        elementId: oculumCombatElementId(selectedIncomingDamageElement()),
      );
      if (remainingMinimum <= 0) return;
      dannoInserito = remainingMinimum;
    }

    final skullFormHit =
        schedaCorrente >= 0 &&
        schedaCorrente < schedePersonaggio.length &&
        schedePersonaggio[schedaCorrente]['skullFormOriginal'] is Map;
    ({String source, String encounter, String scope, int level})? shieldImpact;
    void commitOculumShieldBreak() {
      planarState['oculumShieldBreakDefensePending'] = true;
      shieldImpact = (
        source: sheetTagAt(schedaCorrente),
        encounter: onlineCombatEncounterId,
        scope: permissionScope,
        level: max(0, leggiNumero(livelloController)),
      );
    }

    try {
      final currentOculumForParry = max(0, currentOculum());
      final currentOculumParryRoll = Random.secure().nextInt(1000);
      final parryChanceTriggered =
          !resolvedResistance &&
          oculumParryChanceRollSucceeds(
            currentOculum: currentOculumForParry,
            roll: currentOculumParryRoll,
            difficulty: normalizedCampaignDifficulty(),
          );
      final manifestationStat = hiddenEyeStats.firstWhere(
        (stat) => stat.id == 'manifestazione_potere',
      );
      final bodyControlStat = hiddenEyeStats.firstWhere(
        (stat) => stat.id == 'controllo_corporeo',
      );
      final manifestationBonus =
          hiddenEyeTotal(manifestationStat) +
          hiddenEyeStatRollQuickBonus(manifestationStat);
      final bodyControlBonus =
          hiddenEyeTotal(bodyControlStat) +
          hiddenEyeStatRollQuickBonus(bodyControlStat);
      // A tie favors Manifestazione del Potere, the Oculum-aligned subtrait.
      final useManifestation = manifestationBonus >= bodyControlBonus;
      final parrySubtrait = useManifestation
          ? manifestationStat
          : bodyControlStat;
      final parrySubtraitBonus =
          hiddenEyeTotal(parrySubtrait) +
          hiddenEyeStatRollQuickBonus(parrySubtrait) +
          tiroGlobaleBonus();
      final parryDifficulty = oculumParryDifficulty(
        level: leggiNumero(livelloController),
        grade: leggiNumero(gradoController),
      );
      final parryManifestationRoll = parryChanceTriggered ? tiraD20() : 0;
      final parryManifestationTotal = parryChanceTriggered
          ? rollTotalWithCritical(parryManifestationRoll, 20, [
              parrySubtraitBonus - takeOculumShieldBreakDefensePenalty(),
            ])
          : 0;
      final parryCheckSucceeded =
          parryChanceTriggered &&
          oculumParryManifestationCheckSucceeds(
            total: parryManifestationTotal,
            difficulty: parryDifficulty,
          );
      final parryCriticalAwardsDodge = oculumParryCriticalAwardsDodge(
        parrySucceeded: parryCheckSucceeded,
        naturalRoll: parryManifestationRoll,
      );
      if (parryCriticalAwardsDodge) {
        setState(() => schivateOculumBonus++);
        programmaSalvataggio();
      }
      final activeDifficulty = normalizedCampaignDifficulty();
      final misfortune = oculumMisfortuneProfile(activeDifficulty);
      final misfortuneCriticalRoll = Random.secure().nextInt(10000);
      final misfortuneCriticalTriggered =
          !resolvedResistance &&
          !critico &&
          oculumPercentRollSucceeds(
            chancePercent: misfortune.criticalChance,
            rollBasisPoints: misfortuneCriticalRoll,
          );
      if (misfortuneCriticalTriggered) critico = true;
      final criticalDebuffsBlocked =
          scudoCritico() > 0 || criticalShieldAlreadyBroken;
      final criticalTriggers = critico && !criticalDebuffsBlocked;
      if (critico && criticalDebuffsBlocked) {
        aggiungiLog(
          '[SCUDO CRITICO] Blocca i debuff del critico, anche se questo colpo ne spezza l’ultima carica.',
        );
      }
      if (criticalTriggers) {
        final ashRoll = Random.secure().nextInt(100);
        final ashMessage = ashRoll < 30 ? modificaCenereControllata(1) : null;
        if (ashMessage != null) aggiungiLog(ashMessage);
      }
      final misfortuneShieldRoll = Random.secure().nextInt(10000);
      final misfortuneShieldTriggered = oculumPercentRollSucceeds(
        chancePercent: misfortune.shieldChance,
        rollBasisPoints: misfortuneShieldRoll,
      );

      final activePercentDamageType = selectedIncomingDamageElement()
          .trim()
          .toLowerCase();
      final percentualeLiberaPrima = resistancePresetOverride != null
          ? null
          : oculumIncomingDamagePercentMultiplier(
              configuredIncomingDamagePercentForType(activePercentDamageType),
            );
      final stadioLiberoDopo =
          criticalTriggers && percentualeLiberaPrima != null
          ? prossimoStadioCriticoPercentualeLibera(percentualeLiberaPrima)
          : null;
      final modificatorePrima =
          resistancePresetOverride ?? configuredIncomingDamagePreset();
      final modificatoreDopo =
          stadioLiberoDopo?.name ??
          (criticalTriggers
              ? prossimoStadioCriticoDanno(modificatorePrima)
              : modificatorePrima);
      final riduzioneSchivata = schivataOculumRiduzionePronta;
      final criticalDifficulty =
          enemyDifficulty ?? normalizedCampaignDifficulty();
      final criticalEnemyLevel = max(0, enemyLevel ?? 1);
      final bonusCritico =
          criticalDamageBonusOverride ??
          oculumCriticalDamageBonusForDifficulty(
                criticalDifficulty,
                criticalEnemyLevel,
              ) *
              criticalBonusMultiplier.clamp(1, 2);
      final incomingReductionPercent =
          100 -
          activeStructuredEffectBonus(
            'incoming_reduction_percent',
          ).clamp(0, 100).toInt();
      final dannoPrimaParataLordo = oculumCounterAttackDamage(
        oculumCounterAttackDamage(
          dannoInserito + (critico ? bonusCritico : 0),
          incomingPacketPercent,
        ),
        incomingReductionPercent,
      );
      // Schianto covers the base and its bonus, not just the +20 effect.
      // Keep the existing defense, parry and shield path intact.
      final wholeStrike =
          combatFightContext?['thresholdAttack'] == 'strike' &&
          combatFightContext?['element'] == 'fisico' &&
          (combatFightContext?['effects'] as List? ?? const [])
              .whereType<Map>()
              .any(
                (e) =>
                    e['id'] == 'threshold:strike' &&
                    e['type'] == 'danno' &&
                    e['bypassResistance'] == true,
              );
      final runicBeforeDefense = wholeStrike
          ? dannoPrimaParataLordo
          : min(max(0, resistanceBypassDamage), dannoPrimaParataLordo);
      final dannoPrimaParata =
          oculumReduceIncomingDamage(
            dannoPrimaParataLordo - runicBeforeDefense,
            incomingDamageMultiplier,
          ) +
          runicBeforeDefense;
      final riduzioneParataOculum = parryCheckSucceeded
          ? oculumParryDamageReduction(
              currentOculum: currentOculumForParry,
              incomingDamage: dannoPrimaParata,
            )
          : 0;
      final dannoDopoParataOculum = max(
        0,
        dannoPrimaParata - riduzioneParataOculum,
      );
      final dannoPrimaSchivata = dannoDopoParataOculum;
      final dannoDopoSchivata = applicaRiduzioneSchivataOculum(
        dannoPrimaSchivata,
      );
      final dannoInArrivo = dannoDopoSchivata;
      final difficultyBypasses = rollDifficultyIncreaseDamageBypasses();
      final ignoraDifesa =
          bypassDefense || dannoOltreDifesa || difficultyBypasses.beyondDefense;
      final ignoraScudi =
          bypassShields ||
          (!resolvedResistance &&
              (dannoOltreScudi ||
                  !suppressDifficultyShieldBypass &&
                      difficultyBypasses.beyondShield));
      final bonusScudiManuale =
          bonusDannoScudiPercentuale() +
          shieldDamageBonusPercent.clamp(0, 1000);
      final bonusScudiCorrosione = conditionShieldDamageBonusPercent();
      final bonusScudoNormale =
          bonusScudiManuale +
          bonusScudiCorrosione +
          (misfortuneShieldTriggered ? misfortune.normalShieldBonus : 0);
      final bonusScudoOculum =
          bonusScudiManuale +
          bonusScudiCorrosione +
          (misfortuneShieldTriggered ? misfortune.oculumShieldBonus : 0);
      final physicalArmorDefense = bypassPhysicalArmor
          ? protezioniEquipaggiate()
                .where(isDreadBowPhysicalArmor)
                .fold<int>(
                  0,
                  (sum, item) => sum + max(0, itemDefenseBonus(item)),
                )
          : 0;
      var dannoDopoDifesa = dannoInArrivo <= 0
          ? 0
          : ignoraDifesa
          ? dannoInArrivo
          : max(
              1,
              dannoInArrivo -
                  (max(
                            0,
                            difesa() +
                                max(0, additionalDefense) -
                                physicalArmorDefense,
                          ) *
                          defenseMultiplier.clamp(1, 1.5))
                      .ceil(),
            );
      if (remainingMinimum > 0) {
        final reducedMinimum = oculumCounterAttackDamage(
          oculumCounterAttackDamage(remainingMinimum, incomingPacketPercent),
          incomingReductionPercent,
        );
        dannoDopoDifesa = max(
          dannoDopoDifesa,
          oculumReduceIncomingDamage(reducedMinimum, incomingDamageMultiplier),
        );
      }
      // Split once after Defense, then apply resistances only to ordinary damage.
      final protectedRunicDamage = resolvedResistance
          ? 0
          : wholeStrike
          ? dannoDopoDifesa
          : min(max(0, resistanceBypassDamage), dannoDopoDifesa);
      dannoDopoDifesa -= protectedRunicDamage;
      final adaptiveResistance = elementalAdaptation?.resistanceBeforeHit ?? 0;
      if (dannoDopoDifesa > 0 && adaptiveResistance > 0) {
        dannoDopoDifesa = oculumReduceIncomingDamage(
          dannoDopoDifesa,
          (100 - adaptiveResistance) / 100,
        );
      }
      dannoDopoDifesa = referenceAbsorbDamage(
        dannoDopoDifesa,
        mantleProtectionPercent,
        magicShieldAbsorptionPercent,
      );
      if (dannoDopoDifesa > 0 && fortunaTotale > 0) {
        final chance = oculumLuckMitigationChancePercent(
          resistance: resistenzaTotale,
          luck: fortunaTotale,
        );
        final chanceRoll = Random.secure().nextInt(10000);
        if (oculumPercentRollSucceeds(
          chancePercent: chance,
          rollBasisPoints: chanceRoll,
        )) {
          final sides = oculumLuckDieSides(fortunaTotale);
          final reduction = Random.secure().nextInt(sides) + 1;
          dannoDopoDifesa = oculumDamageAfterPassiveReduction(
            damage: dannoDopoDifesa,
            reduction: reduction,
          );
        }
      }
      if (dannoDopoDifesa > 0 && resistenzaTotale > 0) {
        final chance = oculumResistancePassiveChancePercent(resistenzaTotale);
        final chanceRoll = Random.secure().nextInt(10000);
        if (oculumPercentRollSucceeds(
          chancePercent: chance,
          rollBasisPoints: chanceRoll,
        )) {
          dannoDopoDifesa = oculumDamageAfterPassiveReduction(
            damage: dannoDopoDifesa,
            reduction: resistenzaTotale,
          );
        }
      }
      final modificatore = critico
          ? modificatoreDannoDaNome(modificatoreDopo)
          : resistancePresetOverride != null
          ? modificatoreDannoDaNome(resistancePresetOverride)
          : modificatoreDannoAttuale();
      final basePercent =
          stadioLiberoDopo?.multiplier ?? percentualeLiberaPrima;
      final modificatorePercentualeLibero = extraFragilityPercent > 0
          ? (basePercent ?? modificatore.multiplier) +
                extraFragilityPercent / 100
          : basePercent;
      if (extraFragilityPercent > 0 && modificatorePercentualeLibero != null) {
        final percentText = testoPercentualeDannoLibera(
          modificatorePercentualeLibero,
        );
        dannoSubitoPercentPerTipo[activePercentDamageType] = percentText;
        dannoSubitoPercentController.text = percentText;
      }
      final baseDamageMultiplier =
          modificatorePercentualeLibero ?? modificatore.multiplier;
      final adjustedDamageMultiplier = oculumAddIncomingDamagePercent(
        baseDamageMultiplier,
        incomingDamagePercentAdjustment,
      );
      final usesAdjustedDamageMultiplier =
          modificatorePercentualeLibero != null ||
          incomingDamagePercentAdjustment != 0;
      final magicShare = _thresholdRayMagicShare(
        combatFightContext,
        dannoDopoDifesa,
      );
      dannoDopoDifesa -= magicShare;
      final dannoModificatoBase = !usesAdjustedDamageMultiplier
          ? applicaModificatoreDannoCon(dannoDopoDifesa, modificatore)
          : applicaModificatoreDannoPercentuale(
              dannoDopoDifesa,
              adjustedDamageMultiplier,
            );
      final elementoAttivo = selectedIncomingDamageElement();
      final incomingElementRules = activeIncomingDamageRules(elementoAttivo);
      final dannoDopoRegoleElementali = dannoModificatoBase > 0
          ? applicaParserDanniSubiti(dannoModificatoBase, elementoAttivo)
          : dannoModificatoBase;
      final abilityResistance = abilityElementResistancePercent(elementoAttivo);
      final afterAbilityResistance = oculumAbilityResistanceDamage(
        unmodifiedDamage: dannoDopoDifesa,
        modifiedDamage: dannoDopoRegoleElementali,
        bonusPercent: abilityResistance,
      );
      final rayMagic = magicShare == 0
          ? 0
          : _thresholdRayMagicDamage(
              magicShare,
              critical: criticalTriggers,
              incomingPercent: incomingDamagePercentAdjustment,
              extraFragility: extraFragilityPercent,
              precisionStages: readIntValue(
                combatFightContext?['precisionFragilityStages'],
              ).clamp(0, 3),
            );
      var dannoModificato = resolvedResistance
          ? 1
          : applyConditionIncomingDamage(afterAbilityResistance + rayMagic);

      if (dannoModificato < 0) {
        // A returned counter hit is omitted rather than healing its recipient.
        // Check again here in case protections changed during an awaited reply.
        if (suppressRegenerativeHit) return;
        final curaDaRigenerazione = dannoModificato.abs();
        final hpPrimaCura = hpCorrenti();
        final hpTempPrimaCura = hpTemp();
        final healed = healOculumHp(
          current: hpPrimaCura,
          maximum: maxHp(),
          temporary: hpTempPrimaCura,
          amount: applyConditionHealingAmount(curaDaRigenerazione),
          temporaryLimit: thresholdTemporaryHpLimit(),
        );
        final hpRecuperati = healed.current - hpPrimaCura;
        final hpTempOttenuti = healed.temporary - hpTempPrimaCura;

        setState(() {
          if (critico) {
            incomingDamagePresets[activePercentDamageType] = modificatoreDopo;
            if (stadioLiberoDopo != null) {
              dannoSubitoPercentController.text = testoPercentualeDannoLibera(
                modificatorePercentualeLibero ?? stadioLiberoDopo.multiplier,
              );
            }
          }
          schivataOculumRiduzionePronta = 0;
          schivataOculumEtichettaPronta = '';

          writeHealedLife(healed.current);
          impostaHpTempTotali(healed.temporary);

          dannoSubitoController.clear();
          reportIncomingCombatImpact(
            _CombatLogImpact(hpGained: hpRecuperati),
            onImpact,
          );
        });

        showSheetFeedback(
          OculumFeedbackKind.heal,
          origin: feedbackOrigin,
          amount: hpRecuperati + hpTempOttenuti,
        );
        programmaSalvataggio();
        sendRealtimeHpChanged();
        oculumCombatTheme.react('heal');
        controllaStatoForzaDopoHp();
        if (protectedRunicDamage == 0) return;
        dannoModificato = 0;
      }

      if (dannoModificato == 0 && protectedRunicDamage == 0) {
        setState(() {
          if (critico) {
            incomingDamagePresets[activePercentDamageType] = modificatoreDopo;
            if (stadioLiberoDopo != null) {
              dannoSubitoPercentController.text = testoPercentualeDannoLibera(
                modificatorePercentualeLibero ?? stadioLiberoDopo.multiplier,
              );
            }
          }
          schivataOculumRiduzionePronta = 0;
          schivataOculumEtichettaPronta = '';

          dannoSubitoController.clear();
          reportIncomingCombatImpact(const _CombatLogImpact(), onImpact);
        });

        programmaSalvataggio();
        oculumCombatTheme.react(
          incomingElementRules.isNotEmpty &&
                  dannoDopoRegoleElementali < dannoModificatoBase
              ? 'resisted'
              : incomingElementRules.isNotEmpty &&
                    dannoDopoRegoleElementali > dannoModificatoBase
              ? 'vulnerable'
              : 'blocked',
          elementId: oculumCombatElementId(elementoAttivo),
        );
        return;
      }

      int dannoFinale = dannoModificato;
      final scudoCriticoPrima = scudoCritico();
      final scudoCriticoAttivo = scudoCriticoPrima > 0;
      final scudoCriticoSpezzato =
          critico && scudoCriticoAttivo && !criticalShieldAlreadyBroken;

      final resistenzaStatoForzaAttiva =
          statoForzaAttivo == 'azzeramento_vulnerabilita';
      if (resistenzaStatoForzaAttiva) {
        dannoFinale = max(1, (dannoFinale * 0.75).ceil());
      }

      final resistenzaAdattamentoAttiva =
          currentSheetHasAdaptationTemporaryResistance();
      if (resistenzaAdattamentoAttiva) {
        dannoFinale = max(
          1,
          (dannoFinale * damageRuleMultiplierForCommand('Resistenza')).ceil(),
        );
      }

      dannoFinale = planarModifyIncomingDamage(
        dannoFinale,
        element: incomingElement,
        attackKind: attackKind,
        magical: magicalAttack,
        bypassShields: ignoraScudi,
      );
      dannoFinale += protectedRunicDamage;
      // A no-roll tail parry reduces the actual post-Defense packet once,
      // before any shield layer. It never changes the defensive die or A/R/RV.
      dannoFinale = applySandTailParry(dannoFinale, packetId: damagePacketId);

      if (scudoCriticoAttivo) {
        dannoFinale = max(1, (dannoFinale / 2).ceil());
      }
      if (friendlyFireResisted) dannoFinale = dannoFinale * 3 ~/ 4;
      if (meleeAttack != null) {
        final reduction = activeStructuredEffectBonus(
          meleeAttack
              ? oculumPredoneCloseReduction
              : oculumPredoneRangedReduction,
        );
        final reduced = oculumPredoneOrbitReducedDamage(dannoFinale, reduction);
        if (reduced < dannoFinale) {
          aggiungiLog(
            '[ORBITA DEL BOOMERANG] −${dannoFinale - reduced} Danni.',
          );
          dannoFinale = reduced;
        }
      }

      int rimanente = dannoFinale;
      rimanente = absorbProvokerShield(rimanente, bypassShields: ignoraScudi);
      int oculumShield = scudoOculum();
      int shield = scudo();
      int temp = hpTemp();
      int hp = hpCorrenti();
      var hpPrima = hp;
      beginFleshGolemFight();
      final oculumShieldBeforeDamage = oculumShield;
      final shieldBeforeDamage = shield;
      final transformShieldBeforeDamage =
          posteaTransformShieldRemaining + volenterosiShieldRemaining;
      final stoneguardShieldBeforeDamage = stoneguardShieldRemaining;
      final safeHpPronto = hasSafeHpParserCommand();
      final saveShieldValue = saveShieldParserValue();
      final scudoSalvataggioPronto =
          !ignoraScudi && scudoSalvataggioAttivo && (oculumShield + shield) > 0;
      var scudoSalvataggioAttivato = false;
      final integrityEffectShields = inventario
          .where(
            (item) =>
                item.protegge &&
                item.equipaggiata &&
                canEquipInventoryItem(item) &&
                (item.craftData['clothing'] == true ||
                    protectionShieldContributionTracked(item) ||
                    item.craftData['titleItem'] == true ||
                    item.craftData['senkaMask'] == true ||
                    item.effettoIntegritaScudo.trim().isNotEmpty ||
                    item.effettoRotturaScudo.isNotEmpty) &&
                itemIntegrityShieldCurrent(item) > 0,
          )
          .toList(growable: false);
      final integrityEffectOculumShields = oculumShieldEquipment()
          .where(
            (item) =>
                inventoryOculumShieldTracked(item) &&
                itemIntegrityOculumShieldCurrent(item) > 0,
          )
          .toList(growable: false);
      final integrityShieldTotal = integrityEffectShields.fold<int>(
        0,
        (total, item) => total + itemIntegrityShieldCurrent(item),
      );
      final integrityOculumShieldTotal = integrityEffectOculumShields.fold<int>(
        0,
        (total, item) => total + itemIntegrityOculumShieldCurrent(item),
      );
      final hardIntegrityPriority = switch (normalizedCampaignDifficulty()) {
        'difficile' || 'oculum' => true,
        _ => false,
      };
      final integrityBroken = <InventoryItem>{};
      InventoryItem? blockingEquipmentShield;
      final attributableShield =
          integrityShieldTotal <= max(0, leggiNumero(scudoController));
      var combatArmorBreakLog = '';

      void noteBrokenIntegrity(InventoryItem item) {
        if (itemIntegrityShieldCurrent(item) <= 0 &&
            itemIntegrityOculumShieldCurrent(item) <= 0) {
          integrityBroken.add(item);
        }
      }

      int consumeIntegrityOculumPoints(int amount) {
        var remainingAmount = amount;
        for (final item in integrityEffectOculumShields) {
          if (remainingAmount <= 0) break;
          final before = itemIntegrityOculumShieldCurrent(item);
          final spent = min(before, remainingAmount);
          if (spent <= 0) continue;
          item.scudoIntegritaOculumCorrente = before - spent;
          remainingAmount -= spent;
          noteBrokenIntegrity(item);
        }
        return remainingAmount;
      }

      int consumeIntegrityShieldPoints(int amount) {
        var remainingAmount = amount;
        for (final item in integrityEffectShields) {
          if (remainingAmount <= 0) break;
          final before = itemIntegrityShieldCurrent(item);
          final spent = min(before, remainingAmount);
          if (spent <= 0) continue;
          final contributionKnown = protectionShieldContributionTracked(item);
          item.scudoIntegritaCorrente = before - spent;
          remainingAmount -= spent;
          if (remainingAmount == 0 &&
              attributableShield &&
              contributionKnown &&
              oculumWearProtectionKind(item) ==
                  OculumWearProtectionKind.shield) {
            blockingEquipmentShield = item;
          }
          noteBrokenIntegrity(item);
        }
        return remainingAmount;
      }

      if (!ignoraScudi) {
        final oculumShieldBefore = oculumShield;
        final oculumResult = assorbiDannoDaScudoConBonus(
          layer: oculumShield,
          remaining: rimanente,
          bonusPercent: bonusScudoOculum,
        );
        oculumShield = oculumResult.layer;
        rimanente = oculumResult.remaining;
        var oculumPointsSpent = oculumShieldBefore - oculumShield;
        final ordinaryOculumShield = max(
          0,
          oculumShieldBefore - integrityOculumShieldTotal,
        );
        if (hardIntegrityPriority) {
          consumeIntegrityOculumPoints(oculumPointsSpent);
        } else {
          oculumPointsSpent = max(0, oculumPointsSpent - ordinaryOculumShield);
          consumeIntegrityOculumPoints(oculumPointsSpent);
        }

        final shieldBefore = shield;
        final shieldResult = assorbiDannoDaScudoConBonus(
          layer: shield,
          remaining: rimanente,
          bonusPercent: bonusScudoNormale,
        );
        shield = shieldResult.layer;
        rimanente = shieldResult.remaining;
        var shieldPointsSpent = shieldBefore - shield;
        final specialShield =
            transformShieldBeforeDamage + stoneguardShieldBeforeDamage;
        shieldPointsSpent = max(0, shieldPointsSpent - specialShield);
        final ordinaryShieldBefore = max(0, shieldBefore - specialShield);
        final reactive = posteaReactiveShieldPoints(ordinaryShieldBefore);
        final ordinaryShield = max(
          0,
          ordinaryShieldBefore - integrityShieldTotal - reactive,
        );
        if (hardIntegrityPriority) {
          spendPosteaReactiveShield(
            consumeIntegrityShieldPoints(shieldPointsSpent),
          );
        } else {
          shieldPointsSpent = max(0, shieldPointsSpent - ordinaryShield);
          consumeIntegrityShieldPoints(
            spendPosteaReactiveShield(shieldPointsSpent),
          );
        }
      }
      final oculumShieldAfterAbsorption = oculumShield;
      final oculumShieldBroken =
          oculumShieldBeforeDamage > 0 && oculumShieldAfterAbsorption == 0;
      final shieldAfterAbsorption = shield;
      final stoneguardDamageSpent = max(
        0,
        shieldBeforeDamage -
            shieldAfterAbsorption -
            transformShieldBeforeDamage,
      );
      final normalShieldBroken =
          shieldBeforeDamage > 0 && shieldAfterAbsorption == 0;
      final normalShieldBlocked = rimanente == 0;

      void showShieldImpacts() {
        showSheetFeedback(
          oculumShieldBroken
              ? OculumFeedbackKind.oculumShieldBroken
              : OculumFeedbackKind.oculumShield,
          origin: feedbackOrigin,
          amount: oculumShieldBeforeDamage - oculumShieldAfterAbsorption,
          tint: oculumStatFormulaColor,
        );
        showSheetFeedback(
          shieldAfterAbsorption == 0
              ? OculumFeedbackKind.shieldBroken
              : OculumFeedbackKind.shield,
          origin: feedbackOrigin,
          amount: shieldBeforeDamage - shieldAfterAbsorption,
        );
      }

      if (scudoSalvataggioPronto && oculumShield <= 0 && shield <= 0) {
        rimanente = 0;
        scudoSalvataggioAttivato = true;
      }

      final closingShield = blockingEquipmentShield;
      var armorBroken = false;
      if (rimanente > 0) interruptStat20OculumCharge();
      final protectionWorn = recordProtectionWear(
        rimanente > 0
            ? protezioniEquipaggiate().where(
                (item) =>
                    oculumWearProtectionKind(item) ==
                        OculumWearProtectionKind.armor &&
                    !(bypassPhysicalArmor && isDreadBowPhysicalArmor(item)),
              )
            : normalShieldBlocked && closingShield != null
            ? [closingShield]
            : const [],
        packetId: damagePacketId,
        onArmorBroken: () => armorBroken = true,
      );

      if (temp > 0 && rimanente > 0) {
        final assorbito = min(temp, rimanente);
        temp -= assorbito;
        if (senkaMaskItem != null || senkaIsClone) {
          senkaRuntime['fusionTemporaryHpRemaining'] = max(
            0,
            readIntValue(senkaRuntime['fusionTemporaryHpRemaining']) -
                assorbito,
          );
        }
        rimanente -= assorbito;
      }

      rimanente = absorbLarvalBroodDamage(rimanente);
      var shieldImpactsShown = false;
      if (allowPawnProtection &&
          rimanente > 0 &&
          pawnProtects(sheetTagAt(schedaCorrente))) {
        if (pawnRemoteAuthority) {
          // Commit the target's own shields before requesting only the HP
          // overflow. Retries reuse one persisted ID at the Master.
          setState(() {
            scudoOculumController.text = '$oculumShield';
            if (oculumShieldBroken) commitOculumShieldBreak();
            impostaScudoTotale(
              shield,
              stoneguardDamageSpent: stoneguardDamageSpent,
            );
            if (normalShieldBroken) setNormalShieldBreakPenalty(2);
            impostaHpTempTotali(temp);
          });
          showShieldImpacts();
          shieldImpactsShown = true;
          if (shieldImpact != null || protectionWorn) programmaSalvataggio();
          try {
            final confirmed = await requestPawnHpInterception(
              rimanente,
              intent: intent,
              packetId: damagePacketId,
              combatFightContext: combatFightContext,
            );
            if (confirmed == null) return;
            rimanente = confirmed;
          } catch (error) {
            if (mounted && damageIsCurrent?.call() != false) {
              risultato = 'Protezione Pawn in sospeso: $error';
              notifyDiceResultChanged();
            }
            return;
          }
          if (!mounted ||
              damageIsCurrent?.call() == false ||
              _ventusBodyProtectedNow) {
            return;
          }
          // Preserve changes received while waiting for the authoritative reply.
          hp = hpCorrenti();
          hpPrima = hp;
          oculumShield = scudoOculum();
          shield = scudo();
          temp = hpTemp();
        } else {
          rimanente = redirectPawnHpDamage(
            sheetTagAt(schedaCorrente),
            rimanente,
          );
        }
      }
      if (rimanente > 0 &&
          isLunarGuardianCoreCreature &&
          hitBodyPart == 'core') {
        final coreDamage = intent.protectedHit
            ? min(
                rimanente,
                max(0, readIntValue(lunarGuardianCoreState['coreHp']) - 1),
              )
            : rimanente;
        rimanente = applyLunarGuardianCoreDamage(
          coreDamage,
          requestId: damagePacketId,
        );
      } else if (rimanente > 0 &&
          isConstructCharacter &&
          hitBodyPart == 'core') {
        final coreDamage = intent.protectedHit
            ? min(rimanente, max(0, constructCoreHp - 1))
            : rimanente;
        rimanente = coreDamage == 0 ? 0 : applyConstructCoreDamage(coreDamage);
      }
      if (rimanente > 0) {
        hp = max(0, hp - rimanente);
      }
      if (!intent.protectedHit && rimanente > 0 && hp == 0 && friendlyFireDowned) {
        sheet.remove('friendlyFireDowned');
        sheet.remove('trainingDowned');
      }
      final lunarGuardianCoreDestroyed =
          !intent.protectedHit &&
          isLunarGuardianCoreCreature &&
          hitBodyPart == 'core' &&
          lunarGuardianCoreExposed &&
          readIntValue(lunarGuardianCoreState['coreHp']) <= 0;
      if (lunarGuardianCoreDestroyed) hp = 0;

      // Keep the kill in the normal HP/receipt pipeline: owner ACKs and fight
      // rewards then retain the real attacker and cannot pay a second kill.
      final sandLavaHit = resolveSandLavaHit(
        hpBefore: hpPrima,
        hpAfter: hp,
        element: incomingElement,
        doubleCritical: doubleCritical && !intent.protectedHit,
        criticalProtected: criticalDebuffsBlocked,
        packetId: damagePacketId,
        percentile: sandLavaPercentile,
      );
      hp = sandLavaHit.hp;

      final brokenCoreActive = arti.any(
        (art) => art.sbloccata && art.integritaCorrente == 0,
      );
      final brokenCoreProfile = oculumBrokenCoreDamageProfile(activeDifficulty);
      int? brokenCoreRoll;
      var brokenCoreExtraDamage = 0;
      if (oculumBrokenCoreCanRoll(
        brokenCore: brokenCoreActive,
        hpBeforeDamage: hpPrima,
        hpAfterDamage: hp,
      )) {
        brokenCoreRoll = Random.secure().nextInt(10000);
        if (oculumPercentRollSucceeds(
          chancePercent: brokenCoreProfile.chancePercent,
          rollBasisPoints: brokenCoreRoll,
        )) {
          brokenCoreExtraDamage = oculumBrokenCoreCurrentHpDamage(
            currentHp: hp,
            difficulty: activeDifficulty,
          );
          hp = max(0, hp - brokenCoreExtraDamage);
        }
      }

      if ((sourceMonster?.stats['combatPhases'] ?? 0) > 1 && hpPrima > 0) {
        final oldPhase = max(
          1,
          readIntValue(sheet['aberrationPhase'], fallback: 1),
        );
        if (hp <= 0 &&
            sourceMonster?.stats['combatPhases'] == 3 &&
            !readBoolValue(sheet['aberrationFinalPhaseTriggered'])) {
          sheet['aberrationFinalPhaseTriggered'] = true;
          sheet['aberrationPhase'] = 3;
          hp = max(1, (maxHp() * .75).ceil());
          activeStructuredEffects.add({
            'effectId': 'aberration_final_phase',
            'source': 'Ultima fase · Aberrazione',
            'type': 'danno',
            'value': 2 * activeCriticalLevel(),
            'mode': 'finche_attivo',
            'remaining': -1,
            'unit': 'turni',
            'target': '',
          });
          invalidateDerivedDataCaches();
          aggiungiLog(
            '[ABERRAZIONE · III] Recupera $hp Vita (75% del massimo); +${2 * activeCriticalLevel()} Danni fino alla fine della fase.',
          );
        } else if (hp > 0 && hp <= maxHp() / 2 && oldPhase < 2) {
          sheet['aberrationPhase'] = 2;
          aggiungiLog(
            '[ABERRAZIONE · II] Entrata nella seconda fase al 50% della Vita.',
          );
        }
      }
      // Safe-HP prevents the fall itself. A prevented hit cannot trigger
      // an accidental death. Damage to a shield alone never rolls the d100.
      if (intent.accidentPossible && safeHpPronto && hpPrima > 0 && hp <= 0) {
        hp = 1;
        consumeOneShotParserCommand('safehp');
      }
      final fate = intent.resolve(
        before: hpPrima,
        after: hp,
        alreadyCaptured: hp <= 0 && intent.accidentPossible && _alreadyCapturedByBandits,
        rollD100: () => _granAccidentRoll(combatFightContext, damagePacketId, intent.chance),
      );
      if (fate == OculumHitFate.captured) {
        hp = 1;
        if (intent.accidentPossible && intent.chance == 0) {
          aggiungiLog(t('[Gran Scostumato] Rischio 0% per il livello. KO a 1 Vita senza tiro.',
              '[Gran Scostumato] Level reduces risk to 0%. Knocked out at 1 HP without a roll.'));
        }
        scostuNonLethalDefeat(
          robberyPercent: _scostuTheftPercent(intent.monsterId, nonLethalRobberyPercent),
          banditSourceId: intent.monsterId,
        );
      }
      recordStructuralHpDamage(damagePacketId, hpPrima, hp);
      if (lunarGuardianCoreDestroyed && hpPrima > 0) {
        recordFaunaFallenTurn();
      } else if (hp <= 0 &&
          hpPrima > 0 &&
          !intent.protectedHit) {
        final revived = tryFuocherelliSecondLife(
          hp,
          incomingElement,
          existingShield: shield,
        );
        if (revived > 0) {
          hp = revived;
          shield = scudo();
        } else {
          recordFaunaFallenTurn();
        }
      }
      if (safeHpPronto &&
          !intent.protectedHit &&
          !lunarGuardianCoreDestroyed &&
          hp <= 0 &&
          hpPrima > 0) {
        hp = 1;
        consumeOneShotParserCommand('safehp');
      }

      if (saveShieldValue > 0 &&
          hp > 0 &&
          hp <= max(1, (maxHp() * 0.25).ceil())) {
        shield += saveShieldValue;
        consumeOneShotParserCommand('saveShield');
      }

      finishSandLavaHit(sandLavaHit.receiptId, hp);

      setState(() {
        if (elementalAdaptation != null) {
          sheet['combatElementalAdaptation'] = elementalAdaptation.state;
        }
        // Manual penetration is a per-hit choice too. Never leave it armed for
        // the next attack, including when this hit was absorbed by shields.
        dannoOltreDifesa = false;
        dannoOltreScudi = false;
        dannoBonusScudoPercentController.text = '0';
        if (critico) {
          incomingDamagePresets[activePercentDamageType] = modificatoreDopo;
          if (stadioLiberoDopo != null) {
            dannoSubitoPercentController.text = testoPercentualeDannoLibera(
              modificatorePercentualeLibero ?? stadioLiberoDopo.multiplier,
            );
          }
        }
        schivataOculumRiduzionePronta = 0;
        schivataOculumEtichettaPronta = '';
        if (scudoSalvataggioAttivato) {
          scudoSalvataggioAttivo = false;
        }

        scudoOculumController.text = oculumShield.toString();
        if (oculumShieldBroken && !shieldImpactsShown) {
          commitOculumShieldBreak();
        }
        impostaScudoTotale(
          shield,
          stoneguardDamageSpent: shieldImpactsShown ? 0 : stoneguardDamageSpent,
        );
        if (normalShieldBroken && !shieldImpactsShown) {
          setNormalShieldBreakPenalty(2);
        }
        impostaHpTempTotali(temp);
        currentHpController.text = hp.toString();
        if (attackKind.isNotEmpty || dannoEsplicito == null) {
          planarState['lastAttackHp'] = {
            'before': hpPrima,
            'after': hp,
            'id': DateTime.now().microsecondsSinceEpoch.toString(),
            'rewound': false,
          };
        }
        if (dannoModificato > 0) interruptArtAwakening();
        recordFleshGolemLifeLoss(
          hpLost: max(0, hpPrima - hp),
          packetId: damagePacketId,
        );
        final activatedMemoryFromHit =
            (confirmedAttack || dannoEsplicito == null) &&
            activateResiliumVitalMemory(hpPrima - hp);
        registerVitalMemoryDamage(
          hpPrima - hp,
          includedMemoryPenalty: !activatedMemoryFromHit,
        );
        if (armorBroken && hp < hpPrima) recordOblivionArmorPain();
        final partialAwakeningLog = fate == OculumHitFate.captured
            ? ''
            : applicaRisveglioParzialeMetaHpSeServe(
          hpBefore: hpPrima,
          hpAfter: hp,
          oculumDodgeUsedToday: riduzioneSchivata > 0,
        );
        final lowHpLog = applicaRicompensaAscensionDustRisorsaBassa(
          before: hpPrima,
          after: hp,
          maximum: maxHp(),
          resourceName: t('HP', 'HP'),
        );
        if (scudoCriticoSpezzato && _personalCriticalShields > 0) {
          _changeCriticalShields(-1);
        }
        if (integrityBroken.isNotEmpty) {
          final names = integrityBroken
              .map((item) => item.nome.trim())
              .join(', ');
          final brokenText = t(
            'Scudo d\'integrità spezzato: $names. I suoi parser/effetti non sono più attivi fino alla ricarica.',
            'Integrity shield broken: $names. Its parser/effects stay disabled until it is recharged.',
          );
          combatArmorBreakLog = '\n$brokenText';
          if (integrityBroken.any(
                (item) => item.nome.trim() == 'Armatura del Combattente',
              ) &&
              !activeStructuredEffects.any(
                (effect) => effect['source'] == 'Armatura del Combattente',
              )) {
            final surge = max(1, dannoTotale()) * 2;
            activeStructuredEffects.add(<String, dynamic>{
              'source': 'Armatura del Combattente',
              'target': 'danni',
              'value': surge,
              'remaining': 2,
              'unit': 'turn',
              'frequency': '',
              'type': 'bonus',
              'stackable': false,
            });
            combatArmorBreakLog += t(
              '\nArmatura del Combattente spezzata: +200% danni per 2 turni (+$surge).',
              '\nCombatant Armor broken: +200% damage for 2 turns (+$surge).',
            );
          }
          for (final item in integrityBroken) {
            final cyberPostea = item.craftData['cyberPostea'] == true;
            final effects = oculumEquipmentShieldBreakEffects(item);
            if (cyberPostea) {
              if (item.craftData['cyberWorn'] == true) continue;
              item.craftData['cyberWorn'] = true;
              item.nome = 'Armatura logora · ${item.nome}';
              item.note +=
                  ' Scudo consumato: armatura logora, tutti i bonus passivi dimezzati; non si ricarica automaticamente.';
              if (effects.isEmpty) {
                combatArmorBreakLog +=
                    '\n[POSTEA] ${item.nome}: bonus dimezzati.';
              }
            }
            for (final (index, effect) in effects.indexed) {
              if ((effect['usesPosteaBreakChance'] ?? cyberPostea) == true) {
                final chance = readIntValue(
                  effect['chancePercent'],
                  fallback: 99,
                ).clamp(0, 100);
                final roll = Random.secure().nextInt(100);
                combatArmorBreakLog +=
                    '\n[POSTEA] ${item.nome}: bonus dimezzati. Buff: ${roll + 1}/100, soglia $chance%.';
                if (roll >= chance) continue;
              }
              final suffix = index == 0 ? '' : ' · ${index + 1}';
              final source = 'Rottura scudo: ${item.nome.trim()}$suffix';
              if (activeStructuredEffects.any(
                (active) => active['source'] == source,
              )) {
                continue;
              }
              final duration = max(
                1,
                readIntValue(effect['duration'], fallback: 2),
              );
              final configuredTarget = '${effect['buffTarget'] ?? ''}'.trim();
              final mostUsed = dustExperienceHighestSubtraits();
              final buffTarget = configuredTarget == 'piu_usato'
                  ? (mostUsed.isEmpty ? 'riflessi' : mostUsed.first.id)
                  : configuredTarget;
              final buffValue = readIntValue(effect['buffValue']);
              if (buffTarget.isNotEmpty && buffValue != 0) {
                activeStructuredEffects.add(<String, dynamic>{
                  'source': source,
                  'target': buffTarget,
                  'value': buffValue,
                  'remaining': duration,
                  'unit': 'turn',
                  'frequency': '',
                  'type': 'bonus',
                  'stackable': false,
                });
              }
              final condition = '${effect['condition'] ?? ''}'.trim();
              if (condition.isNotEmpty) {
                applyCondition(condition, duration: duration, source: source);
              }
              final element = oculumNormalizeElementId(
                '${effect['element'] ?? ''}',
              );
              final resistance = '${effect['resistance'] ?? ''}'.trim();
              if (element.isNotEmpty && resistance.isNotEmpty) {
                activeStructuredEffects.add(<String, dynamic>{
                  'source': source,
                  'type': 'elemental_resistance',
                  'target': 'resistenza_elementale',
                  'element': element,
                  'preset': resistance,
                  'value': 0,
                  'remaining': duration,
                  'unit': 'turn',
                  'frequency': '',
                  'stackable': false,
                });
              }
              combatArmorBreakLog += t(
                '\n${item.nome} spezzata: bonus temporaneo${buffValue == 0 ? '' : ' +$buffValue $buffTarget'}, ${condition.isEmpty ? '' : '$condition, '}${resistance.isEmpty ? '' : '$resistance a $element, '}per $duration turni.',
                '\n${item.nome} broken: temporary bonus${buffValue == 0 ? '' : ' +$buffValue $buffTarget'}, ${condition.isEmpty ? '' : '$condition, '}${resistance.isEmpty ? '' : '$resistance to $element, '}for $duration turns.',
              );
            }
          }
        }

        dannoSubitoController.clear();
        final oculumLoss =
            oculumShieldBeforeDamage - oculumShieldAfterAbsorption;
        final shieldLoss = shieldBeforeDamage - shieldAfterAbsorption;
        reportIncomingCombatImpact(
          _CombatLogImpact(
            oculumShieldLost: oculumLoss,
            oculumShieldBroken: oculumShieldBroken,
            shieldLost: shieldLoss,
            shieldBroken: normalShieldBroken,
            hpLost: max(0, hpPrima - hp),
            hpGained: max(0, hp - hpPrima),
          ),
          onImpact,
        );
        for (final note in [
          partialAwakeningLog,
          lowHpLog,
          combatArmorBreakLog,
        ]) {
          if (note.trim().isNotEmpty) aggiungiLog(note.trim());
        }
      });

      if (fate == OculumHitFate.accident) {
        _confirmGranAccident();
      } else if (fate == OculumHitFate.knockout && hpCorrenti() <= 0) {
        resolveFriendlyFireKnockout(
          training: intent.training,
          voluntary: !intent.training && !intent.friendly,
        );
      }
      if (!shieldImpactsShown) showShieldImpacts();
      final criticalShieldBroken =
          scudoCriticoSpezzato && scudoCritico() < scudoCriticoPrima;
      if (criticalShieldBroken) {
        showSheetFeedback(
          OculumFeedbackKind.criticalShieldBroken,
          origin: feedbackOrigin,
        );
      }
      showSheetFeedback(
        OculumFeedbackKind.lifeDamage,
        origin: feedbackOrigin,
        amount: hpPrima - hp,
      );
      consumeDifficultyIncreaseFortunaBonus(hpLost: hp < hpPrima);
      maskedAngelicHpHit(max(0, hpPrima - hp));
      final elementalAdjustment = incomingElementRules.isEmpty
          ? 0
          : dannoDopoRegoleElementali.compareTo(dannoModificatoBase);
      if (criticalShieldBroken ||
          oculumShieldBeforeDamage > 0 && oculumShield <= 0 ||
          shieldBeforeDamage > 0 && shield <= 0) {
        oculumCombatTheme.react(
          'shieldBreak',
          elementId: oculumCombatElementId(elementoAttivo),
        );
      } else if (riduzioneParataOculum > 0) {
        oculumCombatTheme.react(
          'parry',
          elementId: oculumCombatElementId(elementoAttivo),
        );
      } else if (elementalAdjustment < 0) {
        oculumCombatTheme.react(
          'resisted',
          elementId: oculumCombatElementId(elementoAttivo),
        );
      } else if (elementalAdjustment > 0) {
        oculumCombatTheme.react(
          'vulnerable',
          elementId: oculumCombatElementId(elementoAttivo),
        );
      } else if (hp < hpPrima && critico) {
        oculumCombatTheme.react(
          'critical',
          elementId: oculumCombatElementId(elementoAttivo),
        );
      } else if (hp < hpPrima) {
        oculumCombatTheme.react(
          'hit',
          elementId: oculumCombatElementId(elementoAttivo),
        );
      } else if (dannoFinale > 0) {
        oculumCombatTheme.react(
          'blocked',
          elementId: oculumCombatElementId(elementoAttivo),
        );
      }
      programmaSalvataggio();
      sendRealtimeHpChanged();
      if (hp < hpPrima && critico && parasiteInfested) {
        planarState['parasiteInfestation'] = {
          ...parasiteInfestation,
          'adrenaline': readIntValue(parasiteInfestation['adrenaline']) + 5,
        };
      }
      if (hp < hpPrima) {
        interruptPreparedSkill(
          attackerGrade: enemyGrade ?? oculumGradeForLevel(enemyLevel ?? 0),
        );
      }
      if (isMountedInMecha) {
        syncMountedMechaBody();
        if (hpCorrenti() <= 0) await exitMecha(destroyed: true);
        return;
      }
      checkAutomaticAshFromHpLoss(hpPrima, hp, source: t('danno', 'damage'));
      recordEscapeHpLoss(max(0, hpPrima - hp));
      if (damagePacketId == null) {
        final hpLost = max(0, hpPrima - hp);
        recordStat35ResHpHit(hpLost: hpLost);
        healStatOpenVitalEcho(hpLost);
      }
      if (fate == OculumHitFate.accident) return;
      if (fate == OculumHitFate.captured) {
        syncCurrentSheetDeathStateToInitiative();
        return;
      }
      if (!friendlyFireDowned) {
        planarAfterHpDamage();
        controllaCadutaDopoDanno();
      }
      controllaStatoForzaDopoHp();
    } finally {
      if (skullFormHit) advanceSkullFormHit();
      if (damagePacketId == null) completePosteaArmorShocks();
      final impact = shieldImpact;
      if (impact != null) {
        queueOculumShieldBreakImpact(
          source: impact.source,
          encounter: impact.encounter,
          scope: impact.scope,
          level: impact.level,
        );
      }
    }
  }

  void curaHp() {
    final cura = leggiValoreDannoCura();

    if (cura == null || cura <= 0) return;
    final hpPrima = hpCorrenti();
    final hpTempPrima = hpTemp();
    final healed = healOculumHp(
      current: hpPrima,
      maximum: maxHp(),
      temporary: hpTempPrima,
      amount: applyConditionHealingAmount(cura),
      temporaryLimit: thresholdTemporaryHpLimit(),
    );
    final hpRecuperati = healed.current - hpPrima;
    final hpTempOttenuti = healed.temporary - hpTempPrima;

    if (hpRecuperati > 0 || hpTempOttenuti > 0) {
      oculumCombatTheme.react('heal');
    }

    setState(() {
      writeHealedLife(healed.current);
      impostaHpTempTotali(healed.temporary);

      risultato = combatImpactLog(
        '[CURA]',
        _CombatLogImpact(hpGained: hpRecuperati),
      );

      dannoSubitoController.clear();

      aggiungiLog(risultato);
    });

    showSheetFeedback(
      OculumFeedbackKind.heal,
      amount: hpRecuperati + hpTempOttenuti,
    );
    programmaSalvataggio();
    sendRealtimeHpChanged();
    controllaStatoForzaDopoHp();
  }

  void refullVita() {
    setState(() {
      refullaStatsAttuali(forceMaximum: true);
      writeHealedLife(maxHp());
      statoForzaAttivo = '';
      statoForzaPronto = true;
      statoForzaTiriRimanenti = 0;
      hpTempBonusConsumati = 0;
      final oculumShieldMax = scudoOculumMax();
      if (oculumShieldMax > 0) {
        ricaricaScudoOculum();
      }
      risultato = t(
        oculumShieldMax > 0
            ? 'Refull completo: RES ${currentResilienza()}/${currentStatNaturalControllerMax('resilienza')}, VOL ${currentVolonta()}/${currentStatNaturalControllerMax('volonta')}, MAT ${currentMateria()}/${currentStatNaturalControllerMax('materia')}, OCU ${oculumTotale()}/${oculumMassimo()}, HP ${maxHp()}, HP Temp ${hpTemp()} e Scudo Oculum ${scudoOculum()}/$oculumShieldMax. Scudo normale invariato: ${scudo()}.'
            : 'Refull completo: RES ${currentResilienza()}/${currentStatNaturalControllerMax('resilienza')}, VOL ${currentVolonta()}/${currentStatNaturalControllerMax('volonta')}, MAT ${currentMateria()}/${currentStatNaturalControllerMax('materia')}, OCU ${oculumTotale()}/${oculumMassimo()}, HP ${maxHp()} e HP Temp ${hpTemp()}. Scudo normale invariato: ${scudo()}.',
        oculumShieldMax > 0
            ? 'Full refill: RES ${currentResilienza()}/${currentStatNaturalControllerMax('resilienza')}, WILL ${currentVolonta()}/${currentStatNaturalControllerMax('volonta')}, MAT ${currentMateria()}/${currentStatNaturalControllerMax('materia')}, OCU ${oculumTotale()}/${oculumMassimo()}, HP ${maxHp()}, Temp HP ${hpTemp()} and Oculum Shield ${scudoOculum()}/$oculumShieldMax. Normal Shield unchanged: ${scudo()}.'
            : 'Full refill: RES ${currentResilienza()}/${currentStatNaturalControllerMax('resilienza')}, WILL ${currentVolonta()}/${currentStatNaturalControllerMax('volonta')}, MAT ${currentMateria()}/${currentStatNaturalControllerMax('materia')}, OCU ${oculumTotale()}/${oculumMassimo()}, HP ${maxHp()} and Temp HP ${hpTemp()}. Normal Shield unchanged: ${scudo()}.',
      );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    sendRealtimeHpChanged();
    unawaited(sendRealtimeActiveSheetToStaff());
  }

  void ripristinaStatisticheEVita() {
    final before = <String, int>{
      'RES': currentResilienza(),
      'VOL': currentVolonta(),
      'MAT': currentMateria(),
      'OCU': currentOculum(),
      'HP': hpCorrenti(),
    };
    setState(() {
      statoForzaAttivo = '';
      statoForzaPronto = true;
      statoForzaTiriRimanenti = 0;
      hpTempBonusConsumati = 0;
      refullaStatsAttuali(forceMaximum: true);
      writeHealedLife(maxHp());
      if (scudoOculumMax() > 0) ricaricaScudoOculum();
    });
    final after = <String, int>{
      'RES': currentResilienza(),
      'VOL': currentVolonta(),
      'MAT': currentMateria(),
      'OCU': currentOculum(),
      'HP': hpCorrenti(),
    };
    final changes = [
      for (final key in before.keys)
        if (before[key] != after[key]) '$key ${before[key]} → ${after[key]}',
    ];
    setState(() {
      final summary = changes.isEmpty
          ? t(
              'Statistiche e HP erano già al massimo.',
              'Stats and HP were already full.',
            )
          : t(
              'Ripristino completo: ${changes.join(', ')}.',
              'Full restore: ${changes.join(', ')}.',
            );
      risultato = summary;
      aggiungiLog(summary);
    });
    programmaSalvataggio();
    sendRealtimeHpChanged();
    scheduleRealtimeOculumChanged();
    unawaited(sendRealtimeActiveSheetToStaff());
  }

  void rompiScudoCritico() {
    if (_personalCriticalShields == 0 && lunarLinkedCriticalShields > 0) {
      aggiungiLog(
        '[CRISTALLI] Gli Scudi critici collegati scompaiono distruggendo i cristalli.',
      );
      return;
    }
    final before = scudoCritico();
    setState(() {
      if (before > 0) {
        _changeCriticalShields(-1);

        risultato = t(
          'Scudo Critico spezzato da un critico in fight. -1 Scudo Critico.',
          'Critical Shield broken by a critical during combat. -1 Critical Shield.',
        );
      } else {
        risultato = t(
          'Non hai Scudo Critico da spezzare.',
          'You have no Critical Shield to break.',
        );
      }

      aggiungiLog(risultato);
    });

    if (before > 0) showSheetFeedback(OculumFeedbackKind.criticalShieldBroken);
    invalidateHiddenEyeDerivedCaches();
    programmaSalvataggio();
  }

  // =====================================================
  // EXP / LEVEL UP / GRADI / REBIRTH
  // =====================================================

  int gradoAutomaticoDaLivello(int livello, bool rebirth) =>
      oculumGradeForLevel(livello, rebirth: rebirth);

  void aggiornaGradoAutomatico() {
    _syncGatheringLevels();
    final livello = leggiNumero(livelloController);
    final nuovoGrado = gradoAutomaticoDaLivello(livello, rebirthato);
    final gradoAttuale = max(0, leggiNumero(gradoController));

    if (nuovoGrado > gradoAttuale) {
      final gradiGuadagnati = nuovoGrado - gradoAttuale;
      progressionSurge.gainGrades(gradiGuadagnati);
      if (isMostro()) {
        monsterStatPoints +=
            gradiGuadagnati *
            oculumMonsterStatPointsPerGrade(tipoSchedaController.text);
      }
      gradoController.text = nuovoGrado.toString();
      rewardIdentityGrades(gradoAttuale, nuovoGrado);
      scudoController.text =
          (leggiNumero(scudoController) + gradiGuadagnati * 100).toString();
      final gainedCritical = _changeCriticalShields(gradiGuadagnati);

      risultato = t(
        'Grado $nuovoGrado: +${gradiGuadagnati * 100} Scudo temporaneo, +${gradiGuadagnati * 5} a tutte le stats e +$gainedCritical Scudo Critico (${scudoCritico()}/$oculumMaxCriticalShields).',
        'Grade $nuovoGrado: +${gradiGuadagnati * 100} temporary Shield, +${gradiGuadagnati * 5} to all stats and +$gainedCritical Critical Shield (${scudoCritico()}/$oculumMaxCriticalShields).',
      );

      aggiungiLog(
        'Grado automatico: $gradoAttuale -> $nuovoGrado. +${gradiGuadagnati * 100} Scudo temporaneo, +${gradiGuadagnati * 5} stats, +$gainedCritical Scudo Critico (${scudoCritico()}/$oculumMaxCriticalShields).',
      );
      invalidateHiddenEyeDerivedCaches(notifyCards: false);
      scheduleHiddenEyeDerivedCardsRefresh();
    }
  }

  Future<void> toggleRebirth(bool value) async {
    if (!mounted ||
        value == rebirthato ||
        _rebirthConfirmationOpen[this] == true) {
      return;
    }
    final origin = currentSheetScrollId();
    final scope = permissionScope;
    final previousLevel = leggiNumero(livelloController);
    final previousExp = expCorrente();
    final bonusKills = oculumRebirthKillQuota(previousLevel);
    final previousRebirth = rebirthato;
    _rebirthConfirmationOpen[this] = true;
    bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(t('Conferma Rebirth', 'Confirm Rebirth')),
          content: SingleChildScrollView(
            child: Text(
              value
                  ? t(
                      'Il Livello passa da $previousLevel a 0. Inizi un nuovo ciclo EXP da 0: i $previousExp EXP precedenti restano nello storico Rebirth. Grado, statistiche e personalizzazioni sono conservati.\n\nEXP mostri ×1,9 per le prossime $bonusKills uccisioni di mostri con Potenza totale superiore alla tua, anche se li uccide un alleato. Gli altri non consumano la quota.\n\nOgni giorno della campagna puoi convertire un critico negativo in positivo al 100%: automaticamente sul primo nel Fight, oppure su un tiro già uscito fuori Fight.\n\nConfermi il Rebirth?',
                      'Level changes from $previousLevel to 0. A new EXP cycle starts at 0; the previous $previousExp EXP remain in Rebirth history. Grade, statistics and customizations are preserved.\n\nMonster EXP ×1.9 for the next $bonusKills kills of monsters with higher total power, including ally kills. Other monsters do not consume the quota.\n\nOnce per campaign day, turn a negative critical into a positive critical with 100% chance: automatically on the first in Fight, or after rolling outside Fight.\n\nConfirm Rebirth?',
                    )
                  : t(
                      'Disattivi i benefici Rebirth della scheda. Il Livello resta $previousLevel. Vuoi continuare?',
                      'You disable this sheet’s Rebirth benefits. Level stays $previousLevel. Continue?',
                    ),
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('rebirth_cancel'),
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(t('Annulla', 'Cancel')),
            ),
            FilledButton(
              key: const ValueKey('rebirth_confirm'),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(t('Conferma', 'Confirm')),
            ),
          ],
        ),
      );
    } finally {
      _rebirthConfirmationOpen[this] = false;
    }
    if (!mounted ||
        confirmed != true ||
        origin != currentSheetScrollId() ||
        scope != permissionScope ||
        previousRebirth != rebirthato ||
        previousLevel != leggiNumero(livelloController) ||
        previousExp != expCorrente()) {
      return;
    }
    setState(() {
      rebirthato = value;
      if (value) {
        final history = (planarState['rebirthHistory'] as List? ?? const [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        history.add({
          'at': DateTime.now().toIso8601String(),
          'campaignDay': rebirthCampaignDay,
          'calendarDay': currentWorldCalendarDay,
          'previousLevel': max(0, previousLevel),
          'previousExp': previousExp,
          'gradePreserved': max(0, leggiNumero(gradoController)),
          'bonusKillQuota': bonusKills,
        });
        planarState['rebirthHistory'] = history;
        planarState['rebirthPreviousLevel'] = max(0, previousLevel);
        planarState['rebirthExperience'] = {
          'initialQuota': bonusKills,
          'remaining': bonusKills,
          'claimedKills': <String>[],
        };
        livelloController.text = '0';
        expController.text = '0';
        expMilestoneRegenClaimed = 0;
      }
      aggiornaGradoAutomatico();
      invalidateHiddenEyeDerivedCaches();
      risultato = rebirthato
          ? t(
              'Rebirth attivato: Livello $previousLevel → 0. Nuovo ciclo EXP; $bonusKills uccisioni valide a EXP ×1,9.',
              'Rebirth enabled: Level $previousLevel → 0. New EXP cycle; $bonusKills eligible kills at EXP ×1.9.',
            )
          : t(
              'Rebirth disattivato. Le soglie Grado tornano normali.',
              'Rebirth disabled. Grade thresholds are back to normal.',
            );
      aggiungiLog(
        rebirthato
            ? 'Rebirth attivato: Livello $previousLevel → 0.'
            : 'Rebirth disattivato.',
      );
    });
    programmaSalvataggio();
  }

  double expSourceMultiplier() {
    return oculumEnemyExpMultiplier(
      source: fonteExpSelezionata,
      difficulty: normalizedCampaignDifficulty(),
    );
  }

  String expSourceLabel() {
    final multiplier = expSourceMultiplier().toStringAsFixed(1);
    return switch (fonteExpSelezionata) {
      'miniboss' => 'Mini-Boss x$multiplier',
      'boss' => 'Boss x$multiplier',
      _ => t('Normale x1', 'Normal x1'),
    };
  }

  String expDisplayName() {
    final custom = cleanUiText(expNomePersonalizzatoController.text).trim();
    if (custom.isNotEmpty) return custom;
    return isMostro() ? 'EXP MOSTRO' : 'EXP';
  }

  String normalizeObservationStat(
    String value, {
    String fallback = 'Resilienza',
    bool allowEmpty = false,
  }) {
    final normalized = oculumNormalizeText(value);
    if (normalized.isEmpty) return allowEmpty ? '' : fallback;

    for (final stat in statsLevelUp) {
      if (oculumNormalizeText(stat) == normalized) return stat;
    }

    return allowEmpty ? '' : fallback;
  }

  String observationStatKey(String stat) {
    switch (oculumNormalizeText(stat)) {
      case 'resilienza':
      case 'res':
        return 'resilienza';
      case 'volonta':
      case 'vol':
        return 'volonta';
      case 'materia':
      case 'mat':
        return 'materia';
      case 'oculum':
      case 'ocu':
        return 'oculum';
      default:
        return 'resilienza';
    }
  }

  String observationStatLabel(String stat) {
    final normalized = normalizeObservationStat(stat);
    switch (observationStatKey(normalized)) {
      case 'resilienza':
        return t('Resilienza', 'Resilience');
      case 'volonta':
        return t('Volontà', 'Will');
      case 'materia':
        return 'Materia';
      case 'oculum':
        return 'Oculum';
      default:
        return normalized;
    }
  }

  Map<String, int> osservazionePuntiAssegnatiSicuri() {
    return oculumNormalizeObservationAssignedCounts(
      osservazionePuntiAssegnati,
      legacyAssigned: osservazioneStatAssegnata,
    );
  }

  int osservazioneLivelloTotale() {
    return max(0, leggiNumero(livelloController));
  }

  int osservazionePuntiTeorici() {
    return oculumObservationTheoreticalPoints(
      observed: puoEssereOsservato,
      level: osservazioneLivelloTotale(),
    );
  }

  int osservazionePuntiAssegnatiTotali() {
    return oculumObservationAssignedTotal(osservazionePuntiAssegnatiSicuri());
  }

  int osservazionePuntiDisponibili() {
    return oculumObservationAvailablePoints(
      observed: puoEssereOsservato,
      level: osservazioneLivelloTotale(),
      assigned: osservazionePuntiAssegnatiSicuri(),
    );
  }

  String osservazioneStatAssegnataCompatibile() {
    final safe = osservazionePuntiAssegnatiSicuri();
    final preferred = observationStatKey(osservazioneStatAssegnata);
    if ((safe[preferred] ?? 0) > 0) {
      return normalizeObservationStat(osservazioneStatAssegnata);
    }
    for (final entry in safe.entries) {
      if (entry.value > 0) return observationStatLabel(entry.key);
    }
    return '';
  }

  String osservazioneAssegnazioniTesto() {
    final parts = <String>[];
    for (final entry in osservazionePuntiAssegnatiSicuri().entries) {
      if (entry.value <= 0) continue;
      parts.add('+${entry.value} ${observationStatLabel(entry.key)}');
    }
    return parts.join(' · ');
  }

  void sincronizzaOsservazioneDisponibile() {
    osservazionePuntiAssegnati = osservazionePuntiAssegnatiSicuri();
    osservazionePuntiDaAssegnare = osservazionePuntiDisponibili();
    osservazioneStatAssegnata = osservazioneStatAssegnataCompatibile();
  }

  void applicaPuntiOsservazioneAssegnati(int segno) {
    for (final entry in osservazionePuntiAssegnatiSicuri().entries) {
      if (entry.value <= 0) continue;
      aumentaStatBaseEAttuale(entry.key, entry.value * segno);
    }
  }

  String osservazioneMessaggioDisponibili() {
    final available = osservazionePuntiDisponibili();
    final theoretical = osservazionePuntiTeorici();
    final assigned = osservazionePuntiAssegnatiTotali();
    return t(
      'Osservazione: $available punti disponibili su $theoretical totali ($assigned assegnati).',
      'Observation: $available points available out of $theoretical total ($assigned assigned).',
    );
  }

  void togglePuoEssereOsservato(bool value) {
    if (value == puoEssereOsservato) return;

    setState(() {
      osservazionePuntiAssegnati = osservazionePuntiAssegnatiSicuri();
      if (value) {
        puoEssereOsservato = true;
        if (!osservazionePuntiApplicati &&
            osservazionePuntiAssegnatiTotali() > 0) {
          applicaPuntiOsservazioneAssegnati(1);
          osservazionePuntiApplicati = true;
        }
        sincronizzaOsservazioneDisponibile();
        risultato = osservazioneMessaggioDisponibili();
      } else {
        if (osservazionePuntiApplicati &&
            osservazionePuntiAssegnatiTotali() > 0) {
          applicaPuntiOsservazioneAssegnati(-1);
        }
        puoEssereOsservato = false;
        osservazionePuntiApplicati = false;
        sincronizzaOsservazioneDisponibile();
        risultato = t(
          'Osservazione disattivata: il punto bonus è stato rimosso.',
          'Observation disabled: assigned bonuses are suspended without losing the record.',
        );
        risultato = t(
          'Osservazione disattivata: i bonus assegnati sono sospesi senza perdere il registro.',
          'Observation disabled: assigned bonuses are suspended without losing the record.',
        );
      }
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  void assegnaPuntoOsservazione() {
    if (!puoEssereOsservato || osservazionePuntiDisponibili() <= 0) {
      setState(() {
        risultato = t(
          'Non hai punti osservazione da assegnare.',
          'You have no observation points to assign.',
        );
      });
      return;
    }

    final stat = normalizeObservationStat(osservazioneStatScelta);
    final key = observationStatKey(stat);

    setState(() {
      osservazionePuntiAssegnati = osservazionePuntiAssegnatiSicuri();
      if (!osservazionePuntiApplicati &&
          osservazionePuntiAssegnatiTotali() > 0) {
        applicaPuntiOsservazioneAssegnati(1);
      }
      osservazionePuntiApplicati = true;
      aumentaStatBaseEAttuale(key, 1);
      osservazionePuntiAssegnati[key] =
          max(0, osservazionePuntiAssegnati[key] ?? 0) + 1;
      osservazioneStatScelta = stat;
      sincronizzaOsservazioneDisponibile();
      risultato = t(
        'Punto osservazione assegnato a ${observationStatLabel(stat)}. ${osservazioneMessaggioDisponibili()}',
        'Observation point assigned to ${observationStatLabel(stat)}. ${osservazioneMessaggioDisponibili()}',
      );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  void rimuoviPuntoOsservazioneAssegnato([String? stat]) {
    final safe = osservazionePuntiAssegnatiSicuri();
    var key = oculumObservationStatKey(stat ?? '', allowEmpty: true);
    if (key.isEmpty || (safe[key] ?? 0) <= 0) {
      key = safe.entries
          .firstWhere(
            (entry) => entry.value > 0,
            orElse: () => const MapEntry('', 0),
          )
          .key;
    }
    if (key.isEmpty) return;

    setState(() {
      osservazionePuntiAssegnati = safe;
      if (osservazionePuntiApplicati) {
        aumentaStatBaseEAttuale(key, -1);
      }
      osservazionePuntiAssegnati[key] = max(
        0,
        (osservazionePuntiAssegnati[key] ?? 0) - 1,
      );
      osservazioneStatScelta = observationStatLabel(key);
      sincronizzaOsservazioneDisponibile();
      risultato = t(
        'Punto osservazione rimosso da ${observationStatLabel(key)}. ${osservazioneMessaggioDisponibili()}',
        'Observation point removed from ${observationStatLabel(key)}. ${osservazioneMessaggioDisponibili()}',
      );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  double expGradeMultiplier() {
    return oculumExperienceGradeMultiplier(
      leggiNumero(enemyGradeExpController),
      leggiNumero(gradoController),
    );
  }

  int expGradeBonus() => oculumGradeExperienceBonus(
    enemyGrade: max(0, leggiNumero(enemyGradeExpController)),
    rebirth: rebirthato,
    difficulty: normalizedCampaignDifficulty(),
  );

  String expGradeBonusLabel() => '+${expGradeBonus()} EXP grado';

  String applicaEsperienzaFlat(
    int amount, {
    required String motivo,
    bool applyChainedFate = true,
    String? progressionReceiptId,
  }) {
    if (progressionReceiptId != null &&
        characterProgressionReceiptRecorded(progressionReceiptId)) {
      return '';
    }
    final previousLevel = max(0, leggiNumero(livelloController));
    final expAggiunta =
        max(0, amount) *
        (applyChainedFate ? chainedFateExperienceMultiplier() : 1);
    if (expAggiunta == 0) {
      if (progressionReceiptId == null) return '';
      recordCharacterProgressionLog(
        amount: 0,
        beforeLevel: previousLevel,
        reason: motivo,
        receiptId: progressionReceiptId,
      );
      return '\n$motivo: +0 EXP.';
    }

    final expPrima = expCorrente();
    final expTotale = expPrima + expAggiunta;
    final sogliaPrima = max(expMilestoneRegenClaimed, expPrima ~/ 369);
    final sogliaDopo = expTotale ~/ 369;
    final soglieRecupero = max(0, sogliaDopo - sogliaPrima);
    final recuperoCento = applicaRecuperoOgniCentoExp(expAggiunta);

    if (!scalaExpAutomatica) {
      expController.text = expTotale.clamp(0, 999999).toString();
      expMilestoneRegenClaimed = max(
        expMilestoneRegenClaimed,
        expTotale ~/ 369,
      );
      final recupero = applicaRecuperoSogliaExp(soglieRecupero);
      recordExperienceProgress();
      notifyExperienceChanged();
      scheduleInputUiRefresh(delay: Duration.zero);
      recordCharacterProgressionLog(
        amount: expAggiunta,
        beforeLevel: previousLevel,
        reason: motivo,
        receiptId: progressionReceiptId,
      );
      return '\n$motivo: +$expAggiunta EXP. Totale: ${expController.text}.$recuperoCento$recupero';
    }

    final expPerLivello = normalizedCampaignDifficulty() == 'oculum'
        ? 1369
        : 1000;
    final livelliGuadagnati = expTotale ~/ expPerLivello;
    final expRimasta = expTotale % expPerLivello;
    expController.text = expRimasta.toString();
    expMilestoneRegenClaimed = expRimasta ~/ 369;
    final recupero = applicaRecuperoSogliaExp(soglieRecupero);

    var livelloText = '';
    if (livelliGuadagnati > 0) {
      progressionSurge.gainLevels(livelliGuadagnati);
      livelloController.text =
          (leggiNumero(livelloController) + livelliGuadagnati).toString();
      aggiornaGradoAutomatico();
      if (isMostro()) {
        monsterStatPoints +=
            livelliGuadagnati *
            oculumMonsterStatPointsPerLevel(tipoSchedaController.text);
      } else {
        levelUpDaAssegnare += livelliGuadagnati;
      }
      refullaHp();
      invalidateHiddenEyeDerivedCaches(notifyCards: false);
      scheduleHiddenEyeDerivedCardsRefresh();
      livelloText = t(
        ' Livelli ottenuti: $livelliGuadagnati.',
        ' Levels gained: $livelliGuadagnati.',
      );
    }

    recordExperienceProgress();
    notifyExperienceChanged();
    scheduleInputUiRefresh(delay: Duration.zero);
    recordCharacterProgressionLog(
      amount: expAggiunta,
      beforeLevel: previousLevel,
      reason: motivo,
      receiptId: progressionReceiptId,
    );
    return '\n$motivo: +$expAggiunta EXP. EXP attuale: $expRimasta/$expPerLivello.$livelloText$recuperoCento$recupero';
  }

  int expFinalePreview() {
    final base = max(0, leggiNumero(expDaAggiungereController));
    if (base == 0) return 0;
    final value =
        ((base * expSourceMultiplier() * expGradeMultiplier()) +
            expGradeBonus()) *
        chainedFateExperienceMultiplier();
    if (value.isNaN || value.isInfinite) return 0;
    return value.round().clamp(0, 999999).toInt();
  }

  void aggiungiEsperienza() {
    final previousLevel = max(0, leggiNumero(livelloController));
    final expBase = leggiNumero(expDaAggiungereController);
    final expAggiunta = expFinalePreview();

    if (expBase <= 0 || expAggiunta <= 0) {
      risultato = t(
        'Scrivi quanta EXP vuoi aggiungere.',
        'Write how much EXP you want to add.',
      );
      notifyDiceResultChanged();

      return;
    }

    final tassaStatsExp = sottraiStatsDaExpAggiunta
        ? max(
            0,
            resilienzaTotale() +
                volontaTotale() +
                materiaTotale() +
                oculumTotale(),
          )
        : 0;
    final expRealeAggiunta = oculumExperienceAfterStatTax(
      difficulty: normalizedCampaignDifficulty(),
      calculatedExperience: expAggiunta,
      statTax: tassaStatsExp,
    );
    final expPrima = expCorrente();
    final expTotale = expPrima + expRealeAggiunta;
    final sogliaPrima = max(expMilestoneRegenClaimed, expPrima ~/ 369);
    final sogliaDopo = expTotale ~/ 369;
    final soglieRecupero = max(0, sogliaDopo - sogliaPrima);
    final recuperoCento = applicaRecuperoOgniCentoExp(expRealeAggiunta);
    if (!scalaExpAutomatica) {
      expController.text = expTotale.clamp(0, 999999).toString();
      expMilestoneRegenClaimed = max(
        expMilestoneRegenClaimed,
        expTotale ~/ 369,
      );
      final recuperoExpLog = applicaRecuperoSogliaExp(soglieRecupero);
      risultato = t(
        'EXP aggiunta senza scalare livelli: base $expBase, ${expSourceLabel()}, grado x${expGradeMultiplier().toStringAsFixed(2)}, ${expGradeBonusLabel()} → +$expRealeAggiunta${tassaStatsExp > 0 ? ' ($expAggiunta - $tassaStatsExp stats)' : ''}. EXP attuale: ${expController.text}.',
        'EXP added without level scaling: base $expBase, ${expSourceLabel()}, grade x${expGradeMultiplier().toStringAsFixed(2)}, ${expGradeBonusLabel()} → +$expRealeAggiunta${tassaStatsExp > 0 ? ' ($expAggiunta - $tassaStatsExp stats)' : ''}. Current EXP: ${expController.text}.',
      );
      if (recuperoExpLog.isNotEmpty) {
        risultato += recuperoExpLog;
      }
      risultato += recuperoCento;
      expDaAggiungereController.clear();
      aggiungiLog(risultato);

      recordExperienceProgress();
      recordCharacterProgressionLog(
        amount: expRealeAggiunta,
        beforeLevel: previousLevel,
        reason: 'Esperienza assegnata',
      );
      notifyExperienceChanged();
      notifyDiceResultChanged();
      scheduleInputUiRefresh(delay: Duration.zero);
      return;
    }

    final expPerLivello = normalizedCampaignDifficulty() == 'oculum'
        ? 1369
        : 1000;
    final livelliGuadagnati = expTotale ~/ expPerLivello;
    final expRimasta = expTotale % expPerLivello;

    expController.text = expRimasta.toString();
    expMilestoneRegenClaimed = expRimasta ~/ 369;
    final recuperoExpLog = applicaRecuperoSogliaExp(soglieRecupero);

    if (livelliGuadagnati > 0) {
      progressionSurge.gainLevels(livelliGuadagnati);
      livelloController.text =
          (leggiNumero(livelloController) + livelliGuadagnati).toString();

      aggiornaGradoAutomatico();

      if (isMostro()) {
        final points =
            livelliGuadagnati *
            oculumMonsterStatPointsPerLevel(tipoSchedaController.text);
        monsterStatPoints += points;
        refullaHp();

        risultato = t(
          'Mostro salito di $livelliGuadagnati livello/i. +$points punti mostro da distribuire. HP refullati.',
          'Monster gained $livelliGuadagnati level(s). +$points monster points to assign. HP refilled.',
        );
      } else {
        levelUpDaAssegnare += livelliGuadagnati;
        refullaHp();

        risultato = t(
          'Hai guadagnato $livelliGuadagnati livello/i. Level up da assegnare: $levelUpDaAssegnare. HP refullati.',
          'You gained $livelliGuadagnati level(s). Level ups to assign: $levelUpDaAssegnare. HP refilled.',
        );
      }
    } else {
      risultato = t(
        'EXP aggiunta: base $expBase, ${expSourceLabel()}, grado x${expGradeMultiplier().toStringAsFixed(2)}, ${expGradeBonusLabel()} → +$expRealeAggiunta${tassaStatsExp > 0 ? ' ($expAggiunta - $tassaStatsExp stats)' : ''}. EXP attuale: $expRimasta/1000.',
        'EXP added: base $expBase, ${expSourceLabel()}, grade x${expGradeMultiplier().toStringAsFixed(2)}, ${expGradeBonusLabel()} → +$expRealeAggiunta${tassaStatsExp > 0 ? ' ($expAggiunta - $tassaStatsExp stats)' : ''}. Current EXP: $expRimasta/1000.',
      );
    }

    if (recuperoExpLog.isNotEmpty) {
      risultato += recuperoExpLog;
    }
    risultato += recuperoCento;
    expDaAggiungereController.clear();

    aggiungiLog(risultato);

    recordExperienceProgress();
    recordCharacterProgressionLog(
      amount: expRealeAggiunta,
      beforeLevel: previousLevel,
      reason: 'Esperienza assegnata',
    );
    notifyExperienceChanged();
    notifyDiceResultChanged();
    scheduleInputUiRefresh(delay: Duration.zero);
  }

  void aggiungiLivelliRapidi() {
    final previousLevel = max(0, leggiNumero(livelloController));
    final livelli = leggiNumero(livelliRapidiController);

    if (livelli <= 0) {
      setState(() {
        risultato = t(
          'Scrivi quanti livelli vuoi aggiungere.',
          'Write how many levels you want to add.',
        );
      });

      return;
    }

    setState(() {
      livelloController.text = (leggiNumero(livelloController) + livelli)
          .toString();
      progressionSurge.gainLevels(livelli);

      aggiornaGradoAutomatico();

      if (isMostro()) {
        final points =
            livelli *
            oculumMonsterStatPointsPerLevel(tipoSchedaController.text);
        monsterStatPoints += points;
        refullaHp();

        risultato = t(
          'Mostro aumentato di $livelli livelli. +$points punti mostro. HP refullati.',
          'Monster increased by $livelli levels. +$points monster points. HP refilled.',
        );
      } else {
        levelUpDaAssegnare += livelli;
        refullaHp();

        risultato = t(
          'Aggiunti $livelli livelli rapidi. Ora hai $levelUpDaAssegnare level up da assegnare. HP refullati.',
          'Added $livelli quick levels. You now have $levelUpDaAssegnare level ups to assign. HP refilled.',
        );
      }

      aggiungiLog(risultato);
    });

    invalidateHiddenEyeDerivedCaches();
    recordExperienceProgress(immediate: true);
    recordCharacterProgressionLog(
      amount: 0,
      beforeLevel: previousLevel,
      reason: 'Livelli assegnati',
    );
    notifyExperienceChanged();
    scheduleInputUiRefresh(delay: Duration.zero);
    programmaSalvataggio();
  }

  int bonusLevelUpPerStat(String stat) {
    final bonuses = <String, int>{
      for (final name in statsLevelUp)
        name: name == levelUpStatTre ? 3 : (name == levelUpStatDue ? 2 : 1),
    };
    if (oculumTotale() <= 0) {
      var remaining = bonuses['Oculum'] ?? 0;
      bonuses['Oculum'] = 0;
      final totals = <String, int>{
        'Resilienza': resilienzaMassimoNaturale(),
        'Volontà': volontaMassimoNaturale(),
        'Materia': materiaMassimoNaturale(),
      };
      while (remaining-- > 0) {
        final weakest = totals.keys.reduce(
          (a, b) =>
              totals[a]! + bonuses[a]! <= totals[b]! + bonuses[b]! ? a : b,
        );
        bonuses[weakest] = bonuses[weakest]! + 1;
      }
    }
    return bonuses[stat] ?? 0;
  }

  void modificaCmRapido(int delta) {
    if (delta == 0) return;
    final materiaDelta = delta * 2;

    setState(() {
      final baseMateria = leggiNumero(materiaController);
      final nextBaseMateria = max(0, baseMateria + materiaDelta);
      final appliedDelta = nextBaseMateria - baseMateria;
      materiaController.text = nextBaseMateria.toString();
      currentMateriaController.text = (currentMateria() + appliedDelta)
          .toString();
      syncVisibleCurrentStatEditor('materia');
      risultato = t(
        '${delta > 0 ? '+1' : '-1'} CM: Materia reale ${appliedDelta > 0 ? '+' : ''}$appliedDelta.',
        '${delta > 0 ? '+1' : '-1'} CM: real Matter ${appliedDelta > 0 ? '+' : ''}$appliedDelta.',
      );
      aggiungiLog(risultato);
    });

    invalidateHiddenEyeDerivedCaches();
    programmaSalvataggio();
  }

  void modificaBonusCmRapido(int delta) {
    if (delta == 0) return;

    setState(() {
      cmRapidoController.text = (bonusCmRapido() + delta).toString();
      risultato = t(
        'Bonus CM rapido ${delta > 0 ? '+' : ''}$delta. Totale bonus CM: ${cmRapidoController.text}.',
        'Quick CM bonus ${delta > 0 ? '+' : ''}$delta. Total CM bonus: ${cmRapidoController.text}.',
      );
      aggiungiLog(risultato);
    });

    invalidateHiddenEyeDerivedCaches();
    programmaSalvataggio();
  }

  void modificaAttaccoRapido(int delta) {
    if (delta == 0) return;

    setState(() {
      attaccoRapidoController.text =
          (leggiNumero(attaccoRapidoController) + delta).toString();
      risultato = t(
        'Bonus Attacco rapido ${delta > 0 ? '+' : ''}$delta. Totale: ${attaccoRapidoController.text}.',
        'Quick Attack bonus ${delta > 0 ? '+' : ''}$delta. Total: ${attaccoRapidoController.text}.',
      );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  void modificaDifesaRapida(int delta) {
    if (delta == 0) return;

    setState(() {
      difesaRapidaController.text =
          (leggiNumero(difesaRapidaController) + delta).toString();
      risultato = t(
        'Bonus Difesa rapido ${delta > 0 ? '+' : ''}$delta. Totale: ${difesaRapidaController.text}.',
        'Quick Defense bonus ${delta > 0 ? '+' : ''}$delta. Total: ${difesaRapidaController.text}.',
      );
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  void modificaVcRapido(int delta) {
    if (delta == 0) return;
    final volontaDelta = delta * 3;

    setState(() {
      final baseVolonta = leggiNumero(volontaController);
      final nextBaseVolonta = max(0, baseVolonta + volontaDelta);
      final appliedDelta = nextBaseVolonta - baseVolonta;
      volontaController.text = nextBaseVolonta.toString();
      currentVolontaController.text = (currentVolonta() + appliedDelta)
          .toString();
      syncVisibleCurrentStatEditor('volonta');
      risultato = t(
        '${delta > 0 ? '+1' : '-1'} VC: Volonta reale ${appliedDelta > 0 ? '+' : ''}$appliedDelta.',
        '${delta > 0 ? '+1' : '-1'} VC: real Will ${appliedDelta > 0 ? '+' : ''}$appliedDelta.',
      );
      aggiungiLog(risultato);
    });

    invalidateHiddenEyeDerivedCaches();
    programmaSalvataggio();
  }

  void applicaLevelUp({required bool tutti}) {
    if (isMostro()) {
      setState(() {
        risultato = t(
          'Questa crescita è per i Personaggi. I Mostri usano i punti mostro.',
          'This growth is for Characters. Monsters use monster points.',
        );
      });

      return;
    }

    if (levelUpDaAssegnare <= 0) {
      setState(() {
        risultato = t(
          'Non hai level up da assegnare.',
          'You have no level ups to assign.',
        );
      });

      return;
    }

    if (levelUpStatTre == levelUpStatDue) {
      setState(() {
        risultato = t(
          'La statistica da +3 e quella da +2 devono essere diverse.',
          'The +3 stat and +2 stat must be different.',
        );
      });

      return;
    }

    final volte = tutti ? levelUpDaAssegnare : 1;

    final bonusRes = bonusLevelUpPerStat('Resilienza') * volte;
    final bonusVol = bonusLevelUpPerStat('Volontà') * volte;
    final bonusMat = bonusLevelUpPerStat('Materia') * volte;
    final bonusOcu = bonusLevelUpPerStat('Oculum') * volte;
    final bonusScudo = 6 * volte;

    setState(() {
      aumentaStatBaseEAttuale('resilienza', bonusRes);
      aumentaStatBaseEAttuale('volonta', bonusVol);
      aumentaStatBaseEAttuale('materia', bonusMat);
      aumentaStatBaseEAttuale('oculum', bonusOcu);

      scudoController.text = (leggiNumero(scudoController) + bonusScudo)
          .toString();

      levelUpDaAssegnare -= volte;
      refullaHp();

      risultato = t(
        tutti
            ? 'Scelta copiata su $volte livelli: +$bonusRes Res, +$bonusVol Vol, +$bonusMat Mat, +$bonusOcu Ocu, +$bonusScudo Scudo. HP refullati.'
            : 'Level up applicato: +$bonusRes Res, +$bonusVol Vol, +$bonusMat Mat, +$bonusOcu Ocu, +$bonusScudo Scudo. HP refullati.',
        tutti
            ? 'Choice copied on $volte levels: +$bonusRes Res, +$bonusVol Will, +$bonusMat Mat, +$bonusOcu Ocu, +$bonusScudo Shield. HP refilled.'
            : 'Level up applied: +$bonusRes Res, +$bonusVol Will, +$bonusMat Mat, +$bonusOcu Ocu, +$bonusScudo Shield. HP refilled.',
      );

      aggiungiLog(risultato);
    });

    recordExperienceProgress(immediate: true);
    notifyExperienceChanged();
    scheduleInputUiRefresh(delay: Duration.zero);
    invalidateHiddenEyeDerivedCaches();
    programmaSalvataggio();
  }

  void assegnaPuntiMostro() {
    if (!isMostro()) {
      setState(() {
        risultato = t(
          'Questi punti sono riservati alle schede Mostro.',
          'These points are only for Monster sheets.',
        );
      });

      return;
    }

    if (monsterSelectedStat == 'Oculum' && oculumTotale() <= 0) {
      setState(
        () => risultato = 'Oculum totale pari a 0: scegli un’altra statistica.',
      );
      return;
    }
    final quantita = leggiNumero(monsterPointAmountController);

    if (quantita <= 0) {
      setState(() {
        risultato = t(
          'Scrivi quanti punti mostro vuoi assegnare.',
          'Write how many monster points you want to assign.',
        );
      });

      return;
    }

    if (quantita > monsterStatPoints) {
      setState(() {
        risultato = t(
          'Non hai abbastanza punti mostro. Disponibili: $monsterStatPoints.',
          'Not enough monster points. Available: $monsterStatPoints.',
        );
      });

      return;
    }

    setState(() {
      if (monsterSelectedStat == 'Resilienza') {
        aumentaStatBaseEAttuale('resilienza', quantita);
      } else if (monsterSelectedStat == 'Volontà') {
        aumentaStatBaseEAttuale('volonta', quantita);
      } else if (monsterSelectedStat == 'Materia') {
        aumentaStatBaseEAttuale('materia', quantita);
      } else {
        aumentaStatBaseEAttuale('oculum', quantita);
      }

      monsterStatPoints -= quantita;
      refullaHp();

      risultato = t(
        'Assegnati $quantita punti mostro a $monsterSelectedStat. HP refullati.',
        'Assigned $quantita monster points to $monsterSelectedStat. HP refilled.',
      );

      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  void applicaBonusGradoMostro() {
    if (!isMostro()) {
      setState(() {
        risultato = t(
          'Il bonus +10 × Grado è pensato per i Mostri.',
          'The +10 × Grade bonus is meant for Monsters.',
        );
      });

      return;
    }

    if (monsterGradeStat == 'Oculum' && oculumTotale() <= 0) {
      setState(
        () => risultato = 'Oculum totale pari a 0: scegli un’altra statistica.',
      );
      return;
    }
    final grado = leggiNumero(gradoController);
    final bonus =
        grado * oculumMonsterStatPointsPerGrade(tipoSchedaController.text);

    if (bonus <= 0) {
      setState(() {
        risultato = t(
          'Il Mostro deve avere almeno Grado 1.',
          'The Monster must have at least Grade 1.',
        );
      });

      return;
    }

    setState(() {
      if (monsterGradeStat == 'Resilienza') {
        aumentaStatBaseEAttuale('resilienza', bonus);
      } else if (monsterGradeStat == 'Volontà') {
        aumentaStatBaseEAttuale('volonta', bonus);
      } else if (monsterGradeStat == 'Materia') {
        aumentaStatBaseEAttuale('materia', bonus);
      } else {
        aumentaStatBaseEAttuale('oculum', bonus);
      }

      scudoController.text = (leggiNumero(scudoController) + 36).toString();
      final gainedCritical = _changeCriticalShields(1);

      refullaHp();

      risultato = t(
        'Bonus Grado Mostro applicato: +$bonus a $monsterGradeStat, +36 Scudo, +$gainedCritical Scudo Critico (${scudoCritico()}/$oculumMaxCriticalShields), HP refullati.',
        'Monster Grade bonus applied: +$bonus to $monsterGradeStat, +36 Shield, +$gainedCritical Critical Shield (${scudoCritico()}/$oculumMaxCriticalShields), HP refilled.',
      );

      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  void applicaBonusGradoPersonaggio() {
    final grado = leggiNumero(gradoController);

    if (grado <= 0) {
      setState(() {
        risultato = t('Serve almeno Grado 1.', 'At least Grade 1 is required.');
      });

      return;
    }

    setState(() {
      scudoController.text = (leggiNumero(scudoController) + 36).toString();

      final gainedCritical = _changeCriticalShields(1);

      refullaHp();

      risultato = t(
        'Bonus Grado applicato: +36 Scudo, +$gainedCritical Scudo Critico (${scudoCritico()}/$oculumMaxCriticalShields) e HP refullati.',
        'Grade bonus applied: +36 Shield, +$gainedCritical Critical Shield (${scudoCritico()}/$oculumMaxCriticalShields) and HP refilled.',
      );

      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  void randomizzaStatsBilanciate() {
    final base = <String, int>{
      'resilienza': max(0, leggiNumero(resilienzaController)),
      'volonta': max(0, leggiNumero(volontaController)),
      'materia': max(0, leggiNumero(materiaController)),
      'oculum': max(0, leggiNumero(oculumController)),
    };
    final hasArt = arti.any(oculumArtHasUsableSkills);
    final values = oculumVaryMonsterStats(
      base,
      hasOculumArt: !isMostro() || hasArt,
    );
    final res = values['resilienza']!;
    final vol = values['volonta']!;
    final mat = values['materia']!;
    final ocu = values['oculum']!;

    setState(() {
      resilienzaController.text = res.toString();
      volontaController.text = vol.toString();
      materiaController.text = mat.toString();
      oculumController.text = ocu.toString();
      currentResilienzaController.text = res.toString();
      currentVolontaController.text = vol.toString();
      currentMateriaController.text = mat.toString();
      applyTemporaryOculumState(
        TemporaryOculumState(
          normalCurrent: ocu,
          temporary: 0,
          rollsRemaining: 0,
        ),
      );

      refullaHp();

      risultato =
          'Punti posseduti redistribuiti secondo il profilo: RES $res, VOL $vol, MAT $mat, OCU $ocu. Totale invariato.';

      aggiungiLog(
        'Stats randomizzate: RES $res, VOL $vol, MAT $mat, OCU $ocu.',
      );
    });

    invalidateHiddenEyeDerivedCaches();
    programmaSalvataggio();
  }

  // =====================================================
}
