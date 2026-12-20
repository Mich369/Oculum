part of '../../main.dart';

const _nonLethalAttackKey = 'nonLethalAttack';
const _nonLethalManualKey = 'nonLethalManual';
const _granD100Key = 'granAccidentD100';
const _granChanceKey = 'granAccidentChance';
const _granLevelKey = 'granAttackLevel';
const _delayedIntentKey = 'damageIntent';

/// Only levels the victim has *above* this particular attacker reduce risk.
/// Unknown levels in historical packets must not turn a foe into level zero.
int oculumGranAccidentChance({
  required int? attackerLevel,
  required int? victimLevel,
}) {
  if (attackerLevel == null ||
      victimLevel == null ||
      attackerLevel < 0 ||
      victimLevel < 0) {
    return 60;
  }
  return 60 - 10 * (victimLevel - attackerLevel).clamp(0, 6);
}

bool oculumIsGranScostumato(String id) =>
    id == 'granscostumato' ||
    id == 'granscostumato_empatico' ||
    id == 'granscostumato_elite';

bool oculumScostuCannotKill(String id) =>
    id == 'scostubanditi' ||
    id == 'scostubanditi_empatico' ||
    oculumIsBanditLookout(id) ||
    oculumIsErratoBandit(id);

enum OculumHitFate { normal, knockout, captured, accident }

/// A flag on an ordinary attack may only make it safer. Hostile bandits have
/// their own rules, independent of the attacker's preference. No damage roll
/// controls a critical, a shield break, or a death save.
class OculumHitIntent {
  const OculumHitIntent({
    this.monsterId = '',
    this.attackerLevel,
    this.victimLevel,
    this.nonLethal = false,
    this.friendly = false,
    this.training = false,
  });
  final String monsterId;
  final int? attackerLevel, victimLevel;
  int get chance => accidentPossible
      ? oculumGranAccidentChance(
          attackerLevel: attackerLevel,
          victimLevel: victimLevel,
        )
      : 0;
  final bool nonLethal, friendly, training;
  bool get bandit =>
      oculumScostuCannotKill(monsterId) || oculumIsGranScostumato(monsterId);
  bool get protectedHit => training || friendly || nonLethal || bandit;
  bool get accidentPossible =>
      !training && !friendly && oculumIsGranScostumato(monsterId);

  OculumHitFate resolve({
    required int before,
    required int after,
    required int Function() rollD100,
    bool alreadyCaptured = false,
  }) {
    if (!protectedHit || before <= 0 || after > 0) {
      return OculumHitFate.normal;
    }
    if (training || friendly || !bandit) return OculumHitFate.knockout;
    if (chance > 0 && !alreadyCaptured) {
      final face = RangeError.checkValueInInterval(rollD100(), 1, 100, 'd100');
      if (face <= chance) return OculumHitFate.accident;
    }
    return OculumHitFate.captured;
  }

  /// Transfer only the resolved damage flags to a delayed effect. Never take
  /// a victim's own attack or manual-entry defaults as the source.
  Map<String, dynamic> get delayedFlags => {
    if (nonLethal) _nonLethalAttackKey: true,
    if (bandit) 'sourceMonsterBookId': monsterId,
    if (oculumIsGranScostumato(monsterId) && attackerLevel != null)
      _granLevelKey: attackerLevel,
    if (friendly) 'friendlyFire': true,
    if (training) 'nonLethalTraining': true,
  };
}

extension _OculumDamageIntent on _OculumHomePageState {
  bool _savedDamageIntent({bool manual = false}) =>
      schedaCorrente >= 0 &&
      schedaCorrente < schedePersonaggio.length &&
      (!manual && _posteaWolfActiveSheet ||
          schedePersonaggio[schedaCorrente][manual
                  ? _nonLethalManualKey
                  : _nonLethalAttackKey] ==
              true);

  void _rememberDamageIntent(bool value, {bool manual = false}) {
    if (schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length ||
        value == _savedDamageIntent(manual: manual)) {
      return;
    }
    final key = manual ? _nonLethalManualKey : _nonLethalAttackKey;
    updateOculumHomeUi(() => schedePersonaggio[schedaCorrente][key] = value);
    programmaSalvataggio(invalidateCaches: false);
  }

  String? _outgoingHitLock(String monsterId) {
    if (isNonLethalTrainingForSheet(encounterId: onlineCombatEncounterId)) {
      return t(
        'Allenamento · Solo danni non letali.',
        'Training · Nonlethal damage only.',
      );
    }
    if (_posteaWolfActiveSheet) {
      return t(
        'Lupo meccanico · Morso non letale.',
        'Mechanical wolf · Nonlethal bite.',
      );
    }
    if (oculumScostuCannotKill(monsterId)) {
      return t(
        'Scostubanditi · I colpi non uccidono.',
        'Scostubandits · Hits never kill.',
      );
    }
    if (oculumIsGranScostumato(monsterId)) {
      return t(
        'Gran Scostumato · Morte accidentale al KO. Dal 60% togli 10 punti per ogni livello in più dell’avversario, fino a zero.',
        'Gran Scostumato · At 0 HP, 60% accidental death risk, minus 10 points per level above the attacker, down to zero.',
      );
    }
    return null;
  }

  Widget _damageSelector({required bool manual}) {
    final tag = sheetTagAt(schedaCorrente);
    return OculumDamageModeControl(
      key: ValueKey(manual ? 'sheet-manual-mode' : 'sheet-attack-mode'),
      nonLethal: _savedDamageIntent(manual: manual),
      label: manual
          ? t('Danno annotato', 'Damage taken manually')
          : t('I miei attacchi', 'My attacks'),
      english: t('it', 'en') == 'en',
      lock: manual ? null : _outgoingHitLock(faunaCurrentMonsterId),
      onChanged: (v) {
        if (mounted && tag == sheetTagAt(schedaCorrente)) {
          _rememberDamageIntent(v, manual: manual);
        }
      },
    );
  }

  // Local source sheets and the fight roster can restore the family for
  // older senders which did not include monster IDs on automatic bursts.
  String _damageMonsterId(Map? request, String fallback) {
    if (request == null) return fallback;
    final source = '${request['sourceTag'] ?? ''}';
    if (source.isNotEmpty) {
      final i = localSheetIndexForOculumTag(source);
      if (i >= 0) {
        if (_isPosteaWolf(schedePersonaggio[i])) return oculumPosteaWolfKind;
        final id = '${schedePersonaggio[i]['monsterBookSourceId'] ?? ''}';
        if (id.isNotEmpty) return id;
      }
      final bearer = onlineCombatTokens()
          .where((token) => combatTokenMatchesSheet(token, source))
          .firstOrNull;
      if (bearer != null) {
        if (_isPosteaWolf(bearer)) return oculumPosteaWolfKind;
        final id = monsterBookIdForCombatToken(bearer);
        if (id.isNotEmpty) return id;
      }
    }
    final id = '${request['sourceMonsterBookId'] ?? ''}';
    return id.isEmpty ? fallback : id;
  }

  int? _granSourceLevel(Map? request) {
    final stored = int.tryParse('${request?[_granLevelKey]}');
    if (stored != null && stored >= 0) return stored;
    final tag = '${request?['sourceTag'] ?? ''}';
    if (tag.isNotEmpty) {
      final i = localSheetIndexForOculumTag(tag);
      if (i >= 0 && schedePersonaggio[i]['livello'] != null) {
        return readIntValue(schedePersonaggio[i]['livello']);
      }
      final bearer = onlineCombatTokens()
          .where((token) => combatTokenMatchesSheet(token, tag))
          .firstOrNull;
      if (bearer != null && (bearer['level'] ?? bearer['livello']) != null) {
        return masterInitiativeTokenLevel(bearer);
      }
    }
    return request?['faunaBurst'] == true
        ? null
        : int.tryParse('${request?['level']}');
  }

  OculumHitIntent _damageRule(
    Map? request, {
    String fallback = '',
    bool friendly = false,
    bool training = false,
    bool declared = false,
  }) {
    final id = _damageMonsterId(request, fallback);
    // An explicit choice belongs to the declared blow and survives a change
    // of sheet or of preferences while a defender is considering a reaction.
    final tag = '${request?['sourceTag'] ?? ''}';
    final i =
        request != null &&
            !request.containsKey(_nonLethalAttackKey) &&
            tag.isNotEmpty
        ? localSheetIndexForOculumTag(tag)
        : -1;
    return OculumHitIntent(
      monsterId: id,
      attackerLevel: oculumIsGranScostumato(id)
          ? _granSourceLevel(request)
          : null,
      victimLevel: oculumIsGranScostumato(id)
          ? leggiNumero(livelloController)
          : null,
      friendly: friendly || request?['friendlyFire'] == true,
      training: training || request?['nonLethalTraining'] == true,
      nonLethal:
          id == oculumPosteaWolfKind ||
          declared ||
          request?[_nonLethalAttackKey] == true ||
          request?['faunaNonLethal'] == true ||
          i >= 0 && schedePersonaggio[i][_nonLethalAttackKey] == true,
    );
  }

  int _scostuTheftPercent(String id, int fallback) {
    // The base Gran has no theft rule. Empathic variants, Erratos and
    // ordinary bandits keep the theft data printed in their own entries.
    if (id == 'granscostumato' || id == 'granscostumato_elite') return 0;
    final value = monsterBookEntryById(id)?.encounterRules['robberyPercent'];
    return readIntValue(value, fallback: fallback).clamp(0, 100);
  }

  // Some abilities subtract Life directly without a shield or defence roll.
  // All of them still share the same KO rules and one accident per target.
  void _resolveDirectLifeLoss(
    int before,
    OculumHitIntent intent, {
    Map<String, dynamic>? request,
    String? packetId,
  }) {
    if (before <= 0 || hpCorrenti() > 0) return;
    final fate = intent.resolve(
      before: before,
      after: hpCorrenti(),
      alreadyCaptured: _alreadyCapturedByBandits,
      rollD100: () => _granAccidentRoll(request, packetId, intent.chance),
    );
    switch (fate) {
      case OculumHitFate.normal:
        return;
      case OculumHitFate.knockout:
        resolveFriendlyFireKnockout(
          training: intent.training,
          voluntary: !intent.training && !intent.friendly,
        );
      case OculumHitFate.captured:
        currentHpController.text = '1';
        scostuNonLethalDefeat(
          banditSourceId: intent.monsterId,
          robberyPercent: _scostuTheftPercent(intent.monsterId, 75),
        );
        syncCurrentSheetDeathStateToInitiative();
      case OculumHitFate.accident:
        _confirmGranAccident();
    }
  }

  OculumHitIntent _effectDamageIntent(
    Map<String, dynamic>? request,
    bool friendly,
  ) => _damageRule(
    request,
    friendly: friendly,
    training:
        request != null &&
        isNonLethalTrainingForSheet(
          encounterId: request['encounterId']?.toString(),
        ),
  );

  OculumHitIntent _delayedDamageIntent(Map details) {
    final raw = details[_delayedIntentKey];
    return _damageRule(
      raw is Map ? raw : null,
      friendly: details['friendlyFire'] == true,
      training: raw is Map && isNonLethalTrainingForSheet(),
    );
  }

  bool get _alreadyCapturedByBandits {
    if (schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length ||
        hpCorrenti() > 1) {
      return false;
    }
    final tag = sheetTagAt(schedaCorrente);
    return onlineCombatTokens().any(
      (t) =>
          combatTokenMatchesSheet(t, tag) && t['scostuNonLethalDowned'] == true,
    );
  }

  int _granAccidentRoll(
    Map<String, dynamic>? request,
    String? packetId,
    int chance,
  ) {
    final event =
        '${request?['attackGroupId'] ?? request?['id'] ?? packetId ?? ''}';
    final key = jsonEncode([
      onlineCombatEncounterId,
      event,
      sheetTagAt(schedaCorrente),
    ]);
    final seen = Map<String, dynamic>.from(
      (planarState['granAccidentRolls'] as Map?) ?? const {},
    );
    final old = readIntValue(seen[key]);
    final result = event.isNotEmpty && old >= 1 && old <= 100
        ? old
        : Random.secure().nextInt(100) + 1;
    if (event.isNotEmpty) {
      seen[key] = result;
      while (seen.length > 128) {
        seen.remove(seen.keys.first);
      }
      planarState['granAccidentRolls'] = seen;
    }
    if (request != null) {
      request[_granD100Key] = result;
      request[_granChanceKey] = chance;
    }
    _logGranAccidentRoll(result, chance);
    return result;
  }

  void _logGranAccidentRoll(int face, int chance) {
    final text = face <= chance
        ? t('morte accidentale', 'accidental death')
        : t('KO, resta 1 Vita', 'knockout, 1 HP left');
    aggiungiLog('[Gran Scostumato] d100 · $face/100 · $chance% · $text.');
  }

  // The target has already resolved its own fall. Accept a matching reply
  // only on the ordinary, authenticated defence path. No second die on the
  // attacker's device and no currency/loot credit on another owner.
  void _acceptBanditReceipt(
    Map<String, dynamic> request,
    Map<String, dynamic> reply,
    Map receipt,
  ) {
    final captured = reply['banditCaptured'] == true;
    final face = readIntValue(reply[_granD100Key]);
    if ((!captured && face == 0) ||
        _friendlyFireFor(request).friendly ||
        receipt['pawnPending'] == true ||
        request['outcome'] == 'avoided') {
      return;
    }
    final source = _damageMonsterId(request, '');
    final gran = oculumIsGranScostumato(source);
    if (!gran && !oculumScostuCannotKill(source)) return;
    final targetTag = '${request['targetTag'] ?? ''}';
    if (targetTag.isEmpty ||
        isNonLethalTrainingForSheet(
          encounterId: request['encounterId']?.toString(),
          participantTag: targetTag,
        )) {
      return;
    }
    final token = onlineCombatTokens()
        .where((t) => combatTokenMatchesSheet(t, targetTag))
        .firstOrNull;
    final targetLevel =
        token != null && (token['level'] ?? token['livello']) != null
        ? masterInitiativeTokenLevel(token)
        : null;
    final threshold = oculumGranAccidentChance(
      attackerLevel: _granSourceLevel(request),
      victimLevel: targetLevel,
    );
    if (gran && face != 0) {
      final chance = readIntValue(reply[_granChanceKey]);
      if (face < 1 ||
          face > 100 ||
          chance < 10 ||
          chance > 60 ||
          chance % 10 != 0 ||
          (targetLevel != null &&
              _granSourceLevel(request) != null &&
              chance != threshold) ||
          captured != (face > chance) ||
          (!captured &&
              (receipt['targetDownedByHit'] != true ||
                  readIntValue(receipt['hpLost']) <= 0))) {
        return;
      }
      if (request[_granD100Key] != null) return;
      request[_granD100Key] = face;
      request[_granChanceKey] = chance;
      _logGranAccidentRoll(face, chance);
    } else if (face != 0 ||
        !captured ||
        (gran && targetLevel != null && threshold != 0)) {
      return;
    }
    if (!realtimeIsMasterRole) return;
    final target = masterInitiativeTokens
        .where((t) => combatTokenMatchesSheet(t, targetTag))
        .firstOrNull;
    if (target == null ||
        masterInitiativeTokenIsDead(target) ||
        target['outsideFight'] == true ||
        const {'fled', 'expired'}.contains(target['status'])) {
      return;
    }
    if (captured) {
      target.addAll({
        'scostuNonLethalDowned': true,
        'downed': true,
        if (oculumIsErratoBandit(source)) 'scostuDeferredDefeat': true,
        'status': 'downed',
        'currentHp': 1,
        'deathWounds': 0,
        'vitalWills': 0,
      });
    } else {
      target.addAll({
        'currentHp': 0,
        'deathWounds': _OculumHomeDeathRules.deathWoundLimit,
        'friendlyFireDowned': false,
        'status': 'dead',
        'automaticDeath': true,
        'downed': false,
      });
      confirmCombatDeathMetadata(target);
    }
    captureActiveMasterInitiativeGroup();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  void _confirmGranAccident() {
    if (hpCorrenti() > 0 ||
        feriteMorte >= _OculumHomeDeathRules.deathWoundLimit) {
      return;
    }
    final sheet = schedePersonaggio[schedaCorrente];
    sheet.remove('friendlyFireDowned');
    sheet.remove('trainingDowned');
    feriteMorte = _OculumHomeDeathRules.deathWoundLimit;
    volontaVitale = 0;
    personaggioCaduto = false;
    _recordLocalResurrectionDeath(sheet);
    segnaFallenEyeMortoDaScheda(sheet);
    generateMonsterLootForDeath(schedaCorrente);
    risultato = t(
      'Il Gran Scostumato ha ucciso per errore.',
      'Gran Scostumato killed by accident.',
    );
    salvaSchedaCorrenteInMemoria();
    syncCurrentSheetDeathStateToInitiative();
  }
}
