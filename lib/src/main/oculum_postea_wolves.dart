part of '../../main.dart';

const oculumPosteaWolfKind = 'lupo_meccanico_postea';
const _posteaPack = 'scostu_postea_pack';
const _posteaBite = 'postea_morso_a_morsa';
const _posteaWolfTurns = 'posteaWolfTurnsRemaining';

bool _isPosteaWolf(Map data) =>
    data['isSummon'] == true && data['summonKind'] == oculumPosteaWolfKind;

bool _callsPosteaPack(OculumStructuredEffect effect) =>
    effect.enabled &&
    effect.type == 'evocazione' &&
    oculumDynamicFormulaKey(effect.target) == _posteaPack;

bool _posteaStillFighting(Map token) =>
    _oculumBanditPresent(token) && !_oculumBanditDefeated(token);

extension _OculumPosteaWolves on _OculumHomePageState {
  bool get _posteaWolfActiveSheet =>
      schedaCorrente >= 0 &&
      schedaCorrente < schedePersonaggio.length &&
      _isPosteaWolf(schedePersonaggio[schedaCorrente]);

  Map<String, dynamic>? _posteaHandler(String tag) => masterInitiativeTokens
      .where(
        (t) =>
            !masterInitiativeTokenIsTemporary(t) &&
            combatTokenMatchesSheet(t, tag),
      )
      .firstOrNull;

  // A copied template or an arbitrary summon cannot be driven from the
  // Master's roster. Match both local sheets to this pair and its Fight.
  bool _posteaWolfControlled(int i, Map<String, dynamic> token) {
    final wolf = schedePersonaggio[i];
    final handler = '${wolf['summonerTag'] ?? ''}';
    final tag = sheetTagAt(i);
    if (!realtimeIsMasterRole ||
        !_isPosteaWolf(wolf) ||
        !_isPosteaWolf(token) ||
        !sheetIsOwnLocalSheetAt(i) ||
        tipoSchedaPersonaggio(i) != 'Evocazione' ||
        token['type'] != 'Evocazione' ||
        wolf['summonExpired'] == true ||
        readIntValue(wolf[_posteaWolfTurns]) <= 0 ||
        !_posteaStillFighting(token) ||
        token['summonerTag'] != handler ||
        '${wolf['summonInstanceId'] ?? ''}'.isEmpty ||
        token['summonInstanceId'] != wolf['summonInstanceId'] ||
        wolf['summonFightInstanceId'] != _summonFightKey(handler) ||
        realtimeUsers.any(
          (user) =>
              user['role'] != 'master' &&
              (_monsterTagPresent(user, tag) ||
                  _monsterTagPresent(user, handler)),
        )) {
      return false;
    }
    final owner = _posteaHandler(handler);
    if (owner == null ||
        !_posteaStillFighting(owner) ||
        owner['fightInstanceId'] != token['fightInstanceId']) {
      return false;
    }
    final j = masterInitiativeSheetIndexForToken(owner);
    return sheetIsOwnLocalSheetAt(j) &&
        schedePersonaggio[j]['monsterBookSourceId'] == 'scostubandito_postea' &&
        controlsOnlineCombatSheet(handler);
  }

  String? _posteaPackIssue(OculumStructuredEffect effect) {
    final owner = schedePersonaggio[schedaCorrente];
    final tag = sheetTagAt(schedaCorrente);
    final token = _posteaHandler(tag);
    if (!realtimeIsMasterRole ||
        !sheetIsOwnLocalSheetAt(schedaCorrente) ||
        !controlsOnlineCombatSheet(tag) ||
        owner['monsterBookSourceId'] != 'scostubandito_postea' ||
        owner['isSummon'] == true ||
        effect.recipient != 'se_stesso' ||
        !const {'1', '2', '3'}.contains(effect.valueExpression.trim()) ||
        !currentCombatIsActive() ||
        outsideFight ||
        schedaAttivaCaduta ||
        onlineCombatEncounterId != selectedMasterInitiativeGroupId ||
        token == null ||
        !_posteaStillFighting(token) ||
        masterInitiativeTokens.any((t) => t['ventusInitializedFor'] != null) &&
            combatParticipantTeamId(token) != 'ally') {
      return t(
        'Caccia di coppia richiede lo Scostubandito di Postea in Fight, sotto il controllo del Master.',
        'Pack Hunt requires a Postea bandit in combat under Master control.',
      );
    }
    if (masterInitiativeTokens.any(
      (t) =>
          _isPosteaWolf(t) &&
          oculumSameSheetIdentity(t['summonerTag'], tag) &&
          _posteaStillFighting(t),
    )) {
      return t('Il branco è già in campo.', 'The pack is already in play.');
    }
    return null;
  }

  // A pair joins synchronously, before any snapshot can reveal a half pack.
  // Never clone the bandit's inventory, notes, robbery rules or Book identity.
  void _callPosteaPack(int form) {
    final tag = sheetTagAt(schedaCorrente);
    final owner = _posteaHandler(tag)!;
    final encounter = selectedMasterInitiativeGroupId;
    final fight = _summonFightKey(tag);
    final side = sheetSideAt(schedaCorrente);
    final level = max(0, leggiNumero(livelloController));
    final grade = max(0, leggiNumero(gradoController));
    final hp = form * oculumHpMultiplierForGrade(grade, level: level);
    final will = 2 + form;
    final matter = 3 + form;
    final movement = oculumBaseMovement(level: level, materia: matter) + form;
    final detail = t(
      'Due turni personali. Il morso ferma senza uccidere o derubare. Si spegne se cade o esce il padrone.',
      'Two personal turns. The bite incapacitates without killing or stealing. Powers down if its handler falls or leaves.',
    );
    final group = DateTime.now().microsecondsSinceEpoch;
    final activeId = activeMasterInitiativeTokenId();
    for (final slot in [1, 2]) {
      final description = t(
        'Il prossimo attacco stringe la preda senza uccidere. +$form Danni Plasma.',
        'The next attack clamps the target without killing. +$form Plasma damage.',
      );
      final bite = CharacterSkill(
        id: _posteaBite,
        nome: t('Morso a morsa', 'Vice bite'),
        tipo: 'Attacco evocazione',
        costo: '1 azione',
        cooldown: '',
        descrizione: description,
        forme: [
          CharacterSkillForm(
            nome: artLevelRoman(form),
            tipo: 'Attacco',
            livello: '0',
            descrizione: description,
            costo: '1 azione',
            costoStrutturato: OculumSkillCost(
              resource: 'nessuna',
              amountExpression: '0',
            ),
            effettiStrutturati: [
              OculumStructuredEffect(
                id: _posteaBite,
                type: 'danno',
                recipient: 'nemico',
                valueExpression: '$form',
                elementType: 'plasma',
                mode: 'prossima_azione',
                minimumTargets: 1,
                maximumTargets: 1,
              ),
            ],
          ),
        ],
        equipaggiata: true,
      );
      final sheet =
          statoVuotoPersonaggio(
            nome: '${t("Lupo meccanico", "Mechanical wolf")} · $slot',
            tipo: 'Evocazione',
            livello: level,
            grado: grade,
          )..addAll({
            'isSummon': true,
            'npc': true,
            'summonInstanceId': 'postea_${group}_$slot',
            'summonerTag': tag,
            'summonEncounterId': encounter,
            'summonFightInstanceId': fight,
            'summonKind': oculumPosteaWolfKind,
            'summonExpired': false,
            _posteaWolfTurns: 2,
            _nonLethalAttackKey: true,
            'masterSideOverride': side,
            'countsForPartyStats': false,
            'inMasterParty': true,
            'background': detail,
            'notePersonaggio': detail,
            'skills': [bite.toJson()],
            'arti': <dynamic>[],
            'ispirazioni': '0',
            'ispirazioniOculum': '0',
            'resilienza': '$form',
            'currentResilienza': '$form',
            'volonta': '$will',
            'currentVolonta': '$will',
            'materia': '$matter',
            'currentMateria': '$matter',
            'oculum': '0',
            'currentOculum': '0',
            'normalCurrentOculum': 0,
            'maxOculum': 0,
            'currentHp': '$hp',
            'derivedMaxHp': hp,
            'hpGradeMultiplier': oculumHpMultiplierForGrade(
              grade,
              level: level,
            ),
            'buffMalusRapidi': '@Iniziativa+$form @Movimento+$form',
            'derivedUnwoundedMovimento': movement,
            'derivedMovementLevelAdjusted': true,
            'precisionBodyParts': [
              {'id': 'body', 'group': 'body', 'label': 'Scocca'},
              {'id': 'head', 'group': 'head', 'label': 'Testa'},
              {'id': 'jaw', 'group': 'mouth', 'label': 'Morsa'},
              for (int i = 1; i <= 4; i++)
                {'id': 'legs_$i', 'group': 'legs', 'label': 'Zampa $i'},
            ],
          });
      final index = schedePersonaggio.length;
      schedePersonaggio.add(sheet);
      assicuraTagSchede();
      registerSummonSheetPlacement(index, tag);
      final bonus = sheetBonusLivelloGradoAt(index);
      sheet['derivedUnwoundedIniziativa'] = bonus + matter ~/ 5 + form;
      sheet['derivedDanno'] = will + 2 * bonus + will ~/ 3;
      sheet['derivedDifesa'] = (will + matter) ~/ 2 + bonus;
      final roll = tiraD20(countsAsCooldownRoll: false);
      final base = sheetRollBonusAt(index, 'iniziativa');
      final total = rollTotalWithCritical(
        roll,
        20,
        [base],
        level: level,
        grade: grade,
        difficulty: sheetDifficoltaTiroAt(index),
      );
      updateMasterInitiativeToken(
        index: index,
        roll: roll,
        base: base,
        total: total,
      );
      final wolf = _initiativeSummoner(sheetTagAt(index))!;
      if (owner['hidden'] == true || owner['visible'] == false) {
        wolf['hidden'] = true;
      }
      aggiungiLog(
        '${sheet["nome"]} · ${t("Iniziativa", "Initiative")} $roll + $base → $total',
      );
    }
    final active = masterInitiativeTokens.indexWhere(
      (t) => t['id'] == activeId,
    );
    if (active >= 0) masterInitiativeActiveIndex = active;
    captureActiveMasterInitiativeGroup();
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void _retirePosteaWolfSheet(int index) {
    final sheet = schedePersonaggio[index];
    if (!_isPosteaWolf(sheet)) return;
    sheet[_posteaWolfTurns] = 0;
    sheet['summonExpired'] = true;
    sheet['inMasterParty'] = false;
    setMasterEnemyLayerValue(index, 'currentHp', 0);
  }

  void _retirePosteaWolf(Map<String, dynamic> token) {
    token[_posteaWolfTurns] = 0;
    token['status'] = 'expired';
    token['summonExpired'] = true;
    token['currentHp'] = 0;
    token['downed'] = false;
    token['actionUsed'] = true;
    final index = masterInitiativeSheetIndexForToken(token);
    if (index >= 0) _retirePosteaWolfSheet(index);
  }

  void _syncPosteaWolves({bool closing = false}) {
    if (realtimeService?.isConnected == true && !realtimeIsMasterRole) return;
    for (final token in masterInitiativeTokens.where(_isPosteaWolf)) {
      if (token['summonExpired'] == true &&
          token['status'] == 'expired' &&
          token['downed'] != true &&
          readIntValue(token['currentHp']) == 0) {
        continue;
      }
      final owner = _posteaHandler('${token["summonerTag"] ?? ""}');
      final i = masterInitiativeSheetIndexForToken(token);
      if (closing ||
          owner == null ||
          !_posteaStillFighting(owner) ||
          !_posteaStillFighting(token) ||
          i < 0 ||
          schedePersonaggio[i]['summonExpired'] == true) {
        _retirePosteaWolf(token);
      }
    }
  }

  void _posteaWolfFinishedTurn(Map<String, dynamic> token) {
    if (!_isPosteaWolf(token) ||
        token['summonExpired'] == true ||
        masterInitiativeTokenIsTemporary(token)) {
      return;
    }
    final index = masterInitiativeSheetIndexForToken(token);
    if (index < 0) return;
    final sheet = schedePersonaggio[index];
    if (!_isPosteaWolf(sheet)) return;
    final remaining = readIntValue(sheet[_posteaWolfTurns]) - 1;
    if (remaining <= 0) {
      _retirePosteaWolf(token);
      aggiungiLog(
        '${token["name"]} · ${t("Servizio concluso", "Service complete")}.',
      );
    } else {
      sheet[_posteaWolfTurns] = token[_posteaWolfTurns] = remaining;
    }
  }

  void _closePosteaPacks(String encounter) {
    if (encounter.isEmpty) return;
    if (encounter == selectedMasterInitiativeGroupId) {
      _syncPosteaWolves(closing: true);
    }
    for (var i = 0; i < schedePersonaggio.length; i++) {
      final sheet = schedePersonaggio[i];
      if (_isPosteaWolf(sheet) &&
          sheet['summonEncounterId'] == encounter &&
          sheet['summonExpired'] != true) {
        _retirePosteaWolfSheet(i);
      }
    }
  }
}
