part of '../../main.dart';

CharacterArt oculumStarterArtForMaster(CharacterArt preset) {
  final art = CharacterArt.fromJson(preset.toJson());
  art.descrizione = '[Richiede: ???]\n${art.descrizione}';
  art.openDescription = '[Richiede: ???]\n${art.openDescription}';
  for (final skill in art.skills) {
    skill.evo1 = '[Richiede: ???]\n${skill.evo1}';
    skill.evo2 = '[Richiede: ???]\n${skill.evo2}';
    skill.evo3 = '[Richiede: ???]\n${skill.evo3}';
  }
  return art;
}

/// A fully saved starting choice. The four core bonuses are applied when the
/// tutorial is confirmed; the prose is also retained on the generated title
/// or racial trait so the Master can always inspect its origin.
class OculumStarterChoice {
  const OculumStarterChoice({
    required this.id,
    required this.nome,
    required this.descrizione,
    this.luogo = '',
    this.percorsi = const [],
    this.resilienza = 0,
    this.volonta = 0,
    this.materia = 0,
    this.oculum = 0,
    this.obser = 0,
    this.puntoCieco = '',
    this.conMaster = false,
  });

  final String id;
  final String nome;
  final String descrizione;
  final String luogo;
  final List<String> percorsi;
  final int resilienza;
  final int volonta;
  final int materia;
  final int oculum;
  final int obser;
  final String puntoCieco;
  final bool conMaster;

  Map<String, int> get statBonuses => {
    'resilienza': resilienza,
    'volonta': volonta,
    'materia': materia,
    'oculum': oculum,
  };
}

const oculumStarterBackgroundBonuses = {
  'facile': 5,
  'normale': 4,
  'difficile': 3,
  'oculum': 2,
};

int oculumStarterBackgroundBonus(OculumStarterChoice origin, String difficulty) =>
    origin.conMaster
    ? 0
    : oculumStarterBackgroundBonuses[difficulty] ??
          oculumStarterBackgroundBonuses['normale']!;

/// Initial experience is deliberately unpredictable but never exceeds the
/// creation cap requested for a new sheet.
int oculumStarterInitialExperience(Random random) => random.nextInt(121);

int oculumStarterMartialBonus(Random random) => random.nextInt(10) + 3;

bool oculumStarterSubtraitAllocationValid(
  Map<String, int> points,
  Iterable<String> allowed,
) {
  final ids = allowed.toSet();
  return points.entries.every(
        (e) => ids.contains(e.key) && e.value >= 0 && e.value <= 3,
      ) &&
      points.values.fold<int>(0, (sum, value) => sum + value) == 9;
}

String oculumMonsterBirthplace(String origin) =>
    const ['oblio', 'errante'].contains(origin.toLowerCase())
    ? 'dal nulla'
    : 'dalla terra';

int oculumStarterSubtraitPointsRemaining(Map<String, int> allocation) =>
    max(0, 9 - allocation.values.fold<int>(0, (sum, value) => sum + value));

void oculumApplyStarterSubtraits(
  List<HiddenEyeStat> stats,
  Map<String, int> previous,
  Map<String, int> next,
) {
  if (!oculumStarterSubtraitAllocationValid(next, stats.map((s) => s.id))) {
    throw ArgumentError('Distribuisci 9 punti, massimo 3 per sottotratto.');
  }
  for (final stat in stats) {
    stat.valore += (next[stat.id] ?? 0) - (previous[stat.id] ?? 0);
  }
  final savedNext = Map<String, int>.from(next);
  previous
    ..clear()
    ..addAll(savedNext);
}

/// Ogni creatura cresce con il suo rango: Mostro 9, Mini-Boss 11 e Boss 13
/// punti statistica liberamente distribuibili per livello.
int oculumMonsterStatPointsPerLevel(String type) {
  final normalized = type.toLowerCase();
  if (normalized.contains('mini') && normalized.contains('boss')) return 11;
  if (normalized.contains('boss')) return 13;
  return 9;
}

int oculumMonsterStatPointsPerGrade(String type) {
  final normalized = type.toLowerCase();
  if (normalized.contains('mini') && normalized.contains('boss')) return 12;
  if (normalized.contains('boss')) return 15;
  return 10;
}

/// Le Skill generiche del Monster Book non implicano un’Oculum Art: la
/// descrizione esplicita e i dati di creazione determinano se la creatura
/// usa davvero Oculum.
bool oculumMonsterHasOculumArt(MonsterBookEntry monster) {
  if ((monster.stats['oculumArt'] ?? 0) > 0) return true;
  final text = '${monster.descIt} ${monster.descEn}'.toLowerCase();
  if (RegExp(
    r'\b(nessuna?\s+(oculum\s+)?art|senza\s+(oculum\s+)?art|no\s+(oculum\s+)?art|without\s+(an?\s+)?(oculum\s+)?art)\b',
  ).hasMatch(text)) {
    return false;
  }
  return RegExp(r'\b(oculum\s+art|art\s+oculum)\b').hasMatch(text) ||
      (monster.stats['oculum'] ?? 0) > 0;
}

String _monsterBookDefaultCostResource(MonsterBookEntry monster) {
  if (oculumMonsterHasOculumArt(monster)) return 'oculum';
  for (final resource in ['volonta', 'materia', 'resilienza']) {
    if ((monster.stats[resource] ?? 0) > 0) return resource;
  }
  return 'nessuna';
}

String oculumMonsterBookSkillBaseId(String id) =>
    id.replaceFirst(RegExp(r'_variante_[a-z]+$'), '');

bool oculumMonsterBookSkillIsPassive(String id) {
  final base = oculumMonsterBookSkillBaseId(id);
  if (base == oculumBunnysDeathHealSkill) return true;
  return base == 'nuvi_flight' ||
      const {
        'doppione_illness_passive',
        'metallic_quick_passive',
        'time_cyclops_halo',
        'minor_construct_shield',
        'wrong_bandit_sword',
        'strange_presence_watch',
      }.contains(base) ||
      base == 'bone_kill_regen' ||
      base == 'ogor_core' ||
      base == 'monk_ki_hunt' ||
      base == 'lavastrello_hunter' ||
      base == 'lavastrello_nest_intuition' ||
      base == 'bramble_arduous_challenge' ||
      base == 'scostu_breath' ||
      base == 'scostu_recover' ||
      base == 'fuocherelli_second_life' ||
      base == 'feralis_kill_rebirth' ||
      base == 'feralis_elemental_resistance' ||
      base == 'gran_base_counter' ||
      base == 'evergreen_disguise' ||
      base == 'masked_green_memory' ||
      base == 'masked_violet_recovery' ||
      base == 'masked_angelic_memory' ||
      base == 'armored_seed_shell' ||
      base == 'blade_skull_vampirism' ||
      base == 'bringi_seeds' ||
      base == 'blade_skull_critical' ||
      base == 'inferno_in_corpo' ||
      base.startsWith('runic_') ||
      base == 'inverno_in_corpo' ||
      base.startsWith('lava_regeneration_') ||
      (base.startsWith('riccio_aculeo_') && base.endsWith('_armatura'));
}

MonsterConcreteTechnique? _activeConcreteMonsterTechnique(String id) {
  final canonicalId = oculumMonsterBookSkillBaseId(id);
  final technique = monsterBookConcreteTechnique(canonicalId);
  return technique != null &&
          (oculumPlanarTechnique(canonicalId) != null ||
              technique.text() == monsterBookSkillText(canonicalId))
      ? technique
      : null;
}

/// Natural techniques belong to Skills, including on creatures that also
/// possess an Art. The original catalogue Art remains available for exports.
final _naturalMonsterTechniqueIds = <String>{
  oculumBunnysHealSkill,
  oculumBunnysDeathHealSkill,
  'common_wolf_bite',
  'common_wolf_flank',
  'kobold_quarry_pick',
  'kobold_shale_cover',
  'kobold_postea_spark',
  'kobold_postea_plate',
  'gnoll_snow_hook',
  'gnoll_snow_howl',
  'gnoll_diabolic_lance',
  'gnoll_diabolic_step',
  'goblin_pitch_flask',
  'goblin_smoke_roll',
  'inferno_in_corpo',
  'inverno_in_corpo',
  'dirty_strike',
  'run_laugh',
  'junk',
  'tripwire',
  'den_move',
  'pack_attack',
  'scattered_bones',
  'reassemble',
  'hollow',
  'rotten_bite',
  'slow_step',
  'feint',
  'quick_hand',
  'backstab',
  'leg_bite',
  'predator',
  'wolf_pack',
  'blood_scent',
  'predator_laugh',
  'rend',
  'dive',
  'wingbeat',
  'brutal_charge',
  'hurt_rage',
  'shoulder',
  'web',
  'climb',
  'formation',
  'short_order',
  'counterattack',
  'innocent_object',
  'sticky_tongue',
  'ground_maul',
  'grab',
  'hard_head',
  'coordinated_assault',
  'drag',
  'howl',
  'stone_tail',
  'mineral_skin',
  'long_arms',
  'massive_body',
  'seismic_punch',
  'cracks',
  'dive_claw',
  'carry',
  'defensive_wings',
  'maze_charge',
  'blind_fury',
  'corridor_memory',
  'destroying_step',
  'grab_throw',
  'growing_anger',
  'wing_hit',
  'coordinated_heads',
  'head_fury',
  'poison_tongue',
  ...oculumCanonicalBasicTechniqueIds,
};

bool oculumMonsterTechniqueIsNatural(MonsterBookEntry monster, String id) =>
    monster.encounterRules[oculumEivaFamilyIdRule] ==
        oculumPiovraSucchiasangueId
    ? oculumPiovraNaturalSkillIds(monster).contains(id)
    : id.startsWith(oculumMonsterProgressionPrefix) ||
          monster.id == oculumFrutibushId ||
          (monster.id == 'durafur' && id == 'durafur_fur_fury')
    ? true
    : id.startsWith('masked_')
    ? monsterBookConcreteTechnique(id)?.costResource != 'oculum'
    : !const {
            'fiaccolata',
            'topino_backstep',
            'cura_topesca',
            'topino_poison_knife',
          }.contains(oculumMonsterBookSkillBaseId(id)) &&
          (id.startsWith('runic_') ||
              id.startsWith('bramble_') ||
              id.startsWith('thunderbird_') ||
              id.startsWith('scostu_') ||
              id.startsWith('fuocherelli_') ||
              id.startsWith('feralis_') ||
              id.startsWith('gran_') ||
              id.startsWith('evergreen_') ||
              id.startsWith('lavastrello_') ||
              id.startsWith('monk_') ||
              id.startsWith('bone_') ||
              id.startsWith('ogor_') ||
              id.startsWith('cult_') ||
              id.startsWith('teirak_') ||
              id.startsWith('laer_') ||
              id.startsWith('turret_') ||
              id.startsWith('sword_puppet_') ||
              id.startsWith('deadly_') ||
              !oculumMonsterHasOculumArt(monster) ||
              _naturalMonsterTechniqueIds.contains(
                oculumMonsterBookSkillBaseId(id),
              ));

List<CharacterSkill> oculumMonsterBookSkills(MonsterBookEntry monster) =>
    _monsterBookSkills(monster);

List<CharacterSkill> _monsterBookSkills(
  MonsterBookEntry monster, {
  CharacterArt? catalogueArt,
}) {
  if (oculumWitheredLarvaMonster(monster)) {
    return [
      ...oculumWitheredLarvaSkills(monster),
      for (final id in monster.skillIds.where(
        (id) => id.startsWith(oculumMonsterProgressionPrefix),
      ))
        _naturalMonsterSkill(
          monster,
          id,
          oculumProgressionArtSkill(monster, id),
        ),
    ];
  }
  if (monster.id.startsWith('pawn_guardiano')) {
    return [
      for (final id in monster.skillIds.where(
        (id) => id.startsWith(oculumMonsterProgressionPrefix),
      ))
        _naturalMonsterSkill(
          monster,
          id,
          oculumProgressionArtSkill(monster, id),
        ),
    ];
  }
  final art = catalogueArt ?? oculumMonsterBookArt(monster);
  final ids = monsterBookUsableSkillIds(monster);
  return [
    for (var index = 0; index < min(ids.length, art.skills.length); index++)
      if (oculumMonsterTechniqueIsNatural(monster, ids[index]))
        _naturalMonsterSkill(monster, ids[index], art.skills[index]),
  ];
}

CharacterSkill _naturalMonsterSkill(
  MonsterBookEntry monster,
  String id,
  ArtSkill source,
) {
  final passive = oculumMonsterBookSkillIsPassive(id);
  final sacrificial = const {
    'goblin_kamikaze_explosion',
    'thunder_bot_explosion',
  }.contains(id);
  final baseId = oculumMonsterBookSkillBaseId(id);
  final requiredLevel = monsterBookConcreteTechnique(id)?.requiredLevel ?? 0;
  final forms = [
    for (var form = 0; form < 3; form++)
      _naturalMonsterSkillForm(
        monster: monster,
        id: id,
        source: source,
        form: form,
        passive: passive,
        sacrificial: sacrificial,
        baseId: baseId,
        requiredLevel: requiredLevel,
      ),
  ];
  return CharacterSkill(
    nome: source.nome,
    tipo: forms.first.tipo,
    costo: forms.first.costo,
    cooldown: forms.first.cooldown,
    descrizione: forms.first.descrizione,
    equipaggiata: true,
    forme: forms,
  );
}

CharacterSkillForm _naturalMonsterSkillForm({
  required MonsterBookEntry monster,
  required String id,
  required ArtSkill source,
  required int form,
  required bool passive,
  required bool sacrificial,
  required String baseId,
  required int requiredLevel,
}) {
  final sourceText = source.testoEvoluzione(form + 1);
  final resource = passive || sacrificial
      ? 'nessuna'
      : source.risorsaCostoPerLivello(form + 1);
  final noResource = resource == 'nessuna';
  final minimum = passive || sacrificial || noResource
      ? 0
      : source.oculumMinimoPerLivello(form + 1);
  final maximum = passive || sacrificial || noResource
      ? 0
      : source.oculumMassimoPerLivello(form + 1);
  final resourceLabel = oculumArtSkillCostResourceLabel(resource);
  final spendsOculum = resource == 'oculum';
  return CharacterSkillForm(
    nome: const ['I', 'II', 'III'][form],
    unlockRequirements: id.startsWith(oculumMonsterProgressionPrefix)
        ? {
            ...oculumProgressionRequirements(
              id,
              form,
              requiredLevel + form * 3,
            ),
            'element': monster.elementId,
          }
        : null,
    tipo: passive ? 'Passiva mostro' : 'Skill naturale mostro',
    livello:
        '${switch (baseId) {
          'rock_slime_ball' => const [0, 5, 13][form],
          'rock_slime_bounce' => const [1, 6, 12][form],
          'rock_slime_harden' => const [0, 3, 10][form],
          _ => requiredLevel + form * 3,
        }}',
    costo: baseId == oculumBunnysHealSkill
        ? 'Oculum pari al livello del bersaglio'
        : passive || sacrificial || noResource
        ? 'Nessun costo'
        : '$minimum/$maximum $resourceLabel',
    costoStrutturato: OculumSkillCost(
      resource: resource,
      amountExpression: '$minimum',
      variable: minimum != maximum,
      minimum: minimum,
      maximum: maximum,
    ),
    cooldown: passive
        ? '0 turni'
        : '${source.cooldownPerLivello[form].amount} turni',
    cooldownStrutturato: OculumAbilityCooldown.fromJson(
      source.cooldownPerLivello[form].toJson(),
    ),
    descrizione: sourceText
        .replaceAll(
          RegExp(r'Costo:[^\n]*\.?(?:\n|$)', caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(r'\(\s*\d+\s*/\s*\d+\s+[^)]*\)'),
          passive || sacrificial
              ? '(nessun costo)'
              : '($minimum/$maximum $resourceLabel)',
        ),
    oculumMinimoUtilizzabile: spendsOculum ? minimum : 0,
    oculumMassimoUtilizzabile: spendsOculum ? maximum : 0,
    oculumLimitiConfiguratiManualmente: spendsOculum,
    effettiStrutturati: [
      for (final effect in source.effettiPerLivello[form])
        oculumStatPaidEffect(
          // oculumStatPaidEffect already owns a copy. Only prepare another
          // formula when the resource expression actually needs rewriting.
          !effect.valueExpression.contains('oculum_spent') ||
                  effect.valueExpression.contains('obser_spent')
              ? effect
              : OculumStructuredEffect.fromJson({
                  ...effect.toJson(),
                  'valueExpression': effect.valueExpression.replaceAll(
                    'oculum_spent',
                    resource.startsWith('item:') ||
                            resource.startsWith('material:')
                        ? '0'
                        : '${resource}_spent',
                  ),
                }),
          source.effettiPerLivello[form].any(
                (effect) =>
                    effect.type == 'planar' &&
                    effect.target == 'speed_increase',
              )
              ? 'nessuna'
              : resource,
        ),
    ],
  );
}

CharacterArt? oculumMonsterBookImportArt(MonsterBookEntry monster) =>
    _monsterBookImportArt(monster);

CharacterArt? _monsterBookImportArt(
  MonsterBookEntry monster, {
  CharacterArt? catalogueArt,
}) {
  if (oculumWitheredLarvaMonster(monster)) return null;
  final art = catalogueArt ?? oculumMonsterBookArt(monster);
  if (oculumIsSoulFighter(monster.id)) return art;
  if (monster.id.startsWith('pawn_guardiano')) return art;
  final ids = monsterBookUsableSkillIds(monster);
  art.skills = [
    for (var index = 0; index < min(ids.length, art.skills.length); index++)
      if (!oculumMonsterTechniqueIsNatural(monster, ids[index]))
        art.skills[index],
  ];
  return art.openName.isNotEmpty ||
          art.skills.isNotEmpty ||
          monster.id == 'golem_runico'
      ? art
      : null;
}

// Personal catalogue entries and deliberately scripted encounter kits are not
// rerolled. In particular, Nuvì has only its natural flight.
final _builtinMonsterLoadoutEntries = {
  for (final entry in defaultMonsterBookEntries) entry.id: entry,
};

bool _hasFixedMonsterLoadout(MonsterBookEntry monster) {
  final id = monster.id.split('_variante_').first;
  final builtin = _builtinMonsterLoadoutEntries[monster.id];
  return builtin == null ||
      !listEquals(builtin.skillIds, monster.skillIds) ||
      builtin.encounterRules['loadoutPolicy'] !=
          monster.encounterRules['loadoutPolicy'] ||
      (monster.isNpc &&
          (!identical(monster, builtin) ||
              monster.encounterRules['loadoutPolicy'] != 'sample_three')) ||
      monster.encounterRules['fixedInkLoadout'] == true ||
      oculumMonsterHasFixedProgressionSkills(monster) ||
      id.startsWith('pawn_guardiano') ||
      id.startsWith('uomo_maschera') ||
      monster.encounterRules['lunarGuardian'] == true ||
      oculumWitheredLarvaMonster(monster) ||
      const {
        'ombra_ignota',
        'guardiano_solare',
        'nuvola_in_bottiglia',
        'slime_roccioso',
      }.contains(id);
}

bool _isGeneratedMonsterOpen(CharacterArt art) => const [
  'Difesa totale · ',
  'Istinto vigile · ',
  'Assalto finale · ',
  'Open — ',
].any(art.openName.startsWith);

Iterable<String> _authoredMonsterUltimateIds(MonsterBookEntry monster) {
  final ids = monster.encounterRules['authoredUltimateIds'];
  return ids is List ? ids.whereType<String>().toSet() : const [];
}

CharacterArt? _configureAuthoredMonsterOpen(CharacterArt art, String id) {
  final technique = monsterBookConcreteTechnique(id);
  final effects = _monsterBookGenericEffects(id)?.firstOrNull;
  if (technique == null || effects == null || effects.isEmpty) return null;
  final cost = technique.costResource == 'nessuna'
      ? ''
      : '\nCosto: ${technique.minimums.first}/${technique.maximums.first} '
            '${oculumArtSkillCostResourceLabel(technique.costResource)}.';
  art
    ..openName = technique.name
    ..openDescription =
        'Richiede livello ${technique.requiredLevel}. Abilita ${technique.name}.'
    ..openDescriptionEffects = [
      OculumStructuredEffect(
        id: 'monster_open_ultimate_$id',
        type: 'modifica_statistica',
        target: 'monster_open_marker',
        valueExpression: '0',
        mode: 'finche_attivo',
      ),
    ]
    ..openSkill = '${technique.action}$cost'
    ..openSkillType = technique.kind
    ..openSkillEffects = effects
    ..openSkillCooldown = OculumAbilityCooldown(
      amount: technique.cooldowns.first,
      startsReady: technique.startsReady,
    )
    ..monsterOpenSkill = true;
  if (oculumBanditOpen(id)) {
    return oculumCompleteMonsterOpen(
      art,
      name: technique.name,
      level: technique.requiredLevel,
      grade: oculumGradeForLevel(technique.requiredLevel),
    );
  }
  return art;
}

/// The dossier lists real alternative Opens. Each new sheet persists just
/// the chosen Open and its separate buff, skill and cooldowns.
List<CharacterArt> oculumMonsterBookOpenPool(
  MonsterBookEntry monster, {
  CharacterArt? primary,
  int? level,
  int? grade,
}) {
  final art = primary ?? oculumMonsterBookArt(monster);
  final authored = [
    for (final id in _authoredMonsterUltimateIds(monster))
      if (_configureAuthoredMonsterOpen(
            CharacterArt(
              nome: art.nome,
              tipo: art.tipo,
              descrizione: art.descrizione,
              skills: oculumBanditOpen(id) ? art.skills : const [],
            ),
            id,
          )
          case final CharacterArt open)
        open,
  ];
  if (authored.isNotEmpty) return authored;
  if (art.openName.trim().isEmpty) return [];
  if (_hasFixedMonsterLoadout(monster)) return [art];

  final baseLevel = max(0, monster.stats['level'] ?? 0);
  final effectiveGrade = (grade ?? oculumGradeForLevel(level ?? baseLevel))
      .clamp(0, _monsterOpenGradeEntryLevels.length - 1)
      .toInt();
  final effectiveLevel = max(
    0,
    level ?? max(baseLevel, _monsterOpenGradeEntryLevels[effectiveGrade]),
  );
  final requiredLevel = min(
    effectiveLevel,
    max(baseLevel, _monsterOpenGradeEntryLevels[effectiveGrade]),
  );
  final generatedOpen = _isGeneratedMonsterOpen(art);
  final primaryOpen = generatedOpen
      ? oculumCompleteMonsterOpen(
          CharacterArt(
            nome: art.nome,
            tipo: art.tipo,
            descrizione: art.descrizione,
            skills: art.skills,
          ),
          name: monster.nameIt,
          level: requiredLevel,
          grade: effectiveGrade,
        )
      : art;
  final element = oculumNormalizeElementId(monster.elementId);
  final guard = primaryOpen.openSkillEffects.any(
    (effect) =>
        effect.enabled && const {'difesa', 'scudo'}.contains(effect.type),
  );
  final canAttack = art.skills.any(
    (skill) => skill
        .effettiEvoluzione(1)
        .any(
          (effect) =>
              effect.enabled &&
              effect.type == 'danno' &&
              oculumNormalizeElementId(effect.elementType) == element,
        ),
  );
  final (name, skill, effect) = switch ((guard, canAttack)) {
    (true, true) => (
      'Impeto trattenuto',
      'Raccoglie l’energia del proprio elemento per potenziare il prossimo attacco.',
      OculumStructuredEffect(
        type: 'danno',
        valueExpression: '8+livello*2+monster_open_bonus',
        elementType: element,
        mode: 'prossima_azione',
        duration: '',
      ),
    ),
    (true, false) => (
      'Sottrarsi al colpo',
      'Cambia posizione per uscire dalla traiettoria del colpo.',
      OculumStructuredEffect(
        type: 'velocita',
        valueExpression: '5+monster_open_bonus',
        duration: '1',
      ),
    ),
    _ => (
      'Tenuta naturale',
      'Riduce il profilo esposto e rafforza la propria Difesa.',
      OculumStructuredEffect(
        type: 'difesa',
        valueExpression: '5+livello+monster_open_bonus',
        duration: '1',
      ),
    ),
  };
  return [
    primaryOpen,
    oculumCompleteMonsterOpen(
      CharacterArt(
        nome: art.nome,
        tipo: art.tipo,
        descrizione: art.descrizione,
        skills: const [],
        openName: '$name · ${monster.nameIt}',
        openDescription:
            'Richiede livello $requiredLevel. ${monster.nameIt} concentra le proprie capacità.',
        openDescriptionEffects: [
          OculumStructuredEffect(
            id: 'monster_open_ultimate_alt_${monster.id}',
            type: 'modifica_statistica',
            target: 'monster_open_marker',
            valueExpression: '0',
            mode: 'finche_attivo',
          ),
        ],
        openBuff: '+1 Volontà. Il Buff potenzia anche la Skill Open.',
        openBuffEffects: [
          OculumStructuredEffect(
            type: 'modifica_statistica',
            target: 'volonta',
            valueExpression: '1',
            mode: 'finche_attivo',
          ),
        ],
        openSkill: skill,
        openSkillEffects: [effect],
      ),
      name: monster.nameIt,
      level: requiredLevel,
      grade: effectiveGrade,
    ),
  ];
}

CharacterArt? oculumMonsterBookWeakOpen(
  MonsterBookEntry monster,
  CharacterArt primary,
) =>
    _hasFixedMonsterLoadout(monster) ||
        _authoredMonsterUltimateIds(monster).isNotEmpty ||
        monster.isBoss ||
        monster.isMiniBoss
    ? null
    : oculumMonsterWeakOpen(primary);

final _monsterLoadoutEffectSourcePattern = RegExp(r'^(.+)_forma_\d+_\d+$');

String _monsterLoadoutSourceId(
  Iterable<OculumStructuredEffect> effects,
  List<String> knownIds,
  String catalogueId,
) {
  final origins = <String>{
    for (final effect in effects)
      if (_monsterLoadoutEffectSourcePattern.firstMatch(effect.id)?.group(1)
          case final String origin)
        origin,
  };
  final matches = knownIds
      .where((id) => origins.contains(oculumMonsterBookSkillBaseId(id)))
      .take(2)
      .toList();
  // Authored/composite effects need not use generated effect IDs. The explicit
  // catalogue ID-to-slot pairing used by the importer remains authoritative.
  return matches.length == 1 ? matches.single : catalogueId;
}

String? _monsterLoadoutConfiguredSourceId(
  String configuredId,
  Iterable<String> candidateIds,
) {
  final ids = candidateIds.toList(growable: false);
  if (ids.contains(configuredId)) return configuredId;
  final canonical = oculumMonsterBookSkillBaseId(configuredId);
  final matches = ids
      .where((id) => oculumMonsterBookSkillBaseId(id) == canonical)
      .take(2)
      .toList();
  return matches.length == 1 ? matches.single : null;
}

({List<CharacterSkill> skills, CharacterArt? art, CharacterArt? weakOpen})
oculumMonsterBookLoadout(
  MonsterBookEntry monster, {
  required Random random,
  int? level,
  int? grade,
}) {
  final catalogueArt = oculumWitheredLarvaMonster(monster)
      ? null
      : oculumMonsterBookArt(monster);
  final natural = _monsterBookSkills(monster, catalogueArt: catalogueArt);
  if (_hasFixedMonsterLoadout(monster)) {
    return (
      skills: natural,
      art: _monsterBookImportArt(monster, catalogueArt: catalogueArt),
      weakOpen: null,
    );
  }
  final sourceIds = monsterBookUsableSkillIds(monster);
  final sourceByArt = Map<ArtSkill, String>.identity();
  final catalogueSkills = catalogueArt?.skills ?? const <ArtSkill>[];
  for (
    var index = 0;
    index < min(sourceIds.length, catalogueSkills.length);
    index++
  ) {
    final skill = catalogueSkills[index];
    sourceByArt[skill] = _monsterLoadoutSourceId(
      skill.effettiPerLivello.expand((effects) => effects),
      sourceIds,
      sourceIds[index],
    );
  }
  final naturalIds = sourceIds
      .where((id) => oculumMonsterTechniqueIsNatural(monster, id))
      .toList();
  final sourceByNatural = Map<CharacterSkill, String>.identity();
  for (var index = 0; index < min(naturalIds.length, natural.length); index++) {
    final skill = natural[index];
    sourceByNatural[skill] = _monsterLoadoutSourceId(
      skill.forme.expand((form) => form.effettiStrutturati),
      sourceIds,
      naturalIds[index],
    );
  }
  final openPool = oculumMonsterBookOpenPool(
    monster,
    primary: catalogueArt,
    level: level,
    grade: grade,
  );
  final art = _monsterBookImportArt(monster, catalogueArt: catalogueArt);

  // Internal selection keys are source IDs. Display/custom names are untouched.
  final candidates = <String, int>{};
  final multiTarget = <String>{};
  final rolesBySkill = <String, Set<OculumCombatAbilityRole>>{};
  final innateIds = oculumPiovraNaturalSkillIds(monster).toSet();
  bool hasMultipleTargets(Iterable<OculumStructuredEffect> effects) =>
      effects.any(
        (effect) =>
            effect.enabled &&
            (effect.maximumTargets > 1 || effect.allOpponents),
      );
  for (final skill in natural.where(
    (skill) => !skill.passiva && !innateIds.contains(sourceByNatural[skill]),
  )) {
    final sourceId = sourceByNatural[skill]!;
    final form = skill.forme.firstOrNull;
    if (form?.unlockRequirements['open'] == true) continue;
    candidates[sourceId] = readIntValue(form?.livello);
    if (form != null) {
      rolesBySkill[sourceId] = oculumCombatAbilityRoles(
        form.effettiStrutturati,
        explicitType: skill.tipo,
      );
    }
    if (form != null && hasMultipleTargets(form.effettiStrutturati)) {
      multiTarget.add(sourceId);
    }
  }
  for (final skill in art?.skills ?? const <ArtSkill>[]) {
    final sourceId = sourceByArt[skill]!;
    final requirements = skill.unlockRequirementsPerLevel.first;
    if (skill.tipoPerLivello(1).toLowerCase().contains('passiv') ||
        requirements['open'] == true) {
      continue;
    }
    candidates[sourceId] = readIntValue(
      requirements['level'] ??
          RegExp(
            r'Richiede livello\s+(\d+)',
            caseSensitive: false,
          ).firstMatch(skill.testoEvoluzione(1))?[1],
    );
    rolesBySkill[sourceId] = oculumCombatAbilityRoles(
      skill.effettiEvoluzione(1),
      explicitType: skill.tipoPerLivello(1),
    );
    if (hasMultipleTargets(skill.effettiEvoluzione(1))) {
      multiTarget.add(sourceId);
    }
  }
  final atLevel = level ?? monster.stats['level'] ?? 0;
  final eligible =
      candidates.keys.where((name) => candidates[name]! <= atLevel).toList()
        ..shuffle(random);
  final future =
      candidates.keys.where((name) => candidates[name]! > atLevel).toList()
        ..shuffle(random);
  final signatureId = '${monster.encounterRules['signatureSkillId'] ?? ''}';
  final signature = _monsterLoadoutConfiguredSourceId(
    signatureId,
    candidates.keys,
  );
  final fixedIds = monster.encounterRules['fixedSkillIds'];
  final chosen = <String>{
    if (signature != null && candidates.containsKey(signature)) signature,
    if (fixedIds is List)
      for (final id in fixedIds.whereType<String>().take(3))
        if (_monsterLoadoutConfiguredSourceId(id, candidates.keys)
            case final String sourceId)
          sourceId,
  };
  final areaMove = eligible
      .where((name) => !chosen.contains(name) && multiTarget.contains(name))
      .firstOrNull;
  if (areaMove != null &&
      chosen.length < 3 &&
      !chosen.any(
        (name) => multiTarget.contains(name) && eligible.contains(name),
      )) {
    chosen.add(areaMove);
  }
  final availableRoles = {for (final name in eligible) ...?rolesBySkill[name]};
  if (fixedIds is! List &&
      availableRoles.length == OculumCombatAbilityRole.values.length &&
      random.nextInt(4) != 0) {
    for (final role in OculumCombatAbilityRole.values) {
      if (chosen.any((name) => rolesBySkill[name]?.contains(role) == true)) {
        continue;
      }
      final pick = eligible
          .where(
            (name) =>
                !chosen.contains(name) &&
                rolesBySkill[name]?.contains(role) == true,
          )
          .firstOrNull;
      if (pick != null && chosen.length < 3) chosen.add(pick);
    }
  }
  for (final name in [...eligible, ...future]) {
    if (chosen.length == 3) break;
    chosen.add(name);
  }

  final selectedNatural = [
    for (final skill in natural)
      if (skill.passiva ||
          innateIds.contains(sourceByNatural[skill]) ||
          chosen.remove(sourceByNatural[skill]))
        skill,
  ];
  if (art != null) {
    if (openPool.isNotEmpty) {
      final selected = _isGeneratedMonsterOpen(art)
          ? openPool[random.nextInt(openPool.length)]
          : openPool.first;
      art
        ..openName = selected.openName
        ..openDescription = selected.openDescription
        ..openDescriptionType = selected.openDescriptionType
        ..openBuff = selected.openBuff
        ..openBuffType = selected.openBuffType
        ..openBuffEffects = selected.openBuffEffects
        ..openDescriptionEffects = selected.openDescriptionEffects
        ..openSkill = selected.openSkill
        ..openSkillType = selected.openSkillType
        ..openSkillEffects = selected.openSkillEffects
        ..openDescriptionCooldown = selected.openDescriptionCooldown
        ..openBuffCooldown = selected.openBuffCooldown
        ..openSkillCooldown = selected.openSkillCooldown
        ..monsterOpenSkill = selected.monsterOpenSkill;
    }
    art.skills = [
      for (final skill in art.skills)
        if (skill.tipoPerLivello(1).toLowerCase().contains('passiv') ||
            chosen.remove(sourceByArt[skill]))
          skill,
    ];
  }
  return (
    skills: selectedNatural,
    art: art,
    weakOpen: art == null ? null : oculumMonsterBookWeakOpen(monster, art),
  );
}

/// An assortment, not three simultaneous bonuses. Existing/custom titles are
/// never rewritten; the selected visible title supplies its own trade-off.
List<OculumTitle> oculumMonsterBookTitles(MonsterBookEntry monster) {
  final body = '${monster.id} ${monster.speciesNameIt} ${monster.descIt}'
      .toLowerCase();
  final chaos =
      monster.elementId == 'chaos' ||
      monster.formTags.contains('Errante') ||
      body.contains('errante');
  if ((monster.isNpc && !chaos) ||
      monster.id.startsWith('pawn_guardiano') ||
      (!chaos &&
          RegExp(
            r'privo di logica|creatura senza coscienza',
          ).hasMatch(monster.descIt.toLowerCase())) ||
      (!chaos &&
          RegExp(r'\blarva\b').hasMatch(monster.speciesNameIt.toLowerCase()))) {
    return [];
  }
  final aerial = RegExp(
    r'arpia|grifone|corvo|angelo|vespa|pipistrello|falena',
  ).hasMatch(body);
  final armored = RegExp(
    r'golem|roccia|corazz|ferro|metallo|rinocer|tartarug|osso',
  ).hasMatch(body);
  final records = chaos
      ? <(String, String, String, String)>[
          (
            'Dove il mondo sbaglia',
            '@VC+2',
            '@CM-1',
            'Riconosci passaggi e geometrie impossibili, ma la realtà stabile ti mette a disagio.',
          ),
          (
            'Senza un ieri',
            '@Difesa+4',
            '@VC-1',
            'Nessun luogo conserva la tua storia intera; recuperare un ricordo richiede una testimonianza.',
          ),
          (
            'Ospite dell’ultima stanza',
            '@Danni+4',
            '@CM-1',
            'Senti quando una stanza ha trattenuto una presenza di Chaos; attirarne l’attenzione non è sempre un vantaggio.',
          ),
        ]
      : aerial
      ? <(String, String, String, String)>[
          (
            'Occhi sopra la tempesta',
            '@VC+2',
            '@Difesa-2',
            'Dall’alto distingui tracce e movimenti; le coperture basse ti nascondono le prede.',
          ),
          (
            'Custode del nido',
            '@CM+2',
            '@Danni-2',
            'Proteggi il luogo dove allevi o custodisci qualcuno; la tua minaccia è riconoscibile.',
          ),
          (
            'Artiglio del cielo spezzato',
            '@Danni+4',
            '@VC-1',
            'Il tuo passaggio lascia segni riconoscibili sulle superfici colpite.',
          ),
        ]
      : armored
      ? <(String, String, String, String)>[
          (
            'Cuore sotto le placche',
            '@Difesa+4',
            '@VC-1',
            'Porti sulla corazza le cicatrici degli scontri superati.',
          ),
          (
            'Peso del giuramento',
            '@Danni+3',
            '@CM-1',
            'Chi vede il tuo incedere può riconoscere la promessa che custodisci.',
          ),
          (
            'L’ultimo a cedere',
            '@CM+1 @Difesa+2',
            '@Danni-2',
            'Non abbandoni facilmente il luogo o il branco che hai scelto.',
          ),
        ]
      : <(String, String, String, String)>[
          (
            'Custode della soglia',
            '@Difesa+3',
            '@VC-1',
            'Conosci gli ingressi e le tracce del territorio che proteggi.',
          ),
          (
            'Fame dietro gli occhi',
            '@Danni+4',
            '@Difesa-2',
            'Il tuo modo di cacciare lascia una firma che un inseguitore può riconoscere.',
          ),
          (
            'Passo fra le ombre',
            '@CM+2',
            '@Danni-2',
            'Preferisci passaggi riparati e riconosci i nascondigli adatti al tuo corpo.',
          ),
        ];
  return [
    for (var i = 0; i < records.length; i++)
      OculumTitle(
        nome: records[i].$1,
        tipo: chaos ? 'Titolo di Chaos' : 'Titolo Mostro',
        ottenimento: 'Identità di ${monster.nameIt}.',
        leggenda: '${monster.nameIt}. ${records[i].$4}',
        buff: records[i].$2,
        puntoCieco: records[i].$3,
        skill: '',
        richiede: 'Attivo solo come Titolo visibile.',
        equipaggiato: chaos && i == 0,
        sempreVisibile: chaos && i == 0,
        visibleSelectionManual: chaos && i == 0,
        chiaveSistema: 'monster_identity_${monster.id}_$i',
      ),
  ];
}

CharacterArt oculumMonsterBookArt(MonsterBookEntry monster) {
  if (oculumIsSoulFighter(monster.id)) {
    return oculumSoulFighterArt(monster.skillIds);
  }
  if (monster.id == 'fayrek' &&
      monster.skillIds.every(
        (id) => id == 'fayrek_morso' || id == 'fayrek_guardia',
      )) {
    return CharacterArt(
      nome: 'Istinto cremisi',
      tipo: 'Art Mostro',
      descrizione: monster.descIt,
      skills: [
        for (final id in monsterBookUsableSkillIds(monster))
          ArtSkill(
            nome: monsterBookSkillText(id).split(' — ').first,
            livello: 1,
            evo1: monsterBookSkillForms(id).first,
            oculumMinimiPerLivello: const [1],
            oculumMassimiPerLivello: const [1],
            risorseCostoPerLivello: const ['oculum'],
            tipiPerLivello: [id == 'fayrek_morso' ? 'Attacco' : 'Supporto'],
            effettiPerLivello: [
              [
                if (id == 'fayrek_morso')
                  OculumStructuredEffect(
                    id: 'fayrek_morso',
                    type: 'danno',
                    valueExpression: 'danni+2',
                    recipient: 'bersaglio',
                    elementType: 'Fisico',
                    mode: 'immediato',
                  )
                else
                  OculumStructuredEffect(
                    id: 'fayrek_guardia',
                    type: 'difesa',
                    valueExpression: '2',
                    recipient: 'se_stesso',
                    mode: 'finche_attivo',
                    duration: '1',
                  ),
              ],
            ],
          ),
      ],
    );
  }
  if (monster.id == 'durafur') {
    const bonuses = [30, 40, 60];
    return CharacterArt(
      nome: 'Furia del Pelo Ferrigno',
      tipo: 'Tecnica naturale',
      descrizione: 'Una sola tecnica. La furia aumenta i Danni per tre turni.',
      skills: [
        ArtSkill(
          nome: 'Furia del Pelo Ferrigno',
          livello: 1,
          evo1: '+30 Danni per 3 turni.',
          evo2: '+40 Danni per 3 turni.',
          evo3: '+60 Danni per 3 turni.',
          risorseCostoPerLivello: const ['nessuna', 'nessuna', 'nessuna'],
          tipiPerLivello: const ['Supporto', 'Supporto', 'Supporto'],
          cooldownPerLivello: [
            for (final _ in bonuses)
              OculumAbilityCooldown(
                amount: 5,
                startsReady: false,
                initialRemaining: 2,
              ),
          ],
          effettiPerLivello: [
            for (final bonus in bonuses)
              [
                OculumStructuredEffect(
                  id: 'durafur_fur_fury_$bonus',
                  type: 'modifica_statistica',
                  target: 'danni',
                  valueExpression: '$bonus',
                  recipient: 'se_stesso',
                  mode: 'temporaneo',
                  duration: '3',
                ),
              ],
          ],
        ),
      ],
    );
  }
  final extra = monster.skillIds
      .where((id) => id.startsWith(oculumMonsterProgressionPrefix))
      .toList();
  if (extra.isEmpty) return _oculumAuthoredMonsterBookArt(monster);
  final authored = monster.skillIds
      .where((id) => !id.startsWith(oculumMonsterProgressionPrefix))
      .toList();
  final art = _oculumAuthoredMonsterBookArt(
    monster.copyWith(skillIds: authored),
    skillIds: authored,
  );
  art.skills.addAll(extra.map((id) => oculumProgressionArtSkill(monster, id)));
  if (authored.isEmpty && art.openName.isEmpty) {
    final level = monster.stats['level'] ?? 0;
    return oculumCompleteMonsterOpen(
      art,
      name: monster.nameIt,
      level: level,
      grade: oculumGradeForLevel(level),
    );
  }
  return art;
}

ArtSkill oculumProgressionArtSkill(MonsterBookEntry monster, String id) {
  final technique = monsterBookConcreteTechnique(id)!;
  final forms = monsterBookSkillForms(id);
  return ArtSkill(
    nome: technique.name,
    evo1: forms[0],
    evo2: forms[1],
    evo3: forms[2],
    risorseCostoPerLivello: List.filled(3, technique.costResource),
    oculumMinimiPerLivello: technique.minimums,
    oculumMassimiPerLivello: technique.maximums,
    cooldownPerLivello: technique.cooldowns.map(
      (n) => OculumAbilityCooldown(amount: n),
    ),
    effettiPerLivello: _monsterBookGenericEffects(id),
    unlockRequirementsPerLevel: [
      for (var i = 0; i < 3; i++)
        {
          ...oculumProgressionRequirements(
            id,
            i,
            technique.requiredLevel + i * 3,
          ),
          'element': monster.elementId,
        },
    ],
  );
}

CharacterArt _oculumAuthoredMonsterBookArt(
  MonsterBookEntry monster, {
  List<String>? skillIds,
}) {
  if (oculumWitheredLarvaMonster(monster)) {
    return oculumCompleteMonsterOpen(
      oculumWitheredLarvaArt(monster),
      name: monster.nameIt,
      level: monster.stats['level'] ?? 0,
      grade: oculumGradeForLevel(monster.stats['level'] ?? 0),
    );
  }
  final ids = skillIds ?? monsterBookUsableSkillIds(monster);
  final art = _rawMonsterBookArt(monster, ids);
  if (monster.id == 'guardiano_solare') {
    return oculumConfigureGuardianGoldArt(art);
  }
  if (monster.encounterRules['lunarGuardian'] == true) {
    return oculumConfigureLunarGuardianArt(
      art,
      infernal: monster.encounterRules['infernalIk'] == true,
    );
  }
  if (monster.encounterRules['cycleOpenName'] != null) {
    final phase = oculumMonsterCyclePhaseName(monster).isEmpty
        ? 'propria natura'
        : oculumMonsterCyclePhaseName(monster);
    final kind = '${monster.encounterRules['cycleOpenKind'] ?? 'danno'}';
    art.openName = '${monster.encounterRules['cycleOpenName']}';
    art.openDescription =
        '${monster.nameIt} raccoglie il proprio potere di $phase. Il Buff rafforza la creatura e la sua Skill Open.';
    art.openBuff =
        '+1 Volontà e +3 Difesa mentre attiva; potenzia anche la Skill Open.';
    art.openBuffEffects = [
      OculumStructuredEffect(
        type: 'modifica_statistica',
        target: 'volonta',
        valueExpression: '1',
        mode: 'finche_attivo',
      ),
      OculumStructuredEffect(
        type: 'difesa',
        valueExpression: '3',
        mode: 'finche_attivo',
      ),
    ];
    art.openSkill = switch (kind) {
      'cura' =>
        'Dono di ${monster.nameIt}: cura 12 + Livello ×2 + bonus Open Vita a un alleato, entro il massimo. CD 4 turni.',
      'scudo' =>
        'Riparo di ${monster.nameIt}: ottieni 16 + Livello ×2 + bonus Open Scudo normale. CD 4 turni.',
      _ =>
        'Tecnica culminante di ${monster.nameIt}: +12 + Livello ×2 + bonus Open Danni ${monster.elementId} al prossimo attacco. CD 4 turni.',
    };
    art.openSkillEffects = [
      OculumStructuredEffect(
        type: kind,
        valueExpression:
            '${kind == 'scudo' ? 16 : 12}+livello*2+monster_open_bonus',
        elementType: kind == 'danno' ? monster.elementId : '',
        recipient: kind == 'cura' ? 'alleato' : 'se_stesso',
        mode: kind == 'danno' ? 'prossima_azione' : 'immediato',
        duration: '',
      ),
    ];
    art.openSkillCooldown = OculumAbilityCooldown(amount: 4);
  }
  if (const {'zombie_acido', 'cavaliere_non_ritorno'}.contains(monster.id)) {
    final knight = monster.id == 'cavaliere_non_ritorno';
    art.openName = knight ? 'Il varco non si chiude' : 'Gola corrosiva';
    art.openDescription = knight
        ? 'L’occhio del petto apre un varco viola fra le piastre nere; il cavaliere raccoglie lo spadone per un solo fendente.'
        : 'La sacca sotto la mandibola si tende e le fasce del torso si irrigidiscono attorno al getto.';
    art.openBuff = knight
        ? '+2 Materia e +6 Difesa mentre attiva; il Buff aumenta realmente il Fendente del varco.'
        : '+1 Materia e +3 Difesa mentre attiva; il Buff aumenta realmente il Rigurgito profondo.';
    art.openBuffEffects = [
      OculumStructuredEffect(
        type: 'modifica_statistica',
        target: 'materia',
        valueExpression: knight ? '2' : '1',
        mode: 'finche_attivo',
      ),
      OculumStructuredEffect(
        type: 'difesa',
        valueExpression: knight ? '6' : '3',
        mode: 'finche_attivo',
      ),
    ];
    art.openSkill = knight
        ? 'Fendente del varco: +20 + bonus Open Danni Taglio al prossimo attacco, normali protezioni. CD 4 turni.'
        : 'Rigurgito profondo: +9 + bonus Open Danni Acido al prossimo attacco, normali protezioni. CD 4 turni.';
    art.openSkillEffects = [
      OculumStructuredEffect(
        type: 'danno',
        valueExpression: '${knight ? 20 : 9}+monster_open_bonus',
        elementType: knight ? 'taglio' : 'acido',
        mode: 'prossima_azione',
      ),
    ];
    art.openSkillCooldown = OculumAbilityCooldown(amount: 4, unit: 'turni');
  }
  if (const {'teschio_monaco', 'ogor'}.contains(monster.id)) {
    final monk = monster.id == 'teschio_monaco';
    art.openName = monk ? 'Colpo del drago non morto' : 'Raggio di Oculum';
    art.openDescription = monk
        ? 'Il Ki verde attraversa le ossa e prepara un colpo che scuote il terreno.'
        : 'Il nucleo VIOLA nel petto si apre per liberare il suo raggio.';
    art.openBuff =
        '+2 Materia e +6 Difesa; il bonus Open potenzia la sua Skill.';
    art.openBuffEffects = [
      OculumStructuredEffect(
        type: 'modifica_statistica',
        target: 'materia',
        valueExpression: '2',
        mode: 'finche_attivo',
      ),
      OculumStructuredEffect(
        type: 'difesa',
        valueExpression: '6',
        mode: 'finche_attivo',
      ),
    ];
    art.openSkill = monk
        ? 'Colpo del drago: +30 + bonus Open Danni Non morto. Costo 4 Oculum, CD 5 turni. Eventuali crolli sono decisi dal Master.'
        : 'Raggio di Oculum: Danni normali +1d90+50 + bonus Open. Costo 5 Oculum, CD 5 turni. Nucleo rotto: non utilizzabile.';
    art.openSkillEffects = [
      OculumStructuredEffect(
        type: 'danno',
        valueExpression: monk
            ? '30+monster_open_bonus'
            : '1d90+50+monster_open_bonus',
        elementType: monk ? 'nonmorto' : 'oculum',
        mode: 'prossima_azione',
      ),
    ];
    art.openSkillCooldown = OculumAbilityCooldown(amount: 5, unit: 'turni');
  }
  if (monster.id == 'feralis' ||
      monster.encounterRules['canonicalVariantOf'] == 'feralis') {
    art.openName = 'Furia Primordiale';
    art.openDescription =
        'A metà Vita o meno risvegli la furia. Puoi terminarla gratuitamente in qualunque momento.';
    art.openBuff =
        'Danni ×2 e danni ricevuti dimezzati. Recupera ¼ Oculum massimo all’attivazione; dal secondo turno paga 3 Oculum e aggiunge +5 Danni/+2 Difesa per turno pagato.';
    art.openBuffEffects = [
      OculumStructuredEffect(
        type: 'planar',
        target: 'feralis_fury',
        valueExpression: '1',
        mode: 'immediato',
      ),
    ];
    art.openSkill =
        'Ruggito e artigli: +12 + Livello ×2 + bonus Open Danni Natura. I Danni del mostro sono già potenziati dalla furia; non raddoppiare di nuovo il pacchetto.';
    art.openSkillEffects = [
      OculumStructuredEffect(
        type: 'danno',
        valueExpression: '12+livello*2+monster_open_bonus',
        elementType: 'natura',
        mode: 'prossima_azione',
      ),
    ];
    art.openSkillCooldown = OculumAbilityCooldown(amount: 3, unit: 'turni');
  }
  if (monster.id == 'fuocherelli') {
    art.openName = 'Seconda Vita';
    art.openDescription =
        'La passiva Seconda Vita esplode e rianima una volta per Riposo Lungo, salvo morte da Acqua. L’Open attiva alimenta le braci della creatura.';
    art.openBuff =
        '+2 Resilienza e +8 Scudo; il bonus Open potenzia Ultimo guizzo.';
    art.openBuffEffects = [
      OculumStructuredEffect(
        type: 'modifica_statistica',
        target: 'resilienza',
        valueExpression: '2',
        mode: 'finche_attivo',
      ),
      OculumStructuredEffect(
        type: 'scudo',
        valueExpression: '8',
        mode: 'immediato',
      ),
    ];
    art.openSkill =
        'Ultimo guizzo: al prossimo attacco +10 + Livello ×2 + bonus Open Danni Fuoco.';
    art.openSkillEffects = [
      OculumStructuredEffect(
        type: 'danno',
        valueExpression: '10+livello*2+monster_open_bonus',
        elementType: 'fuoco',
        mode: 'prossima_azione',
      ),
    ];
    art.openSkillCooldown = OculumAbilityCooldown(amount: 3, unit: 'turni');
  }
  if (monster.id == 'bramble') {
    art.openName = 'Cuore del roveto';
    art.openDescription =
        'Il cuore accende le venature del legno: i rovi proteggono il custode e preparano la sua fioritura di spine.';
    art.openBuff =
        '+2 Resilienza e +3 Difesa mentre l’Open è attiva. La Skill Open riceve il bonus del Buff.';
    art.openBuffEffects = [
      OculumStructuredEffect(
        type: 'modifica_statistica',
        target: 'resilienza',
        valueExpression: '2',
        mode: 'finche_attivo',
      ),
      OculumStructuredEffect(
        type: 'difesa',
        valueExpression: '3',
        mode: 'finche_attivo',
      ),
    ];
    art.openSkill =
        'Fioritura di spine: al prossimo attacco +12 + Livello ×2 + bonus Open Danni Natura; un bersaglio, normale Difesa e Scudi.';
    art.openSkillEffects = [
      OculumStructuredEffect(
        type: 'danno',
        valueExpression: '12+livello*2+monster_open_bonus',
        elementType: 'natura',
        mode: 'prossima_azione',
      ),
    ];
    art.openSkillCooldown = OculumAbilityCooldown(amount: 3, unit: 'turni');
  }
  if (monster.id == 'ombra_ignota') {
    art.nome = 'L’Ombra';
    art.openName = 'Ombra senza volto';
  }
  if (monster.id == 'golem_runico') {
    art.openName = 'Portali del nucleo';
    art.openDescription =
        'Livello 6. I raggi attraversano il campo da portali runici. Una sola attivazione per fight, CD 6 turni.';
    art.openSkill =
        'Infligge la Vita attuale del Golem a ciascun bersaglio scelto; semicolpito metà, senza aggiungere i Danni base.';
    art.monsterOpenSkill = true;
    art.openSkillCooldown = OculumAbilityCooldown(amount: 6);
    art.openSkillEffects = [
      OculumStructuredEffect(
        id: 'runic_open_current_hp',
        damagePerTarget: true,
        type: 'danno',
        valueExpression: 'hp_current',
        recipient: 'nemico',
        minimumTargets: 1,
        maximumTargets: 999,
        narrativeText:
            'Un raggio per ciascun bersaglio scelto; non dividere il danno fra i bersagli.',
      ),
    ];
  }
  for (final (skillIndex, skill) in art.skills.indexed) {
    final id = ids[skillIndex];
    for (var form = 1; form <= 3; form++) {
      if (skill.effettiPerLivello[form - 1].isEmpty &&
          !id.startsWith('pawn_guardiano') &&
          !id.startsWith('riccio_aculeo_') &&
          !id.startsWith('necromancer_raise_dead')) {
        skill.effettiPerLivello[form - 1] = oculumParseAbilityMechanics(
          monsterBookSkillForms(id)[form - 1],
          investedOculum: true,
        ).effects;
      }
      final authoredCost = oculumParseAbilityCost(
        monsterBookSkillForms(id)[form - 1],
      );
      if (authoredCost != null) {
        skill.impostaRisorsaCostoPerLivello(form, authoredCost.resource);
        skill.impostaLimitiOculumPerLivello(
          form,
          minimo: authoredCost.minimum,
          massimo: authoredCost.maximum,
        );
      }
      final text = skill.testoEvoluzione(form);
      if (text.isEmpty || text == '???') continue;
      final passive =
          oculumMonsterBookSkillIsPassive(id) ||
          skill.tipoPerLivello(form).toLowerCase().contains('passiv');
      final index = form - 1;
      final sacrificial = const {
        'goblin_kamikaze_explosion',
        'thunder_bot_explosion',
      }.contains(oculumMonsterBookSkillBaseId(id));
      if (passive || sacrificial) {
        skill.impostaRisorsaCostoPerLivello(form, 'nessuna');
        skill.impostaLimitiOculumPerLivello(form, minimo: 0, massimo: 0);
        continue;
      }
      final spent =
          skill
              .effettiEvoluzione(form)
              .any(
                (e) => '${e.valueExpression} ${e.duration}'.contains(
                  'oculum_spent',
                ),
              ) ||
          RegExp(
            r'Oculum (?:immesso|speso)',
            caseSensitive: false,
          ).hasMatch(text) ||
          skill.nome == 'Lancio di aculei' ||
          skill.nome == 'Aculei precisi' && form == 3;
      if (!spent &&
          oculumMonsterBookSkillBaseId(id) != 'rock_slime_bounce' &&
          skill.oculumMassimoPerLivello(form) >
              skill.oculumMinimoPerLivello(form)) {
        final amount = skill.oculumMinimoPerLivello(form);
        skill.impostaLimitiOculumPerLivello(
          form,
          minimo: amount,
          massimo: amount,
        );
        skill.oculumMassimiInizialiPerLivello[index] = amount;
        skill.aumentoMassimoOculumAttivoPerLivello[index] = false;
        final corrected = text.replaceAllMapped(
          RegExp(r'\(\s*\d+\s*/\s*\d+\s*(Oculum)?\s*\)', caseSensitive: false),
          (match) =>
              '($amount/$amount${match.group(1) == null ? "" : " Oculum"})',
        );
        switch (form) {
          case 1:
            skill.evo1 = corrected;
          case 2:
            skill.evo2 = corrected;
          case 3:
            skill.evo3 = corrected;
        }
      }
    }
    final authoredTechnique = oculumPlanarTechnique(
      oculumMonsterBookSkillBaseId(id),
    );
    if (authoredTechnique != null && !oculumMonsterBookSkillIsPassive(id)) {
      skill.impostaRisorsaCostoPerLivello(1, authoredTechnique.costResource);
      skill.impostaRisorsaCostoPerLivello(2, authoredTechnique.costResource);
      skill.impostaRisorsaCostoPerLivello(3, authoredTechnique.costResource);
      for (var form = 0; form < 3; form++) {
        final scalesWithSpend =
            authoredTechnique.forms[form].any(
              (effect) => effect.formula.contains('oculum_spent'),
            ) ||
            skill.effettiPerLivello[form].any(
              (effect) => effect.valueExpression.contains('oculum_spent'),
            );
        skill.impostaLimitiOculumPerLivello(
          form + 1,
          minimo: authoredTechnique.minimums[form],
          massimo: scalesWithSpend
              ? authoredTechnique.maximums[form]
              : authoredTechnique.minimums[form],
        );
        skill.cooldownPerLivello[form] = OculumAbilityCooldown(
          amount: authoredTechnique.cooldowns[form],
          startsReady: authoredTechnique.startsReady,
        );
      }
    }
  }
  if (monster.id.startsWith(oculumSpineHedgehogId)) {
    final skill = art.skills
        .where((candidate) => candidate.nome == 'Aculei precisi')
        .firstOrNull;
    if (skill != null) {
      skill.impostaLimitiOculumPerLivello(3, minimo: 10, massimo: 11);
      skill.oculumMassimiInizialiPerLivello[2] = 11;
      skill.aumentoMassimoOculumAttivoPerLivello[2] = true;
    }
  }
  for (final (index, skill) in art.skills.indexed) {
    final id = ids[index];
    // Initial catalogue balancing only. Imported/saved customized skills never
    // pass through this constructor. Explicit cooldowns and passive rules win.
    if (!oculumMonsterBookSkillIsPassive(id)) {
      for (var form = 0; form < 3; form++) {
        final resourceGain = skill.effettiPerLivello[form].any(
          (e) => const {
            'aggiungi_reazioni',
            'aggiungi_reazioni_rapide',
            'cura',
            'scudo',
            'hp_temporanei',
          }.contains(e.type),
        );
        if (resourceGain &&
            skill.oculumMinimoPerLivello(form + 1) > 0 &&
            skill.cooldownPerLivello[form].amount <= 0) {
          skill.cooldownPerLivello[form] = OculumAbilityCooldown(
            amount: form + 3,
          );
        }
      }
    }
    if (id == 'monk_ki' || id == 'monk_seal') {
      for (final cd in skill.cooldownPerLivello) {
        cd.unit = id == 'monk_ki' ? 'sessioni' : 'azioni';
      }
    }
  }
  for (final id in _authoredMonsterUltimateIds(monster)) {
    if (_configureAuthoredMonsterOpen(art, id) != null) return art;
  }
  if (oculumMonsterHasFixedProgressionSkills(monster) ||
      (skillIds != null && skillIds.isEmpty)) {
    return art;
  }
  final completed = oculumCompleteMonsterOpen(
    art,
    name: monster.nameIt,
    level: monster.stats['level'] ?? 0,
    grade: oculumGradeForLevel(monster.stats['level'] ?? 0),
  );
  return monster.id == 'nuvola_in_bottiglia'
      ? oculumConfigureBottledCloudArt(completed)
      : completed;
}

CharacterArt _rawMonsterBookArt(MonsterBookEntry monster, List<String> ids) =>
    oculumMonsterBookSkillBaseId(monster.id) == 'slime_roccioso'
    ? oculumRockSlimeArt(monster)
    : monster.id.startsWith('pawn_guardiano')
    ? CharacterArt(
        nome: 'Capacità — ${monster.nameIt}',
        tipo: 'Capacità Pawn',
        hasIntegrity: false,
        descrizione: monster.descIt,
        skills: [
          for (final id in ids)
            ArtSkill(
              nome: monsterBookSkillText(id).split('—').first.trim(),
              livello: 0,
              evo1:
                  '${monsterBookSkillText(id)}\nRichiede livello 0. Gestione automatica nel pannello Pawn · Guardiani.',
              evo2:
                  '${monsterBookSkillText(id)}\nRichiede livello 0. Gestione automatica nel pannello Pawn · Guardiani.',
              evo3:
                  '${monsterBookSkillText(id)}\nRichiede livello 0. Gestione automatica nel pannello Pawn · Guardiani.',
              tipiPerLivello: const [
                'Passiva Pawn',
                'Passiva Pawn',
                'Passiva Pawn',
              ],
              oculumMinimiPerLivello: const [0, 0, 0],
              oculumMassimiPerLivello: const [0, 0, 0],
              risorseCostoPerLivello: const ['nessuna', 'nessuna', 'nessuna'],
            ),
        ],
      )
    : CharacterArt(
        nome: monster.id.startsWith(oculumSpineHedgehogId)
            ? 'L’aculeo'
            : oculumBanditArtName(monster) ?? 'Peculiarità — ${monster.nameIt}',
        tipo: 'Art Mostro',
        descrizione:
            'Le tecniche di ${monster.nameIt}. La forma 0 indica che la Skill non è in uso; scegli I, II o III quando la attivi.${monster.id.startsWith(oculumSpineHedgehogId) ? '\n${monster.descIt}' : ''}',
        openName: monster.id == oculumSpineHedgehogId
            ? 'Pioggia di aculei'
            : '',
        openDescription: monster.id == oculumSpineHedgehogId
            ? 'Richiede livello 10. Apri tutti gli aculei: Skill Open Pioggia di aculei.'
            : '',
        openSkill: monster.id == oculumSpineHedgehogId
            ? '1d200 aculei da 1 danno: 1d200 + Danni normali totali. Se CM del bersaglio supera il tuo VC, dimezza l’intero totale, arrotondando per eccesso. Difesa e Scudi si applicano normalmente.'
            : '',
        monsterOpenSkill: monster.id == oculumSpineHedgehogId,
        skills: [
          for (final (index, id) in ids.indexed)
            ArtSkill(
              nome: monsterBookSkillText(id).split('—').first.trim(),
              livello: 0,
              cooldownPerLivello: id == 'goblin_kamikaze_explosion'
                  ? List.generate(
                      3,
                      (_) =>
                          OculumAbilityCooldown(amount: 2, startsReady: false),
                    )
                  : _activeConcreteMonsterTechnique(id) != null
                  ? [
                      for (final turns in _activeConcreteMonsterTechnique(
                        id,
                      )!.cooldowns)
                        OculumAbilityCooldown(
                          amount: turns,
                          startsReady: _activeConcreteMonsterTechnique(
                            id,
                          )!.startsReady,
                        ),
                    ]
                  : id.startsWith('weak_horror_')
                  ? [
                      for (var i = 0; i < 3; i++)
                        OculumAbilityCooldown(amount: 3),
                    ]
                  : null,
              evo1: _monsterBookSkillEvolution(monster, id, index, 0),
              evo2: _monsterBookSkillEvolution(monster, id, index, 1),
              evo3: _monsterBookSkillEvolution(monster, id, index, 2),
              tipiPerLivello: oculumMonsterBookSkillIsPassive(id)
                  ? const ['Passiva mostro', 'Passiva mostro', 'Passiva mostro']
                  : null,
              risorseCostoPerLivello: oculumMonsterBookSkillIsPassive(id)
                  ? const ['nessuna', 'nessuna', 'nessuna']
                  : _activeConcreteMonsterTechnique(id) != null
                  ? List<String>.filled(
                      3,
                      _activeConcreteMonsterTechnique(id)!.costResource,
                    )
                  : _monsterBookDefaultCostResource(monster) != 'oculum'
                  ? List<String>.filled(
                      3,
                      _monsterBookDefaultCostResource(monster),
                    )
                  : null,
              oculumMinimiPerLivello: oculumMonsterBookSkillIsPassive(id)
                  ? [0, 0, 0]
                  : _activeConcreteMonsterTechnique(id) != null
                  ? _activeConcreteMonsterTechnique(id)!.minimums
                  : _monsterBookDefaultCostResource(monster) == 'nessuna'
                  ? [0, 0, 0]
                  : id.startsWith('riccio_aculeo_')
                  ? oculumMonsterBookSkillBaseId(id).endsWith('_precisi')
                        ? [2, 5, 10]
                        : [1, 5, 11]
                  : id.startsWith('weak_horror_')
                  ? [1, 2, 3]
                  : id.startsWith('inspired_')
                  ? [1, 5, 11]
                  : id.startsWith('snorlo_') ||
                        id.startsWith('incubo_') ||
                        id.startsWith('legno_marcio_')
                  ? [1, 5, 11]
                  : null,
              oculumMassimiPerLivello: oculumMonsterBookSkillIsPassive(id)
                  ? [0, 0, 0]
                  : _activeConcreteMonsterTechnique(id) != null
                  ? _activeConcreteMonsterTechnique(id)!.maximums
                  : _monsterBookDefaultCostResource(monster) == 'nessuna'
                  ? [0, 0, 0]
                  : id.startsWith('riccio_aculeo_')
                  ? oculumMonsterBookSkillBaseId(id).endsWith('_precisi')
                        ? [2, 5, 11]
                        : [4, 10, 40]
                  : id.startsWith('weak_horror_')
                  ? [1, 2, 3]
                  : id.startsWith('inspired_')
                  ? [4, 10, 30]
                  : id.startsWith('snorlo_') ||
                        id.startsWith('incubo_') ||
                        id.startsWith('legno_marcio_')
                  ? [4, 10, 30]
                  : null,
              effettiPerLivello:
                  id == 'inferno_in_corpo' || id == 'inverno_in_corpo'
                  ? List.generate(
                      3,
                      (_) => oculumParseStructuredEffectsFromText(
                        monsterBookSkillText(id),
                      ).effects,
                    )
                  : id.startsWith('snorlo_') ||
                        id.startsWith('incubo_') ||
                        id.startsWith('legno_marcio_')
                  ? List.generate(
                      3,
                      (form) => id.startsWith('snorlo_')
                          ? oculumSnorloSkillEffects(id)
                          : id.startsWith('incubo_')
                          ? oculumNightmareSkillEffects(id, form: form)
                          : oculumRotwoodSkillEffects(id),
                    )
                  : _monsterBookGenericEffects(id),
            ),
        ],
      );

CharacterArt oculumRockSlimeArt(MonsterBookEntry monster) => CharacterArt(
  nome: 'Il cuore della roccia slime',
  tipo: 'Art Mostro',
  descrizione:
      '${monster.descIt}\nTecniche dello Slime Roccioso. Le forme richiedono il livello indicato; ogni attivazione sceglie il proprio investimento di Oculum.',
  openName: 'Masso Slime',
  openDescription:
      'Richiede livello 15. Ti gonfi in cielo e cadi: Oculum attuale ×5 Danni, senza aggiungere il Danno base. Dopo il colpo ottieni +5 a tutte le statistiche e +9 ai tiri; il Buff potenzia Schiaccio del 50%.',
  openDescriptionEffects: [
    OculumStructuredEffect(
      id: 'rock_slime_open_crash',
      type: 'danno',
      valueExpression: 'oculum*5',
      recipient: 'bersaglio',
    ),
  ],
  openBuff:
      '+5 Resilienza, Volontà, Materia e Oculum; +9 a tutti i tiri. Termina quando l’Open si disattiva.',
  openBuffEffects: [
    OculumStructuredEffect(
      id: 'rock_slime_open_power',
      type: 'modifica_statistica',
      target: 'monster_open_power',
      valueExpression: '50',
      mode: 'finche_attivo',
    ),
    for (final stat in ['Resilienza', 'Volontà', 'Materia', 'Oculum'])
      OculumStructuredEffect(
        id: 'rock_slime_open_$stat',
        type: 'modifica_statistica',
        target: stat,
        valueExpression: '5',
      ),
    OculumStructuredEffect(
      id: 'rock_slime_open_rolls',
      type: 'modifica_statistica',
      target: 'tiro_globale',
      valueExpression: '9',
    ),
  ],
  openSkill:
      'Schiaccio — Danni normali ×2, poi +50% dal Buff Open: ×3 totali. CD 3 turni. Difesa e Scudi restano validi.',
  openSkillEffects: [
    OculumStructuredEffect(
      id: 'rock_slime_open_schiaccio',
      type: 'danno_percentuale',
      valueExpression: '100+monster_open_bonus*2',
      mode: 'prossima_azione',
      recipient: 'se_stesso',
    ),
  ],
  monsterOpenSkill: true,
  skills: [
    for (final id in monster.skillIds.map(oculumMonsterBookSkillBaseId))
      ArtSkill(
        cooldownPerLivello: [
          for (final turns in switch (id) {
            'rock_slime_bounce' => [2, 3, 5],
            'rock_slime_harden' => [3, 4, 6],
            _ => [2, 3, 4],
          })
            OculumAbilityCooldown(amount: turns),
        ],
        nome: monsterBookSkillText(id).split('—').first.trim(),
        livello: 0,
        evo1:
            '${monsterBookSkillForms(id)[0]}\nCosto: ${switch (id) {
              'rock_slime_ball' => '1–4 Oculum',
              'rock_slime_bounce' => '1–3 Oculum',
              _ => '1–2 Oculum',
            }}.',
        evo2:
            '${monsterBookSkillForms(id)[1]}\nCosto: ${switch (id) {
              'rock_slime_ball' => '5–10 Oculum',
              'rock_slime_bounce' => '4–6 Oculum',
              _ => '3–4 Oculum',
            }}.',
        evo3:
            '${monsterBookSkillForms(id)[2]}\nCosto: ${switch (id) {
              'rock_slime_ball' => '11–20 Oculum',
              'rock_slime_bounce' => '7–10 Oculum',
              _ => '5–10 Oculum',
            }}.',
        oculumMinimiPerLivello: switch (id) {
          'rock_slime_ball' => [1, 5, 11],
          'rock_slime_bounce' => [1, 4, 7],
          _ => [1, 3, 5],
        },
        oculumMassimiPerLivello: switch (id) {
          'rock_slime_ball' => [4, 10, 20],
          'rock_slime_bounce' => [3, 6, 10],
          _ => [2, 4, 10],
        },
        effettiPerLivello: List.generate(
          3,
          (form) => oculumRockSlimeEffects(id, form),
        ),
      ),
  ],
);

List<OculumStructuredEffect> oculumRockSlimeEffects(
  String id,
  int form, {
  bool block = false,
}) {
  if (id == 'rock_slime_ball') {
    return [
      OculumStructuredEffect(
        id: '${id}_${form + 1}_${block ? 'block' : 'attack'}',
        type: block ? 'costrutto' : 'danno',
        target: block ? 'Blocco di Roccia Slime' : '',
        valueExpression: block
            ? 'oculum_spent*${form == 1 ? 3 : 10}'
            : 'oculum_spent+${const [15, 0, 0][form]}',
        recipient: block ? 'se_stesso' : 'bersaglio',
        mode: block ? 'immediato' : 'prossima_azione',
        customDisplayText: block
            ? 'Blocco con Vita propria; concede una Reazione contro il bersaglio.'
            : '',
      ),
      if (block)
        OculumStructuredEffect(
          id: '${id}_reaction',
          type: 'aggiungi_reazioni',
          valueExpression: '1',
          duration: '1',
        ),
    ];
  }
  if (id == 'rock_slime_bounce') {
    return [
      OculumStructuredEffect(
        id: '${id}_reaction',
        type: 'aggiungi_reazioni',
        valueExpression: '1',
        duration: '1',
        diceExpression: form == 2 ? '1d3' : '',
        diceDestination: form == 2 ? 'moltiplicatore' : 'valore',
      ),
      OculumStructuredEffect(
        id: '${id}_damage',
        type: 'danno_percentuale',
        valueExpression: form == 0 ? '25' : '50',
        mode: form == 2 ? 'finche_attivo' : 'prossima_azione',
        duration: form == 2 ? '1' : '',
        diceExpression: form == 2 ? '1d3' : '',
        diceDestination: form == 2 ? 'moltiplicatore' : 'valore',
      ),
    ];
  }
  return [
    OculumStructuredEffect(
      id: '${id}_shield',
      type: 'scudo',
      valueExpression: form == 2
          ? '1d250+50+oculum_spent*3'
          : '${form == 0 ? 10 : 25}+oculum_spent*${form == 0 ? 1 : 1.5}',
      mode: 'immediato',
    ),
    OculumStructuredEffect(
      id: '${id}_def',
      type: 'difesa',
      valueExpression:
          '${const [5, 6, 15][form]}+oculum_spent*${const [1, 1.5, 3][form]}',
      duration: '6',
    ),
  ];
}

String _monsterBookSkillEvolution(
  MonsterBookEntry monster,
  String id,
  int index,
  int form,
) {
  final text = monsterBookSkillForms(id)[form];
  final concrete = _activeConcreteMonsterTechnique(id);
  if (concrete != null && monsterBookSkillText(id) == concrete.text()) {
    return text;
  }
  if (id.startsWith('riccio_aculeo_')) {
    final variant = oculumSpineVariants
        .where((v) => id.startsWith('riccio_aculeo_${v.id}_'))
        .firstOrNull;
    return '$text${variant == null ? '' : '\n${variant.effect}'}';
  }
  final authoredRequirement = RegExp(
    r'Richiede livello\s+\d+',
    caseSensitive: false,
  );
  final explicitLevel = RegExp(
    r'Livello\s+(\d+)',
    caseSensitive: false,
  ).firstMatch(monsterBookSkillForms(id).first);
  final baseLevel = explicitLevel == null
      ? monsterBookSkillRequiredLevel(monster, index)
      : int.parse(explicitLevel.group(1)!);
  final requirement = text.contains(authoredRequirement)
      ? ''
      : 'Richiede livello ${baseLevel + form * 3}\n';
  final parsedCost = oculumParseAbilityCost(text);
  final fallbackResource = _monsterBookDefaultCostResource(monster);
  final resource = parsedCost?.resource ?? fallbackResource;
  final resourceLabel = oculumArtSkillCostResourceLabel(resource);
  final hasCost =
      parsedCost != null ||
      RegExp(
        r'(?:costo\s*[:=]?.{0,24}oculum|\d+\s*[/–-]\s*\d+\s*oculum)',
        caseSensitive: false,
      ).hasMatch(text);
  final explicitFree = RegExp(
    r'\b(?:nessun\s+costo|senza\s+costo|gratuit[oa])\b',
    caseSensitive: false,
  ).hasMatch(text);
  final fallbackCost = resource == 'oculum'
      ? const ['I (1/4) Oculum', 'II (5/10) Oculum', 'III (11/30) Oculum'][form]
      : '${form + 1}/${form + 1} $resourceLabel, costo fisso';
  final cost =
      id.startsWith('hero_path:') ||
          hasCost ||
          explicitFree ||
          resource == 'nessuna' ||
          oculumMonsterBookSkillIsPassive(id)
      ? ''
      : 'Costo: $fallbackCost.\n';
  final resourceText = resource == 'oculum'
      ? text
      : text
            .replaceAll('Oculum speso', '$resourceLabel spesa')
            .replaceAll('Oculum immesso', '$resourceLabel immessa')
            .replaceAll('Oculum ×', '$resourceLabel ×');
  if (resource == 'nessuna') {
    return '$requirement$resourceText Nessun costo.';
  }
  final effects = _monsterBookGenericEffects(id);
  if (id.startsWith('weak_horror_')) {
    return '$cost$requirement$resourceText';
  }
  if (effects == null) {
    if (id.startsWith('incubo_')) {
      final effect = oculumNightmareSkillEffects(id, form: form).firstOrNull;
      if (effect != null) {
        final formula = effect.valueExpression
            .replaceAll('oculum_spent', 'Oculum speso')
            .replaceAll('danni', 'Danni')
            .replaceAll('*', ' × ');
        return '$cost$requirement${resourceText.replaceAll('stessa formula', 'formula della forma')}\n'
            'Valore ${effect.target.isEmpty ? effect.type : effect.target}: $formula.';
      }
    }
    return '$cost$requirement$resourceText';
  }
  if (effects[form].length != 1) {
    return '$cost$requirement$resourceText';
  }
  final effect = effects[form].single;
  final multiplier = const ['1', '1,5', '2'][form];
  final bonus = effect.type == 'danno'
      ? 'Danni + $multiplier × $resourceLabel spesa'
      : 'Difesa + $multiplier × $resourceLabel spesa per 1 turno';
  return '$cost$requirement$resourceText\n$bonus.';
}

/// Only fills narrative-only techniques. Authored numeric powers and Oculus
/// techniques keep their own formulas instead of receiving a second effect.
List<List<OculumStructuredEffect>>? _monsterBookGenericEffects(String id) {
  final canonical = oculumMonsterBookSkillBaseId(id);
  final effects = _monsterBookBaseEffects(canonical);
  return oculumPlanarSkillEffects(canonical, effects);
}

List<List<OculumStructuredEffect>>? _monsterBookBaseEffects(String id) {
  if (id == 'thunder_bot_explosion') {
    return List.generate(
      3,
      (form) => [
        OculumStructuredEffect(
          id: 'thunder_bot_explosion_$form',
          type: 'danno',
          elementType: 'fulmine',
          valueExpression: 'hp_current',
          recipient: 'nemico',
          minimumTargets: 1,
          maximumTargets: 999,
          damagePerTarget: true,
          killSource: true,
          allOpponents: true,
          narrativeText:
              'Autodistruzione: Vita attuale + Danni inflitti per ogni avversario, senza limite di bersagli.',
        ),
      ],
    );
  }
  if (id == 'goblin_kamikaze_explosion') {
    return List.generate(
      3,
      (form) => [
        OculumStructuredEffect(
          id: 'goblin_kamikaze_explosion_$form',
          damagePerTarget: true,
          killSource: true,
          allOpponents: true,
          type: 'danno',
          valueExpression: 'hp',
          recipient: 'nemico',
          minimumTargets: 1,
          maximumTargets: 999,
          shieldDamageBonusPercent: 50,
          narrativeText:
              'Tutti gli avversari dello schieramento effettivo; morte del goblin dopo l’esplosione. CD iniziale 2 turni.',
        ),
      ],
    );
  }
  if (id == 'corrosive_acid_spit') {
    return List.generate(
      3,
      (form) => [
        OculumStructuredEffect(
          id: 'corrosive_acid_spit_${form + 1}',
          type: 'stato',
          target: 'corrosione_acida',
          appliedState: 'corrosione_acida',
          elementType: 'acido',
          valueExpression: '${[2, 3, 6][form]}',
          recipient: 'bersaglio',
          mode: 'prossima_azione',
          duration: '3',
          bypassDefense: true,
          bypassShields: true,
          narrativeText:
              'Logoramento acido: dura 2/3/5/6 turni in Facile/Normale/Difficile/Oculum.',
        ),
      ],
    );
  }
  if (id.startsWith('runic_')) {
    return List.generate(
      3,
      (form) => id == 'runic_guard'
          ? [
              OculumStructuredEffect(
                id: 'runic_guard_${form + 1}',
                type: 'modifica_statistica',
                target: 'cm',
                valueExpression: '${3 + form}',
                mode: 'finche_attivo',
                duration: '',
              ),
            ]
          : [
              OculumStructuredEffect(
                id: '${id}_${form + 1}',
                type: 'modifica_statistica',
                target: id == 'runic_reflection'
                    ? 'runic_reflection_percent'
                    : 'runic_wound_penalty',
                valueExpression:
                    '${id == 'runic_reflection' ? [10, 15, 20][form] : [2, 3, 4][form]}',
                mode: 'finche_attivo',
              ),
            ],
    );
  }
  final canonical = oculumMonsterBookSkillBaseId(id);
  if (canonical != id) return _monsterBookGenericEffects(canonical);
  final concrete = monsterBookConcreteTechnique(id);
  if (concrete != null && monsterBookSkillText(id) == concrete.text()) {
    return [
      for (var form = 0; form < 3; form++)
        [
          for (var index = 0; index < concrete.forms[form].length; index++)
            OculumStructuredEffect(
              id: '${oculumMonsterBookSkillBaseId(id)}_forma_${form + 1}_$index',
              type: concrete.forms[form][index].type,
              diceExpression: concrete.forms[form][index].dice,
              target: concrete.forms[form][index].target,
              valueExpression: concrete.forms[form][index].formula,
              elementType:
                  concrete.forms[form][index].type == 'danno' ||
                      concrete.forms[form][index].target ==
                          oculumPiovraGripEffect
                  ? concrete.element
                  : '',
              mode: concrete.forms[form][index].mode,
              duration: concrete.forms[form][index].duration,
              durationUnit: concrete.forms[form][index].durationUnit,
              recipient: concrete.forms[form][index].recipient,
              maximumTargets: concrete.forms[form][index].maximumTargets,
              criticalOnly: concrete.forms[form][index].criticalOnly,
              requiresHpDamage: concrete.forms[form][index].requiresHpDamage,
              minimumNaturalD20: concrete.forms[form][index].minimumNaturalD20,
              shieldDamageBonusPercent:
                  concrete.forms[form][index].shieldDamageBonusPercent,
              appliedState: concrete.forms[form][index].type == 'stato'
                  ? concrete.forms[form][index].target
                  : '',
              resource: concrete.forms[form][index].type == 'cura'
                  ? 'vita'
                  : '',
              narrativeText: concrete.action,
            ),
        ],
    ];
  }
  if (id == 'inferno_in_corpo' || id == 'inverno_in_corpo') {
    return List.generate(
      3,
      (_) => oculumParseStructuredEffectsFromText(
        monsterBookSkillText(id),
      ).effects,
    );
  }
  if (id.startsWith('lava_regeneration_')) {
    return List.generate(
      3,
      (form) => [
        OculumStructuredEffect(
          id: '${id}_automatic',
          type: 'cura',
          resource: 'vita',
          valueExpression: '${oculumLavaRegenerationAmount(id, form: form)}',
          mode: 'rigenerazione',
          frequency: '1',
          duration: '-1',
          durationUnit: 'turni',
          narrativeText: monsterBookSkillText(id),
          customDisplayText:
              'Rigenera ${oculumLavaRegenerationAmount(id, form: form)} HP a fine turno',
        ),
      ],
    );
  }
  if (id.startsWith('riccio_aculeo_')) return List.generate(3, (_) => []);
  if (id.startsWith('weak_horror_')) {
    final guard = oculumMonsterBookSkillBaseId(id).endsWith('_guard');
    return List.generate(
      3,
      (form) => [
        OculumStructuredEffect(
          id: '${id}_forma_${form + 1}',
          type: guard ? 'difesa' : 'danno',
          valueExpression: '${form + 1}',
          recipient: guard ? 'se_stesso' : 'bersaglio',
          mode: guard ? 'finche_attivo' : 'prossima_azione',
          duration: guard ? '1' : '',
          narrativeText: guard
              ? 'Difesa personale per un turno; stessa tecnica non cumulabile.'
              : 'Un bersaglio, soltanto dopo un tiro per colpire riuscito; rispetta Scudi e Difesa.',
        ),
      ],
    );
  }
  if (id.startsWith('hero_path:')) return null;
  final inspired = id.startsWith('inspired_');
  final text = monsterBookSkillText(id);
  if (!inspired &&
      RegExp(r'\d|@|Oculum', caseSensitive: false).hasMatch(text)) {
    return null;
  }
  final defensive = RegExp(
    r'guard|shield|shell|hide|skin|armor|cover|dash|step|hop|sprint|flight|escape|vanish|illusion|mirror|fake|reflect|invisible',
    caseSensitive: false,
  ).hasMatch(id);
  final offense =
      (inspired && !id.endsWith('_guard')) ||
      (!defensive &&
          RegExp(
            r'dann|attacc|colpis|caric|ferisc|morso|artigl|esplos|colpo',
            caseSensitive: false,
          ).hasMatch(text));
  return List.generate(
    3,
    (form) => [
      OculumStructuredEffect(
        id: '${id}_forma_${form + 1}',
        type: offense ? 'danno' : 'difesa',
        valueExpression: 'oculum_spent*${const ['1', '1.5', '2'][form]}',
        recipient: offense ? 'bersaglio' : 'se_stesso',
        mode: offense ? 'prossima_azione' : 'finche_attivo',
        duration: offense ? '' : '1',
        narrativeText:
            'Restano validi bersagli, limiti e condizioni della tecnica.',
      ),
    ],
  );
}

List<OculumStructuredEffect> oculumSnorloSkillEffects(String id) {
  final baseId = id.replaceFirst(RegExp(r'_variante_[a-z]+$'), '');
  final targets = switch (baseId) {
    'snorlo_body' => ['Resilienza', 'Volontà', 'Materia'],
    'snorlo_cm' => ['CM'],
    'snorlo_will' => ['Volontà'],
    _ => <String>[],
  };
  return [
    for (final target in targets)
      OculumStructuredEffect(
        id: '${baseId}_$target',
        type: 'modifica_statistica',
        target: target,
        valueExpression: switch (baseId) {
          'snorlo_cm' => 'oculum_spent*2',
          'snorlo_will' => 'oculum_spent*1.5',
          _ => 'oculum_spent',
        },
        mode: 'aumento',
        duration: '1',
      ),
  ];
}

List<OculumStructuredEffect> oculumNightmareSkillEffects(
  String id, {
  int form = 0,
}) {
  final baseId = id.replaceFirst(RegExp(r'_variante_[a-z]+$'), '');
  final (type, target, formula, element) = switch (baseId) {
    'incubo_vespro_taglio' => ('danno', '', 'danni+oculum_spent', 'Vuoto'),
    'incubo_vespro_velo' => (
      'modifica_sottotratto',
      'Velo',
      'oculum_spent',
      '',
    ),
    'incubo_vespro_scarta' => ('modifica_statistica', 'CM', 'oculum_spent', ''),
    'incubo_campana_rintocco' => ('danno', '', 'danni+oculum_spent', 'Sonoro'),
    'incubo_campana_corazza' => ('difesa', '', 'oculum_spent*2', ''),
    'incubo_campana_ascolto' => (
      'modifica_sottotratto',
      'Percezione',
      'oculum_spent',
      '',
    ),
    'incubo_marea_mani' => ('danno', '', 'danni+oculum_spent*2', 'Acqua'),
    'incubo_marea_velo' => ('difesa', '', 'oculum_spent*2', ''),
    'incubo_marea_riflesso' => (
      'modifica_statistica',
      'CM',
      'oculum_spent',
      '',
    ),
    _ => ('', '', '', ''),
  };
  if (type.isEmpty) return [];
  return [
    OculumStructuredEffect(
      id: baseId,
      type: type,
      target: target,
      valueExpression: form == 0
          ? formula
          : formula.replaceAll(
              'oculum_spent',
              '(oculum_spent*${form == 1 ? 1.5 : 2})',
            ),
      elementType: element,
      recipient: type == 'danno' ? 'bersaglio' : 'se_stesso',
      mode: type == 'danno'
          ? 'immediato'
          : type == 'difesa'
          ? 'finche_attivo'
          : 'aumento',
      duration: type == 'danno' ? '' : '1',
      narrativeText:
          'Rispetta i requisiti ambientali e i limiti descritti nella Skill.',
    ),
  ];
}

int oculumRotwoodSkillDamage(int damage, {required bool rollSucceeded}) =>
    rollSucceeded ? max(0, damage) : max(0, (damage / 2).floor());

int oculumRotwoodSkillStage(int currentStage, {required bool rollSucceeded}) =>
    rollSucceeded ? min(3, max(0, currentStage) + 1) : max(0, currentStage);

List<OculumStructuredEffect> oculumRotwoodSkillEffects(String id) => [
  OculumStructuredEffect(
    id: id,
    type: 'danno',
    target: 'danni',
    valueExpression: 'danni',
    recipient: 'bersaglio',
    elementType: 'Natura',
    narrativeText:
        'Tiro fallito: soltanto metà dei Danni. Tiro riuscito: Danni totali e Rinsecchito I; applicazioni successive aumentano lo stadio fino a III.',
    customDisplayText:
        'Fallimento: 50% Danni; successo: Danni totali + Rinsecchito I, fino a Rinsecchito III',
  ),
];

String oculumMonsterTechniqueName(String element, int index) {
  final names = switch (element.toLowerCase()) {
    'natura' ||
    'nature' => ['Radici serrate', 'Frusta di rovi', 'Spine a ventaglio'],
    'fuoco' || 'fire' => [
      'Soffio di brace',
      'Artiglio incandescente',
      'Esplosione di cenere',
    ],
    'gelo' || 'ice' => ['Morso di brina', 'Lancia di ghiaccio', 'Morsa gelida'],
    'fulmine' || 'lightning' => [
      'Scatto folgorante',
      'Scarica a catena',
      'Ruggito del tuono',
    ],
    'sangue' ||
    'blood' => ['Artiglio emorragico', 'Richiamo del sangue', 'Morso drenante'],
    'sonoro' ||
    'sound' => ['Urlo assordante', 'Colpo risonante', 'Onda di pressione'],
    'vuoto' ||
    'void' ||
    'shadow' => ['Squarcio oscuro', 'Presa dell’ombra', 'Morso del vuoto'],
    _ => ['Testata con rinculo', 'Spazzata dirompente', 'Carica travolgente'],
  };
  return names[index % names.length];
}

bool oculumArtHasUsableSkills(CharacterArt art) => art.skills.any(
  (skill) =>
      skill.livello > 0 ||
      skill.evo1.trim().isNotEmpty ||
      skill.evo2.trim().isNotEmpty ||
      skill.evo3.trim().isNotEmpty,
);

CharacterArt oculumCompleteMonsterOpen(
  CharacterArt art, {
  required String name,
  required int level,
  required int grade,
}) {
  if (oculumIsMonsterWeakOpen(art) ||
      oculumBottledCloudArt(art) ||
      name.startsWith('Nuvì') ||
      name == 'Thunder Bot' ||
      art.skills.any((s) => s.nome == 'Volo naturale')) {
    return art;
  }
  art.monsterOpenSkill = true;
  final power = max(2, 2 + level ~/ 3 + grade * 2);
  final source = art.skills.expand((s) => s.effettiEvoluzione(3)).toList();
  final attack = source.where((e) => e.type == 'danno').firstOrNull;
  final guard = RegExp(
    'golem|scudo|guard|corazz|tartarug|rockshield',
    caseSensitive: false,
  ).hasMatch(name);
  final utility = attack == null && !guard;
  final generated = art.openName.isEmpty || art.openName == 'Open — $name';
  if (generated) {
    art.openName = guard
        ? 'Difesa totale · $name'
        : utility
        ? 'Istinto vigile · $name'
        : 'Assalto finale · $name';
  }
  if (art.openDescription.isEmpty || generated) {
    art.openDescription =
        'Richiede livello $level. Risveglia le capacità di $name. Il Buff potenzia la creatura e la Skill Open; attivazione e Skill hanno cooldown separati.';
    art.openDescriptionEffects = [
      if (attack != null)
        OculumStructuredEffect(
          type: 'danno',
          valueExpression: '${oculumItemTitleOpenPower(grade).flat}',
          diceExpression: '1d${oculumItemTitleOpenPower(grade).faces}',
          mode: 'prossima_azione',
          elementType: attack.elementType,
        ),
      OculumStructuredEffect(
        id: 'monster_open_ultimate_${art.nome}',
        type: 'modifica_statistica',
        target: 'monster_open_marker',
        valueExpression: '0',
        mode: 'finche_attivo',
      ),
    ];
  }
  if (art.openBuff.isEmpty && art.openBuffEffects.isEmpty) {
    art.openBuff = guard
        ? 'Scudo 50 + Livello ×3; Materia +${max(1, power ~/ 2)} mentre attiva. Skill Open +$power.'
        : '${utility ? 'Riflessi' : 'Volontà'} +${max(1, power ~/ 2)} mentre attiva. Skill Open +$power.';
    art.openBuffEffects = [
      if (guard)
        OculumStructuredEffect(type: 'scudo', valueExpression: '50+livello*3'),
      OculumStructuredEffect(
        type: utility ? 'modifica_sottotratto' : 'modifica_statistica',
        target: guard
            ? 'materia'
            : utility
            ? 'riflessi'
            : 'volonta',
        valueExpression: '${max(1, power ~/ 2)}',
        mode: 'finche_attivo',
      ),
    ];
  }
  if (!art.openBuffEffects.any((e) => e.target == 'monster_open_power')) {
    art.openBuffEffects.add(
      OculumStructuredEffect(
        id: 'monster_open_power_${art.nome}',
        type: 'modifica_statistica',
        target: 'monster_open_power',
        valueExpression: '$power',
        mode: 'finche_attivo',
      ),
    );
  }
  if (art.openSkill.isEmpty ||
      art.openSkill == 'Combo naturale fra skill generate.') {
    art.openSkill = guard
        ? 'Riparo rinforzato: Difesa extra per un turno, potenziata dal Buff Open.'
        : utility
        ? 'Scatto di fuga: Movimento extra per un turno, potenziato dal Buff Open.'
        : '${art.skills.firstOrNull?.nome ?? 'Colpo finale'}: versione più forte della tecnica naturale, nello stesso elemento; il Buff Open aumenta realmente i danni.';
    art.openSkillEffects = [
      OculumStructuredEffect(
        id: 'monster_open_skill_${art.nome}',
        type: guard
            ? 'difesa'
            : utility
            ? 'modifica_sottotratto'
            : 'danno',
        target: guard
            ? 'difesa'
            : utility
            ? 'movimento'
            : 'danni',
        valueExpression:
            '${guard
                ? 5 + level
                : utility
                ? 5
                : 8 + level * 2}+monster_open_bonus',
        elementType: attack?.elementType ?? '',
        mode: utility || guard ? 'aumento' : 'prossima_azione',
        duration: utility || guard ? '1' : '',
        recipient: 'se_stesso',
      ),
    ];
  } else {
    for (final effect in art.openSkillEffects.where(
      (e) => const {'danno', 'difesa', 'cura'}.contains(e.type),
    )) {
      if (!effect.valueExpression.contains('monster_open_bonus')) {
        effect.valueExpression =
            '(${effect.valueExpression})+monster_open_bonus';
      }
    }
  }
  art.openDescriptionCooldown ??= OculumAbilityCooldown(
    amount: 6,
    unit: 'turni',
  );
  art.openBuffCooldown ??= OculumAbilityCooldown(amount: 6, unit: 'turni');
  art.openSkillCooldown ??= OculumAbilityCooldown(amount: 3, unit: 'turni');
  return art;
}

const _monsterOpenGradeEntryLevels = [
  0,
  10,
  30,
  40,
  50,
  60,
  70,
  80,
  90,
  100,
  120,
  150,
  200,
];

int oculumGradeForLevel(int level, {bool rebirth = false}) {
  final thresholds = rebirth
      ? const [8, 20, 30, 40, 50, 60, 70, 80, 90, 110, 130, 190]
      : _monsterOpenGradeEntryLevels.skip(1);
  return thresholds.where((threshold) => level >= threshold).length;
}

/// Comprende la compensazione dei Titoli già prevista per i mostri generati.
int oculumGeneratedMonsterBudget(String type, int level) =>
    max(0, level) * (oculumMonsterStatPointsPerLevel(type) + 3) +
    oculumGradeForLevel(level) * oculumMonsterStatPointsPerGrade(type);

/// Assegna ogni punto una sola volta. VOL e MAT raggiungono soglie utili
/// (multipli di 3 e 2); Oculum sostiene le tecniche e RES mantiene la tenuta.
Map<String, int> oculumDistributeMonsterStats(
  int points, {
  required bool hasSkills,
  required bool hasOculumArt,
  String role = '',
  Map<String, int> buildStats = const {},
}) {
  final total = max(0, points);
  final usesOculum = hasOculumArt;
  final stats = <String, int>{
    'resilienza': 0,
    'volonta': 0,
    'materia': 0,
    'oculum': 0,
  };
  final keys = ['resilienza', 'volonta', 'materia', if (usesOculum) 'oculum'];
  if (total < keys.length) {
    final smallOrder = [
      if (usesOculum) 'oculum',
      'resilienza',
      'volonta',
      'materia',
    ];
    for (var i = 0; i < total; i++) {
      stats[smallOrder[i]] = 1;
    }
    return stats;
  }
  final text = role.toLowerCase();
  final tank = RegExp('tank|difens|guard|protett').hasMatch(text);
  final glass = RegExp('glass|cannone|fragile|berserker').hasMatch(text);
  final support = RegExp('support|sostegno|curator|guarit').hasMatch(text);
  final assassin = RegExp(
    'assassin|assassino|ladro|predator|cacciator|assalt|inseguit',
  ).hasMatch(text);
  final weights = <String, double>{
    'resilienza': tank
        ? .56
        : glass
        ? .16
        : support
        ? .24
        : .38,
    'volonta': glass
        ? .40
        : assassin
        ? .40
        : tank
        ? .18
        : support
        ? .14
        : .30,
    'materia': glass
        ? .29
        : assassin
        ? .30
        : tank
        ? .12
        : support
        ? .25
        : .10,
    'oculum': usesOculum
        ? (support
              ? .37
              : glass
              ? .15
              : tank
              ? .14
              : .22)
        : 0,
  };
  // La distribuzione automatica mantiene la specializzazione riconosciuta
  // (nome, descrizione e tecniche), ma corregge le statistiche carenti nella
  // scheda base: la build resta riconoscibile senza lasciare un punto debole
  // accidentale dovuto a una scheda incompleta.
  final recognizedStats = weights.keys
      .map((key) => max(0, buildStats[key] ?? 0))
      .toList();
  if (recognizedStats.any((value) => value > 0)) {
    final strongest = recognizedStats.reduce((a, b) => a > b ? a : b);
    for (final key in weights.keys) {
      final value = max(0, buildStats[key] ?? 0);
      final deficit = strongest - value;
      weights[key] = weights[key]! * (1 + deficit / max(1, strongest));
    }
  }
  if (!usesOculum) weights.remove('oculum');
  // Ogni statistica attiva parte da un punto: un'Arte che usa Oculum non
  // può ricevere una quota nulla per effetto dell'arrotondamento.
  for (final key in weights.keys) {
    stats[key] = 1;
  }
  final distributable = total - weights.length;
  final weightSum = weights.values.fold<double>(0, (sum, value) => sum + value);
  final remainders = <String, double>{};
  for (final key in weights.keys) {
    final exact = distributable * weights[key]! / weightSum;
    stats[key] = stats[key]! + exact.floor();
    remainders[key] = exact - exact.floor();
  }
  final remaining =
      total - stats.values.fold<int>(0, (sum, value) => sum + value);
  final priority = weights.keys.toList()
    ..sort((a, b) => remainders[b]!.compareTo(remainders[a]!));
  for (var index = 0; index < remaining; index++) {
    final key = priority[index % priority.length];
    stats[key] = stats[key]! + 1;
  }
  return stats;
}

/// A bounded variation of an existing creature's allocation. The total is exact.
Map<String, int> oculumVaryMonsterStats(
  Map<String, int> base, {
  required bool hasOculumArt,
  Random? random,
}) {
  final rng = random ?? Random.secure();
  const keys = ['resilienza', 'volonta', 'oculum', 'materia'];
  final total = keys.fold<int>(0, (sum, key) => sum + max(0, base[key] ?? 0));
  final reference = {...base};
  if (!hasOculumArt) {
    final excess = max(0, reference['oculum'] ?? 0);
    reference['oculum'] = 0;
    final shares = oculumDistributeMonsterStats(
      excess,
      hasSkills: false,
      hasOculumArt: false,
    );
    for (final key in ['resilienza', 'volonta', 'materia']) {
      reference[key] = max(0, reference[key] ?? 0) + shares[key]!;
    }
  }
  final weights = {
    for (final key in keys)
      key: max(0, reference[key] ?? 0) * (.9 + rng.nextDouble() * .2),
  };
  final weightSum = weights.values.fold<double>(0, (a, b) => a + b);
  if (weightSum == 0) return {for (final key in keys) key: 0};
  final result = {
    for (final key in keys) key: (total * weights[key]! / weightSum).floor(),
  };
  var remainder = total - result.values.fold<int>(0, (a, b) => a + b);
  final ranked = keys.toList()
    ..sort((a, b) => weights[b]!.compareTo(weights[a]!));
  for (var i = 0; i < remainder; i++) {
    result[ranked[i % ranked.length]] = result[ranked[i % ranked.length]]! + 1;
  }
  return result;
}

Map<String, int> oculumMonsterCreationStats(
  MonsterBookEntry monster,
  int level,
) {
  final base = monster.stats;
  // Il budget di crescita si aggiunge alla base; non la ridistribuisce.
  final startingStats = <String, int>{
    'resilienza': max(
      0,
      base['resilienza'] ?? max(1, (base['hp'] ?? 10) ~/ 10),
    ),
    'volonta': max(0, base['volonta'] ?? max(1, (base['atk'] ?? 1) ~/ 4)),
    'materia': max(0, base['materia'] ?? max(1, (base['def'] ?? 1) ~/ 3)),
    'oculum': max(0, base['oculum'] ?? 0),
  };
  var creationRole =
      '${monster.creationProfileName} ${monster.creationStatType} ${monster.elementId} ${monster.descIt} ${monster.descEn} ${monster.formTags.join(' ')} ${monster.skillIds.join(' ')}';
  if (monster.encounterRules.containsKey('creationProfileName')) {
    final displayNames =
        {
            monster.nameIt,
            monster.nameEn,
          }.where((name) => name.trim().isNotEmpty).toList()
          ..sort((a, b) => b.length.compareTo(a.length));
    for (final name in displayNames) {
      creationRole = creationRole.replaceAll(
        RegExp(RegExp.escape(name), caseSensitive: false),
        monster.creationProfileName,
      );
    }
  }
  final growth = oculumDistributeMonsterStats(
    oculumGeneratedMonsterBudget(monster.creationStatType, level) -
        oculumGeneratedMonsterBudget(
          monster.creationStatType,
          readIntValue(monster.encounterRules['creationBaseStatLevel']),
        ),
    hasSkills: monsterBookUsableSkillIds(monster).isNotEmpty,
    hasOculumArt: oculumMonsterHasOculumArt(monster),
    role: creationRole,
    buildStats: startingStats,
  );
  return {
    for (final key in startingStats.keys)
      key: startingStats[key]! + growth[key]!,
  };
}

/// The Patalpa summon keeps the species' level-based stat budget, but shifts
/// it toward Will and Materia. It has no Oculum stat in the current Bestiary;
/// an additional +1 Resilience per level is an optional rare spawn roll.
Map<String, int> oculumPatalpaSummonStats(
  int level, {
  bool receivesNoOculumResilienceBonus = false,
}) {
  final safeLevel = max(0, level);
  final monster = monsterById('patalpa_dolce');
  if (monster == null) {
    throw StateError('Patalpa Dolce is missing from the Monster Book.');
  }
  final base = oculumMonsterCreationStats(monster, safeLevel);
  // Patalpa is explicitly Oculum-less; don't count transient Oculum that
  // generic monster generation may allocate from an ability description.
  final total = [
    'resilienza',
    'volonta',
    'materia',
  ].fold<int>(0, (sum, key) => sum + max(0, base[key] ?? 0));
  final resilience = total * 20 ~/ 100;
  final will = total * 50 ~/ 100;
  return {
    'resilienza':
        resilience + (receivesNoOculumResilienceBonus ? safeLevel : 0),
    'volonta': will,
    'materia': max(0, total - resilience - will),
    'oculum': 0,
  };
}

/// Ticks the summon ability once for each distinct completed encounter.
bool oculumTickPatalpaSummonCooldown(
  Map<String, dynamic> sheet, {
  required String encounterId,
}) {
  final remaining = max(
    0,
    readIntValue(sheet['patalpaSummonCooldownFightsRemaining']),
  );
  if (remaining <= 0 ||
      '${sheet['patalpaSummonCooldownLastEncounterId'] ?? ''}' == encounterId) {
    return false;
  }
  sheet['patalpaSummonCooldownFightsRemaining'] = remaining - 1;
  sheet['patalpaSummonCooldownLastEncounterId'] = encounterId;
  return true;
}

/// Fallen Eyes earn nine level points in addition to their original base.
/// Grade points remain separate; a creature without Oculum keeps that identity.
Map<String, int> oculumFallenEyeGrowthStats(
  int level,
  Map<String, int> baseStats,
) => oculumDistributeMonsterStats(
  max(0, level) * 9 + oculumGradeForLevel(level) * 10,
  hasSkills: true,
  hasOculumArt: (baseStats['oculum'] ?? 0) > 0,
  buildStats: baseStats,
);

/// Counts earned growth separately from the original four base statistics.
int oculumMonsterMissingStatPoints({
  required String type,
  required int level,
  required int grade,
  required int resilienza,
  required int volonta,
  required int materia,
  required int oculum,
  Map<String, int> baseStats = const {},
}) {
  final required =
      max(0, level) * oculumMonsterStatPointsPerLevel(type) +
      max(0, grade) * oculumMonsterStatPointsPerGrade(type);
  final baseTotal = [
    'resilienza',
    'volonta',
    'materia',
    'oculum',
  ].fold<int>(0, (sum, key) => sum + max(0, baseStats[key] ?? 0));
  final assigned = max(
    0,
    max(0, resilienza) +
        max(0, volonta) +
        max(0, materia) +
        max(0, oculum) -
        baseTotal,
  );
  return max(0, required - assigned).toInt();
}

/// Punti che il creatore può assegnare liberamente oltre alla distribuzione
/// umanoide 3/2/1/1. I mostri ricevono nove punti per livello e dieci per
/// grado: un Mostro livello 10, grado I, parte quindi da 100 punti liberi.
int oculumStarterFreeStatPoints({
  required bool monster,
  required int level,
  required int grade,
}) {
  final safeLevel = max(0, level);
  final safeGrade = max(0, grade);
  return (monster ? safeLevel * 9 : safeLevel) + safeGrade * 10;
}

CharacterArt oculumStarterMartialArt(CharacterArt art, String resource) {
  for (final skill in art.skills) {
    skill.oculumMinimiPerLivello = <int>[1, 4, 7, 0, 0];
    skill.oculumMassimiPerLivello = <int>[3, 6, 9, 0, 0];
    skill.oculumMassimiInizialiPerLivello = <int>[3, 6, 9, 0, 0];
    skill.risorseCostoPerLivello = <String>[
      resource,
      resource,
      resource,
      '',
      '',
    ];
    skill.costoOculumDisabilitatoPerLivello = <bool>[
      true,
      true,
      true,
      false,
      false,
    ];
  }
  return art;
}

const List<OculumStarterChoice> oculumStarterBackgrounds = [
  OculumStarterChoice(
    id: 'contatto_naturale',
    nome: 'Nato tra le Radici',
    luogo: 'Foresta elementale',
    percorsi: ['Erborista', 'Guida dei boschi', 'Custode dei semi'],
    descrizione:
        'Nella Foresta elementale hai imparato a ritrovare casa seguendo le radici. '
        'Stamattina puntano tutte verso la tana di un animale ferito. '
        'Contatto naturale ti dà +1 Percezione, +2 Sopravvivenza e +1 Adattamento.',
    puntoCieco:
        'Non sai bene come conversare con chi vive lontano dalla natura.',
  ),
  OculumStarterChoice(
    id: 'povero_citta',
    nome: 'Figlio dei Vicoli',
    luogo: 'Lost Town bassa',
    percorsi: ['Rigattiere', 'Corriere dei vicoli', 'Cuoco di strada'],
    descrizione:
        'A Lost Town bassa dividevi il pane con i poveri del tuo vicolo. '
        'Dai condotti dei ricchi Solari scendono fumi tossici di Oculum esausto. '
        'Prima che arrivino devi ritrovare chi ha le chiavi del rifugio. '
        'Inizi con 1d4 Obser, +2 Velo e +2 Adattamento.',
    obser: 2,
    puntoCieco: 'Per molti sarai sempre un lurido scarafaggio.',
  ),
  OculumStarterChoice(
    id: 'benestante',
    nome: 'Erede delle Torri',
    luogo: 'Lost Town alta',
    percorsi: ['Banchiere', 'Perito di gemme', 'Mecenate'],
    descrizione:
        'A Lost Town alta frequentavi i salotti dei ricchi Solari. '
        'Nel testamento di tuo padre scopri che la tua torre spetta a una famiglia dei gironi bassi. '
        'Inizi con 1d50+20 Obser e +1 Sopravvivenza.',
    obser: 45,
    puntoCieco: 'Non puoi mentire.',
  ),
  OculumStarterChoice(
    id: 'umano_postea',
    nome: 'Umano di Postea',
    luogo: 'Postea',
    percorsi: ['Scavatore', 'Cartografo di rovine', 'Soccorritore'],
    descrizione:
        'Tra le rovine di Postea hai imparato a distinguere i colpi di chi è rimasto sepolto. '
        'Sotto il Sole Errante senti il segnale di tua sorella da una sala murata da anni.',
    puntoCieco: 'Non riesci a ignorare chi viene lasciato indietro.',
  ),
  OculumStarterChoice(
    id: 'bocciolo_angelico',
    nome: 'Bocciolo Angelico',
    luogo: 'Regno angelico',
    percorsi: ['Tessitore di piume', 'Cantore', 'Fonditore di campane'],
    descrizione:
        'Nelle manifatture del Regno angelico hai scoperto la tua sensibilità innata agli echi. '
        'Una campana ancora senza battaglio ripete il nome di chi ti promise le ali.',
    puntoCieco: 'Le richieste di aiuto ti feriscono più di quanto ammetti.',
  ),
  OculumStarterChoice(
    id: 'nobile_decaduto',
    nome: 'Nobile Decaduto',
    luogo: 'Lost Town alta',
    percorsi: ['Diplomatico', 'Banditore d’aste', 'Esule di corte'],
    descrizione:
        'A Lost Town alta vivevi fra l’oro e il marmo dei ricchi Solari. '
        'All’asta della tua casa riconosci un ritratto di famiglia. Sul retro avevi nascosto le prove dei furti di Oculum ai gironi bassi.',
    puntoCieco:
        'Pur di salvare il buon nome di tua madre, taci il suo ruolo nei furti.',
  ),
  OculumStarterChoice(
    id: 'servitore_del_sole',
    nome: 'Servitore del Sole',
    luogo: 'Lost Town alta',
    percorsi: ['Valletto di casa', 'Guardia delle scale', 'Corriere dei Solari'],
    descrizione:
        'A Lost Town alta scortavi i ricchi Solari sulle scale invisibili che si fanno d’oro sotto i piedi. '
        'Hai lasciato salire una ragazza lunare con una petizione. Ora il tuo padrone ti ordina di ritrovarla prima dell’udienza.',
    puntoCieco:
        'Quando senti il campanello di servizio, interrompi anche una confidenza per rispondere.',
  ),
  OculumStarterChoice(
    id: 'studioso_delle_rune',
    nome: 'Studioso delle Rune',
    luogo: 'Lost Town alta',
    percorsi: ['Copista di rune', 'Perito dei sigilli', 'Restauratore di iscrizioni'],
    descrizione:
        'A Lost Town alta ricopiavi le rune dei condotti che scaricano l’Oculum esausto dei Solari nei gironi poveri. '
        'Sul disegno del nuovo scarico trovi la firma del tuo maestro, sepolto da anni. Chi ha accesso al suo sigillo?',
    puntoCieco:
        'Dai più credito a un sigillo ben impresso che a chi ha visto i fatti.',
  ),
  OculumStarterChoice(
    id: 'medico_errante',
    nome: 'Medico Errante',
    luogo: 'Lost Town bassa',
    percorsi: ['Medico di strada', 'Erborista', 'Levatrice'],
    descrizione:
        'A Lost Town bassa curavi di casa in casa la tosse dei poveri. Dai condotti dei Solari scendono i fumi tossici violacei dell’Oculum esausto. '
        'Una sola corte respira ancora aria pulita. Le famiglie ti chiedono di scoprire come ci riesca.',
    puntoCieco:
        'Nascondi la tua tosse per paura che le famiglie smettano di aprirti la porta.',
  ),
  OculumStarterChoice(
    id: 'cresciuto_nella_criminalita',
    nome: 'Cresciuto nella Criminalità',
    luogo: 'Lost Town bassa',
    percorsi: ['Borseggiatore', 'Contrabbandiere', 'Informatore'],
    descrizione:
        'A Lost Town bassa nascondevi filtri rubati sotto i pavimenti delle case lunari. '
        'Ora la banda li rivende vuoti a chi vive sotto gli scarichi della città alta. Conosci il luogo della prossima consegna.',
    puntoCieco:
        'Proteggi chi ti ha insegnato il mestiere anche quando riconosci la sua truffa.',
  ),
  OculumStarterChoice(
    id: 'ex_prigioniero',
    nome: 'Ex Prigioniero',
    luogo: 'Lost Town bassa',
    percorsi: ['Scalpellino', 'Lavandaio del carcere', 'Scrivano dei detenuti'],
    descrizione:
        'Nelle celle di Lost Town bassa scrivevi le suppliche dei compagni alla luce di un lume. '
        'Il giorno della tua liberazione una donna ti ha messo in mano la grazia destinata a suo figlio. Porta il tuo numero di cella.',
    puntoCieco:
        'In una stanza chiusa segui ogni giro di chiave e perdi il filo della conversazione.',
  ),
  OculumStarterChoice(
    id: 'voce_dei_condotti',
    nome: 'Voce dei Condotti',
    luogo: 'Lost Town bassa',
    percorsi: ['Sentinella dei fumi', 'Battitore di allarmi', 'Riparatore di filtri'],
    descrizione:
        'A Lost Town bassa battevi sui condotti per avvertire il vicinato quando i ricchi Solari scaricavano dall’alto i fumi tossici dell’Oculum esausto. '
        'Stasera qualcuno risponde da dietro una parete murata. Riconosci il richiamo di tua sorella.',
    puntoCieco:
        'A quel richiamo rispondi subito, anche quando dovresti mantenere il silenzio.',
  ),
  OculumStarterChoice(
    id: 'figlio_della_luna',
    nome: 'Figlio della Luna',
    luogo: 'Vaitern',
    percorsi: ['Argentiere', 'Pellegrino lunare', 'Custode di reliquie'],
    descrizione:
        'A Vaitern tua madre ti mostrava le due mezze lune e il centro del suo Simbolo della Luna. '
        'Un viaggiatore paga la cena con una delle mezzelune. Riconosci il fiore che avevi inciso nell’argento annerito.',
    puntoCieco:
        'Scambi per un amico di famiglia chiunque conosca il significato di quel fiore.',
  ),
  OculumStarterChoice(
    id: 'orfano_del_fato',
    nome: 'Orfano del Fato',
    luogo: 'Vaitern',
    percorsi: ['Trovatello di bottega', 'Lettore di carte', 'Cercatore di parenti'],
    descrizione:
        'A Vaitern hai imparato a leggere cercando il tuo nome nei registri dei trovatelli. '
        'Oggi due sconosciuti reclamano la tua parentela. Ognuno conosce una strofa diversa della ninnananna che ricordi.',
    puntoCieco:
        'Pur di sentirti chiamare per nome a tavola accetti inviti che mettono a disagio i tuoi compagni.',
  ),
  OculumStarterChoice(
    id: 'figlio_della_guerra',
    nome: 'Figlio della Guerra',
    luogo: 'Vaitern',
    percorsi: ['Staffetta', 'Cuoco da campo', 'Portabandiera'],
    descrizione:
        'Durante la guerra portavi a Vaitern le lettere dei soldati. '
        'Nella fodera del tuo vecchio mantello ritrovi l’ultima, mai consegnata. Chiede di testimoniare per un disertore che domani sarà giudicato.',
    puntoCieco:
        'Se due ordini si contraddicono, segui la voce di chi portava i tuoi colori.',
  ),
  OculumStarterChoice(
    id: 'figlio_della_forgia',
    nome: 'Figlio della Forgia',
    luogo: 'Postea',
    percorsi: ['Incisore di anime', 'Fabbro combattente', 'Fabbro errante'],
    descrizione:
        'A Postea riconoscevi dal suono del martello chi lavorava alla forgia. '
        'Al mercato di Rusty senti battere il ritmo di tuo padre dentro una cassa di rottami. Il compratore ha già chiamato il trasporto.',
    puntoCieco:
        'Quando senti un colpo fuori tempo ti avvicini al banco senza badare a chi ti segue.',
  ),
  OculumStarterChoice(
    id: 'artigiano_di_postea',
    nome: 'Artigiano di Postea',
    luogo: 'Postea',
    percorsi: ['Tecnico di innesti', 'Collaudatore di capsule', 'Recuperatore di automi'],
    descrizione:
        'A Postea riparavi innesti leggendo le rune fra le piastre di metallo. '
        'Tre clienti tornano con lo stesso guasto. Sotto ogni piastra trovi inciso il numero di un armadietto della stazione.',
    puntoCieco:
        'Davanti a un guasto ti metti al lavoro prima di chiedere al proprietario cosa desidera.',
  ),
  OculumStarterChoice(
    id: 'mazziere_del_sole',
    nome: 'Mazziere del Sole',
    luogo: 'Postea',
    percorsi: ['Mazziere', 'Contabile del banco', 'Giocatore di professione'],
    descrizione:
        'A Postea distribuivi le carte a un tavolo tenuto da un diavolo convertito al Sole Errante. '
        'Un operaio ha vinto abbastanza da saldare i debiti di tutta la sua squadra. Prima di sparire ti ha affidato la ricevuta.',
    puntoCieco:
        'Se qualcuno contesta la tua onestà al tavolo, accetti di giocare ancora una mano.',
  ),
  OculumStarterChoice(
    id: 'custode_di_un_santuario',
    nome: 'Custode di un Santuario',
    luogo: 'Nuvole rocciose',
    percorsi: ['Campanaro', 'Ospitaliere', 'Intagliatore di ex voto'],
    descrizione:
        'Fra le Nuvole rocciose offrivi ai pellegrini un cortile di pietra dove riposare in silenzio. '
        'La campana che li richiamava prima delle tempeste è sparita. Una corda recisa pende da una roccia sospesa poco lontano.',
    puntoCieco:
        'Lasci sempre aperta la porta del santuario, anche quando qualcuno cerca di nascondersi al suo interno.',
  ),
  OculumStarterChoice(
    id: 'cercatore_di_forzieri',
    nome: 'Cercatore di Forzieri',
    luogo: 'Nuvole rocciose',
    percorsi: ['Cercatore di tesori', 'Guida delle correnti', 'Stimatore di reperti'],
    descrizione:
        'Nella quiete delle Nuvole rocciose cercavi forzieri di roccia. '
        'Da sotto un coperchio senti un pianto. All’orizzonte si addensa una tempesta e sai che i fulmini ti colpiranno senza tregua finché durerà.',
    puntoCieco:
        'Ti ostini ad aprire sul posto ogni forziere, anche quando sarebbe più prudente tornare.',
  ),
  OculumStarterChoice(
    id: 'esploratore_dei_regni',
    nome: 'Esploratore dei Regni',
    luogo: 'Regno Sommerso',
    percorsi: ['Cartografo', 'Guida di spedizione', 'Cercatore di passaggi'],
    descrizione:
        'Nel Regno Sommerso respiravi l’Eiva mentre disegnavi le strade della Barriera del Corallo Cavo. '
        'Una bambina ha riempito un angolo vuoto della tua carta con il disegno di una casa. Vuole che la riporti là.',
    puntoCieco:
        'Ti fidi tanto delle tue carte da ignorare chi ricorda una strada diversa.',
  ),
  OculumStarterChoice(
    id: 'nato_fra_i_mostri',
    nome: 'Nato fra i Mostri',
    luogo: 'Regno Sommerso',
    percorsi: ['Guardiano di covate', 'Raccoglitore di alghe', 'Osservatore di branchi'],
    descrizione:
        'Nel Regno Sommerso sei cresciuto fra le tane della Selva delle Fronde d’Eiva. '
        'Oggi i piccoli del branco ti seguono per le vie immerse fino a casa. Fra le alghe trovi le reti che hanno portato via gli adulti.',
    puntoCieco:
        'Interpreti uno sguardo diretto come una sfida, anche durante una trattativa.',
  ),
  OculumStarterChoice(
    id: 'eremita_elementale',
    nome: 'Eremita Elementale',
    luogo: 'Foresta elementale',
    percorsi: ['Guardaboschi', 'Coltivatore di germogli', 'Osservatore delle tempeste'],
    descrizione:
        'Nella Foresta elementale vivevi in un tronco cavo fra radici calde e foglie di ghiaccio. '
        'Qualcuno ha sotterrato una fila di bracieri accesi che conduce al tuo rifugio. Il primo porta il marchio di un vecchio amico.',
    puntoCieco:
        'Dopo anni di solitudine prendi alla lettera anche le battute dei compagni.',
  ),
  OculumStarterChoice(
    id: 'evocatore_di_anime',
    nome: 'Evocatore di Anime',
    luogo: 'Regno dei Morti',
    percorsi: ['Cantore funebre', 'Custode di ossari', 'Interprete dei defunti'],
    descrizione:
        'Nel Regno dei Morti annotavi le ultime volontà delle anime richiamate dal tuo maestro. '
        'Tre defunti ti hanno chiesto di restituire la stessa fede nuziale a tre persone diverse. Il maestro l’ha lasciata sul tuo banco.',
    puntoCieco:
        'Consideri sacra la parola dei morti anche quando un testimone vivo li smentisce.',
  ),
  OculumStarterChoice(
    id: 'sopravvissuto_all_oblio',
    nome: 'Sopravvissuto all’Oblio',
    luogo: 'Oblio',
    percorsi: ['Guida dei dispersi', 'Ricognitore', 'Raccoglitore di frammenti'],
    descrizione:
        'Per ritrovare la via nell’Oblio incidevi frecce nella materia senza riflesso. '
        'Un mercante ti mostra un frammento con il tuo segno. Accanto alla freccia qualcuno ha inciso i nomi di chi credevi di aver perso.',
    puntoCieco:
        'Segui le tue vecchie frecce anche quando sono state spostate.',
  ),
  OculumStarterChoice(
    id: 'cacciatore_di_creature',
    nome: 'Cacciatore di Creature',
    luogo: 'Terre di ghiaccio',
    percorsi: ['Battitore di piste', 'Conciatore di pelli', 'Guida di caccia'],
    descrizione:
        'Nelle Terre di ghiaccio seguivi un Cervo dal Fiato Bianco quando hai visto sul suo palco la sciarpa di una guida dispersa. '
        'Il vento cancella le tracce. Al campo una famiglia aspetta ancora notizie.',
    puntoCieco:
        'Quando trovi una pista fresca parti senza aspettare chi deve ancora coprirsi.',
  ),
  OculumStarterChoice(
    id: 'mercante_delle_microrealta',
    nome: 'Mercante delle Microrealtà',
    luogo: 'Reame Cristallo',
    percorsi: ['Grossista di gemme', 'Mediatore di scambi', 'Carovaniere'],
    descrizione:
        'Nel Reame Cristallo compravi prismarite sulle rive dei laghi luminosi. '
        'Due carovane ti hanno venduto i diritti sulla stessa vena. Alla parete della cava è rimasta appesa una terza concessione, firmata da te.',
    puntoCieco:
        'Pur di tenere aperta una trattativa prometti consegne che dipendono da altri.',
  ),
  OculumStarterChoice(
    id: 'sopravvissuto_alla_corruzione',
    nome: 'Sopravvissuto alla Corruzione',
    luogo: 'Regno mezzano',
    percorsi: ['Assistente di infermeria', 'Cronista dei contagi', 'Scorta di guaritori'],
    descrizione:
        'Nel Regno mezzano hai superato la Corruzione con l’aiuto di una guaritrice. '
        'Ora la accusano di averla diffusa. Nel diario dei giorni di cura hai descritto il vero primo malato, che ha appena lasciato la città.',
    puntoCieco:
        'Nascondi ogni malessere per paura che i tuoi compagni ti isolino di nuovo.',
  ),
  OculumStarterChoice(
    id: 'maschera_di_zucchero',
    nome: 'Maschera di Zucchero',
    luogo: 'Regno Caramella',
    percorsi: ['Confettiere', 'Attore di piazza', 'Scultore di zucchero'],
    descrizione:
        'Nel Regno Caramella modellavi maschere di zucchero cristallino per una compagnia di attori. '
        'Dopo lo spettacolo una maschera continua a ridere. Dietro le quinte manca il bambino che la indossava.',
    puntoCieco:
        'Davanti a un pubblico che ride scambi per una battuta anche una vera richiesta di aiuto.',
  ),
  OculumStarterChoice(
    id: 'crea_master',
    nome: 'Crea con il Master',
    descrizione:
        'Nessun bonus automatico: definisci passato e punto cieco al tavolo.',
    conMaster: true,
  ),
];

const List<OculumStarterChoice> oculumStarterRaces = [
  OculumStarterChoice(
    id: 'figli_madre_natura',
    nome: 'Figli di Madre Natura',
    descrizione:
        'Nati dalla vita del mondo: pelle, foglie, cortecce o piccoli tratti animali. Custodiscono la memoria dei materiali viventi; curiosità e rispetto della vita sono inclinazioni, non obblighi. Vantaggio nelle prove alchemiche e di Crafting.\n@RazzaVantaggio alchimia 3\n@RazzaVantaggio crafting 3',
  ),
  OculumStarterChoice(
    id: 'demone_maggiore',
    nome: 'Demone Maggiore',
    descrizione:
        'Intelletto demoniaco: +3 punti alle statistiche, +5 Difesa Fuoco.',
    resilienza: 1,
    volonta: 1,
    materia: 1,
  ),
  OculumStarterChoice(
    id: 'angelo',
    nome: 'Angelo',
    descrizione:
        'Ali grandi, percorse da occhi: puoi planare; con un tiro Echo positivo puoi volare. +2 statistiche, +3 Fortuna.',
    resilienza: 1,
    volonta: 1,
  ),
  OculumStarterChoice(
    id: 'mhunan',
    nome: 'Mhuman',
    descrizione: 'Umano della luna: visione al buio, +1 statistica, +2 Velo.',
    materia: 1,
  ),
  OculumStarterChoice(
    id: 'hideniano',
    nome: 'Hideniano',
    descrizione:
        'Sangue che trattiene la brace: +2 Difesa Fuoco, +3 Attacco Fuoco. Punto cieco: Acqua Magica infligge x2 danni.',
    puntoCieco: 'Acqua Magica: subisci x2 danni.',
  ),
  OculumStarterChoice(
    id: 'ceneride',
    nome: 'Ceneride',
    descrizione:
        'Nato dalla cenere: +1 RES, resiste al calore e lascia poche tracce.',
    resilienza: 1,
  ),
  OculumStarterChoice(
    id: 'silvano_rovine',
    nome: 'Silvano delle Rovine',
    descrizione:
        'Occhi del bosco spezzato: +1 MAT, riconosci sentieri e piante ostili.',
    materia: 1,
  ),
  OculumStarterChoice(
    id: 'slime',
    nome: 'Slime',
    materia: 1,
    descrizione:
        'Creatura gelatinosa cosciente. Scegli colore, trasparenza, consistenza e forma abituale; il corpo può ricordare una piccola massa oppure una sagoma umanoide. Curiosità e imitazione ne influenzano spesso la cultura. Non ottiene automaticamente immunità fisiche o le Skill degli altri Slime.',
  ),
  OculumStarterChoice(
    id: 'mezzo_slime',
    nome: 'Mezzo Slime',
    materia: 2,
    descrizione:
        'Retaggio umano e gelatinoso: consistenza, colore e tratti visibili restano una scelta personale. Il corpo flessibile sostiene Controllo corporeo e Riflessi. +2 Materia, +2 Controllo corporeo e +2 Riflessi. Fuoco ed Esplosioni infliggono il 25% di danni in più. Come lo Slime puro, impara permanentemente Forma Slime raggiungendo Materia base 12 senza buff temporanei; non concede immunità fisiche.\n@ControlloCorporeo+2\n@Riflessi+2\n@DanniSubiti+25% Fuoco\n@DanniSubiti+25% Esplosivo',
    puntoCieco:
        'Il calore disperde la consistenza gelatinosa; le esplosioni la lacerano: +25% Danni da Fuoco e da Esplosioni.',
  ),
  OculumStarterChoice(
    id: 'marino',
    nome: 'Marino',
    materia: 1,
    descrizione:
        'Branchie discrete, pelle madreperlacea e mani adatte alle correnti. Respira sott’acqua e all’aria. Spesso paziente nell’attesa e diretto nei legami.\n@RespiraAcqua',
  ),
  OculumStarterChoice(
    id: 'lunare',
    nome: 'Lunare',
    volonta: 1,
    descrizione:
        'Occhi luminosi e segni pallidi sulla pelle. Vede perfettamente al buio naturale; le tenebre magiche conservano le proprie regole. Custodisce promesse e ricordi con attenzione.\n@VisioneBuio',
  ),
  OculumStarterChoice(
    id: 'costrutto',
    nome: 'Costrutto',
    resilienza: 1,
    descrizione:
        'Corpo artificiale e coscienza personale: materiali, voce e scopo sono scelti dal giocatore. Nucleo con Vita separata pari a un quarto della Vita massima, minimo 15. Ultime forze automatica a 0 Vita, una volta per Riposo Breve o Lungo, se il nucleo è integro e l’ultimo attacco non l’ha colpito.\n@Costrutto',
  ),
  OculumStarterChoice(
    id: 'mezzo_mostro',
    nome: 'Mezzo Mostro',
    resilienza: 1,
    descrizione:
        'Aspetto umano con tratti della specie scelta: corna, pelo, scaglie o occhi insoliti. Scegli origine e rapporto con l’istinto; non eredita automaticamente le Skill di ogni mostro.',
  ),
  OculumStarterChoice(
    id: 'mezzo_demone',
    nome: 'Mezzo Demone',
    volonta: 1,
    descrizione:
        'Eredità umana e demoniaca, segni incandescenti e volontà inquieta. Può essere aggressivo, riflessivo o protettivo: il sangue non decide le sue scelte.',
  ),
  OculumStarterChoice(
    id: 'mezzo_marino',
    nome: 'Mezzo Marino',
    materia: 1,
    descrizione:
        'Tratti acquatici lievi e branchie funzionali; respira nell’acqua. Porta spesso con sé ricordi di due comunità.\n@RespiraAcqua',
  ),
  OculumStarterChoice(
    id: 'mezzo_lunare',
    nome: 'Mezzo Lunare',
    volonta: 1,
    descrizione:
        'Retaggio umano e lunare, pupille argentee e vista perfetta nel buio naturale. Vive il rapporto con la Luna a modo proprio.\n@VisioneBuio',
  ),
  OculumStarterChoice(
    id: 'petrino',
    nome: 'Petrino',
    resilienza: 1,
    descrizione:
        'Pelle minerale, venature e voce profonda. Tende a ricordare luoghi e impegni più dei titoli; può essere lento a fidarsi senza essere lento nei gesti.',
  ),
  OculumStarterChoice(
    id: 'micelio',
    nome: 'Micelio',
    materia: 1,
    descrizione:
        'Corpo fungino cosciente con colori e cappello scelti dal giocatore. Cerca connessioni e comprende il valore del decadimento; non è automaticamente velenoso.',
  ),
  OculumStarterChoice(
    id: 'vitreo',
    nome: 'Vitreo',
    materia: 1,
    descrizione:
        'Pelle traslucida e riflessi interni, ma corpo solido e visibile. Ama custodire dettagli e rifrangere idee: trasparenza e fragilità non sono imposte come poteri o malus.',
  ),
  OculumStarterChoice(
    id: 'ramato',
    nome: 'Ramato Fatato',
    volonta: 1,
    descrizione:
        'Retaggio fatato con pigmenti di rame opaco e dettagli ambrati. Bargugni, promesse e curiosità ne segnano spesso la cultura; il carattere individuale resta libero.',
  ),
  OculumStarterChoice(
    id: 'alato',
    nome: 'Alato delle Correnti',
    materia: 1,
    descrizione:
        'Piume e ali di forma scelta dal giocatore. Cerca spazio e prospettiva; volo e planata richiedono le capacità concordate e non rendono automaticamente immuni alle cadute.',
  ),
  OculumStarterChoice(
    id: 'ferino',
    nome: 'Ferino',
    resilienza: 1,
    descrizione:
        'Umanoide con tratti animali scelti: muso, coda, mantello o artigli. I legami possono essere di branco o solitari; nessun istinto sostituisce la sua coscienza.',
  ),
  OculumStarterChoice(
    id: 'innestato',
    nome: 'Innestato',
    materia: 1,
    descrizione:
        'Persona vivente con protesi e innesti scelti. La storia degli interventi conta quanto il materiale. Non è un Costrutto finché non possiede coscienza e corpo legati a un nucleo.',
  ),
  ...oculumFantasyRaces,
  OculumStarterChoice(
    id: 'crea_master',
    nome: 'Crea con il Master',
    descrizione:
        'Razza, sottorazza e tratti vengono fissati insieme al Master.',
    conMaster: true,
  ),
];

const List<OculumStarterChoice> oculumStarterFateTitles = [
  OculumStarterChoice(
    id: 'vendetta',
    nome: 'Vendetta',
    descrizione:
        '+1 VOL: quando insegui chi ti ha ferito, non arretri facilmente.',
    volonta: 1,
  ),
  OculumStarterChoice(
    id: 'odio',
    nome: 'Odio',
    descrizione: '+1 MAT: il rancore rende il tuo corpo difficile da spezzare.',
    materia: 1,
  ),
  OculumStarterChoice(
    id: 'amore',
    nome: 'Amore',
    descrizione: '+1 RES: proteggere qualcuno ti mantiene in piedi.',
    resilienza: 1,
  ),
  OculumStarterChoice(
    id: 'avventura',
    nome: 'Avventura',
    descrizione: '+1 Oculum: l’ignoto chiama il tuo Occhio.',
    oculum: 1,
  ),
  OculumStarterChoice(
    id: 'grandezza',
    nome: 'Grandezza',
    descrizione: '+1 RES e +1 VOL: pretendi di superare i limiti.',
    resilienza: 1,
    volonta: 1,
  ),
  OculumStarterChoice(
    id: 'crea_master',
    nome: 'Crea con il Master',
    descrizione: 'Il Fato verrà scritto durante la prima sessione.',
    conMaster: true,
  ),
];

List<CharacterArt> oculumStarterArtChoices() => [
  for (final element in const [
    'fuoco',
    'terra',
    'vento',
    'ghiaccio',
    'fulmine',
    'luce',
    'buio',
    'natura',
    'luna',
    'spirituale',
  ])
    oculumStarterElementArt(element),
  oculumStarterWaterArt(),
  oculumStarterRockArt(),
  oculumStarterMartialArt(
    CharacterArt(
      nome: 'Zanna del Drago',
      tipo: 'Martial Art',
      descrizione: 'Palmi, respiro e fiamma disciplinata.',
      skills: [
        ArtSkill(
          nome: 'Morso di Brace',
          livello: 1,
          evo1:
              'I — Con 18 naturale crei una bocca di fiamme: +20 danni (1–3 VOL).',
          evo2: 'II — Richiede 15 naturale: +20 danni (4–6 VOL).',
          evo3: 'III — Richiede 12 naturale: +60 danni e bruciatura (7–9 VOL).',
        ),
        ArtSkill(
          nome: 'Passo del Wyrm',
          livello: 1,
          evo1: 'I — Avanzi senza reazioni (1–3 VOL).',
          evo2: 'II — Colpisci con +20 danni dopo il passo (4–6 VOL).',
          evo3: 'III — Attraversi una linea di nemici: +60 danni (7–9 VOL).',
        ),
        ArtSkill(
          nome: 'Ruggito dei Palmi',
          livello: 1,
          evo1: 'I — Spingi un bersaglio (1–3 VOL).',
          evo2: 'II — +20 danni e sbilanciamento (4–6 VOL).',
          evo3: 'III — Onda ardente da +60 danni in area breve (7–9 VOL).',
        ),
      ],
    ),
    'materia',
  ),
  oculumStarterMartialArt(
    CharacterArt(
      nome: 'Berserk',
      tipo: 'Martial Art',
      descrizione: 'Furia controllata e colpi che spezzano la guardia.',
      skills: [
        ArtSkill(
          nome: 'Furia Vincolata',
          livello: 1,
          evo1:
              'I — Consumi 2 VOL a turno: +10 VOL temporanea; ogni punto speso aggiunge +2 danni.',
          evo2: 'II — +20 danni mentre la furia resta attiva (4–6 VOL).',
          evo3: 'III — +60 danni e non puoi essere sbilanciato (7–9 VOL).',
        ),
        ArtSkill(
          nome: 'Spalla dell’Orso',
          livello: 1,
          evo1: 'I — Carica e spinta (1–3 VOL).',
          evo2: 'II — +20 danni e rompi la guardia (4–6 VOL).',
          evo3: 'III — +60 danni, travolgi fino a due bersagli (7–9 VOL).',
        ),
        ArtSkill(
          nome: 'Ultimo Ruggito',
          livello: 1,
          evo1: 'I — Ignori un dolore per un turno (1–3 VOL).',
          evo2: 'II — Contrattacco da +20 danni (4–6 VOL).',
          evo3:
              'III — Contrattacco da +60 danni e recuperi posizione (7–9 VOL).',
        ),
      ],
    ),
    'volonta',
  ),
];

/// Starter Arts used by the guided character creation. Costs are real per-form
/// Oculum bounds, while the prose remains visible in the normal Art editor.
CharacterArt oculumStarterWaterArt() => CharacterArt(
  nome: 'Oculum Art Acquatica',
  tipo: 'Oculum Art',
  descrizione:
      'L’Oculum prende la forma dell’acqua: pressione, prigione e caccia.',
  skills: [
    ArtSkill(
      nome: 'Getto Distruttivo',
      livello: 1,
      evo1: 'I — Supera lo Scudo: +25% danni Oculum (costo 1–4 Oculum).',
      evo2:
          'II — Supera lo Scudo: +20 danni + danni Oculum (costo 5–10 Oculum).',
      evo3: 'III — Supera Scudo e Difesa: +100 danni (costo 11–60 Oculum).',
      oculumMinimiPerLivello: [1, 5, 11],
      oculumMassimiPerLivello: [4, 10, 60],
      effettiPerLivello: [
        [
          OculumStructuredEffect(
            type: 'danno',
            valueExpression: 'oculum*25%',
            bypassShields: true,
            elementType: 'Acqua',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'danno',
            valueExpression: '20+oculum',
            bypassShields: true,
            elementType: 'Acqua',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'danno',
            valueExpression: '100',
            bypassShields: true,
            bypassDefense: true,
            elementType: 'Acqua',
          ),
        ],
      ],
    ),
    ArtSkill(
      nome: 'Raggio Segugio',
      livello: 1,
      evo1:
          'I — Tre raggi d’acqua infliggono metà dei tuoi danni; un tiro con +3 VC (2 Oculum).',
      evo2: 'II — Il tiro riceve +6 VC (3 Oculum).',
      evo3: 'III — Il tiro riceve +9 VC (5 Oculum).',
      oculumMinimiPerLivello: [2, 3, 5],
      oculumMassimiPerLivello: [2, 3, 5],
      effettiPerLivello: [
        [
          for (var raggio = 0; raggio < 3; raggio++)
            OculumStructuredEffect(
              type: 'danno',
              valueExpression: 'danni*50%',
              elementType: 'Acqua',
              customDisplayText:
                  'Raggio ${raggio + 1}/3: metà dei danni; tiro VC +3',
            ),
        ],
        [
          for (var raggio = 0; raggio < 3; raggio++)
            OculumStructuredEffect(
              type: 'danno',
              valueExpression: 'danni*50%',
              elementType: 'Acqua',
              customDisplayText:
                  'Raggio ${raggio + 1}/3: metà dei danni; tiro VC +6',
            ),
        ],
        [
          for (var raggio = 0; raggio < 3; raggio++)
            OculumStructuredEffect(
              type: 'danno',
              valueExpression: 'danni*50%',
              elementType: 'Acqua',
              customDisplayText:
                  'Raggio ${raggio + 1}/3: metà dei danni; tiro VC +9',
            ),
        ],
      ],
    ),
    ArtSkill(
      nome: 'Bolla Magica',
      livello: 1,
      evo1:
          'I — Imprigioni una creatura: deve superare il tuo tiro Manifestazione del Potere (1 Oculum).',
      evo2:
          'II — +3 + Oculum a Manifestazione; puoi creare due bolle (2–3 Oculum).',
      evo3:
          'III — +6 + Oculum; puoi intrappolare creature Oculum (4–20 Oculum).',
      oculumMinimiPerLivello: [1, 2, 4],
      oculumMassimiPerLivello: [1, 3, 20],
      effettiPerLivello: [
        [
          OculumStructuredEffect(
            type: 'stato',
            appliedState: 'Intrappolato nella Bolla Magica',
            duration: '1',
            narrativeText:
                'La creatura deve superare la Manifestazione del Potere.',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'stato',
            appliedState: 'Intrappolato nella Bolla Magica',
            duration: '1',
            customDisplayText: 'Due bolle; Manifestazione +3 + Oculum',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'stato',
            appliedState: 'Intrappolato nella Bolla Magica Oculum',
            duration: '1',
            customDisplayText:
                'Può intrappolare creature Oculum; Manifestazione +6 + Oculum',
          ),
        ],
      ],
    ),
  ],
);

CharacterArt oculumStarterRockArt() => CharacterArt(
  nome: 'Oculum Art Rocciosa',
  tipo: 'Oculum Art',
  descrizione: 'L’Oculum condensa pietra: mura, caccia sotterranea e fratture.',
  skills: [
    ArtSkill(
      nome: 'Muro Roccioso',
      livello: 1,
      evo1: 'I — Crei un muro che resiste a 10 danni (1 Oculum).',
      evo2: 'II — Muro da 35 + Oculum×2 danni (2–5 Oculum).',
      evo3: 'III — Muro da 100 + Oculum×2,5 danni (6–30 Oculum).',
      oculumMinimiPerLivello: [1, 2, 6],
      oculumMassimiPerLivello: [1, 5, 30],
      effettiPerLivello: [
        [
          OculumStructuredEffect(
            type: 'scudo',
            valueExpression: '10',
            customDisplayText: 'Muro roccioso: assorbe 10 danni',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'scudo',
            valueExpression: '35+oculum*2',
            customDisplayText: 'Muro roccioso: assorbe 35 + Oculum×2 danni',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'scudo',
            valueExpression: '100+oculum*2.5',
            customDisplayText: 'Muro roccioso: assorbe 100 + Oculum×2,5 danni',
          ),
        ],
      ],
    ),
    ArtSkill(
      nome: 'Spuntoni Rocciosi',
      livello: 1,
      evo1:
          'I — Spuntoni seguono il nemico per 10 metri e ti danno vantaggio (1 Oculum).',
      evo2: 'II — +20 danni e il bersaglio resta ostacolato (4–6 Oculum).',
      evo3:
          'III — +50 danni, due bersagli e terreno spezzato per 2 turni (7–9 Oculum).',
      oculumMinimiPerLivello: [1, 4, 7],
      oculumMassimiPerLivello: [1, 6, 9],
      effettiPerLivello: [
        [
          OculumStructuredEffect(
            type: 'stato',
            appliedState: 'Spuntoni Rocciosi: vantaggio',
            duration: '1',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'danno',
            valueExpression: '20',
            elementType: 'Roccia',
            customDisplayText: '+20 danni; bersaglio ostacolato',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'danno',
            valueExpression: '50',
            elementType: 'Roccia',
            customDisplayText: '+50 danni; due bersagli e terreno spezzato',
          ),
        ],
      ],
    ),
    ArtSkill(
      nome: 'Frana del Bastione',
      livello: 1,
      evo1: 'I — Sollevi detriti: +10 danni e copertura leggera (1–3 Oculum).',
      evo2: 'II — +20 danni e il bersaglio perde Velo (4–6 Oculum).',
      evo3:
          'III — Crollo da +50 danni ad area breve; chi fallisce resta bloccato per un turno (7–9 Oculum).',
      oculumMinimiPerLivello: [1, 4, 7],
      oculumMassimiPerLivello: [3, 6, 9],
      effettiPerLivello: [
        [
          OculumStructuredEffect(
            type: 'danno',
            valueExpression: '10',
            elementType: 'Roccia',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'danno',
            valueExpression: '20',
            elementType: 'Roccia',
          ),
        ],
        [
          OculumStructuredEffect(
            type: 'danno',
            valueExpression: '50',
            elementType: 'Roccia',
          ),
        ],
      ],
    ),
  ],
);

CharacterArt oculumStarterElementArt(String element) {
  final names = const {
    'fuoco': 'Focolare Vermiglio',
    'terra': 'Radici del Suolo',
    'vento': 'Respiro delle Correnti',
    'ghiaccio': 'Cuore di Brina',
    'fulmine': 'Circuito della Tempesta',
    'luce': 'Lanterna Interiore',
    'buio': 'Velo del Crepuscolo',
    'natura': 'Linfa Risvegliata',
    'luna': 'Custodia della Luna',
    'spirituale': 'Risonanza dell’Anima',
  };
  return CharacterArt(
    nome: names[element] ?? element,
    tipo: 'Oculum Art',
    descrizione:
        'Art iniziale di $element. Tre tecniche: colpo, protezione e movimento. Costi, effetti e cooldown modificabili.',
    skills: [
      for (var slot = 0; slot < 3; slot++)
        ArtSkill(
          nome: '${['Impulso', 'Custodia', 'Passo'][slot]} di $element',
          livello: 0,
          evo1: 'I/ Richiede livello 0. (1/4 Oculum).',
          evo2: 'II/ Richiede livello 3. (5/10 Oculum).',
          evo3: 'III/ Richiede livello 6. (11/20 Oculum).',
          cooldownPerLivello: [
            for (var form = 0; form < 3; form++)
              OculumAbilityCooldown(amount: slot == 0 ? 2 + form : 3 + form),
          ],
          effettiPerLivello: [
            for (var form = 0; form < 3; form++)
              [
                OculumStructuredEffect(
                  id: 'starter:$element:$slot:$form',
                  type: slot == 0
                      ? 'danno'
                      : slot == 1
                      ? 'scudo'
                      : 'modifica_sottotratto',
                  target: slot == 2 ? 'movimento' : '',
                  valueExpression: slot == 0
                      ? '${3 + form * 5}+oculum_spent'
                      : slot == 1
                      ? '${5 + form * 5}+oculum_spent'
                      : '${2 + form}',
                  mode: slot == 0
                      ? 'prossima_azione'
                      : slot == 1
                      ? 'immediato'
                      : 'finche_attivo',
                  duration: slot == 2 ? '2' : '',
                  elementType: element,
                ),
              ],
          ],
        ),
    ],
  );
}
