part of '../../main.dart';

String oculumCombatHealthLabel(int hp, int maximumHp) {
  if (maximumHp <= 0 || hp <= 0) return '';
  if (hp * 4 <= maximumHp) return 'Morente';
  if (hp * 2 <= maximumHp) return 'Gravemente ferito';
  if (hp * 4 <= maximumHp * 3) return 'Ferito';
  return '';
}

bool oculumCombatConfirmedDeath({required int hp, required int deathWounds}) =>
    hp <= 0 && deathWounds >= 3;

const oculumForgottenCharacterName = 'Identità dimenticata';

void oculumRecordBalenaKnockout(
  Map<String, dynamic> target,
  Map request, {
  required String sourceMonsterId,
}) {
  final fight = '${target['fightInstanceId'] ?? ''}';
  final receipt = request['damageReceipt'];
  if (fight.isEmpty ||
      fight != request['targetFightInstance'] ||
      request['status'] != 'resolved' ||
      request['outcome'] == OculumAttackOutcome.avoided.name ||
      receipt is! Map ||
      receipt['targetDownedByHit'] != true ||
      readIntValue(receipt['hpLost']) <= 0) {
    return;
  }
  if (sourceMonsterId == oculumBalenaMilleOcchiId) {
    target['balenaKnockoutFight'] = fight;
  } else {
    target.remove('balenaKnockoutFight');
  }
}

bool oculumConfirmCombatDeathMetadata(Map<String, dynamic> token) {
  if (token['status'] != 'dead') return false;
  final plane = '${token['fightPlaneId'] ?? ''}';
  if (plane.isNotEmpty) token.putIfAbsent('deathPlaneId', () => plane);
  final fight = '${token['fightInstanceId'] ?? ''}';
  if (fight.isEmpty ||
      token['balenaKnockoutFight'] != fight ||
      token['forgottenByBalena'] == true) {
    return false;
  }
  token['forgottenByBalena'] = true;
  return true;
}

String oculumCombatTokenHealthLabel(Map token) {
  if (const {'dead', 'fled', 'expired'}.contains(token['status'])) return '';
  if (token.containsKey('currentHp') && token.containsKey('maxHp')) {
    return oculumCombatHealthLabel(
      readIntValue(token['currentHp']),
      readIntValue(token['maxHp']),
    );
  }
  final label = '${token['healthLabel'] ?? ''}';
  return const {'Ferito', 'Gravemente ferito', 'Morente'}.contains(label)
      ? label
      : '';
}

int? oculumSheetFixedCloneHpMaximum(Map<String, dynamic> sheet) {
  final runtime = sheet['planarRuntime'];
  if (runtime is Map && runtime['doppioneCopy'] == true) return 1;
  final clone =
      sheet['oculumShadowClone'] == true ||
      '${sheet['shadowCloneOwnerTag'] ?? ''}'.isNotEmpty ||
      (runtime is Map && runtime['senkaClone'] == true);
  final saved = readIntValue(sheet['derivedMaxHp']);
  return clone && saved > 0 ? saved : null;
}

int oculumMonsterIntrinsicHealth(String id, int resilienceHealth) {
  final health = oculumOculiathHealthFromResilience(id, resilienceHealth);
  final percent = readIntValue(
    monsterBookEntryById(id)?.encounterRules['variantHpPercent'],
    fallback: 100,
  );
  return max(1, health * percent ~/ 100);
}

int oculumSheetHpMaximum(Map<String, dynamic> sheet) {
  final copiedMaximum = oculumDoppelgangerMaximum(sheet['planarRuntime']);
  if (copiedMaximum != null) return copiedMaximum;
  final fixedCloneHp = oculumSheetFixedCloneHpMaximum(sheet);
  if (fixedCloneHp != null) return fixedCloneHp;
  final runtime = sheet['planarRuntime'];
  if (runtime is Map && readIntValue(runtime['mechaBodyMaxHp']) > 0) {
    return readIntValue(runtime['mechaBodyMaxHp']);
  }
  final resilience = max(
    1,
    readIntValue(
      sheet['derivedResilienzaTotal'],
      fallback: readIntValue(
        sheet['currentResilienza'],
        fallback: readIntValue(sheet['resilienza'], fallback: 1),
      ),
    ),
  );
  final multiplier = oculumHpMultiplierForGrade(
    readIntValue(sheet['grado']),
    level: sheet.containsKey('livello') ? readIntValue(sheet['livello']) : null,
  );
  final saved = readIntValue(sheet['derivedMaxHp']);
  final monsterId = '${sheet['monsterBookSourceId'] ?? ''}';
  if (saved > 0) {
    return max(
      1,
      saved +
          oculumMonsterIntrinsicHealth(monsterId, resilience * multiplier) -
          oculumMonsterIntrinsicHealth(
            monsterId,
            resilience * readIntValue(sheet['hpGradeMultiplier'], fallback: 10),
          ),
    );
  }
  return max(
    1,
    oculumMonsterIntrinsicHealth(monsterId, resilience * multiplier) +
        readIntValue(sheet['manualHpMaximumAdjustment']),
  );
}

extension _OculumHomeDeathRules on _OculumHomePageState {
  static const int deathWoundLimit = 3;

  void snapshotCombatFightPlane() {
    final plane = selectedPlaneId;
    for (final token in masterInitiativeTokens) {
      token['fightPlaneId'] = plane;
      if (!masterInitiativeTokenIsDead(token)) {
        token.remove('deathPlaneId');
        token.remove('balenaKnockoutFight');
      }
    }
  }

  bool campaignHasForgottenCharacter(Object? tag) =>
      (partyChest['forgottenCharacterTags'] as List? ?? const []).any(
        (forgotten) => oculumSameSheetIdentity(forgotten, tag),
      );

  bool sheetIdentityForgotten(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return false;
    // Tag generation can read this display name before the tag is assigned.
    final sheet = schedePersonaggio[index];
    return campaignHasForgottenCharacter(sheet['sheetTag'] ?? sheet['id']) ||
        campaignHasForgottenCharacter(sheet['realtimeSourceSheetTag']);
  }

  void confirmCombatDeathMetadata(
    Map<String, dynamic> token, {
    bool atSettlement = false,
  }) {
    if (!atSettlement) _recordFirstKillDeath(token);
    if (!oculumConfirmCombatDeathMetadata(token)) return;
    final tag = publicInitiativeSourceTag(token);
    if (tag.isEmpty || campaignHasForgottenCharacter(tag)) return;
    partyChest['forgottenCharacterTags'] = [
      ...(partyChest['forgottenCharacterTags'] as List? ?? const []),
      tag,
    ];
    partyChest['revision'] = readIntValue(partyChest['revision']) + 1;
    programmaSalvataggio();
    unawaited(sendPartyChestState());
  }

  void recordWhaleDamageAttribution(Map<String, dynamic> request) {
    if (!haPermessiMaster ||
        realtimeService?.isConnected == true && !realtimeIsMasterRole) {
      return;
    }
    final group = rewardSupportEncounter('${request['encounterId'] ?? ''}');
    if (group == null || group['combatEnded'] == true) return;
    final tokens = rewardSupportTokens(group);
    final sourceTag = '${request['sourceTag'] ?? ''}';
    final targetTag = '${request['targetTag'] ?? ''}';
    final attacker = tokens
        .where((token) => combatTokenMatchesSheet(token, sourceTag))
        .firstOrNull;
    final target = tokens
        .where((token) => combatTokenMatchesSheet(token, targetTag))
        .firstOrNull;
    if (attacker == null || target == null) return;
    final previous = target['balenaKnockoutFight'];
    oculumRecordBalenaKnockout(
      target,
      request,
      sourceMonsterId: monsterBookIdForCombatToken(attacker),
    );
    if (previous == target['balenaKnockoutFight']) return;
    confirmCombatDeathMetadata(target);
    if (group['id'] == selectedMasterInitiativeGroupId) {
      captureActiveMasterInitiativeGroup();
    } else {
      group['tokens'] = tokens;
    }
    programmaSalvataggio();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  static const int vitalWillLimit = 3;

  bool get schedaAttivaCaduta => personaggioCaduto || hpCorrenti() <= 0;

  bool get friendlyFireDowned =>
      hpCorrenti() <= 0 &&
      schedaCorrente >= 0 &&
      schedaCorrente < schedePersonaggio.length &&
      schedePersonaggio[schedaCorrente]['friendlyFireDowned'] == true;

  void resolveFriendlyFireKnockout({bool training = false, bool voluntary = false}) {
    if (_breakDoppelganger()) return;
    if (hpCorrenti() > 0 ||
        personaggioCaduto ||
        feriteMorte >= deathWoundLimit ||
        schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    schedePersonaggio[schedaCorrente]['friendlyFireDowned'] = true;
    if (training) {
      schedePersonaggio[schedaCorrente]['trainingDowned'] = true;
    }
    segnaSchedaAttivaCaduta(friendlyFire: true, training: training, voluntary: voluntary);
  }

  int sheetMaxHpForDeathAt(int index) {
    if (index == schedaCorrente) return max(1, maxHp());
    if (index < 0 || index >= schedePersonaggio.length) return 1;
    return oculumSheetHpMaximum(schedePersonaggio[index]);
  }

  int sheetCurrentHpForDeathAt(int index) {
    if (index == schedaCorrente) return hpCorrenti();
    if (index < 0 || index >= schedePersonaggio.length) return 1;
    final sheet = schedePersonaggio[index];
    final savedHp = sheet['currentHp'];
    if (savedHp != null) return max(0, readIntValue(savedHp));
    final downed =
        readBoolValue(sheet['personaggioCaduto']) ||
        readIntValue(sheet['feriteMorte']) >= deathWoundLimit;
    return downed ? 0 : sheetMaxHpForDeathAt(index);
  }

  int sheetCurrentOculumForDeathAt(int index) {
    if (index == schedaCorrente) return oculumTotale();
    if (index < 0 || index >= schedePersonaggio.length) return 0;
    return max(
      0,
      readIntValue(
        schedePersonaggio[index]['derivedOculumTotal'],
        fallback: readIntValue(
          schedePersonaggio[index]['currentOculum'],
          fallback: readIntValue(schedePersonaggio[index]['oculum']),
        ),
      ),
    );
  }

  int sheetMaxOculumForDeathAt(int index) {
    if (index == schedaCorrente) return max(0, oculumMassimo());
    if (index < 0 || index >= schedePersonaggio.length) return 0;
    return max(
      0,
      readIntValue(
        schedePersonaggio[index]['maxOculum'],
        fallback: readIntValue(schedePersonaggio[index]['oculum']),
      ),
    );
  }

  // A token carries effective points. The sheet keeps a manual pool and
  // a consumable bonus separately. Never fold the latter into the former.
  int _storedShieldBonus(Map sheet) {
    final saved = sheet['derivedNormalShieldBonus'];
    if (saved != null) return readIntValue(saved);
    // Older sheets lack a projection. Special passives need their actual
    // state, so do not substitute the generic monster bonus for them.
    if (const {
      'mostro_lunare',
      'mostro_lunare_demoniaco',
      'costrutto_minore',
    }.contains(sheet['monsterBookSourceId'])) {
      return 0;
    }
    return _standardMonsterShield(
      '${sheet['tipoScheda'] ?? ''}',
      readIntValue(sheet['livello']),
      readIntValue(sheet['grado']),
    );
  }

  int sheetNormalShieldAt(int index) {
    if (index == schedaCorrente) return scudo();
    final sheet = schedePersonaggio[index];
    final bonus = _storedShieldBonus(sheet);
    final spent = readIntValue(
      sheet['scudoBonusConsumati'],
    ).clamp(0, max(0, bonus)).toInt();
    return max(0, readIntValue(sheet['scudo']) + bonus - spent) +
        max(0, readIntValue(sheet['derivedAdditionalShield']));
  }

  // The token is a projection. Never apply damage again from a combat
  // receipt or replace the manual shield pool with its effective points.
  Map<String, int> _fightVitalsAt(int index) {
    final active = index == schedaCorrente;
    final sheet = schedePersonaggio[index];
    final manual = active
        ? max(0, leggiNumero(hpTempController))
        : max(0, readIntValue(sheet['hpTemp']));
    return {
      'currentHp': sheetCurrentHpForDeathAt(index),
      'maxHp': sheetMaxHpForDeathAt(index),
      'hpTemp': manual,
      'hpTempBonus': active
          ? hpTemp() - manual
          : readIntValue(sheet['derivedHpTempBonus']),
      'shield': sheetNormalShieldAt(index),
      'oculumShield': active
          ? scudoOculum()
          : max(0, readIntValue(sheet['derivedScudoOculum'] ?? sheet['scudoOculum'])),
    };
  }

  // A local change of controller must leave the previous monster's actual
  // resources on its token. Neither turn nor death state belongs to this sync.
  void _syncControlledFightVitals() {
    if (!_usesLocalMasterInitiative ||
        !sheetIsOwnLocalSheetAt(schedaCorrente) ||
        masterInitiativeTokens.isEmpty ||
        isVentusCoreToken(schedePersonaggio[schedaCorrente])) {
      return;
    }
    final group = masterInitiativeGroups.where(
      (g) => g['id'] == selectedMasterInitiativeGroupId,
    ).firstOrNull;
    if (group == null ||
        group['fightStarted'] != true ||
        group['combatEnded'] == true) {
      return;
    }
    final owner = sheetTagAt(schedaCorrente);
    final matches = masterInitiativeTokens.where(
      (t) => t['sheetTag'] == owner &&
          !masterInitiativeTokenIsTemporary(t) &&
          !isVentusCoreToken(t) &&
          t['outsideFight'] != true &&
          !const {'dead', 'expired', 'fled'}.contains(t['status']),
    );
    if (owner.isEmpty || matches.length != 1) return;
    final token = matches.single;
    final values = _fightVitalsAt(schedaCorrente);
    if (values.entries.every((e) => token[e.key] == e.value)) return;
    final previous = oculumCombatTokenHealthLabel(token);
    token.addAll(values);
    captureActiveMasterInitiativeGroup();
    // Only the coarse health label is public. Never publish a private fight
    // or a new turn snapshot for shield-only changes.
    if (masterInitiativePublished &&
        !isMasterOnlyDraft(group) &&
        !realtimeHiddenEncounterIds.contains(selectedMasterInitiativeGroupId) &&
        previous != oculumCombatTokenHealthLabel(token)) {
      sendRealtimeInitiativeSnapshot(includeStaffSheets: false);
    }
  }

  int sheetWillForDeathAt(int index) {
    if (index == schedaCorrente) return max(0, volontaTotale());
    return max(0, sheetIntValueAt(index, 'volonta'));
  }

  int sheetMateriaForDeathAt(int index) {
    if (index == schedaCorrente) return max(0, materiaTotale());
    return max(0, sheetIntValueAt(index, 'materia'));
  }

  bool masterInitiativeTokenIsDowned(Map<String, dynamic> token) {
    return '${token['status'] ?? ''}' == 'downed' ||
        readBoolValue(token['downed']);
  }

  bool masterInitiativeTokenCanAct(Map<String, dynamic> token) {
    if (isVentusCoreToken(token)) return false;
    if (_isPosteaWolf(token) && !_posteaStillFighting(token)) return false;
    if (token['lavastrelloNest'] == true) return false;
    if (token['mechaOccupied'] == true) return false;
    return !readBoolValue(token['shadowCloneExpired']) &&
        '${token['status'] ?? ''}' != 'expired' &&
        ('${token['status'] ?? ''}' != 'fled' ||
            token['outsideFight'] == true) &&
        !masterInitiativeTokenIsDead(token) &&
        !masterInitiativeTokenIsDowned(token);
  }

  int masterInitiativeTokenLevel(Map<String, dynamic> token) {
    return max(
      0,
      readIntValue(token['level'], fallback: readIntValue(token['livello'])),
    );
  }

  int masterInitiativeTokenGrade(Map<String, dynamic> token) {
    return max(
      0,
      readIntValue(token['grade'], fallback: readIntValue(token['grado'])),
    );
  }

  int assistedReviveTemporaryHp(Map<String, dynamic> token) {
    return masterInitiativeTokenLevel(token) +
        masterInitiativeTokenGrade(token) * 6;
  }

  void setMasterInitiativeDeathOutcome(
    Map<String, dynamic> token, {
    required String italian,
    required String english,
  }) {
    token['realtimeDeathOutcomeIt'] = italian;
    token['realtimeDeathOutcomeEn'] = english;
    token['realtimeDeathOutcomeAt'] = DateTime.now().toIso8601String();
  }

  int masterInitiativeSheetIndexForToken(Map<String, dynamic> token) {
    final tag = '${token['sheetTag'] ?? ''}'.trim();
    if (tag.isEmpty) return -1;
    return schedePersonaggio.indexWhere(
      (sheet) => '${sheet['sheetTag'] ?? ''}' == tag,
    );
  }

  void syncMasterInitiativeTokenDeathFromSheet(
    int index, {
    Map<String, dynamic>? participant,
  }) {
    if (index < 0 || index >= schedePersonaggio.length) return;
    final tag = sheetTagAt(index);
    final tokenIndex = masterInitiativeTokens.indexWhere(
      (token) => '${token['sheetTag'] ?? ''}' == tag,
    );
    if (tokenIndex < 0 && participant == null) return;

    final token = participant ?? masterInitiativeTokens[tokenIndex];
    if (isVentusCoreToken(token)) {
      token['currentHp'] = sheetCurrentHpForDeathAt(index);
      syncVentusCoreLife(token);
      return;
    }
    final sheetWindow = schedePersonaggio[index][_resurrectionWindowKey];
    if (sheetWindow != null) token[_resurrectionWindowKey] = sheetWindow;
    final isCurrent = index == schedaCorrente;
    final downed = isCurrent
        ? schedaAttivaCaduta
        : readBoolValue(schedePersonaggio[index]['personaggioCaduto']) ||
              sheetCurrentHpForDeathAt(index) <= 0;
    token.addAll(_fightVitalsAt(index));
    token['friendlyFireDowned'] =
        readIntValue(token['currentHp']) <= 0 &&
        schedePersonaggio[index]['friendlyFireDowned'] == true;
    token['currentOculum'] = sheetCurrentOculumForDeathAt(index);
    token['maxOculum'] = sheetMaxOculumForDeathAt(index);
    token['will'] = sheetWillForDeathAt(index);
    token['materia'] = sheetMateriaForDeathAt(index);
    token['faunaPublic'] =
        schedaJsonAt(index)['faunaPublic'] ?? const <String, dynamic>{};
    token['precisionBodyParts'] =
        schedaJsonAt(index)['precisionBodyParts'] ?? const [];
    token['deathWounds'] = isCurrent
        ? feriteMorte
        : readIntValue(
            schedePersonaggio[index]['feriteMorte'],
          ).clamp(0, deathWoundLimit).toInt();
    token['vitalWills'] = isCurrent
        ? volontaVitale
        : readIntValue(
            schedePersonaggio[index]['volontaVitale'],
          ).clamp(0, vitalWillLimit).toInt();
    if (token['scostuNonLethalDowned'] == true &&
        readIntValue(token['currentHp']) > 1 &&
        !downed) {
      token.remove('scostuDeferredDefeat');
      token.remove('scostuNonLethalDowned');
    }
    if (_isPosteaWolf(token) &&
        (downed || token['summonExpired'] == true)) {
      _retirePosteaWolf(token);
      return;
    }
    token['downed'] = downed || token['scostuNonLethalDowned'] == true;
    if (oculumCombatConfirmedDeath(
      hp: readIntValue(token['currentHp']),
      deathWounds: readIntValue(token['deathWounds']),
    )) {
      token['status'] = 'dead';
      token['automaticDeath'] = true;
      token['downed'] = false;
      confirmCombatDeathMetadata(token);
      generateMonsterLootForDeath(index);
      resolveBunnysDeathHealing(index, token);
      resolveAculotideDeath(index, token);
    } else if (readIntValue(token['currentHp']) > 0 &&
        readBoolValue(token['automaticDeath'])) {
      token['automaticDeath'] = false;
      token['downed'] = false;
      token['status'] = 'ready';
    } else if (!masterInitiativeTokenIsDead(token) &&
        token['status'] != 'fled') {
      // Syncing vitals is not a new round. Incapacitation still takes priority.
      if (token['downed'] == true) {
        token['status'] = 'downed';
      } else if (!const {'acted', 'skipped', 'active'}.contains(token['status'])) {
        token['status'] = 'ready';
      }
    }
    if (readIntValue(token['currentHp']) > 0 &&
        !masterInitiativeTokenIsDead(token)) {
      token.remove('balenaKnockoutFight');
      token.remove('deathPlaneId');
    }
    token['updatedAt'] = DateTime.now().toIso8601String();
  }

  void syncCurrentSheetDeathStateToInitiative() {
    syncMasterInitiativeTokenDeathFromSheet(schedaCorrente);
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void segnaSchedaAttivaCaduta({
    bool voluntary = false,
    bool friendlyFire = false,
    bool training = false,
  }) {
    if (personaggioCaduto) return;
    personaggioCaduto = true;
    feriteMorte = 0;
    volontaVitale = 0;
    risultato = training
        ? t(
            'Sei a terra durante l’allenamento.',
            'You are down during training.',
          )
        : voluntary
        ? t('A terra per danni non letali. Nessun tiro contro la morte.',
             'Down from nonlethal damage. No death saves.')
        : friendlyFire
        ? t('Sei a terra per un colpo alleato.', 'A teammate knocked you down.')
        : t(
            'Sei a terra. Al tuo turno effettua un tiro contro la morte.',
            'You are down. Make a death save on your turn.',
          );
    aggiungiLog(risultato);
    syncCurrentSheetDeathStateToInitiative();
  }

  void controllaCadutaDopoDanno() {
    if (_breakDoppelganger()) return;
    if (friendlyFireDowned || feriteMorte >= deathWoundLimit) return;
    if (hpCorrenti() <= 0 && tryConstructLastStrength()) return;
    if (hpCorrenti() > 0 || personaggioCaduto) return;
    segnaSchedaAttivaCaduta();
  }

  void rialzaSchedaAttiva({
    bool forzaMassimo = false,
    bool scudoCritico = false,
    String? prefissoIt,
    String? prefissoEn,
  }) {
    final fullStrength = forzaMassimo || feriteMorte == 0;
    final maxHitPoints = max(1, maxHp());
    final maxOculum = max(0, oculumMassimo());
    final hp = fullStrength ? maxHitPoints : max(1, (maxHitPoints / 2).ceil());
    final requestedOculum = fullStrength
        ? maxOculum
        : max(0, (maxOculum / 2).ceil());
    final oculum = oculumGainWhileSleeping(
      requestedOculum,
      sleeping: oculumAddormentato,
    );
    final shield = max(
      0,
      volontaTotale() + (scudoCritico ? materiaTotale() : 0),
    );

    currentHpController.text = hp.toString();
    _closeLocalResurrectionDeath(schedePersonaggio[schedaCorrente]);
    applyTemporaryOculumState(
      TemporaryOculumState(
        normalCurrent: oculum,
        temporary: 0,
        rollsRemaining: 0,
      ),
    );
    impostaScudoTotale(shield);
    personaggioCaduto = false;
    schedePersonaggio[schedaCorrente].remove('friendlyFireDowned');
    schedePersonaggio[schedaCorrente].remove('trainingDowned');
    personaggioSvenuto = false;
    feriteMorte = 0;
    volontaVitale = 0;
    final strengthIt = fullStrength
        ? 'al massimo delle forze'
        : 'con meta HP e meta Oculum';
    final strengthEn = fullStrength
        ? 'at full strength'
        : 'with half HP and half Oculum';
    risultato =
        '${prefissoIt ?? ''}Ti rialzi $strengthIt. Scudo ${scudoCritico ? '${volontaTotale()} Volonta + ${materiaTotale()} Materia' : '${volontaTotale()} Volonta'}.';
    aggiungiLog(
      '${prefissoIt ?? ''}${t('Ti rialzi', 'You rise')} $strengthIt.',
    );
    if (prefissoEn != null && linguaInglese) {
      risultato =
          '$prefissoEn${t('You rise', 'You rise')} $strengthEn. ${t('Shield', 'Shield')} ${scudoCritico ? '${volontaTotale()} Will + ${materiaTotale()} Materia' : '${volontaTotale()} Will'}.';
    }
    salvaSchedaCorrenteInMemoria();
    syncCurrentSheetDeathStateToInitiative();
  }

  void effettuaTiroMorteSchedaAttiva() {
    if (_breakDoppelganger()) return;
    if (friendlyFireDowned || _alreadyCapturedByBandits ||
        oculumCombatConfirmedDeath(
          hp: hpCorrenti(),
          deathWounds: feriteMorte,
        )) {
      return;
    }
    if (!schedaAttivaCaduta) {
      updateOculumHomeUi(() {
        risultato = t(
          'Il personaggio non e a terra.',
          'The character is not down.',
        );
        aggiungiLog(risultato);
      });
      return;
    }

    final roll = tiraD20();
    registerValidRoll();
    final difficulty = difficoltaTiro();
    final total = roll + modificatoreDifficoltaTiro(difficulty: difficulty);
    final rollText = difficulty == 0
        ? '1d20=$roll'
        : '1d20=$roll${signedRollPart(modificatoreDifficoltaTiro(difficulty: difficulty))}=$total (DT ${signedRollPart(difficulty)})';
    updateOculumHomeUi(() {
      final expText = applicaEsperienzaFlat(
        oculumRollExperienceGain(
          naturalRoll: roll,
          faces: 20,
          rollSucceeded: roll == 20 || total >= 10,
        ),
        motivo: t('Tiro superato', 'Successful roll'),
      );
      dadoMostrato = rollText;
      dadoMostratoFacce = 20;
      tiroCriticoUno = roll == 1;
      tiroCriticoVenti = roll == 20;
      if (roll == 20) {
        rialzaSchedaAttiva(
          forzaMassimo: true,
          scudoCritico: true,
          prefissoIt: '20 critico. ',
          prefissoEn: 'Critical 20. ',
        );
      } else if (total >= 10) {
        volontaVitale = min(vitalWillLimit, volontaVitale + 1);
        risultato =
            'Tiro contro la morte: $rollText, successo. Volonta Vitale $volontaVitale/$vitalWillLimit.';
        if (volontaVitale >= vitalWillLimit) {
          rialzaSchedaAttiva(prefissoIt: 'Tre Volonta Vitale. ');
        } else {
          aggiungiLog(risultato);
          salvaSchedaCorrenteInMemoria();
          syncCurrentSheetDeathStateToInitiative();
        }
      } else {
        final newlyDead = feriteMorte == deathWoundLimit - 1;
        feriteMorte = min(deathWoundLimit, feriteMorte + 1);
        risultato =
            'Tiro contro la morte: $rollText${roll == 1 ? ' critico negativo' : ''}. Ferite $feriteMorte/$deathWoundLimit.';
        if (feriteMorte >= deathWoundLimit) {
          personaggioCaduto = false;
          if (newlyDead) {
            _recordLocalResurrectionDeath(schedePersonaggio[schedaCorrente]);
          }
          risultato =
              'Tiro contro la morte: terza Ferita. Il personaggio e morto.';
          segnaFallenEyeMortoDaScheda(schedePersonaggio[schedaCorrente]);
          generateMonsterLootForDeath(schedaCorrente);
        }
        aggiungiLog(risultato);
        salvaSchedaCorrenteInMemoria();
        syncCurrentSheetDeathStateToInitiative();
      }
      if (expText.isNotEmpty) {
        risultato += expText;
        aggiungiLog(expText.trim());
      }
    });
    mostraDadoCentrale(
      valore: rollText,
      criticoUno: roll == 1,
      criticoVenti: roll == 20,
    );
    programmaSalvataggio();
    sendRealtimeHpChanged();
  }

  void normalizeMasterInitiativeDeathState(Map<String, dynamic> token) {
    token['deathWounds'] = readIntValue(
      token['deathWounds'],
    ).clamp(0, deathWoundLimit).toInt();
    token['vitalWills'] = readIntValue(
      token['vitalWills'],
    ).clamp(0, vitalWillLimit).toInt();
    token['currentHp'] = max(0, readIntValue(token['currentHp'], fallback: 1));
    token['maxHp'] = max(
      1,
      readIntValue(
        token['maxHp'],
        fallback: readIntValue(token['currentHp'], fallback: 1),
      ),
    );
    token['currentOculum'] = max(0, readIntValue(token['currentOculum']));
    token['maxOculum'] = max(0, readIntValue(token['maxOculum']));
    token['shield'] = max(0, readIntValue(token['shield']));
    token['will'] = max(0, readIntValue(token['will']));
    token['materia'] = max(0, readIntValue(token['materia']));
    final markedDown =
        readBoolValue(token['downed']) ||
        '${token['status'] ?? ''}' == 'downed';
    token['downed'] = markedDown;
    if (markedDown && !masterInitiativeTokenIsDead(token)) {
      token['status'] = 'downed';
    }
  }

  void applyMasterInitiativeTokenVitalsToSource(Map<String, dynamic> token) {
    if (isVentusCoreToken(token)) {
      syncVentusCoreLife(token);
      return;
    }
    if (_isPosteaWolf(token) && !_posteaStillFighting(token)) {
      _retirePosteaWolf(token);
      return;
    }
    resolveLavastrelloNestDestroyed(token);
    confirmCombatDeathMetadata(token);
    final hp = max(0, readIntValue(token['currentHp']));
    if (hp > 0 && token['status'] != 'dead') {
      token.remove('balenaKnockoutFight');
      token.remove('deathPlaneId');
    }
    final index = masterInitiativeSheetIndexForToken(token);
    if (index < 0) return;

    final downed = masterInitiativeTokenIsDowned(token);
    final sheet = schedePersonaggio[index];
    if (hp > 0 && token['status'] != 'dead') {
      _closeLocalResurrectionDeath(token);
      _closeLocalResurrectionDeath(sheet);
    }
    if (token['status'] == 'dead') {
      generateMonsterLootForDeath(index);
      resolveBunnysDeathHealing(index, token);
      resolveAculotideDeath(index, token);
    }
    final oculum = max(0, readIntValue(token['currentOculum']));
    final previousShield = sheetNormalShieldAt(index);
    final shield = max(
      0,
      readIntValue(token['shield'], fallback: previousShield),
    );
    final temporaryHp = readIntValue(
      token['hpTemp'],
    ).clamp(0, oculumTemporaryHpLimit).toInt();
    final wounds = readIntValue(
      token['deathWounds'],
    ).clamp(0, deathWoundLimit).toInt();
    final vital = readIntValue(
      token['vitalWills'],
    ).clamp(0, vitalWillLimit).toInt();

    sheet['currentHp'] = '$hp';
    sheet['currentOculum'] = '$oculum';
    if (index != schedaCorrente && shield != previousShield) {
      final bonus = _storedShieldBonus(sheet);
      // Spend the automatic reserve first, just as impostaScudoTotale does.
      final manual = readIntValue(
        sheet['scudo'],
      ).clamp(max(0, shield - bonus), shield - min(0, bonus));
      sheet['scudo'] = '$manual';
      sheet['scudoBonusConsumati'] = max(0, manual + bonus - shield);
    }
    sheet['hpTemp'] = '$temporaryHp';
    sheet['personaggioCaduto'] = downed;
    sheet['friendlyFireDowned'] =
        hp <= 0 && token['friendlyFireDowned'] == true;
    sheet['feriteMorte'] = wounds;
    sheet['volontaVitale'] = vital;
    final outcomeIt = '${token['realtimeDeathOutcomeIt'] ?? ''}'.trim();
    final outcomeEn = '${token['realtimeDeathOutcomeEn'] ?? ''}'.trim();
    if (outcomeIt.isNotEmpty) sheet['realtimeDeathOutcomeIt'] = outcomeIt;
    if (outcomeEn.isNotEmpty) sheet['realtimeDeathOutcomeEn'] = outcomeEn;
    final outcomeAt = '${token['realtimeDeathOutcomeAt'] ?? ''}'.trim();
    if (outcomeAt.isNotEmpty) sheet['realtimeDeathOutcomeAt'] = outcomeAt;

    if (index == schedaCorrente) {
      currentHpController.text = '$hp';
      applyTemporaryOculumState(
        TemporaryOculumState(
          normalCurrent: oculum,
          temporary: 0,
          rollsRemaining: 0,
        ),
      );
      hpTempController.text = '$temporaryHp';
      impostaScudoTotale(shield);
      personaggioCaduto = downed;
      feriteMorte = wounds;
      volontaVitale = vital;
      salvaSchedaCorrenteInMemoria();
    }
    sendRealtimeMasterDeathPatchToOwner(index, token);
  }

  void reviveMasterInitiativeToken(
    Map<String, dynamic> token, {
    bool forceFull = false,
    bool criticalShield = false,
    bool assisted = false,
    String? prefixIt,
    String? prefixEn,
  }) {
    final fullStrength = forceFull || readIntValue(token['deathWounds']) == 0;
    final maxHp = max(1, readIntValue(token['maxHp'], fallback: 1));
    final maxOculum = max(0, readIntValue(token['maxOculum']));
    final will = max(0, readIntValue(token['will']));
    final materia = max(0, readIntValue(token['materia']));
    token['currentHp'] = fullStrength ? maxHp : max(1, (maxHp / 2).ceil());
    token['currentOculum'] = fullStrength
        ? maxOculum
        : max(0, (maxOculum / 2).ceil());
    token['shield'] = will + (criticalShield ? materia : 0);
    final grantedTemporaryHp = assisted ? assistedReviveTemporaryHp(token) : 0;
    if (grantedTemporaryHp > 0) {
      token['hpTemp'] = max(readIntValue(token['hpTemp']), grantedTemporaryHp);
    }
    token['deathWounds'] = 0;
    token['friendlyFireDowned'] = false;
    token.remove('scostuNonLethalDowned');
    token.remove('scostuDeferredDefeat');
    token['vitalWills'] = 0;
    token['downed'] = false;
    token['status'] = 'ready';
    final name = '${token['name'] ?? '???'}';
    final strengthIt = fullStrength ? 'al massimo delle forze' : 'con meta HP';
    final strengthEn = fullStrength ? 'at full strength' : 'with half HP';
    final temporaryIt = grantedTemporaryHp > 0
        ? ' +$grantedTemporaryHp HP temporanei.'
        : '';
    final temporaryEn = grantedTemporaryHp > 0
        ? ' +$grantedTemporaryHp temporary HP.'
        : '';
    final resultIt =
        '${prefixIt ?? ''}$name si rialza $strengthIt. Scudo ${token['shield']}.$temporaryIt';
    final resultEn =
        '${prefixEn ?? ''}$name rises $strengthEn. Shield ${token['shield']}.$temporaryEn';
    setMasterInitiativeDeathOutcome(
      token,
      italian: resultIt,
      english: resultEn,
    );
    token['updatedAt'] = DateTime.now().toIso8601String();
    applyMasterInitiativeTokenVitalsToSource(token);
    risultato = resultIt;
    aggiungiLog(
      '${prefixIt ?? ''}$name ${t('si rialza', 'rises')} $strengthIt.',
    );
    if (linguaInglese && prefixEn != null) {
      risultato = resultEn;
    }
  }

  void resolveMasterInitiativeDeathSaveInPlace(Map<String, dynamic> token) {
    if (!masterInitiativeTokenIsDowned(token) ||
        token['scostuNonLethalDowned'] == true ||
        token['friendlyFireDowned'] == true) {
      return;
    }
    final roll = tiraD20();
    final difficulty = readIntValue(token['rollDifficulty']);
    final total = roll + modificatoreDifficoltaTiro(difficulty: difficulty);
    final rollText = difficulty == 0
        ? '1d20=$roll'
        : '1d20=$roll${signedRollPart(modificatoreDifficoltaTiro(difficulty: difficulty))}=$total (DT ${signedRollPart(difficulty)})';
    final name = '${token['name'] ?? '???'}';
    if (roll == 20) {
      reviveMasterInitiativeToken(
        token,
        forceFull: true,
        criticalShield: true,
        prefixIt: 'Tiro contro la morte 20 critico. ',
        prefixEn: 'Critical 20 death save. ',
      );
      return;
    }
    if (total >= 10) {
      token['vitalWills'] = min(
        vitalWillLimit,
        readIntValue(token['vitalWills']) + 1,
      );
      risultato =
          'Tiro contro la morte di $name: $rollText, successo. Volonta Vitale ${token['vitalWills']}/$vitalWillLimit.';
      if (readIntValue(token['vitalWills']) >= vitalWillLimit) {
        reviveMasterInitiativeToken(
          token,
          prefixIt: 'Tre Volonta Vitale. ',
          prefixEn: 'Three Vital Wills. ',
        );
      } else {
        final outcomeIt =
            'Tiro contro la morte di $name: $rollText, successo. Volonta Vitale ${token['vitalWills']}/$vitalWillLimit.';
        final outcomeEn =
            '$name death save: $rollText, success. Vital Will ${token['vitalWills']}/$vitalWillLimit.';
        setMasterInitiativeDeathOutcome(
          token,
          italian: outcomeIt,
          english: outcomeEn,
        );
        risultato = linguaInglese ? outcomeEn : outcomeIt;
        aggiungiLog(risultato);
        applyMasterInitiativeTokenVitalsToSource(token);
      }
      return;
    }

    token['deathWounds'] = min(
      deathWoundLimit,
      readIntValue(token['deathWounds']) + 1,
    );
    final wounds = readIntValue(token['deathWounds']);
    if (wounds >= deathWoundLimit) {
      token['downed'] = false;
      token['status'] = 'dead';
      _recordLocalResurrectionTokenDeath(token);
      risultato =
          'Tiro contro la morte di $name: $rollText. Terza Ferita: morto.';
    } else {
      risultato =
          'Tiro contro la morte di $name: $rollText${roll == 1 ? ' critico negativo' : ''}. Ferite $wounds/$deathWoundLimit.';
    }
    setMasterInitiativeDeathOutcome(
      token,
      italian: risultato,
      english: wounds >= deathWoundLimit
          ? '$name death save: $rollText. Third Wound: dead.'
          : '$name death save: $rollText${roll == 1 ? ' critical failure' : ''}. Wounds $wounds/$deathWoundLimit.',
    );
    token['updatedAt'] = DateTime.now().toIso8601String();
    aggiungiLog(risultato);
    applyMasterInitiativeTokenVitalsToSource(token);
    if (wounds >= deathWoundLimit) {
      final sheetIndex = masterInitiativeSheetIndexForToken(token);
      if (sheetIndex >= 0) {
        segnaFallenEyeMortoDaScheda(schedePersonaggio[sheetIndex]);
      }
    }
  }

  void tryRaiseMasterInitiativeCompanion(int targetIndex) {
    if (targetIndex < 0 || targetIndex >= masterInitiativeTokens.length) return;
    if (masterInitiativeTokens.isEmpty) return;

    updateOculumHomeUi(() {
      normalizeMasterInitiativeTokens();
      if (targetIndex >= masterInitiativeTokens.length) return;
      final target = masterInitiativeTokens[targetIndex];
      if (!masterInitiativeTokenIsDowned(target)) {
        risultato = t(
          'Questo partecipante non e a terra.',
          'This participant is not down.',
        );
        aggiungiLog(risultato);
        return;
      }

      final activeIndex = masterInitiativeActiveIndex
          .clamp(0, masterInitiativeTokens.length - 1)
          .toInt();
      final helper = masterInitiativeTokens[activeIndex];
      if (!masterInitiativeTokenCanAct(helper) ||
          '${helper['side'] ?? 'ally'}' == 'enemy' ||
          masterInitiativeActionUsed(helper)) {
        risultato = t(
          'Per rialzare un compagno serve un alleato con azione pronta nel turno attivo.',
          'Raising a companion needs an ally with an available action in the active turn.',
        );
        aggiungiLog(risultato);
        return;
      }

      final roll = tiraD20();
      final difficulty = readIntValue(helper['rollDifficulty']);
      final total = roll + modificatoreDifficoltaTiro(difficulty: difficulty);
      final rollText = difficulty == 0
          ? '1d20=$roll'
          : '1d20=$roll${signedRollPart(modificatoreDifficoltaTiro(difficulty: difficulty))}=$total (DT ${signedRollPart(difficulty)})';
      helper['actionUsed'] = true;
      helper['updatedAt'] = DateTime.now().toIso8601String();
      dadoMostrato = rollText;
      dadoMostratoFacce = 20;
      tiroCriticoUno = roll == 1;
      tiroCriticoVenti = roll == 20;
      final targetName = '${target['name'] ?? '???'}';

      if (roll == 1) {
        if (target['friendlyFireDowned'] == true ||
            target['scostuNonLethalDowned'] == true) {
          aggiungiLog(
            t('Il compagno rimane a terra.', 'Your companion stays down.'),
          );
          return;
        }
        target['deathWounds'] = min(
          deathWoundLimit,
          readIntValue(target['deathWounds']) + 1,
        );
        if (readIntValue(target['deathWounds']) >= deathWoundLimit) {
          target['downed'] = false;
          target['status'] = 'dead';
          _recordLocalResurrectionTokenDeath(target);
          risultato =
              'Rialza compagno: 1 critico. $targetName riceve la terza Ferita e muore.';
        } else {
          risultato =
              'Rialza compagno: 1 critico. $targetName riceve una Ferita (${target['deathWounds']}/$deathWoundLimit).';
        }
        setMasterInitiativeDeathOutcome(
          target,
          italian: risultato,
          english: readIntValue(target['deathWounds']) >= deathWoundLimit
              ? 'Raise companion: critical 1. $targetName receives the third Wound and dies.'
              : 'Raise companion: critical 1. $targetName receives a Wound (${target['deathWounds']}/$deathWoundLimit).',
        );
        aggiungiLog(risultato);
        applyMasterInitiativeTokenVitalsToSource(target);
        if (readIntValue(target['deathWounds']) >= deathWoundLimit) {
          final sheetIndex = masterInitiativeSheetIndexForToken(target);
          if (sheetIndex >= 0) {
            segnaFallenEyeMortoDaScheda(schedePersonaggio[sheetIndex]);
          }
        }
      } else if (roll == 20 || total >= 20) {
        reviveMasterInitiativeToken(
          target,
          forceFull: true,
          criticalShield: true,
          assisted: true,
          prefixIt: 'Rialza compagno $rollText. ',
          prefixEn: 'Raise companion $rollText. ',
        );
      } else if (total <= 7) {
        risultato =
            'Rialza compagno: $rollText. Nessun effetto su $targetName.';
        setMasterInitiativeDeathOutcome(
          target,
          italian: risultato,
          english: 'Raise companion: $rollText. No effect on $targetName.',
        );
        aggiungiLog(risultato);
        applyMasterInitiativeTokenVitalsToSource(target);
      } else if (total <= 15) {
        target['vitalWills'] = min(
          vitalWillLimit,
          readIntValue(target['vitalWills']) + 1,
        );
        if (readIntValue(target['vitalWills']) >= vitalWillLimit) {
          reviveMasterInitiativeToken(
            target,
            assisted: true,
            prefixIt: 'Rialza compagno $rollText. ',
            prefixEn: 'Raise companion $rollText. ',
          );
        } else {
          risultato =
              'Rialza compagno: $rollText. $targetName riceve 1 Volonta Vitale (${target['vitalWills']}/$vitalWillLimit).';
          setMasterInitiativeDeathOutcome(
            target,
            italian: risultato,
            english:
                'Raise companion: $rollText. $targetName receives 1 Vital Will (${target['vitalWills']}/$vitalWillLimit).',
          );
          aggiungiLog(risultato);
          applyMasterInitiativeTokenVitalsToSource(target);
        }
      } else if (total <= 19) {
        target['vitalWills'] = min(
          vitalWillLimit,
          readIntValue(target['vitalWills']) + 2,
        );
        if (readIntValue(target['vitalWills']) >= vitalWillLimit) {
          reviveMasterInitiativeToken(
            target,
            assisted: true,
            prefixIt: 'Rialza compagno $rollText. ',
            prefixEn: 'Raise companion $rollText. ',
          );
        } else {
          risultato =
              'Rialza compagno: $rollText. $targetName riceve 2 Volonta Vitale (${target['vitalWills']}/$vitalWillLimit).';
          setMasterInitiativeDeathOutcome(
            target,
            italian: risultato,
            english:
                'Raise companion: $rollText. $targetName receives 2 Vital Wills (${target['vitalWills']}/$vitalWillLimit).',
          );
          aggiungiLog(risultato);
          applyMasterInitiativeTokenVitalsToSource(target);
        }
      } else {
        reviveMasterInitiativeToken(
          target,
          forceFull: true,
          criticalShield: true,
          assisted: true,
          prefixIt: 'Rialza compagno $rollText. ',
          prefixEn: 'Raise companion $rollText. ',
        );
      }
    });

    mostraDadoCentrale(
      valore: dadoMostrato,
      criticoUno: tiroCriticoUno,
      criticoVenti: tiroCriticoVenti,
    );
    programmaSalvataggio();
    sendRealtimeInitiativeSnapshotIfPublished();
  }
}
