part of '../../main.dart';

final _lastMonsterChoice =
    Expando<
      ({
        _QuickSession session,
        String actor,
        String turn,
        List<String> lines,
        Set<String> targets,
      })
    >();
final _monsterSending = Expando<_QuickSession>();
const _monsterReactionId = 'eiva-monster:';

enum _MonsterMove { guard, attack, heal, buff, weaken }

class _MonsterOption {
  const _MonsterOption(
    this.move,
    this.score,
    this.reason, {
    this.target,
    this.skill,
    this.form,
    this.effect,
    this.cost = const {},
  });
  final _MonsterMove move;
  final int score;
  final String reason;
  final String? target;
  final CharacterSkill? skill;
  final CharacterSkillForm? form;
  final OculumStructuredEffect? effect;
  final Map<String, int> cost;

  _MonsterOption ranked(({int score, String reason}) result) => _MonsterOption(
    move,
    result.score,
    result.reason,
    target: target,
    skill: skill,
    form: form,
    effect: effect,
    cost: cost,
  );
}

class _MonsterResponse {
  _MonsterResponse(this.actor, this.turn);
  final String actor;
  final String turn;
  bool guard = false;
  final Set<String> assisted = {};
  Map<String, dynamic>? attack;
  final List<String> details = [];
}

extension _OculumMonsterReactions on _OculumHomePageState {
  bool get _controlsMonsterTurn {
    final connection = realtimeService;
    return _quickAuthority &&
        !realtimeUsesSameAccountMaster &&
        !activeMasterOnlyDraft &&
        !appOculumInBackground &&
        (connection == null ||
            connection.isConnected &&
                connection.authenticatedRole == 'master' &&
                masterInitiativePublished);
  }

  bool _controlledMonster(Map<String, dynamic> token) {
    if (!masterInitiativeTokenCanAct(token) ||
        masterInitiativeTokenIsTemporary(token) ||
        token['outsideFight'] == true ||
        token['encounterObject'] == true ||
        token['senkaClone'] == true ||
        token['hidden'] == true ||
        token['visible'] == false ||
        token['forgottenByBalena'] == true ||
        _isGoblinRoyalGuard(token) ||
        _isMutantRatPup(token)) {
      return false;
    }
    final tag = publicInitiativeSourceTag(token);
    final index = localSheetIndexForOculumTag(tag);
    if (tag.isEmpty ||
        index < 0 ||
        !sheetIsOwnLocalSheetAt(index) ||
        !controlsOnlineCombatSheet(tag) ||
        sheetTagAt(index) != tag ||
        campaignHasForgottenCharacter(tag) ||
        !escapeMasterControlsNpc(token)) {
      return false;
    }
    bool monster(Object? value) => const {
      'mostro',
      'monster',
      'boss',
      'miniboss',
    }.contains(oculumNormalizeText('$value').replaceAll(' ', ''));
    final wolf = _isPosteaWolf(token) || _isPosteaWolf(schedePersonaggio[index]);
    if ((wolf
            ? !_posteaWolfControlled(index, token)
            : !monster(tipoSchedaPersonaggio(index)) ||
                  token['type'] != null && !monster(token['type'])) ||
        (token['sheetTag'] ?? token['id']) != tag ||
        '${schedePersonaggio[index]['realtimeSourceSheetTag'] ?? ''}'
            .isNotEmpty) {
      return false;
    }
    if (masterInitiativeTokens
            .where((t) => publicInitiativeSourceTag(t) == tag)
            .length !=
        1) {
      return false;
    }
    // A monster lent to a player remains theirs even during a sheet change.
    return !realtimeUsers.any(
      (user) => user['role'] != 'master' && _monsterTagPresent(user, tag),
    );
  }

  bool _monsterCanSpend() =>
      hpCorrenti() > 0 &&
      !totalPowerExhausted &&
      !stat20OculumChargeActive &&
      !elementalSphereFrozen &&
      !elementalSphereSoulSeparated &&
      !hasCondition('paralisi_fato') &&
      !hasCondition('corruzione') &&
      !hasCondition('stordito') &&
      !goblinRoyalGuardActiveSheet &&
      !mutantRatPupActiveSheet &&
      !outsideFight &&
      !combatSupportTargeting &&
      executingCombatCommand == null &&
      sheetRollReview == null &&
      !activeStructuredEffects.any(
        (entry) =>
            entry['type'] == 'pending_target' ||
            entry['mode'] == 'prossima_azione',
      );

  // Never guess a price from prose. Variable skills use their legal minimum.
  // Leave equipment, sacrifice and multi-stage payments with the Master.
  Map<String, int>? _monsterPrice(CharacterSkillForm form) {
    final price = oculumCharacterSkillFormCost(form);
    if (price == null || !price.isValid(subtraits: hiddenEyeStats)) return null;
    final result = <String, int>{};
    for (final item in [price, ...price.additionalCosts]) {
      if (item.perTurn) return null;
      final resource = oculumNormalizeEffectResource(item.resource);
      if (resource == 'nessuna') continue;
      if (!const {'volonta', 'materia', 'oculum'}.contains(resource)) {
        return null;
      }
      final amount = item.variable
          ? item.minimum
          : int.tryParse(item.amountExpression.trim());
      if (amount == null || amount <= 0 || amount > 1000000) return null;
      result[resource] = (result[resource] ?? 0) + amount;
    }
    return canPayArtSkillPayments(result) ? result : null;
  }

  bool _monsterHasDefender(String tag) =>
      controlsOnlineCombatSheet(tag) ||
      realtimeService?.isConnected == true &&
          realtimeUsers.any((user) => _monsterTagPresent(user, tag));

  bool _monsterTagPresent(Map user, String tag) =>
      oculumSameSheetIdentity(user['activeSheetTag'], tag) ||
      user['localSheetTags'] is List &&
          (user['localSheetTags'] as List).any(
            (raw) => oculumSameSheetIdentity(raw, tag),
          );

  bool _monsterVisibleTarget(Map<String, dynamic> token) =>
      masterInitiativeTokenCanAct(token) &&
      !masterInitiativeTokenIsTemporary(token) &&
      token['hidden'] != true &&
      token['visible'] != false &&
      token['outsideFight'] != true &&
      token['encounterObject'] != true &&
      token['forgottenByBalena'] != true &&
      '${token['fightInstanceId'] ?? ''}'.isNotEmpty &&
      !campaignHasForgottenCharacter(onlineCombatTokenTag(token));

  bool _monsterFormFits(
    CharacterSkill skill,
    CharacterSkillForm form,
    bool fast, {
    required bool action,
  }) {
    // There is no general interpreter for narrative prerequisites. Keep
    // action-only, free, multi-stage or explicitly triggered moves manual.
    final text = oculumNormalizeText(
      [
        skill.tipo,
        skill.descrizione,
        form.tipo,
        form.descrizione,
        form.effetto,
        form.note,
      ].join(' '),
    );
    if (form.azioneGratuita ||
        RegExp(
          r'\b(open|gratuita|contrattacco|controattacco|solo se|quando|una volta)\b',
        ).hasMatch(text) ||
        (action
            ? RegExp(r'\breazion[ei]\b').hasMatch(text)
            : RegExp(
                r'\b(azione|azioni|durante il proprio turno|nel proprio turno)\b',
              ).hasMatch(text)) ||
        fast && RegExp(r'\breazione (normale|ordinaria)\b').hasMatch(text) ||
        !fast && RegExp(r'\breazione (veloce|rapida)\b').hasMatch(text)) {
      return false;
    }
    return form.cooldownStrutturato != null ||
        (form.cooldown.trim().isEmpty && skill.cooldown.trim().isEmpty);
  }

  _MonsterOption? _monsterChoose(
    Map<String, dynamic> actor, {
    required bool guarded,
    required bool another,
    required bool fast,
    bool action = false,
  }) {
    if (!_monsterCanSpend()) return null;
    final hp = hpCorrenti();
    final maximum = maxHp();
    final vulnerable = hp * 2 <= maximum;
    final team = combatParticipantTeamId(actor);
    final owner = publicInitiativeSourceTag(actor);
    final position = masterInitiativeTokens.indexOf(actor);
    if (position < 0) return null;
    // Rebuild this list after every spend, preserving initiative on ties.
    final rivals = onlineAttackTokens()
        .where(
          (t) =>
              _attackTokenIsOpponent(t, team) &&
              _monsterVisibleTarget(t) &&
              masterInitiativeTokens
                      .where(
                        (candidate) =>
                            onlineCombatTokenTag(candidate) ==
                            onlineCombatTokenTag(t),
                      )
                      .length ==
                  1 &&
              _monsterHasDefender(onlineCombatTokenTag(t)),
        )
        .toList();
    final distances = _mapAttackDistances(
      owner,
      rivals.map(onlineCombatTokenTag).toSet(),
    );
    rivals.removeWhere((t) {
      final distance = distances[onlineCombatTokenTag(t)];
      return distance != null && !OculumMapRange.veryLong.reaches(distance);
    });
    String? imminent;
    for (var step = 1; step < masterInitiativeTokens.length; step++) {
      final next =
          masterInitiativeTokens[(position + step) %
              masterInitiativeTokens.length];
      if (!_monsterVisibleTarget(next)) continue;
      if (_attackTokenIsOpponent(next, team)) {
        imminent = onlineCombatTokenTag(next);
      }
      break;
    }
    final threatened =
        vulnerable &&
        imminent != null &&
        (hp + scudo() + scudoOculum()) * 2 <= maximum;
    final baseDamage = rivals.isEmpty || hasCondition('disarmato')
        ? 0
        : dannoTotale();
    final tactics = _monsterMind(actor, rivals);
    final basicElement = elementoDannoDominante();
    _MonsterOption? best;
    void consider(
      _MonsterOption item, {
      bool finisher = false,
      int? healing,
      bool? urgent,
    }) {
      final effect = item.effect;
      final stat = effect == null
          ? ''
          : effect.type == 'scudo'
          ? 'scudo'
          : normalizedStructuredTarget(oculumStructuredEffectTargetKey(effect));
      final amount =
          int.tryParse(effect?.valueExpression.trim() ?? '')?.abs() ?? 0;
      final effective = healing == null ? amount : min(amount, healing);
      final ranked = item.ranked(
        tactics.assess(
          move: item.move.name,
          base: item.score,
          reason: item.reason,
          target: item.target ?? '',
          stat: stat,
          effective: effective,
          costPercent: _monsterCostShare(item.cost),
          urgent: urgent ?? vulnerable,
          another: another,
          finisher: finisher,
          skill: effect != null,
          element: item.move == _MonsterMove.attack
              ? oculumNormalizeElementId(
                  effect != null && effect.elementType.isNotEmpty
                      ? effect.elementType
                      : basicElement,
                )
              : '',
        ),
      );
      if (ranked.score > 0 && (best == null || ranked.score > best!.score)) {
        best = ranked;
      }
    }

    if (!guarded && cm() ~/ 4 > 0 && rivals.isNotEmpty) {
      consider(
        _MonsterOption(
          _MonsterMove.guard,
          another
              ? 93
              : threatened
              ? 66
              : vulnerable
              ? 61
              : 20,
          threatened
              ? 'pericolo imminente, +25% CM'
              : vulnerable
              ? 'Vita bassa, +25% CM'
              : 'prima parata +25% CM',
        ),
      );
    }
    void strike(
      Map<String, dynamic> rival, {
      CharacterSkill? skill,
      CharacterSkillForm? form,
      OculumStructuredEffect? effect,
      Map<String, int> cost = const {},
    }) {
      final tag = onlineCombatTokenTag(rival);
      // Use exactly the public wound description, never inspect a player's
      // private HP, equipment, resistances or remaining shield charges.
      final health = oculumCombatTokenHealthLabel(rival);
      final close = health == 'Morente';
      final wounded = health == 'Gravemente ferito' || rival['wounded'] == true;
      final imminentThreat = imminent == tag;
      final score =
          (close
              ? 102
              : wounded
              ? 76
              : 50) +
          (imminentThreat ? 5 : 0) +
          (effect == null
              ? 0
              : close
              ? -1
              : 12);
      // A contested hit waits for a defence. Prefer an instant response
      // first if two resources are available, then re-evaluate the hit.
      consider(
        _MonsterOption(
          _MonsterMove.attack,
          another ? min(88, score) : score,
          close
              ? 'può chiudere il duello'
              : wounded
              ? 'avversario ferito'
              : imminentThreat
              ? 'anticipa il prossimo rivale'
              : 'pressione sul rivale',
          target: tag,
          skill: skill,
          form: form,
          effect: effect,
          cost: cost,
        ),
        finisher: close,
      );
    }

    if (baseDamage > 0) {
      for (final rival in rivals) {
        strike(rival);
      }
    }

    // Only equipped, authored single-effect forms. Complex plans, areas,
    // prompts, free activations and Open abilities stay under manual control.
    for (final skill in skills) {
      if (!skill.equipaggiata ||
          skill.passiva ||
          skill.scrollData.isNotEmpty ||
          skill.thresholdData.isNotEmpty) {
        continue;
      }
      for (final form in skill.forme) {
        final effects = form.effettiStrutturati
            .where((e) => e.enabled)
            .toList();
        if (effects.length != 1 ||
            !_monsterFormFits(skill, form, fast, action: action) ||
            !combatNaturalFormAvailable(form) ||
            !meccanioSkillAllowed(effects) ||
            !armadilloCanUseAbility(effects)) {
          continue;
        }
        final e = effects.single;
        if (e.criticalOnly ||
            e.requiresHpDamage ||
            e.killSource ||
            e.allOpponents ||
            e.minimumNaturalD20 != null ||
            e.maximumTargets > 1 ||
            e.minimumTargets > 1 ||
            e.damagePerTarget ||
            e.activationOption.isNotEmpty ||
            e.frequency.isNotEmpty ||
            e.diceExpression.isNotEmpty ||
            e.bypassDefense ||
            e.bypassResistance ||
            e.bypassShields ||
            e.shieldDamageBonusPercent != 0 ||
            e.chargeOculumPerTurn != 0 ||
            e.appliedState.isNotEmpty ||
            e.includeGrade ||
            e.includeLevel ||
            e.minimum != null ||
            e.maximum != null ||
            e.scaleMonsterWeakOpen ||
            activeStructuredEffects.any((a) => a['effectId'] == e.id)) {
          continue;
        }
        final value = int.tryParse(e.valueExpression.trim());
        if (value == null || value == 0) continue;
        final self = e.recipient == 'se_stesso';
        final duration = int.tryParse(e.duration) ?? 0;
        final cost = _monsterPrice(form);
        if (cost == null) continue;
        final target = normalizedStructuredTarget(
          oculumStructuredEffectTargetKey(e),
        );
        final timed =
            duration > 0 &&
            e.mode != 'prossima_azione' &&
            const {
              'difesa',
              'difesa_percentuale',
              'modifica_statistica',
            }.contains(e.type) &&
            const {
              'volonta',
              'materia',
              'resilienza',
              'oculum',
              'vc',
              'cm',
              'difesa',
              'difesa_percentuale',
              'danni',
              'tiro_attacco',
              'tiro_difesa',
            }.contains(target);
        void option(
          _MonsterMove move,
          int score,
          String reason, {
          String? to,
          int? healing,
          bool? urgent,
        }) {
          consider(
            _MonsterOption(
              move,
              score,
              reason,
              target: to,
              skill: skill,
              form: form,
              effect: e,
              cost: cost,
            ),
            healing: healing,
            urgent: urgent,
          );
        }

        final cure =
            e.type == 'cura' &&
            e.mode == 'immediato' &&
            const {'hp', 'vita'}.contains(e.resource) &&
            value > 0;
        final shield = e.type == 'scudo' && e.mode == 'immediato' && value > 0;
        if (self && cure && hp < maximum) {
          final curse = getCondition('maledetto');
          if (curse == null ||
              statoForzaRimuoveMalus() ||
              oculumCursedHealing(value, curse.stage) > 0) {
            option(
              _MonsterMove.heal,
              vulnerable
                  ? 121
                  : another
                  ? 100
                  : 75,
              'recupera Vita',
              healing: min(
                maximum - hp,
                curse == null || statoForzaRimuoveMalus()
                    ? value
                    : oculumCursedHealing(value, curse.stage),
              ),
            );
          }
        } else if (self && value > 0 && (shield || timed)) {
          option(
            _MonsterMove.buff,
            another
                ? 96
                : vulnerable
                ? 79
                : 58,
            shield ? 'assorbe il prossimo colpo' : 'rafforza la scheda',
          );
        } else if (e.recipient == 'alleato' &&
            team != 'neutral' &&
            value > 0 &&
            (cure || shield || timed)) {
          for (final ally in masterInitiativeTokens) {
            final tag = onlineCombatTokenTag(ally);
            if (tag == owner ||
                combatParticipantTeamId(ally) != team ||
                !_monsterVisibleTarget(ally) ||
                !_controlledMonster(ally)) {
              continue;
            }
            final index = localSheetIndexForOculumTag(tag);
            final life = sheetCurrentHpForDeathAt(index),
                capacity = sheetMaxHpForDeathAt(index);
            if (life <= 0) continue;
            final sheet = schedePersonaggio[index];
            if ((sheet['activeStructuredEffects'] as List? ?? const [])
                .whereType<Map>()
                .any((v) => v['effectId'] == e.id)) {
              continue;
            }
            final urgent = life * 2 <= capacity;
            if (cure) {
              if (life >= capacity) continue;
              final curse = (sheet['conditions'] as List? ?? const [])
                  .whereType<Map>()
                  .where((entry) => entry['conditionType'] == 'maledetto')
                  .firstOrNull;
              if (curse != null &&
                  oculumCursedHealing(value, readIntValue(curse['stage'])) ==
                      0) {
                continue;
              }
              option(
                _MonsterMove.heal,
                (urgent ? 110 : 74) + min(10, capacity - life),
                'soccorre un alleato ferito',
                to: tag,
                urgent: urgent,
                healing: min(
                  capacity - life,
                  curse == null
                      ? value
                      : oculumCursedHealing(
                          value,
                          readIntValue(curse['stage']),
                        ),
                ),
              );
            } else if (!shield || sheetNormalShieldAt(index) == 0) {
              option(
                _MonsterMove.buff,
                urgent ? 98 : 62,
                shield ? 'protegge un alleato' : 'potenzia un alleato',
                to: tag,
                urgent: urgent,
              );
            }
          }
        } else if (e.recipient == 'nemico' &&
            e.type == 'modifica_statistica' &&
            value < 0 &&
            timed) {
          for (final rival in rivals) {
            final tag = onlineCombatTokenTag(rival);
            // Do not inspect an opponent's private effects to select a move.
            if (_monsterRecentlyApplied(owner, tag, e, duration)) continue;
            option(
              _MonsterMove.weaken,
              imminent == tag ? 70 : 59,
              'indebolisce il rivale',
              to: tag,
            );
          }
        } else if ((self || e.recipient == 'nemico') &&
            e.type == 'danno' &&
            target == 'danni' &&
            e.mode == 'prossima_azione' &&
            value > 0 &&
            !hasCondition('disarmato')) {
          for (final rival in rivals) {
            strike(rival, skill: skill, form: form, effect: e, cost: cost);
          }
        }
      }
    }
    return best;
  }

  _MonsterResponse? _monsterBeforeTurn(int next) {
    final group = _activeQuickGroup;
    if (group == null ||
        group['autoMonsterReactions'] == false ||
        !_controlsMonsterTurn ||
        masterInitiativeRound < 1 ||
        next < 0 ||
        next >= masterInitiativeTokens.length ||
        next == masterInitiativeActiveIndex) {
      return null;
    }
    final actor = masterInitiativeTokens[next];
    final instance = '${actor['fightInstanceId'] ?? ''}';
    final tag = publicInitiativeSourceTag(actor);
    final stamp = '$instance:$masterInitiativeRound';
    if (instance.isEmpty ||
        actor['monsterReactionTurn'] == stamp ||
        '$stamp:${readIntValue(group['passRevision']) + 1}'.length > 80 ||
        '$_monsterReactionId$stamp:$tag:reazione_veloce'.length > 160 ||
        actor['reactionPoolInitialized'] != true ||
        readIntValue(actor['reactionPoolRound'], fallback: -1) < 0 ||
        readIntValue(actor['reactionPoolRound']) >= masterInitiativeRound ||
        !_controlledMonster(actor) ||
        !masterInitiativeCanUseReaction(next) ||
        _activeOpposedAttackReviews.isNotEmpty ||
        sheetRollReview != null ||
        onlineCombatRequests.values.any(
          (r) =>
              r['scope'] == permissionScope &&
              r['encounterId'] == selectedMasterInitiativeGroupId &&
              r['status'] == 'pending' &&
              r['closedForFightRestart'] != true &&
              r['escapeEvent'] != true &&
              (r['attack'] is num ||
                  r['opposedRollDraft'] == true ||
                  r['kind'] == 'attack') &&
              _onlineCombatFightIsCurrent(r),
        )) {
      return null;
    }
    return _monsterPlay(next, stamp);
  }

  _MonsterResponse? _monsterPlay(int next, String stamp, {_QuickKey? action}) {
    final actor = masterInitiativeTokens[next];
    final tag = publicInitiativeSourceTag(actor);
    final instance = '${actor['fightInstanceId'] ?? ''}';
    final window = _MonsterResponse(tag, stamp);
    faunaForOwnedSheet(tag, () {
      if (!_monsterCanSpend()) return;
      final normal = masterInitiativeNormalReactionRemaining(actor) > 0;
      final fast =
          masterInitiativeFastReactionMax(actor) >
          masterInitiativeFastReactionUsedThisTurn(actor);
      for (final resource in [
        if (action != null) 'azione',
        if (action == null && normal) 'reazione',
        if (action == null && fast) 'reazione_veloce',
      ]) {
        if (!(action == null ? _controlsMonsterTurn : _controlsMonsterOrders) ||
            (action == null
                ? !masterInitiativeCanUseReaction(next)
                : _masterQuickKey != action || _quickBusy(action))) {
          break;
        }
        final move = _monsterChoose(
          actor,
          guarded:
              window.guard || action != null && _currentGuard(actor) != null,
          action: action != null,
          fast: resource == 'reazione_veloce',
          another: resource == 'reazione' && fast,
        );
        if (move == null) continue;
        if (action != null && move.move == _MonsterMove.guard) {
          window.guard = true;
          window.details.add(move.reason);
          break;
        }
        final attack =
            move.move == _MonsterMove.attack ||
            move.move == _MonsterMove.weaken;
        final target = move.target == null
            ? null
            : masterInitiativeTokens
                  .where((t) => onlineCombatTokenTag(t) == move.target)
                  .firstOrNull;
        if (move.target != null &&
            (target == null || !_monsterVisibleTarget(target))) {
          break;
        }
        final distance = attack
            ? _mapAttackDistances(tag, {move.target!})[move.target]
            : null;
        final band = distance == null
            ? null
            : OculumMapRange.forDistance(distance);
        if (distance != null && !band!.reaches(distance)) break;
        if (!_consumeLocalCombatTurnResource(
          tag,
          resource,
          advanceMasterTurn: false,
          grantFastRollBonus: attack,
        )) {
          break;
        }
        if (action == null) actor['monsterReactionTurn'] = stamp;
        consumeSwordBreakerDisarmAction();
        if (consumeOblivionForget(resource)) {
          window.details.add(
            action == null
                ? 'Oblio · Reazione persa senza pagare la tecnica'
                : 'Oblio · Azione persa senza pagare la tecnica',
          );
          continue;
        }
        final name = move.skill?.nome ?? (attack ? 'Attacco VC' : 'Parata');
        final source = move.skill == null ? name : '$name / ${move.form!.nome}';
        if (move.move == _MonsterMove.guard) window.guard = true;
        final effect = move.effect;
        final frozen = <Map<String, dynamic>>[];
        if (effect != null) {
          if (!spendArtSkillPayments(move.cost)) break;
          processConditionTick(OculumConditionTickTrigger.action);
          referenceBeforeMagic([effect]);
          applyStructuredEffectsOnActivation(
            [effect],
            source: source,
            sourceCooldown: move.form!.cooldownStrutturato,
            spentResources: move.cost,
          );
          move.form!.cooldownStrutturato?.activate();
          activateSharedFaunaCooldown([effect], move.form!.cooldownStrutturato);
          deactivateUsedSingleAttackSkill(move.skill!, move.form!, [effect]);
          if (move.target != null) {
            final pending = activeStructuredEffects
                .where(
                  (entry) =>
                      entry['type'] == 'pending_target' &&
                      entry['effectId'] == effect.id,
                )
                .firstOrNull;
            if (pending != null && pending['effect'] is Map) {
              frozen.add(Map<String, dynamic>.from(pending['effect'] as Map));
              activeStructuredEffects.remove(pending);
            }
          }
        }
        final destination = target == null
            ? ''
            : ' → ${oculumReferenceEncounterTokenName(target)}';
        window.details.add(
          '${action != null
              ? "Azione"
              : resource == "reazione"
              ? "Reazione"
              : "Veloce"} · $source$destination · ${move.reason}',
        );
        if (target == null) continue;
        if (!attack) {
          final recipient = move.target!;
          if (!_controlledMonster(target) || frozen.length != 1) break;
          final delivered = OculumStructuredEffect.fromJson(frozen.single)
            ..recipient = 'se_stesso';
          faunaForOwnedSheet(recipient, () {
            applyStructuredEffectsOnActivation(
              [delivered],
              source: source,
              applyFusionBonus: false,
              rewardRequest: {
                'id': 'monster-support:$stamp:$tag:$resource',
                'encounterId': selectedMasterInitiativeGroupId,
                'sourceTag': tag,
                'targetTag': recipient,
                'effects': frozen,
              },
            );
          });
          window.assisted.add(recipient);
          continue;
        }
        final natural = tiraDado(20);
        final bonus =
            vc() -
            fractureRollPenalty('VC') +
            consumeCombatHelp() +
            dustInfusionRollBonus(
              usesOculum: false,
              attack: true,
              defense: false,
            ) +
            posteaHomingPlasmaAttackBonus +
            activeStructuredEffectBonus('tiro_attacco') +
            planarAttackRollBonus() +
            readIntValue(
              actor['pendingReactionRollBonus'],
            ).clamp(0, 12).toInt() +
            readIntValue(
              actor['pendingFastReactionRollBonus'],
            ).clamp(0, 6).toInt();
        actor['pendingReactionRollBonus'] = 0;
        actor['pendingFastReactionRollBonus'] = 0;
        final roll = _captureSheetRollMath(20, bonus);
        final total = roll.totalForNatural(natural);
        final effectOnly = move.move == _MonsterMove.weaken;
        final fastDamage = effectOnly
            ? 0
            : max(
                0,
                readIntValue(actor['pendingFastReactionConsequenceBonus']),
              );
        if (fastDamage > 0) actor['pendingFastReactionConsequenceBonus'] = 0;
        final damage = effectOnly ? 0 : max(0, dannoTotale() + fastDamage);
        final monsterId = monsterBookIdForCombatToken(actor);
        window.attack = {
          'id': '$_monsterReactionId$stamp:$tag:$resource',
          'encounterId': selectedMasterInitiativeGroupId,
          'scope': permissionScope,
          'sourceTag': tag,
          'sourceName': oculumReferenceEncounterTokenName(actor),
          'targetTag': move.target,
          'targetName': oculumReferenceEncounterTokenName(target),
          'sourceFightInstance': instance,
          'targetFightInstance': target['fightInstanceId'],
          'kind': 'attack',
          'choice': 'vc',
          'attack': total,
          'natural': natural,
          'dieFaces': 20,
          'damage': damage,
          'damageTotal': damage,
          'baseAttack': effect == null,
          'element': effect != null && effect.elementType.isNotEmpty
              ? effect.elementType
              : elementoDannoDominante(),
          'level': roll.level,
          'grade': roll.grade,
          'difficulty': roll.difficulty,
          if (band != null) 'mapRangeMeters': band.metres,
          if (fastDamage > 0) 'unusedFastDamageBonus': fastDamage,
          if (_isPosteaWolf(actor)) _nonLethalAttackKey: true,
          if (monsterId.isNotEmpty) 'sourceMonsterBookId': monsterId,
          if (oculumMonsterAttackCanHitIntangible(
            monsterBookEntryById(monsterId),
          ))
            'canHitIntangible': true,
          'effects': frozen,
          'status': 'pending',
          'activityResource': resource,
          if (activeMasterOnlyDraft) 'localTrainingOnly': true,
          'focusRound': masterInitiativeRound,
          'turnResourceSpends': <Map<String, dynamic>>[],
          'abilityName': source,
          'createdAt': DateTime.now().toIso8601String(),
        };
        if (!effectOnly &&
            planarState['doppioneCopy'] != true &&
            !isLarvalParasite) {
          final weapons = armiEquipaggiate();
          final charge = _vitaliumWeaponSnapshot(weapons);
          if (charge != null) window.attack![_vitaliumWeaponClaim] = charge;
          recordWeaponAttackWear(
            weapons.where(oculumEquipmentCanWear).toList(),
            {move.target!},
            onlineCombatTokens(),
            boosted: weaponWearAttackBoosted,
          );
        }
        consumeNextAttackStructuredEffects();
        break; // an unanswered attack must never trigger another choice
      }
    });
    if (window.details.isEmpty) return null;
    for (final changed in [tag, ...window.assisted]) {
      syncMasterInitiativeTokenDeathFromSheet(
        localSheetIndexForOculumTag(changed),
      );
    }
    return window;
  }

  void _finishMonsterReactions(
    _MonsterResponse response, {
    bool action = false,
  }) {
    if (!(action ? _controlsMonsterOrders : _controlsMonsterTurn) ||
        masterInitiativeActiveIndex < 0 ||
        masterInitiativeActiveIndex >= masterInitiativeTokens.length) {
      return;
    }
    final actor = masterInitiativeTokens[masterInitiativeActiveIndex];
    if (publicInitiativeSourceTag(actor) != response.actor) return;
    if (!action) actor['monsterReactionTurn'] = response.turn;
    if (response.guard) {
      actor[_quickGuard] =
          '${response.turn}:${readIntValue(_activeQuickGroup?['passRevision'])}';
    }
    final session = _quickSession;
    if (session != null) {
      _lastMonsterChoice[this] = (
        session: session,
        actor: response.actor,
        turn: response.turn,
        lines: response.details,
        targets: {
          ...response.assisted,
          if (response.attack != null) '${response.attack!['targetTag']}',
        },
      );
    }
    final label = oculumReferenceEncounterTokenName(actor);
    for (final line in response.details) {
      combatLogFor(response.actor, '[FIGHT] $label · $line.');
    }
    final request = response.attack;
    if (request == null) return;
    final id = '${request['id']}';
    if (onlineCombatRequests.containsKey(id)) return;
    actor['monsterReactionAttackId'] = id;
    onlineCombatRequests[id] = request;
    receiveLocalCombatAttack(request);
    if (_quickClock?.session == session) _refreshQuickClock(wake: false);
    if (realtimeService?.isConnected == true &&
        request['status'] == 'pending') {
      unawaited(_dispatchMonsterReaction(request));
    }
  }

  Future<void> _dispatchMonsterReaction(Map<String, dynamic> request) async {
    final service = realtimeService;
    if (service == null ||
        !service.isConnected ||
        !_controlsMonsterTurn ||
        request['attackAcknowledged'] == true ||
        request['localTrainingOnly'] == true ||
        request['closedForFightRestart'] == true ||
        !identical(onlineCombatRequests[request['id']], request) ||
        request['scope'] != permissionScope ||
        request['encounterId'] != selectedMasterInitiativeGroupId ||
        request['status'] != 'pending' ||
        !_onlineCombatFightIsCurrent(request)) {
      return;
    }
    final tag = '${request['sourceTag']}';
    final actor = masterInitiativeTokens
        .where((t) => publicInitiativeSourceTag(t) == tag)
        .firstOrNull;
    if (actor == null ||
        actor['monsterReactionAttackId'] != request['id'] ||
        !_controlledMonster(actor) ||
        request['sourceFightInstance'] != actor['fightInstanceId']) {
      return;
    }
    final targets = masterInitiativeTokens.where(
      (t) => onlineCombatTokenTag(t) == request['targetTag'],
    );
    if (targets.length != 1 ||
        targets.single['fightInstanceId'] != request['targetFightInstance'] ||
        !_monsterVisibleTarget(targets.single) ||
        !_attackTokenIsOpponent(
          targets.single,
          combatParticipantTeamId(actor),
        )) {
      return;
    }
    // Use the Master's actual locally owned tag. Ordinary Presence and
    // combat packet validation apply to these attacks too.
    String label(Map<String, dynamic> token) {
      final name = '${oculumPublicEncounterIdentity(token)['name'] ?? ''}'
          .trim();
      return name.isEmpty || name == onlineCombatTokenTag(token) ? '???' : name;
    }

    final packet =
        permissionEnvelope({
            for (final key in const [
              'id',
              'encounterId',
              'scope',
              'sourceTag',
              'targetTag',
              'sourceFightInstance',
              'targetFightInstance',
              'kind',
              'choice',
              'attack',
              'natural',
              'dieFaces',
              'damage',
              'damageTotal',
              'baseAttack',
              'element',
              'level',
              'grade',
              'difficulty',
              'sourceMonsterBookId',
              _nonLethalAttackKey,
              'canHitIntangible',
              'effects',
              'status',
              'activityResource',
              'turnResourceSpends',
              'abilityName',
              'createdAt',
              'mapRangeMeters',
              'unusedFastDamageBonus',
            ])
              if (request.containsKey(key)) key: request[key],
          })
          ..['senderTag'] = tag
          ..['sourceName'] = label(actor)
          ..['targetName'] = label(targets.single);
    // Keep unrevealed identity, private ability titles and tactical notes
    // out of the attack, including a retry after the Master hides a name.
    if (packet['sourceName'] == '???') {
      packet.remove('sourceMonsterBookId');
      packet['abilityName'] = request['baseAttack'] == true
          ? 'Attacco VC'
          : 'Tecnica';
    }
    final current = _quickSession;
    if (current == null || _monsterSending[request] == current) return;
    _monsterSending[request] = current;
    try {
      final sent = await service.sendCombatEvent('combat_attack', packet);
      if (mounted &&
          _quickSession == current &&
          request['status'] == 'pending') {
        request['sent'] = sent;
      }
    } on Exception {
      if (mounted &&
          _quickSession == current &&
          request['status'] == 'pending') {
        request['sent'] = false;
      }
    } finally {
      if (_monsterSending[request] == current) _monsterSending[request] = null;
    }
  }
}

extension _OculumMonsterReactionControl on _OculumHomePageState {
  Widget _monsterDecision(Widget controls) {
    final last = _lastMonsterChoice[this];
    if (last == null ||
        last.session != _quickSession ||
        !_controlsMonsterTurn ||
        masterInitiativeActiveIndex < 0 ||
        masterInitiativeActiveIndex >= masterInitiativeTokens.length) {
      return controls;
    }
    final actor = masterInitiativeTokens[masterInitiativeActiveIndex];
    if (last.actor != onlineCombatTokenTag(actor) ||
        last.turn != actor['monsterReactionTurn'] ||
        last.turn != '${actor['fightInstanceId']}:$masterInitiativeRound' ||
        !_controlledMonster(actor)) {
      return controls;
    }
    if (!last.targets.every(
      (tag) => masterInitiativeTokens.any(
        (t) => onlineCombatTokenTag(t) == tag && _monsterVisibleTarget(t),
      ),
    )) {
      return controls;
    }
    final reason = last.lines.join('\n');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        controls,
        Tooltip(
          message: reason,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: Text(
              reason,
              key: const ValueKey('eiva_monster_reason'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xff9bf4d8),
                fontSize: 12,
                height: 1.15,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _monsterSwitch(_EivaAnchor anchor, Map<String, dynamic> group) {
    final enabled = group['autoMonsterReactions'] != false;
    return Tooltip(
      message: t(
        'Reazioni automatiche dei mostri prima del loro turno',
        'Automatic monster reactions before their turn',
      ),
      child: TextButton.icon(
        key: const ValueKey('eiva_monster_reactions'),
        style: TextButton.styleFrom(
          foregroundColor: enabled
              ? const Color(0xff9bf4d8)
              : const Color(0xffe6c982),
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        onPressed: () {
          if (!anchor.local ||
              !anchor.master ||
              _eivaAnchor(anchor.encounter) != anchor ||
              !_quickAuthority) {
            return;
          }
          final current = _activeQuickGroup;
          if (current == null ||
              current['id'] != anchor.encounter ||
              _quickSession?.fight != anchor.instance ||
              (current['autoMonsterReactions'] != false) != enabled) {
            return;
          }
          current['autoMonsterReactions'] = !enabled;
          notifyActiveSheetSummaryChanged();
          programmaSalvataggio();
        },
        icon: Icon(
          enabled ? Icons.toggle_on_outlined : Icons.toggle_off_outlined,
          size: 20,
        ),
        label: Text(
          enabled
              ? t('Mostri · Auto', 'Monsters · Auto')
              : t('Mostri · Manuale', 'Monsters · Manual'),
        ),
      ),
    );
  }
}
