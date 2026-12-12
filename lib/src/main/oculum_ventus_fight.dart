part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member

const _ventusSoloMessage =
    'Ventus affronta il gruppo da solo. Seleziona un solo Ventus tra i nemici e almeno un alleato.';

bool isVentusCoreToken(Map data) => '${data['ventusCoreOf'] ?? ''}'.isNotEmpty;

extension _OculumVentusFight on _OculumHomePageState {
  bool _isVentusBoss(Map<String, dynamic> token) =>
      !masterInitiativeTokenIsTemporary(token) &&
      !isVentusCoreToken(token) &&
      monsterBookIdForCombatToken(token) == oculumVentusId;

  bool validVentusDraft(Map<String, String> assignments) {
    var bosses = 0;
    for (final entry in assignments.entries) {
      final index = localSheetIndexForOculumTag(entry.key);
      if (index < 0) continue;
      final sheet = schedePersonaggio[index];
      if (isVentusCoreToken(sheet)) return false;
      if (sheet['monsterBookSourceId'] != oculumVentusId) continue;
      if (entry.value != 'enemy') return false;
      bosses++;
    }
    return bosses == 0 ||
        (bosses == 1 &&
            assignments.values.where((side) => side == 'enemy').length == 1 &&
            assignments.containsValue('ally') &&
            assignments.values.every(
              (side) => side == 'ally' || side == 'enemy',
            ));
  }

  bool _ventusPartyMember(Map<String, dynamic> token) =>
      combatParticipantTeamId(token) == 'ally' &&
      token['outsideFight'] != true &&
      !const {'fled', 'expired'}.contains(token['status']) &&
      !masterInitiativeTokenIsTemporary(token) &&
      !oculumEncounterEnemyIsSummon(token) &&
      token['encounterObject'] != true &&
      token['pawnId'] == null;

  bool canStartVentusEncounter(Map<String, dynamic> group) {
    final bosses = masterInitiativeTokens.where(_isVentusBoss);
    if (bosses.isEmpty) return true;
    final boss = bosses.first;
    if (group['fightStarted'] == true &&
        group['combatEnded'] != true &&
        boss['ventusInitializedFor'] != null &&
        boss['ventusInitializedFor'] == boss['fightInstanceId']) {
      return false;
    }
    if (bosses.length == 1 &&
        combatParticipantTeamId(boss) == 'enemy' &&
        !masterInitiativeTokens.any(
          (token) =>
              !identical(token, boss) &&
              combatParticipantTeamId(token) != 'ally' &&
              !isVentusCoreToken(token) &&
              !masterInitiativeTokenIsTemporary(token),
        ) &&
        masterInitiativeTokens.any(
          (token) =>
              combatParticipantTeamId(token) == 'ally' &&
              token['encounterObject'] != true &&
              !oculumEncounterEnemyIsSummon(token) &&
              token['pawnId'] == null,
        )) {
      return true;
    }
    risultato = _ventusSoloMessage;
    aggiungiLog(risultato);
    return false;
  }

  int _ventusHighestPartyLife({required bool maximum}) {
    var highest = 0;
    for (final member in masterInitiativeTokens.where(_ventusPartyMember)) {
      final index = masterInitiativeSheetIndexForToken(member);
      final hp = index >= 0
          ? maximum
                ? sheetMaxHpForDeathAt(index)
                : sheetCurrentHpForDeathAt(index)
          : readIntValue(
              member[maximum ? 'maxHp' : 'currentHp'],
              fallback: readIntValue(member['maxHp']),
            );
      highest = max(highest, hp);
    }
    return highest;
  }

  void beginVentusEncounter(String fightId) {
    final boss = masterInitiativeTokens.where(_isVentusBoss).firstOrNull;
    if (boss == null || boss['ventusInitializedFor'] == fightId) return;
    boss['ventusInitializedFor'] = fightId;
    boss['ventusFifthUsed'] = false;
    final hp = 100 + (_ventusHighestPartyLife(maximum: false) + 1) ~/ 2;
    for (var slot = 1; slot <= 4; slot++) {
      _addVentusCore(boss, slot, hp);
    }
    refreshVentusProtection();
    placeVentusMapTokens();
  }

  bool canSummonVentusFifthCore(Map<String, dynamic> ventusToken) {
    if (!canUseFightCreator ||
        !masterInitiativeTokens.contains(ventusToken) ||
        !_isVentusBoss(ventusToken) ||
        ventusToken['ventusInitializedFor'] == null ||
        ventusToken['ventusInitializedFor'] != ventusToken['fightInstanceId'] ||
        ventusToken['ventusFifthUsed'] == true ||
        ventusToken['outsideFight'] == true ||
        !masterInitiativeTokenCanAct(ventusToken) ||
        readIntValue(ventusToken['currentHp'], fallback: 1) <= 0) {
      return false;
    }
    final group = masterParticipantGroup(selectedMasterInitiativeGroupId);
    if (group?['fightStarted'] != true || group?['combatEnded'] == true) {
      return false;
    }
    // A missing token or an old encounter cannot count as a destroyed core.
    final destroyed = <int>{};
    for (final core in masterInitiativeTokens) {
      if (core['ventusCoreOf'] != ventusToken['id'] ||
          core['fightInstanceId'] != ventusToken['fightInstanceId']) {
        continue;
      }
      final slot = readIntValue(core['ventusCoreSlot']);
      if (slot < 1 || slot > 4 || core['ventusDestroyed'] != true ||
          readIntValue(core['currentHp'], fallback: 1) != 0) {
        return false;
      }
      destroyed.add(slot);
    }
    return destroyed.length == 4;
  }

  bool summonVentusFifthCore(Map<String, dynamic> ventusToken) {
    if (!canSummonVentusFifthCore(ventusToken)) return false;
    final hp = 50 + _ventusHighestPartyLife(maximum: true);
    ventusToken['ventusFifthUsed'] = true;
    _addVentusCore(ventusToken, 5, hp);
    refreshVentusProtection();
    placeVentusMapTokens();
    captureActiveMasterInitiativeGroup();
    risultato =
        'Ventus evoca il quinto nucleo con $hp Vita. Il corpo è intangibile.';
    aggiungiLog(risultato);
    setState(() {});
    programmaSalvataggio();
    sendRealtimeInitiativeSnapshotIfPublished();
    return true;
  }

  void _addVentusCore(Map<String, dynamic> boss, int slot, int hp) {
    final encounter = selectedMasterInitiativeGroupId;
    final owner = '${boss['id']}';
    final name = 'Nucleo $slot di Ventus';
    final fight = '${boss['fightInstanceId']}';
    final fields = <String, dynamic>{
      'ventusCoreOf': owner,
      'ventusCoreSlot': slot,
      'ventusCoreMaxHp': hp,
      'encounterObject': true,
      'isSummon': true,
      'summonKind': 'ventus_core',
      'summonInstanceId': 'ventus_${fight}_$slot',
      'summonEncounterId': encounter,
      'summonFightInstanceId': fight,
      'summonerTag': boss['sheetTag'] ?? owner,
    };
    final multiplier = oculumHpMultiplierForGrade(0, level: 0);
    final sheet = statoVuotoPersonaggio(nome: name, tipo: 'Evocazione')
      ..addAll(fields)
      ..['resilienza'] = '1'
      ..['currentResilienza'] = '1'
      ..['derivedMaxHp'] = hp
      ..['hpGradeMultiplier'] = multiplier
      ..['manualHpMaximumAdjustment'] = hp - multiplier
      ..['currentHp'] = '$hp'
      ..['hpTemp'] = '0'
      ..['scudo'] = '0'
      ..['scudoOculum'] = '0'
      ..['masterSideOverride'] = 'enemy'
      ..['countsForPartyStats'] = false
      ..['inMasterParty'] = false
      ..['notePersonaggio'] =
          'Nucleo volante di Ventus. Bersaglio senza turno.';
    if (activeMasterOnlyDraft) sheet[_oculumMasterOnlyDraft] = true;
    final index = schedePersonaggio.length;
    schedePersonaggio.add(sheet);
    final tag = generaTagUnicoScheda(index, {
      for (final existing in schedePersonaggio)
        '${existing['sheetTag'] ?? existing['id'] ?? ''}'.toUpperCase(),
    });
    sheet['id'] = sheet['sheetTag'] = tag;
    registerSummonSheetPlacement(index, '${fields['summonerTag']}');
    masterInitiativeTokens.add({
      ...fields,
      'id': tag,
      'sheetTag': tag,
      'fightInstanceId': fight,
      'name': name,
      'type': 'Nucleo volante',
      'side': 'enemy',
      if (boss['fightTeamId'] != null) 'fightTeamId': boss['fightTeamId'],
      'currentHp': hp,
      'maxHp': hp,
      'status': 'ready',
      'actionUsed': true,
      'reactionMax': 0,
      'reactionFastMax': 0,
      'manualOrder': masterInitiativeManualCounter++,
    });
  }

  bool _ventusLiveCore(Map core, Map boss) =>
      core['ventusCoreOf'] == boss['id'] &&
      core['fightInstanceId'] == boss['fightInstanceId'] &&
      core['ventusDestroyed'] != true &&
      !const {'expired', 'dead'}.contains(core['status']) &&
      readIntValue(core['currentHp']) > 0;

  bool isVentusBodyProtected(Map tokenOrSheet) {
    if (isVentusCoreToken(tokenOrSheet)) return false;
    if (tokenOrSheet['ventusIntangible'] == null &&
        tokenOrSheet['monsterBookSourceId'] != oculumVentusId &&
        tokenOrSheet['monsterBookId'] != oculumVentusId) {
      return false;
    }
    final tag = tokenOrSheet['sheetTag'] ?? tokenOrSheet['id'];
    if (tag == null || tag == '') {
      return tokenOrSheet['ventusIntangible'] == true;
    }
    final boss = masterInitiativeTokens
        .where(
          (token) =>
              (token['sheetTag'] ?? token['id']) == tag &&
              token['ventusInitializedFor'] != null,
        )
        .firstOrNull;
    if (boss == null) return tokenOrSheet['ventusIntangible'] == true;
    return masterInitiativeTokens.any((core) => _ventusLiveCore(core, boss));
  }

  void refreshVentusProtection() {
    for (final boss in masterInitiativeTokens) {
      if (boss['ventusInitializedFor'] == null) continue;
      final count = masterInitiativeTokens
          .where((core) => _ventusLiveCore(core, boss))
          .length;
      boss['ventusIntangible'] = count > 0;
      boss['ventusLiveCores'] = count;
      final index = masterInitiativeSheetIndexForToken(boss);
      if (index >= 0) schedePersonaggio[index]['ventusIntangible'] = count > 0;
    }
  }

  void syncVentusCoreLife(Map<String, dynamic> core) {
    final hp = core['ventusDestroyed'] == true
        ? 0
        : readIntValue(
            core['currentHp'],
          ).clamp(0, readIntValue(core['ventusCoreMaxHp'])).toInt();
    core['currentHp'] = hp;
    if (hp == 0) {
      core['ventusDestroyed'] = true;
      core['status'] = 'dead';
      core['downed'] = false;
    }
    final index = masterInitiativeSheetIndexForToken(core);
    if (index >= 0) {
      schedePersonaggio[index]['currentHp'] = '$hp';
      if (index == schedaCorrente && currentHpController.text != '$hp') {
        currentHpController.text = '$hp';
      }
      final mapIndex = localMapTokenIndexForSheet(index);
      if (mapIndex >= 0) {
        localMapTokens[mapIndex]
          ..['currentHp'] = hp
          ..['defeated'] = hp == 0
          ..['dead'] = hp == 0;
        markVttLegacyMapChanged();
      }
    }
    refreshVentusProtection();
  }

  void placeVentusMapTokens() {
    if (activeMasterOnlyDraft && realtimeService?.isConnected == true) return;
    final boss = masterInitiativeTokens
        .where((token) => token['ventusInitializedFor'] != null)
        .firstOrNull;
    if (boss == null) return;
    final index = masterInitiativeSheetIndexForToken(boss);
    if (index < 0) return;
    var mapBoss = localMapTokenIndexForSheet(index);
    if (mapBoss < 0) {
      mapBoss = localMapTokens.length;
      localMapTokens.add(localMapTokenFromSheet(index));
    }
    final center = localMapTokens[mapBoss];
    final x = localMapTokenAxis(center, 'x').clamp(.17, .83).toDouble();
    final y = localMapTokenAxis(center, 'y').clamp(.17, .83).toDouble();
    for (final core in masterInitiativeTokens.where(isVentusCoreToken)) {
      final coreIndex = masterInitiativeSheetIndexForToken(core);
      if (coreIndex < 0 || localMapTokenIndexForSheet(coreIndex) >= 0) continue;
      final slot = readIntValue(core['ventusCoreSlot']);
      final angle = (slot - 1) * pi / 2 + pi / 4;
      final offset = slot == 5
          ? const Offset(0, -.16)
          : Offset(.14 * cos(angle), .14 * sin(angle));
      localMapTokens.add(
        localMapTokenFromSheet(coreIndex, x: x + offset.dx, y: y + offset.dy)
          ..['ventusCoreOf'] = core['ventusCoreOf']
          ..['elevationMeters'] = 1.0
          ..['publicNotes'] = 'Nucleo volante $slot di Ventus',
      );
    }
    markVttLegacyMapChanged();
  }

  void expireVentusCores({Iterable<Map<String, dynamic>>? participants}) {
    final tags = <String>{};
    for (final token in participants ?? masterInitiativeTokens) {
      if (!isVentusCoreToken(token) && token['ventusInitializedFor'] == null) {
        continue;
      }
      final index = masterInitiativeSheetIndexForToken(token);
      if (index < 0) continue;
      final sheet = schedePersonaggio[index];
      if (isVentusCoreToken(token)) {
        sheet['summonExpired'] = true;
        tags.add('${token['sheetTag']}');
      } else {
        sheet.remove('ventusIntangible');
      }
    }
    if (tags.isEmpty) return;
    final oldSize = localMapTokens.length;
    localMapTokens.removeWhere((token) => tags.contains(token['sheetTag']));
    if (localMapTokens.length != oldSize) markVttLegacyMapChanged();
  }
}

extension OculumVentusFightProbe on OculumPerformanceProbe {
  bool summonVentusFifthCore(Map<String, dynamic> boss) =>
      _state.summonVentusFifthCore(boss);
  bool isVentusBodyProtected(Map token) => _state.isVentusBodyProtected(token);
  void syncVentusTestLife(Map<String, dynamic> core) =>
      _state.applyMasterInitiativeTokenVitalsToSource(core);
  bool ventusTokenCanAct(Map<String, dynamic> token) =>
      _state.masterInitiativeTokenCanAct(token);
}
