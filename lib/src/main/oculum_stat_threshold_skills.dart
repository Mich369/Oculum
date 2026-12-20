part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member, unused_element

const _slimeFormLearnedField = 'slimeFormLearned';
const _slimeFormSkillId = 'forma_slime';

extension _OculumSlimeFormLearning on _OculumHomePageState {
  void ensureActiveSlimeForm() {
    if (!datiCaricati ||
        loadingThresholdSheet ||
        schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    ensureSlimeForm(schedePersonaggio[schedaCorrente]);
  }

  void ensureSlimeForm(Map<String, dynamic> sheet, {bool loading = false}) {
    if (sheet[_slimeFormLearnedField] == true ||
        readBoolValue(sheet['realtimeSharedSheet']) ||
        readBoolValue(sheet['realtimeReadOnlyByMaster']) ||
        readBoolValue(sheet['realtimeRestrictedByMaster'])) {
      return;
    }

    final starterRace = trattiRazziali.any(
      (trait) => const {'tutorial_race_slime', 'tutorial_race_mezzo_slime'}
          .contains(trait.chiaveSistema),
    );
    if (!starterRace &&
        !const {'slime', 'slime puro', 'mezzo slime'}.contains(
          oculumNormalizeText(razzaVisibile()),
        )) {
      return;
    }

    const skillAliases = {'forma slime', 'slime form'};
    if (skills.any(
      (skill) => skillAliases.contains(oculumNormalizeText(skill.id)) ||
          skillAliases.contains(oculumNormalizeText(skill.nome)),
    )) {
      // Keep the original skill, including its ID, edited name and forms.
      sheet[_slimeFormLearnedField] = true;
      return;
    }
    if ((stat35PermanentBaseStats()['materia'] ?? 0) < 12) return;

    final rawSkills = sheet['skills'];
    if (loading && rawSkills != null && rawSkills is! List) return;
    final type = t('Passiva razziale', 'Racial passive');
    final description = t(
      'Appresa permanentemente con Materia base 12. Applica contatti, reazione e Assorbi manualmente al tavolo. Le regole sono nelle Note della forma.',
      'Learned permanently at 12 base Matter. Resolve contact, the reaction, and Absorb manually at the table. See the form’s Notes for the rules.',
    );
    final skill = CharacterSkill(
      id: _slimeFormSkillId,
      nome: 'Forma Slime',
      tipo: type,
      costo: '',
      cooldown: '',
      descrizione: description,
      forme: [
        CharacterSkillForm(
          nome: 'Forma I',
          tipo: type,
          descrizione: description,
          // Passive descriptions are parsed by the combat engine. Notes keep
          // these table rulings editable without applying them automatically.
          note: t(
            'Su un colpo riuscito, i contatti di Forza provocano un rimbalzo e i tagli fanno aderire ciò che tocca lo Slime. '
                'Chi impugna un’arma aderente resta collegato allo Slime mentre la tiene. Attaccare con l’arma ancora infilzata '
                'comporta una penalità di 2 al tiro per colpire e 5 punti aggiuntivi di Danni Taglienti.\n\n'
                'Il contatto concede una Reazione gratuita dedicata, senza avanzare la turnistica. '
                'Puoi attaccare tutti quelli rimasti collegati oppure usare Assorbi. Su ciascun avversario che fallisce la difesa, '
                'Assorbi trasferisce allo Slime 1 punto per ciascuna statistica principale in Forma I, 3 in Forma II e 6 in Forma III. '
                'Si parte dai punti già consumati dell’avversario. Bonus e penalità terminano al Riposo Breve o Lungo.',
            'On a successful hit, forceful contact rebounds and cuts make what touched the Slime stick. '
                'A wielder stays linked to the Slime while holding a stuck weapon. Attacking with that weapon while it remains '
                'embedded gives a 2-point attack roll penalty and 5 extra Slashing Damage.\n\n'
                'Contact grants a dedicated free reaction and leaves the turn order in place. '
                'You can attack everyone still linked or use Absorb. From each opponent who fails their defence, Absorb '
                'transfers 1 point from each main statistic to the Slime in Form I, 3 in Form II, and 6 in Form III. '
                'Start with the opponent’s already spent points. Bonuses and penalties end at a Short or Long Rest.',
          ),
        ),
      ],
    );
    skills.add(skill);
    sheet[_slimeFormLearnedField] = true;
    if (loading) {
      sheet['skills'] = [if (rawSkills is List) ...rawSkills, skill.toJson()];
    } else {
      aggiungiLog(t('Forma Slime appresa.', 'Slime Form learned.'));
    }
  }
}

const oculumStatThresholdSkills = <String, List<Map<String, dynamic>>>{
  'volonta': [
    {
      'name': 'Schianto distruttivo',
      'cost': 1,
      'cd': 6,
      'kind': 'strike',
      'description':
          'Ti lanci contro il nemico e infliggi i tuoi Danni attuali più 20. Questo attacco ignora le resistenze, mantenendo Difesa e Scudi.',
    },
    {
      'name': 'Voto del baluardo',
      'cost': 1,
      'cd': 6,
      'kind': 'shield',
      'amount': 20,
      'description':
          'La tua volontà si condensa: ottieni 20 Scudo. Non aumenta lo Scudo Oculum.',
    },
    {
      'name': 'Impeto indomito',
      'cost': 1,
      'cd': 6,
      'kind': 'impetus',
      'description':
          'Ottieni +4 Danni e +2 Difesa per un turno. Gli usi non si sommano.',
    },
  ],
  'resilienza': [
    {
      'name': 'Cura magica',
      'cost': 0,
      'cd': 4,
      'kind': 'heal',
      'description':
          'Recuperi HP pari a Medicina + Oculum immesso ×2, senza superare la Vita massima. Costo variabile: 1/6 Oculum.',
    },
    {
      'name': 'Radice vitale',
      'cost': 1,
      'cd': 6,
      'kind': 'heal_fixed',
      'description':
          'Recuperi 10 HP + Resilienza base, senza superare la Vita massima.',
    },
    {
      'name': 'Pelle del superstite',
      'cost': 1,
      'cd': 6,
      'kind': 'shield',
      'amount': 15,
      'description':
          'Ottieni 15 Scudo. La protezione assorbe i danni secondo le normali regole.',
    },
  ],
  'materia': [
    {
      'name': 'Doppio salto',
      'cost': 1,
      'cd': 3,
      'kind': 'jump',
      'description':
          'Esegui un secondo salto in aria: +3 Riflessi e +2 Materia soltanto per questa azione. Il tiro di Riflessi include i bonus e poi li rimuove.',
    },
    {
      'name': 'Passo del predatore',
      'cost': 1,
      'cd': 4,
      'kind': 'step',
      'description':
          'Ottieni +3 Iniziativa e +2 Controllo di Movimento per un turno.',
    },
    {
      'name': 'Colpo di leva',
      'cost': 1,
      'cd': 5,
      'kind': 'lever',
      'description':
          'Attacco preciso: @Danni+10 danni perforanti. Le resistenze restano applicabili.',
    },
  ],
  'oculum': [
    {
      'name': 'Raggio di Oculum',
      'cost': 2,
      'cd': 4,
      'kind': 'ray',
      'description':
          'Lanci un raggio: @Danni+5 danni Magia e @Danni+10 danni Oculum. Le due componenti mantengono il proprio elemento.',
    },
    {
      'name': 'Velo della pupilla',
      'cost': 2,
      'cd': 5,
      'kind': 'shield',
      'amount': 20,
      'description': 'Condensi il tuo potere in un velo che concede 20 Scudo.',
    },
    {
      'name': 'Eco del nucleo',
      'cost': 2,
      'cd': 5,
      'kind': 'echo',
      'description':
          'Emetti un impulso: @Danni+15 danni Oculum, soggetti alle normali resistenze.',
    },
  ],
};

String? oculumFirstThresholdStat(Map<String, int> baseStats) {
  for (final key in oculumStatThresholdSkills.keys) {
    if ((baseStats[key] ?? 0) >= 6) return key;
  }
  return null;
}

CharacterSkill oculumCreateThresholdSkill(
  String stat,
  int variant, {
  Random? random,
}) {
  final data = oculumStatThresholdSkills[stat]![variant.clamp(0, 2)];
  final rng = random ?? Random();
  final damageBonus = stat == 'volonta' ? 16 + rng.nextInt(10) : 0;
  final defenseBonus = stat == 'materia' ? 15 + rng.nextInt(6) : 0;
  final temporaryHpRests = stat == 'resilienza' ? 4 + rng.nextInt(9) : 0;
  final rewardText = stat == 'volonta'
      ? 'Bonus possesso: +3 Volontà e +$damageBonus Danni.'
      : stat == 'materia'
      ? 'Bonus possesso: +3 Materia e +$defenseBonus Difesa.'
      : stat == 'resilienza'
      ? 'Bonus possesso: +3 Resilienza. Ottieni una sola volta 50 HP temporanei per $temporaryHpRests riposi lunghi (1d9 + 3).'
      : '';
  final variable = data['kind'] == 'heal';
  final cost = variable
      ? '1/6 Oculum'
      : '${data['cost']} ${stat == 'volonta'
            ? 'Volontà'
            : stat == 'resilienza'
            ? 'Resilienza'
            : stat == 'materia'
            ? 'Materia'
            : 'Oculum'}';
  return CharacterSkill(
    thresholdData: {
      ...data,
      'stat': stat,
      if (stat == 'resilienza') 'temporaryHpRemaining': 50,
      if (stat == 'resilienza') 'longRestsRemaining': temporaryHpRests,
      if (stat == 'resilienza') 'longRestsGranted': temporaryHpRests,
    },
    resilienza: stat == 'resilienza' ? 3 : 0,
    volonta: stat == 'volonta' ? 3 : 0,
    materia: stat == 'materia' ? 3 : 0,
    danni: damageBonus,
    difesa: defenseBonus,
    nome: '${data['name']}',
    tipo: 'Skill di soglia · $stat',
    costo: cost,
    cooldown: '${data['cd']} turni',
    descrizione: '${data['description']}\n$rewardText',
    forme: [
      CharacterSkillForm(
        nome: 'Forma I',
        tipo: 'Skill di soglia · $stat',
        costo: cost,
        cooldown: '${data['cd']} turni',
        descrizione: '${data['description']}\n$rewardText',
        aumentoMassimoOculumAttivo: false,
        oculumMinimoUtilizzabile: variable
            ? 1
            : stat == 'oculum'
            ? data['cost'] as int
            : 0,
        oculumMassimoUtilizzabile: variable
            ? 6
            : stat == 'oculum'
            ? data['cost'] as int
            : 0,
        costoStrutturato: OculumSkillCost(
          resource: variable ? 'oculum' : stat,
          amountExpression: '${data['cost']}',
          variable: variable,
          minimum: variable ? 1 : 0,
          maximum: variable ? 6 : 0,
        ),
        cooldownStrutturato: OculumAbilityCooldown(amount: data['cd'] as int),
      ),
    ],
  );
}

// Only the declaration lives here. The normal combat planner owns targeting,
// the turn resource, the attack roll and the opponent's defense.
const _thresholdAttacks = {
  'strike': (element: 'fisico', bonus: 20),
  'lever': (element: 'perforante', bonus: 10),
  'ray': (element: 'oculum', bonus: 10),
  'echo': (element: 'oculum', bonus: 15),
};

typedef _ThresholdAttack = ({
  String kind,
  String name,
  String element,
  int bonus,
  String summary,
  bool Function() available,
  bool Function() commit,
});

// Both components of a ray follow the same opposed roll, defense and shield
// layers. Split the remaining packet in proportion to the declared components
// without rounding both up. The ordinary attack already carries the Oculum part.
int _thresholdRayMagicShare(Map<String, dynamic>? request, int remaining) {
  if (remaining <= 0 ||
      request?['thresholdAttack'] != 'ray' ||
      request?['element'] != 'oculum') {
    return 0;
  }
  final effects = (request?['effects'] as List? ?? const []).whereType<Map>();
  final magic = effects
      .where(
        (e) =>
            e['id'] == 'threshold:ray:magia' &&
            e['type'] == 'danno' &&
            e['elementType'] == 'magia',
      )
      .firstOrNull;
  if (magic == null) return 0;
  final amount = readIntValue(magic['valueExpression']);
  final total = readIntValue(request?['damage']);
  if (amount <= 0 || total <= amount) return 0;
  return (amount * remaining / total).round().clamp(0, remaining);
}

extension _OculumStatThresholdSkills on _OculumHomePageState {
  int _thresholdRayMagicDamage(
    int amount, {
    required bool critical,
    required int incomingPercent,
    required int extraFragility,
    required int precisionStages,
  }) {
    if (amount <= 0) return 0;
    const element = 'magia';
    final preset = configuredIncomingDamagePreset(element);
    final free = oculumIncomingDamagePercentMultiplier(
      configuredIncomingDamagePercentForType(element),
    );
    final stages = precisionStages + (critical ? 1 : 0);
    final double multiplier;
    if (stages == 0) {
      multiplier = free ?? modificatoreDannoDaNome(preset).multiplier;
    } else {
      final advanced = oculumAdvanceDamagePreset(
        free == null
            ? preset
            : prossimoStadioCriticoPercentualeLibera(free).name,
        free == null ? stages : stages - 1,
        scalaCriticaDanno(),
      );
      multiplier = modificatoreDannoDaNome(advanced).multiplier;
    }
    final mitigated = applicaModificatoreDannoPercentuale(
      amount,
      oculumAddIncomingDamagePercent(
        multiplier + extraFragility / 100,
        incomingPercent,
      ),
    );
    return oculumAbilityResistanceDamage(
      unmodifiedDamage: amount,
      modifiedDamage: mitigated > 0
          ? applicaParserDanniSubiti(mitigated, element)
          : mitigated,
      bonusPercent: abilityElementResistancePercent(element),
    );
  }

  int thresholdTemporaryHp() => skills.fold<int>(
    stat20WakingLifeRemaining(),
    (total, skill) =>
        total +
        max(0, readIntValue(skill.thresholdData['temporaryHpRemaining'])),
  );

  int thresholdTemporaryHpLimit() =>
      oculumTemporaryHpLimit + thresholdTemporaryHp();

  void consumeThresholdTemporaryHp(int amount) {
    var remaining = consumeStat20WakingLife(amount);
    for (final skill in skills) {
      final pool = max(
        0,
        readIntValue(skill.thresholdData['temporaryHpRemaining']),
      );
      final spent = min(pool, remaining);
      if (spent == 0) continue;
      skill.thresholdData['temporaryHpRemaining'] = pool - spent;
      remaining -= spent;
    }
  }

  void restThresholdTemporaryHp() {
    for (final skill in skills) {
      final rests = readIntValue(skill.thresholdData['longRestsRemaining']);
      if (rests <= 0) continue;
      skill.thresholdData['longRestsRemaining'] = rests - 1;
      if (rests == 1) {
        final expired = readIntValue(
          skill.thresholdData['temporaryHpRemaining'],
        );
        skill.thresholdData['temporaryHpRemaining'] = 0;
        aggiungiLog(
          '${skill.nome}: scaduti $expired HP temporanei allo scadere dei riposi lunghi previsti.',
        );
      }
    }
  }

  bool grantFirstStatThresholdSkill({String? changedStat, int? variant}) {
    if (!datiCaricati ||
        loadingThresholdSheet ||
        statThresholdReward.isNotEmpty ||
        schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length) {
      return false;
    }
    final stats = <String, int>{
      'resilienza': leggiNumero(resilienzaController),
      'volonta': leggiNumero(volontaController),
      'materia': leggiNumero(materiaController),
      'oculum': leggiNumero(oculumController),
    };
    // Summoning bonuses are temporary even when mirrored in legacy base fields.
    // They must not unlock the reward for reaching six permanent base points.
    final ownerTag = sheetTagAt(schedaCorrente);
    for (final eye in occhiCaduti) {
      if (!readBoolValue(eye['active']) ||
          '${eye['ownerSheetId'] ?? ''}' != ownerTag) {
        continue;
      }
      final bonuses = eye['summonStatBonuses'] as Map? ?? const {};
      for (final entry in bonuses.entries) {
        final key = '${entry.key}';
        if (stats.containsKey(key)) {
          stats[key] = max(0, stats[key]! - readIntValue(entry.value));
        }
      }
    }
    final stat = changedStat != null && (stats[changedStat] ?? 0) >= 6
        ? changedStat
        : oculumFirstThresholdStat(stats);
    if (stat == null) return false;
    final skill = oculumCreateThresholdSkill(
      stat,
      variant ?? Random().nextInt(3),
    );
    statThresholdReward = '$stat:${skill.nome}';
    skills.add(skill);
    applicaBonusSkillAttuali(skill, 1);
    schedePersonaggio[schedaCorrente]['statThresholdReward'] =
        statThresholdReward;
    aggiungiLog(
      'Prima statistica base a 6: $stat. Skill ottenuta: ${skill.nome} · ${skill.costo} · CD ${skill.cooldown}. Bonus: +${skill.resilienza} Resilienza, +${skill.volonta} Volontà, +${skill.materia} Materia, +${skill.danni} Danni, +${skill.difesa} Difesa${stat == 'resilienza' ? ', +50 HP temporanei per ${skill.thresholdData['longRestsGranted']} riposi lunghi (1d9 + 3)' : ''}.',
    );
    return true;
  }

  Future<void> useStatThresholdSkill(CharacterSkill skill) async {
    if (!mounted || !thresholdSkillsInUse.add(skill)) return;
    try {
      await _useStatThresholdSkill(skill);
    } finally {
      thresholdSkillsInUse.remove(skill);
    }
  }

  Future<void> _useStatThresholdSkill(CharacterSkill skill) async {
    final data = skill.thresholdData;
    if (data.isEmpty) return;
    final startingSheetTag = sheetTagAt(schedaCorrente);
    final startingCampaignId = activeCampaignId;
    skill.ensureForms();
    final stat = '${data['stat']}';
    final form = skill.forme.first;
    final cooldown = form.cooldownStrutturato;
    if (cooldown != null && !cooldown.ready) {
      aggiungiLog('${skill.nome}: CD ${cooldown.remaining} ${cooldown.unit}.');
      return;
    }
    var cost = max(0, readIntValue(data['cost']));
    var resource = stat;
    final configuredCost = form.costoStrutturato;
    if (configuredCost != null && !configuredCost.variable) {
      resource = configuredCost.resource;
      cost = max(
        0,
        oculumEvaluateStructuredEffectValue(
          OculumStructuredEffect(
            valueExpression: configuredCost.amountExpression,
          ),
          variables: formulaValueContext(),
          subtraits: hiddenEyeStats,
        ),
      );
    }
    if (data['kind'] == 'heal') {
      final selected = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: backgroundBottomColor,
          title: Text('Cura magica', style: TextStyle(color: tertiaryColor)),
          content: Text(
            'Medicina + Oculum immesso ×2 HP',
            style: TextStyle(color: primaryColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla'),
            ),
            for (
              var amount = max(1, form.oculumMinimoUtilizzabile);
              amount <= form.oculumMassimoUtilizzabile;
              amount++
            )
              TextButton(
                onPressed: amount <= oculumTotale()
                    ? () => Navigator.pop(ctx, amount)
                    : null,
                child: Text('$amount Oculum'),
              ),
          ],
        ),
      );
      if (selected == null || !mounted) return;
      // A cost dialog can outlive the sheet it was opened for. Never spend
      // resources or apply its result to a different character or campaign.
      if (startingSheetTag != sheetTagAt(schedaCorrente) ||
          startingCampaignId != activeCampaignId ||
          !skills.contains(skill)) {
        return;
      }
      cost = selected;
      resource = 'oculum';
    }
    final available = resource == 'oculum'
        ? oculumTotale()
        : artSkillCostResourceAvailable(resource);
    if (available < cost) {
      aggiungiLog('${skill.nome}: $resource insufficiente, servono $cost.');
      return;
    }
    final damage = dannoTotale();
    final medicine = hiddenEyeStats
        .where((stat) => stat.id == 'medicina')
        .firstOrNull;
    final kind = data['kind'];
    final effects = <OculumStructuredEffect>[];
    String details = skill.descrizione;
    if (kind == 'heal' || kind == 'heal_fixed') {
      final healing = kind == 'heal'
          ? (medicine == null ? 0 : hiddenEyeTotal(medicine)) + cost * 2
          : 10 + leggiNumero(resilienzaController);
      effects.add(
        OculumStructuredEffect(
          type: 'cura',
          resource: 'vita',
          valueExpression: '$healing',
        ),
      );
      details = '$healing HP di cura (entro Vita massima).';
    } else if (kind == 'shield') {
      effects.add(
        OculumStructuredEffect(
          type: 'scudo',
          valueExpression: '${data['amount']}',
        ),
      );
    } else if (kind == 'jump' || kind == 'impetus' || kind == 'step') {
      final bonuses = kind == 'jump'
          ? {'riflessi': 3, 'materia': 2}
          : kind == 'impetus'
          ? {'danni': 4, 'difesa': 2}
          : {'iniziativa': 3, 'controllo_movimento': 2};
      for (final entry in bonuses.entries) {
        effects.add(
          OculumStructuredEffect(
            id: 'threshold:${skill.nome}:${entry.key}',
            type: entry.key == 'riflessi' || entry.key == 'controllo_movimento'
                ? 'modifica_sottotratto'
                : 'modifica_statistica',
            target: entry.key,
            valueExpression: '${entry.value}',
            duration: kind == 'jump' ? '0' : '1',
            durationUnit: 'turni',
          ),
        );
      }
    } else {
      details = kind == 'strike'
          ? '${damage + 20} danni · ignora le resistenze, mantiene Difesa e Scudi.'
          : kind == 'ray'
          ? '${damage + 5} danni Magia + ${damage + 10} danni Oculum.'
          : kind == 'lever'
          ? '${damage + 10} danni perforanti.'
          : '${damage + 15} danni Oculum.';
    }
    bool activate() {
      if (spendArtSkillCostResource(resource, cost) != cost) return false;
      cooldown?.activate();
      final messages = applyStructuredEffectsOnActivation(
        [...effects, ...form.effettiStrutturati],
        source: skill.nome,
        spentResources: {resource: cost},
      );
      setState(() {
        risultato =
            '${skill.nome}: $details\nCosto: $cost $resource · CD ${cooldown?.amount ?? 0} ${cooldown?.unit ?? 'turni'}.${messages.isEmpty ? '' : '\n${messages.join('\n')}'}';
        aggiungiLog(risultato);
      });
      if (realtimeService?.isConnected == true) {
        unawaited(realtimeService!.sendPartyLog(risultato));
      }
      programmaSalvataggio();
      notifyActiveSheetSummaryChanged();
      return true;
    }

    final attack = _thresholdAttacks[kind];
    if (attack != null && currentCombatIsActive()) {
      final owner = _eivaRoute;
      final route = owner is _EivaFightRoute ? owner : null;
      final fight = _eivaAnchor(onlineCombatEncounterId);
      var committed = false;
      bool available() =>
          !committed &&
          mounted &&
          !outsideFight &&
          currentCombatIsActive() &&
          (route == null ||
              (identical(_eivaRoute, route) &&
                  route.isActive &&
                  !route.panels.closed &&
                  route.anchor == fight)) &&
          (fight == null || _eivaAnchor(onlineCombatEncounterId) == fight) &&
          startingCampaignId == activeCampaignId &&
          _stat35CanEdit &&
          startingSheetTag == sheetTagAt(schedaCorrente) &&
          controlsOnlineCombatSheet(startingSheetTag) &&
          skills.contains(skill) &&
          skill.forme.firstOrNull == form &&
          form.cooldownStrutturato == cooldown &&
          (cooldown?.ready ?? true) &&
          artSkillCostResourceAvailable(resource) >= cost;
      if (!available()) return;
      await planOnlineAttack(
        resourceAlreadySpent: form.azioneGratuita,
        thresholdAttack: (
          kind: '$kind',
          name: skill.nome,
          element: attack.element,
          bonus: attack.bonus,
          summary:
              '${skill.nome} · $cost ${resource == 'volonta' ? 'Volontà' : resource} · CD ${cooldown?.amount ?? 0} · $details',
          available: available,
          commit: () {
            if (!available()) return false;
            committed = true;
            return activate();
          },
        ),
      );
      return;
    }
    if (!activate()) return;
    if (kind == 'jump') {
      ensureHiddenEyeDefaults();
      final reflexes = hiddenEyeStats
          .where((stat) => stat.id == 'riflessi')
          .firstOrNull;
      try {
        if (reflexes != null) {
          await tiraSottotrattoOcchio(reflexes, actionLabel: 'Doppio salto');
        }
      } finally {
        activeStructuredEffects.removeWhere(
          (effect) =>
              '${effect['effectId']}'.startsWith('threshold:Doppio salto:'),
        );
        invalidateDerivedDataCaches();
        aggiungiLog(
          'Doppio salto: azione conclusa, rimossi +3 Riflessi e +2 Materia.',
        );
        programmaSalvataggio();
        notifyActiveSheetSummaryChanged();
      }
    }
  }
}
