part of 'monster_book.dart';

/// The Book owns the techniques. A saved sheet remains an independent copy.
/// IDs are stable even if a translated title or a local name changes.
String? oculumBanditArtName(MonsterBookEntry monster) =>
    _banditById[monster.id]?.art;

bool oculumIsBanditLookout(String id) =>
    _banditById.containsKey(id) && id != 'granscostumato_elite';

bool oculumBanditOpen(String id) => _banditOpenById.containsKey(id);

final _banditById = {for (final p in _banditScouts) p.id: p};

final _banditOpenById = <String, MonsterConcreteTechnique>{
  for (final entry in _originalBanditOpens.entries)
    '${entry.key}_open': entry.value,
  for (final p in _banditScouts) '${p.id}_open': p.open,
};

final _banditTechniques = <String, MonsterConcreteTechnique>{
  ..._banditOpenById,
  for (final p in _banditScouts) ...p.skills,
};

/// Only called on bundled entries. The old six keep their natural techniques,
/// passive skills, random selection and reward tables.
MonsterBookEntry _withBanditOpen(MonsterBookEntry monster) {
  final id = '${monster.id}_open';
  if (!oculumBanditOpen(id)) return monster;
  return monster.copyWith(
    encounterRules: {
      ...monster.encounterRules,
      'authoredUltimateIds': [id],
    },
  );
}

Iterable<String> _banditSearchAliases(MonsterBookEntry entry) {
  final p = _banditById[entry.id];
  if (p == null) return const [];
  final suffix = p.name.replaceFirst(RegExp(r'^Vedetta\s*'), '');
  return [
    'Scostubanditi',
    'Scostubandito',
    if (!p.elite) 'Scostubandito $suffix',
    if (!p.elite) 'Vedetta ${oculumMonsterHabitats[p.plane]}',
    if (p.elite) 'GranScostumato Élite',
    p.site,
    p.art,
    ...p.aliases,
  ];
}

final _banditScoutEntries = [for (final p in _banditScouts) p.entry()];

class _BanditScout {
  _BanditScout({
    required this.id,
    required this.name,
    required this.english,
    required this.plane,
    required this.site,
    required this.art,
    required this.element,
    required this.level,
    required this.stats,
    required this.look,
    required this.role,
    required this.weak,
    required this.weapon,
    required this.material,
    required this.base,
    required this.special,
    required this.tactic,
    required this.open,
    this.aliases = const [],
    this.resistances = const {},
  });

  final String id,
      name,
      english,
      plane,
      site,
      art,
      element,
      look,
      role,
      material;
  final int level;
  // Unscaled Resilienza, Volontà, Materia, Oculum. The normal creation
  // pipeline applies points per level and grade once, including planar minima.
  final (int, int, int, int) stats;
  final ({String part, String it, String en}) weak;
  final List<String> weapon, aliases;
  final Map<String, String> resistances;
  final MonsterConcreteTechnique base, special, tactic, open;
  bool get elite => id == 'granscostumato_elite';

  Map<String, MonsterConcreteTechnique> get skills => {
    '${id}_base': base,
    if (id == 'scostubandito_postea')
      'scostubandito_postea_caccia_di_coppia': special
    else
      '${id}_speciale': special,
    '${id}_tattica': tactic,
  };

  MonsterBookEntry entry() {
    final grade = _planarMinimumGrade[plane] ?? 0;
    final skillIds = skills.keys.toList(growable: false);
    final intention = elite
        ? _granAccidentIt
        : 'I suoi colpi sono non letali. Lascia la vittima KO con 1 Vita e si prende il 75% degli Obser personali. Oggetti e cassa comune restano intatti.';
    final intentionEn = elite
        ? _granAccidentEn
        : 'Its attacks are nonlethal. It leaves victims unconscious at 1 HP and takes 75% of their personal Obser. Items and party funds are safe.';
    return MonsterBookEntry(
      id: id,
      nameIt: name,
      nameEn: english,
      descIt: '$look Padroneggia l’$art. $intention Ruolo in scena: $role',
      descEn: '$english. $intentionEn',
      elementId: element,
      planeIds: [plane],
      spriteAssetPath: '',
      isMiniBoss: false,
      isBoss: elite,
      isNullFateless: false,
      canWieldWeapons: true,
      weaponTags: weapon,
      weakPointIt: weak.it,
      weakPointEn: weak.en,
      classificationTags: [
        'Scostubandito',
        if (elite) 'Élite' else 'Vedetta',
        'Umanoide',
      ],
      damageResistancePresets: resistances,
      stats: {
        'level': level,
        'grade': grade,
        'resilienza': stats.$1,
        'volonta': stats.$2,
        'materia': stats.$3,
        'oculum': stats.$4,
        'oculumArt': 1,
      },
      encounterRules: {
        'authoredCanonical': true,
        'canonicalVariantOf': elite ? 'granscostumato' : 'scostubanditi',
        'authoredSkillPool': true,
        'fixedInkLoadout': true,
        'recommendedLevel': level,
        'minimumGrade': grade,
        'site': site,
        'naturalAttitude': elite
            ? '$role Mira al KO ma può uccidere per errore un avversario. Alleati e allenamento sono al sicuro.'
            : '$role Lascia in vita gli sconfitti.',
        'precisionBodyParts': _banditAnatomy(weak.part),
        'nonLethal': true,
        'killsDefeatedAtFightEnd': false,
        if (!elite) 'robberyPercent': 75,
        if (elite) ...{
          'accidentalKillChancePercent': _granAccidentPercent,
          'accidentalKillReductionPerLevel': _granAccidentReduction,
          'firearmWeaknessPercent': 50,
          'difficulty': 'difficile',
        },
      },
      skillIds: skillIds,
      dropIds: [material],
      dropChances: {material: elite ? 65 : 35},
    );
  }
}

// A mask, mantle, riding beast or pair of mechanical wolves must not add
// animal limbs to a rodent's precision targets. Custom Master anatomy wins.
List<Map<String, dynamic>> _banditAnatomy(String weak) => [
  for (final (group, label) in const [
    ('body', 'Corpo'),
    ('head', 'Testa'),
    ('tail', 'Coda'),
  ])
    {
      'id': group,
      'label': label,
      'group': group,
      'weak': weak == group,
      'penalty': 0,
    },
  for (final (group, first, second) in const [
    ('eyes', 'Occhio destro', 'Occhio sinistro'),
    ('ears', 'Orecchio destro', 'Orecchio sinistro'),
    ('arms', 'Braccio destro', 'Braccio sinistro'),
    ('legs', 'Gamba destra', 'Gamba sinistra'),
  ])
    for (final i in [1, 2])
      {
        'id': '${group}_$i',
        'label': i == 1 ? first : second,
        'group': group,
        'weak': weak == '${group}_$i',
        'penalty': 0,
        'side': i == 1 ? 'right' : 'left',
        'sideIndex': 1,
      },
];

typedef _BanditEffects = List<MonsterTechniqueEffect>;

/// All three forms pay the displayed amount once, even on a fan of shots.
/// Costs, cooldowns and aim are imported through the usual Book pathway.
MonsterConcreteTechnique _banditMove(
  String name,
  String story,
  String element,
  String kind,
  _BanditEffects Function(int i) effects, {
  String resource = 'oculum',
  List<int> cost = const [2, 3, 4],
  List<int> cd = const [3, 3, 4],
  int level = 0,
}) => _BanditTechnique(
  name: name,
  action: story,
  element: element,
  kind: kind,
  forms: List.generate(3, effects),
  requiredLevel: level,
  costResource: resource,
  minimums: cost,
  maximums: cost,
  cooldownValues: cd,
);

// Keep the Book and the importer's per-form text in sync with targeting,
// thresholds and real effects. Summon targets are internal identifiers.
class _BanditTechnique extends MonsterConcreteTechnique {
  const _BanditTechnique({
    required super.name,
    required super.action,
    required super.element,
    required super.kind,
    required super.forms,
    required super.requiredLevel,
    required super.costResource,
    required super.minimums,
    required super.maximums,
    required super.cooldownValues,
  });

  @override
  String text() {
    final resource = switch (costResource) {
      'materia' => 'Materia',
      'volonta' => 'Volontà',
      'resilienza' => 'Resilienza',
      _ => 'Oculum',
    };
    return '$name — ${[
      for (var i = 0; i < 3; i++) '${const ['I', 'II', 'III'][i]}/$action '
            '${_banditMechanics(forms[i])} '
            'Richiede livello ${requiredLevel + i * 3}. '
            '(${minimums[i]}/${maximums[i]} $resource, costo fisso). '
            'CD ${cooldowns[i]} ${cooldowns[i] == 1 ? 'turno personale' : 'turni personali'}.',
    ].join(' ')} I bonus della stessa tecnica non si cumulano. Difesa e Scudi restano validi.';
  }
}

String _banditMechanics(_BanditEffects effects) {
  final parts = <String>[];
  for (final effect in effects) {
    final n = effect.formula;
    final turns = effect.duration == '1'
        ? 'un turno'
        : '${effect.duration} turni';
    final state = effect.target.replaceAll('_', ' ');
    final who = effect.recipient != 'alleato'
        ? ''
        : effect.maximumTargets > 1
        ? 'Fino a ${effect.maximumTargets} alleati ricevono '
        : 'Un alleato riceve ';
    parts.add(switch (effect.type) {
      'danno' =>
        '+$n Danni al prossimo attacco${effect.maximumTargets > 1 ? ' su un massimo di ${effect.maximumTargets} nemici distinti' : ''}.',
      'stato' =>
        '${effect.requiresHpDamage ? 'Se il colpo toglie Vita' : 'Se il colpo supera la difesa'}${effect.minimumNaturalD20 > 0 ? ' con d20 naturale da ${effect.minimumNaturalD20} in su' : ''}${effect.criticalOnly ? ' e ottiene un critico positivo' : ''}, $state di grado $n per $turns.',
      'scudo' => '$who+$n Scudo fino a esaurimento.',
      'cura' => '$who+$n Vita entro il massimo.',
      'difesa' => '$who+$n Difesa per $turns.',
      'costrutto' =>
        '${effect.target} con $n Vita per $turns. Il Master ne gestisce la posizione.',
      'evocazione' =>
        'Branco di forma ${const {'1': 'I', '2': 'II', '3': 'III'}[n]}.',
      'modifica_sottotratto' || 'modifica_statistica' =>
        '$who+$n ${const {'vc': 'VC', 'cm': 'CM', 'movimento': 'Movimento', 'riflessi': 'Riflessi', 'precisione': 'Precisione'}[effect.target] ?? state} per $turns.',
      _ => throw StateError('Effetto non descritto ${effect.type}'),
    });
  }
  return parts.join(' ');
}

_BanditEffects _banditHit(
  int bonus, {
  int count = 1,
  String? condition,
  int threshold = 0,
  bool injury = true,
  bool critical = false,
}) => [
  MonsterTechniqueEffect(
    'danno',
    '$bonus',
    recipient: 'nemico',
    mode: 'prossima_azione',
    duration: '',
    maximumTargets: count,
  ),
  if (condition != null)
    MonsterTechniqueEffect(
      'stato',
      '1',
      recipient: 'nemico',
      target: condition,
      maximumTargets: count,
      requiresHpDamage: injury,
      criticalOnly: critical,
      minimumNaturalD20: threshold,
    ),
];

MonsterConcreteTechnique _banditAttack(
  String name,
  String story,
  String element,
  List<int> damage, {
  String resource = 'oculum',
  bool special = false,
  int count = 1,
  String? condition,
  int threshold = 0,
  bool injury = true,
  bool critical = false,
  List<int>? cd,
}) => _banditMove(
  name,
  story,
  element,
  'danno',
  (i) => _banditHit(
    damage[i],
    count: count,
    condition: condition,
    threshold: threshold,
    injury: injury,
    critical: critical,
  ),
  resource: resource,
  cost: special ? const [2, 3, 4] : const [1, 2, 3],
  cd: cd ?? (special ? const [3, 3, 4] : const [1, 1, 2]),
);

MonsterTechniqueEffect _banditBoon(
  String type,
  int amount, {
  String target = '',
  int turns = 1,
  int allies = 0,
}) {
  final instant = type == 'cura' || type == 'scudo';
  return MonsterTechniqueEffect(
    type,
    '$amount',
    target: target,
    mode: instant ? 'immediato' : 'temporaneo',
    duration: instant ? '' : '$turns',
    recipient: allies > 0 ? 'alleato' : 'se_stesso',
    maximumTargets: allies,
  );
}

MonsterConcreteTechnique _banditTactic(
  String name,
  String story,
  String element,
  String kind,
  List<int> values, {
  String target = '',
  int turns = 1,
  int allies = 0,
  String resource = 'volonta',
  _BanditEffects extra = const [],
}) => _banditMove(
  name,
  story,
  element,
  kind,
  (i) => [
    _banditBoon(kind, values[i], target: target, turns: turns, allies: allies),
    ...extra,
  ],
  resource: resource,
  cost: const [1, 2, 3],
);

// A Skill Open is a single move, not a fourth evolvable slot. The sheet
// imports form I. The remaining forms stay identical for catalogue tools.
MonsterConcreteTechnique _banditFinish(
  String name,
  String story,
  String element,
  _BanditEffects effects, {
  int cost = 3,
  int cd = 5,
}) => _banditMove(
  name,
  '$story ${_banditMechanics(effects)}',
  element,
  effects.first.type,
  (_) => effects,
  cost: List.filled(3, cost),
  cd: List.filled(3, cd),
);

// The six familiar profiles keep every existing skill ID. The two hidden
// dispositions do not advertise their identity in initiative or in Open names.
final _originalBanditOpens = <String, MonsterConcreteTechnique>{
  'scostubanditi': _banditFinish(
    'Un fischio per il Gran',
    'Fischia fra le dita. La cannonata di copertura del Gran batte la strada davanti alla banda e copre la ritirata. Un solo attacco, senza aggiungere una pedina.',
    'contundente',
    _banditHit(8, count: 2, condition: 'rallentato', threshold: 13),
  ),
  'scostubanditi_empatico': _banditFinish(
    'Rammendo d’ottone',
    'Taglia la striscia di feltro del cappuccio e la stringe sulla ferita di un compagno. Un bottone d’ottone ferma il nodo prima che il compagno si rialzi.',
    'cura',
    [_banditBoon('cura', 12, allies: 1), _banditBoon('scudo', 5, allies: 1)],
  ),
  'scostubandito_errato': _banditFinish(
    'Lama spirituale del chiavistello',
    'Punta la bacchetta fra due sbarre. Il filo della spada diventa un dardo che raggiunge il carceriere entro 9 m e gli apre la guardia.',
    'spirituale',
    _banditHit(10, condition: 'esposto', threshold: 11),
  ),
  'scostubandito_veterano_errato': _banditFinish(
    'Doppia magia spirituale',
    'La lama descrive un arco davanti al veterano. Un dardo del bastone ne prolunga la punta fino a 9 m, mentre la seconda magia tiene la guardia.',
    'spirituale',
    [..._banditHit(9, count: 2), _banditBoon('difesa', 5)],
  ),
  'granscostumato': _banditFinish(
    'Chiamata della banda',
    'Batte due volte sul cannone. Due fucili spuntano dai sacchi e incrociano i tiri sulla prima fila. La salva della banda si risolve come un solo attacco.',
    'proiettile',
    _banditHit(11, count: 3, condition: 'assordato', threshold: 14),
    cost: 4,
    cd: 6,
  ),
  'granscostumato_empatico': _banditFinish(
    'Il muro delle spalle',
    'Appoggia il cannone di traverso e fa entrare due compagni nello spazio fra la canna e il proprio petto. Li copre finché riprendono fiato.',
    'fisico',
    [
      _banditBoon('difesa', 7, allies: 2, turns: 2),
      _banditBoon('scudo', 10, allies: 2),
    ],
    cost: 4,
    cd: 6,
  ),
};

final _banditScouts = <_BanditScout>[
  _BanditScout(
    id: 'scostubandito_miniera',
    name: 'Vedetta della miniera',
    english: 'Mine Lookout',
    plane: 'sotterraneo',
    site: 'Galleria dei carrelli',
    aliases: ['Vedetta del minatore', 'Minatore'],
    art: 'Oculum Art della Vena Viva',
    element: 'roccia',
    level: 2,
    stats: (5, 3, 5, 4),
    look:
        'Nel Regno sotterraneo gli Scostubanditi mandano avanti chi sa leggere le crepe. Dal casco di questa vedetta spuntano due orecchie impolverate. La lampada gira per prima oltre la curva, il piccone resta basso dietro la corazza da miniera.',
    role:
        'Conta i passi dal rumore sulle rotaie. Chiude una galleria con lo slime e punta la luce dove aspetta il secondo intruso.',
    weak: (
      part: 'head',
      it: 'La tempia sotto la cerniera della lampada.',
      en: 'The temple under the hinge of the lamp.',
    ),
    weapon: ['piccone'],
    material: 'lente_della_lampada_di_miniera',
    base: _banditAttack(
      'Piccone da guerra',
      'Spazza il fronte in mischia con il dorso del piccone.',
      'contundente',
      [3, 6, 9],
      count: 2,
      resource: 'materia',
    ),
    special: _banditMove(
      'Richiamo dalla vena',
      'Dal minerale cola uno slime che indurisce la crosta. Scegli un tratto di terreno libero e raggiungibile entro 4,8 m, senza muri in mezzo. È un riparo senza iniziativa.',
      'slime',
      'costrutto',
      (i) => [
        MonsterTechniqueEffect(
          'costrutto',
          '${[12, 20, 30][i]}',
          target: 'Slime di vena',
          mode: 'temporaneo',
          duration: '2',
        ),
      ],
      cd: const [4, 4, 4],
    ),
    tactic: _banditAttack(
      'Lampada di taglio',
      'Ruota la lente contro chi entra nel cono di luce. La polvere di quarzo gli vela gli occhi.',
      'cristallo',
      [2, 5, 9],
      condition: 'vista_appannata',
      threshold: 12,
      injury: false,
      resource: 'volonta',
      cd: const [2, 3, 3],
    ),
    open: _banditFinish(
      'Il filone si piega',
      'Pianta il piccone fra due traversine. La vena di roccia si solleva a cerniera, chiudendo il passaggio alle gambe di chi avanza.',
      'roccia',
      _banditHit(9, count: 2, condition: 'immobilizzato', threshold: 14),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_postea',
    name: 'Vedetta di Postea',
    english: 'Postea Lookout',
    plane: 'postea',
    site: 'Fonderie e linea di montaggio',
    aliases: ['Vedetta della fonderia', 'Lupi meccanici', 'Caccia di coppia'],
    art: 'Oculum Art del Branco di Rame',
    element: 'postea',
    level: 3,
    stats: (3, 4, 6, 4),
    look:
        'Una vedetta degli Scostubanditi si apposta fra i tubi di Postea. L’ottone della carabina è nero di fuliggine. Quando sul calcio si accendono due rune a forma di zanna, alla macchina risponde il raschiare di unghie metalliche.',
    role:
        'Si avvicina alla preda da isolare prima di evocare la coppia. Segue i lupi dal riparo di una pressa e difende il corridoio alle loro spalle.',
    weak: (
      part: 'arms_1',
      it: 'Il polso destro sotto la manopola runica.',
      en: 'The right wrist below the rune dial.',
    ),
    weapon: ['carabina'],
    material: 'dente_di_rame_della_carabina',
    base: _banditAttack(
      'Carabina semiautomatica',
      'Una runa chiude il circuito della canna. Parte un impulso sottile contro una sola preda.',
      'plasma',
      [5, 9, 13],
      resource: 'materia',
    ),
    special: _banditMove(
      'Caccia di coppia',
      'Evoca due lupi meccanici aggressivi per due turni personali ciascuno. Hanno iniziativa propria e morsi non letali. Velocità e morso crescono con la forma. Non puoi rinnovare il branco attivo. I lupi si spengono se la vedetta va KO o esce dal Fight.',
      'postea',
      'evocazione',
      (i) => [
        MonsterTechniqueEffect(
          'evocazione',
          '${i + 1}',
          target: 'scostu_postea_pack',
          mode: 'immediato',
          duration: '',
        ),
      ],
      resource: 'materia',
      cd: const [4, 4, 4],
    ),
    tactic: _banditTactic(
      'Doppio fischietto',
      'Due fischi a frequenze diverse dirigono i compagni sui fianchi della preda. Puoi guidare anche la coppia meccanica.',
      'sonoro',
      'modifica_statistica',
      [2, 3, 4],
      target: 'vc',
      allies: 2,
    ),
    open: _banditFinish(
      'La fabbrica chiude i denti',
      'Le ganasce delle presse si disegnano in aria ai due lati della preda. Quando si serrano sulla sua sagoma, un impulso disturba i suoi comandi.',
      'tecnologia',
      _banditHit(13, condition: 'interferenza', threshold: 11),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_dune',
    name: 'Vedetta delle dune',
    english: 'Dune Lookout',
    plane: 'deserto_divoratore',
    site: 'Dune di vetro bagnato',
    aliases: ['Vedetta del deserto', 'Deserto di Vetro'],
    art: 'Oculum Art del Vetro Bagnato',
    element: 'taglio',
    level: 3,
    stats: (4, 4, 4, 4),
    look:
        'Nel Deserto Divoratore la vedetta degli Scostubanditi avvolge il muso in veli dello stesso azzurro della sabbia umida. La lama curva riflette il vetro delle dune. Cammina con passo leggero e tiene entrambe le mani lontane dal terreno.',
    role:
        'Sceglie prima la via di ritorno. Fa sbilanciare l’inseguitore senza rischiare di cadere sul vetro a sua volta.',
    weak: (
      part: 'legs_2',
      it: 'Il ginocchio sinistro in torsione prima del ritorno.',
      en: 'The twisting left knee before the return dash.',
    ),
    weapon: ['sciabola'],
    material: 'velo_di_vetro_azzurro',
    base: _banditAttack(
      'Sciabola delle dune',
      'Segui il fianco di un avversario in mischia e chiudi il taglio sotto la sua arma.',
      'taglio',
      [4, 8, 13],
      resource: 'materia',
    ),
    special: _banditAttack(
      'Passo di ritorno',
      'Scatta di 3,6 m al massimo, taglia e torna sui tuoi passi. Il Master verifica andata e ritorno, un muro arresta la corsa.',
      'taglio',
      [8, 13, 19],
      special: true,
    ),
    tactic: _banditTactic(
      'Il velo fa un passo in più',
      'Sfila il lembo dal polso. Il tessuto prosegue oltre il punto in cui ti fermi e nasconde lo scarto.',
      'vento',
      'modifica_sottotratto',
      [3, 5, 7],
      target: 'riflessi',
    ),
    open: _banditFinish(
      'Miraggio a filo d’acqua',
      'Due immagini si incrociano sulla sabbia lucida. Una trattiene la guardia in alto, l’altra passa rasoterra e falcia le gambe.',
      'taglio',
      _banditHit(12, condition: 'atterrato', threshold: 13),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_azzurro',
    name: 'Vedetta azzurra',
    english: 'Azure Lookout',
    plane: 'orea_zalira',
    site: 'Piane dei due soli',
    aliases: ['Vedetta azzurra di Orea', 'Scostubandito azzurro'],
    art: 'Oculum Art del Polline Gemello',
    element: 'veleno',
    level: 3,
    stats: (3, 5, 3, 5),
    look:
        'Sotto i due soli senza occhi di Orea Zalira, la polvere azzurra filtra dalle cuciture del mantello. Questa vedetta degli Scostubanditi custodisce in tasca una sfera rosa. Quando cade una compagna rosa o un animale a cui badava, stringe la sacca fino a farne uscire un filo di luce.',
    role:
        'Sbarra la vista con una nube rosa e concentra il tiro su chi ha ferito il branco. Preferisce restare a distanza.',
    weak: (
      part: 'eyes_2',
      it: 'L’occhio sinistro scoperto quando scuote la sacca.',
      en: 'The left eye uncovered when the pouch is shaken.',
    ),
    weapon: ['sacca di polline'],
    material: 'polline_azzurro_di_orea',
    base: _banditAttack(
      'Polvere azzurra',
      'Tre getti di veleno azzurro convergono su una preda in un unico tiro.',
      'veleno',
      [4, 8, 12],
      condition: 'indebolito',
      threshold: 16,
    ),
    special: _banditAttack(
      'Sfera rosa',
      'La sfera si rompe al contatto. La foschia rosa irrita gli occhi anche quando uno Scudo assorbe tutto il colpo.',
      'veleno',
      [4, 7, 10],
      special: true,
      count: 2,
      condition: 'vista_appannata',
      threshold: 11,
      injury: false,
    ),
    tactic: _banditTactic(
      'Il nome nel palmo',
      'Stringe nel pugno il segno lasciato da un compagno. Il ricordo le ferma la mano sulla preda scelta.',
      'psichico',
      'modifica_statistica',
      [2, 4, 6],
      target: 'vc',
      turns: 2,
    ),
    open: _banditFinish(
      'Il sole che manca',
      'Disegna con la polvere il contorno di un compagno perduto. Quando lo attraversa, tutta la luce si concentra in un solo seme che si apre sulla preda.',
      'veleno',
      _banditHit(14, condition: 'marchiato', threshold: 10),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_rosa',
    name: 'Vedetta rosa',
    english: 'Rose Lookout',
    plane: 'orea_zalira',
    site: 'Giardini di Orea Zalira',
    aliases: ['Vedetta rosa di Orea', 'Rosa pastello'],
    art: 'Oculum Art della Terza Corolla',
    element: 'veleno',
    level: 3,
    stats: (3, 4, 4, 5),
    look:
        'La vedetta rosa degli Scostubanditi porta piume color pastello fra le orecchie dello stesso rosa. Sotto i due soli di Orea Zalira le ombre dei petali si incrociano sul sentiero. Dal fondo della sacca tintinnano soltanto sfere azzurre.',
    role:
        'Finge un’uscita, ne prova un’altra e prende la terza. Lascia una nuvola azzurra nel varco e apre il roseto quando arrivano i rinforzi.',
    weak: (
      part: 'legs_1',
      it: 'La caviglia destra quando cambia direzione.',
      en: 'The right ankle while changing direction.',
    ),
    weapon: ['sfere di polline'],
    material: 'petalo_rosa_di_orea',
    base: _banditAttack(
      'Polvere rosa',
      'Tre soffi di polvere rosa investono lo stesso avversario e gli tolgono l’equilibrio.',
      'veleno',
      [3, 7, 11],
      condition: 'rallentato',
      threshold: 15,
    ),
    special: _banditAttack(
      'Corolla azzurra',
      'Una sola sfera scoppia ai piedi dell’inseguitore. Il polline azzurro indebolisce la sua presa.',
      'veleno',
      [6, 10, 14],
      special: true,
      condition: 'indebolito',
      threshold: 11,
    ),
    tactic: _banditTactic(
      'Tre uscite',
      'Tre scarti di seguito rendono imprevedibile il passo. Il bonus vale sui tiri di Riflessi e non concede Reazioni aggiuntive.',
      'vento',
      'modifica_sottotratto',
      [2, 3, 4],
      target: 'riflessi',
      turns: 3,
    ),
    open: _banditFinish(
      'Roseto di Orea',
      'Fa sbocciare tre nubi velenose azzurre a ventaglio. Ognuna investe un avversario diverso e la corolla centrale si apre una sola volta.',
      'veleno',
      _banditHit(7, count: 3, condition: 'confusione', threshold: 15),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_infernale',
    name: 'Vedetta infernale',
    english: 'Infernal Lookout',
    plane: 'demoniaco',
    site: 'Inferno, strettoia dei carbonai',
    aliases: ['Inferno', 'Vedetta dell’Inferno'],
    art: 'Oculum Art della Brace in Pugno',
    element: 'fuoco',
    level: 4,
    stats: (4, 4, 4, 5),
    look:
        'Nelle strettoie del Regno demoniaco questa vedetta degli Scostubanditi nasconde una brace nel pugno. Due piccole corna di carbone affiorano sul casco. Gli occhi chiari restano visibili quando chiude le dita e il cunicolo si fa buio.',
    role:
        'Accende il passaggio più stretto e apre le dita a ventaglio solo quando il gruppo si divide.',
    weak: (
      part: 'arms_2',
      it: 'Il gomito sinistro scoperto mentre apre il pugno.',
      en: 'The exposed left elbow when the fist opens.',
    ),
    weapon: ['guanto da carbonaio'],
    material: 'carbone_del_guanto_infernale',
    base: _banditAttack(
      'Sfera di fuoco',
      'Rinchiude il fiato nella brace e lo spara in linea retta.',
      'fuoco',
      [5, 9, 13],
    ),
    special: _banditAttack(
      'Tre braci',
      'Allarga tre dita. I tizzoni si aprono sul passaggio e il calore costringe chi viene ferito a scoprire la guardia.',
      'fuoco',
      [4, 7, 11],
      special: true,
      count: 3,
      condition: 'esposto',
      threshold: 15,
    ),
    tactic: _banditTactic(
      'Pugno di cenere',
      'Stringi la fuliggine fra le nocche finché diventa una seconda pelle sopra il guanto.',
      'cenere',
      'scudo',
      [7, 12, 18],
      resource: 'materia',
    ),
    open: _banditFinish(
      'La fornace respira',
      'Toglie il tappo di argilla al cunicolo. Una lingua di fiamma si allunga sul selciato, poi torna indietro portandosi via il fiato di chi è davanti.',
      'fuoco',
      _banditHit(10, count: 2, condition: 'indebolito', threshold: 12),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_caramella',
    name: 'Vedetta Caramella',
    english: 'Candy Lookout',
    plane: 'caramella',
    site: 'Lastre di zucchero del Regno Caramella',
    aliases: ['Scostubandito dolcioso', 'Vedetta dei dolci', 'Divoramitù'],
    art: 'Oculum Art dei Dolci',
    element: 'fisico',
    level: 3,
    stats: (4, 4, 4, 5),
    look:
        'Nel Regno Caramella la vedetta degli Scostubanditi assaggia il pavimento di zucchero a quattro zampe, ma solo quando tutto tace. Una ciliegia chiude il manico di liquirizia della sciabola di panna a righe. Alla cintura ha un cartoccio di cialde intatte.',
    role:
        'Aspetta che un piede rimanga nella glassa, poi apre la panna a ventaglio. Spezza l’ultima cialda per chiamare Divoramitù.',
    weak: (
      part: 'arms_1',
      it: 'Il polso destro fra l’impugnatura di liquirizia e il guanto.',
      en: 'The right wrist between the liquorice grip and glove.',
    ),
    weapon: ['fucile', 'sciabola'],
    material: 'cialda_di_zucchero_filato',
    base: _banditAttack(
      'Fucile di zucchero',
      'La carica di zucchero si scioglie sugli stivali. Su un critico positivo il caramello indurisce e li incolla al suolo.',
      'perforante',
      [4, 8, 12],
      condition: 'immobilizzato',
      critical: true,
      resource: 'materia',
    ),
    special: _banditAttack(
      'Sciabola di panna',
      'Traccia con la sciabola a righe un arco entro 4,8 m. Tre fiocchi di crema schizzano su altrettanti avversari.',
      'fisico',
      [4, 8, 11],
      special: true,
      count: 3,
      condition: 'confusione',
    ),
    tactic: _banditTactic(
      'Millefoglie di guardia',
      'Spezza il cartoccio sopra un compagno. Le cialde gli si chiudono intorno a strati e si sbriciolano al posto suo.',
      'fisico',
      'scudo',
      [9, 15, 21],
      allies: 1,
    ),
    open: _banditFinish(
      'In sella a Divoramitù',
      'Il serpente di tiramisù affiora dalle lastre. La vedetta si aggrappa ai savoiardi, guida una carica serpeggiante e spara dalla sella. La cavalcata si risolve nel turno della vedetta.',
      'contundente',
      [
        ..._banditHit(12),
        _banditBoon('modifica_statistica', 4, target: 'movimento', turns: 2),
      ],
      cost: 4,
    ),
  ),
  _BanditScout(
    id: 'scostubandito_pirata',
    name: 'Vedetta pirata',
    english: 'Pirate Lookout',
    plane: 'affogato',
    site: 'Regno Sommerso, relitti del porto',
    aliases: ['Regno Sommerso', 'Vedetta del Regno Sommerso', 'Pirati di Eiva'],
    art: 'Oculum Art dell’Abbordaggio',
    element: 'proiettile',
    level: 4,
    stats: (4, 4, 5, 4),
    look:
        'Tra i relitti del Regno Sommerso, nelle acque di Eiva, il tricorno della vedetta degli Scostubanditi rimane asciutto. La tesa mostra due tacche, una per la pistola e una per il punto in cui conviene sguainare la sciabola.',
    role:
        'Protegge il ponte del relitto, sfida a duello chi gli sale a bordo e riserva la scorta per quando gli resta metà Vita.',
    weak: (
      part: 'body',
      it: 'Il fianco esposto quando incrocia le armi.',
      en: 'The flank exposed as the weapons cross.',
    ),
    weapon: ['pistola', 'sciabola'],
    material: 'fibbia_di_ottone_del_tricorno',
    base: _banditAttack(
      'Pistola e sciabola',
      'Un solo colpo. Spara contro un nemico lontano oppure usa il piatto della sciabola se è già in mischia.',
      'fisico',
      [5, 9, 13],
      resource: 'materia',
    ),
    special: _banditAttack(
      'Colpo di marea',
      'Carica una sfera di piombo pesante. Il proiettile comprime l’acqua davanti a sé e raggiunge un bersaglio entro 13 m.',
      'proiettile',
      [10, 15, 21],
      special: true,
      cd: const [3, 4, 5],
    ),
    tactic: _banditAttack(
      'Uncino alla cintura',
      'Un gancio di bordo aggancia l’arma del duellante. Uno strappo della cima tenta di togliergliela di mano.',
      'metallo',
      [2, 5, 8],
      condition: 'disarmato',
      threshold: 15,
      resource: 'volonta',
      cd: const [3, 3, 4],
    ),
    open: _banditFinish(
      'Guardia della marea',
      'Dal fasciame emergono due sagome di pirati. Incrociano le sciabole davanti alla vedetta e spariscono nel legno. La scorta protegge il capitano senza agire da sola.',
      'acqua',
      [_banditBoon('difesa', 6, turns: 2), _banditBoon('scudo', 15)],
      cost: 4,
    ),
  ),
  _BanditScout(
    id: 'scostubandito_nuvole',
    name: 'Vedetta delle nuvole',
    english: 'Cloud Lookout',
    plane: 'nuvole_rocciose',
    site: 'Archi delle Nuvole rocciose',
    art: 'Oculum Art del Tuono in Vetro',
    element: 'fulmine',
    level: 4,
    stats: (3, 4, 4, 6),
    look:
        'Sul margine di una nuvola rocciosa, questa vedetta degli Scostubanditi tiene il mantello chiuso con due ganci di vetro. Fra le pieghe una saetta picchietta contro il tappo di una bottiglia. Prima della doppia scarica si vede la luce passare da un gancio all’altro.',
    role:
        'Aspetta che due sagome si allineino sul ponte. Si sposta di riparo in riparo mentre l’eco del tuono copre i passi.',
    weak: (
      part: 'arms_2',
      it: 'L’avambraccio sinistro che sostiene la bottiglia.',
      en: 'The left forearm holding the bottle.',
    ),
    weapon: ['bottiglia di fulmini'],
    material: 'vetro_folgorato_delle_nuvole',
    base: _banditAttack(
      'Fulmine in bottiglia',
      'Socchiude il tappo per far uscire una saetta sottile lungo la linea di mira.',
      'fulmine',
      [5, 9, 14],
    ),
    special: _banditAttack(
      'Tuono biforcuto',
      'Spalanca il mantello. Due saette colpiscono da lati opposti del ponte e intorpidiscono le gambe.',
      'fulmine',
      [6, 10, 14],
      special: true,
      count: 2,
      condition: 'rallentato',
      threshold: 11,
    ),
    tactic: _banditTactic(
      'A cavallo del tuono',
      'Sfila la bottiglia dalla cintura. Il contraccolpo della pressione ti spinge al prossimo riparo.',
      'nuvola',
      'modifica_statistica',
      [3, 5, 7],
      target: 'movimento',
      turns: 2,
    ),
    open: _banditFinish(
      'Il cielo sotto i piedi',
      'Capovolge la bottiglia sul bordo del ponte. Il lampo sale da sotto la roccia e il rombo esplode all’altezza delle orecchie.',
      'sonoro',
      _banditHit(9, count: 3, condition: 'assordato', threshold: 12),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_oblio',
    name: 'Vedetta dell’Oblio',
    english: 'Oblivion Lookout',
    plane: 'oblio',
    site: 'Cripta della Campana Cieca',
    aliases: ['Campana Cieca'],
    art: 'Oculum Art della Goccia Sospesa',
    element: 'vuoto',
    level: 5,
    stats: (3, 6, 3, 6),
    look:
        'Nella cripta della Campana Cieca la vedetta degli Scostubanditi abbassa le spalle e tiene il muso rivolto alla volta. Nel buio dell’Oblio si distinguono due occhi bianchi, il cerchio della bocca e una goccia che non cade mai.',
    role:
        'Conta le voci dal riverbero e sceglie quella che dà ordini. La lascia arrivare al centro della cripta prima di aprire la bocca.',
    weak: (
      part: 'head',
      it: 'La gola tesa sotto il muso sollevato.',
      en: 'The stretched throat below the upturned muzzle.',
    ),
    weapon: ['gocce d’eco'],
    material: 'goccia_bianca_della_cripta',
    base: _banditAttack(
      'Gocce d’eco',
      'Sputa una goccia bianca lungo lo sguardo contro un avversario entro 10 m.',
      'vuoto',
      [4, 9, 14],
    ),
    special: _banditAttack(
      'Grido senza voce',
      'La bocca si apre verso un avversario davanti alla vedetta. Il grido si sente solo dentro la ferita.',
      'psichico',
      [7, 11, 16],
      special: true,
      condition: 'confusione',
    ),
    tactic: _banditTactic(
      'Un secondo battito',
      'Segue la cadenza dei passi dal pavimento della cripta e anticipa di un battito il gesto della parata.',
      'sonoro',
      'modifica_statistica',
      [3, 5, 7],
      target: 'cm',
    ),
    open: _banditFinish(
      'Il rintocco sottratto',
      'La goccia cade verso l’alto e urta la campana. L’ultima parola dell’avversario si ripete nella cripta e copre la successiva.',
      'vuoto',
      _banditHit(12, condition: 'silenziato', threshold: 14),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_ferro_lunare',
    name: 'Vedetta del ferro lunare',
    english: 'Moon Iron Lookout',
    plane: 'sotterraneo_maggiore',
    site: 'Vene del Sotterraneo maggiore',
    aliases: ['Ferro lunare'],
    art: 'Oculum Art della Faglia Bianca',
    element: 'lunare',
    level: 10,
    stats: (5, 4, 6, 5),
    look:
        'La vedetta degli Scostubanditi del Sotterraneo maggiore passa di traverso nelle gallerie. Un cristallo lunare le cresce sul dorso come una seconda corazza. Il ferro lascia sul margine di ogni scheggia una linea scura, sottile quanto un pelo.',
    role:
        'Si volta per assorbire i colpi sulle placche e stacca due schegge quando sente uscire più passi dalla stessa galleria.',
    weak: (
      part: 'body',
      it: 'La pelle fra l’ultima placca e il fianco.',
      en: 'The skin between the lowest plate and the flank.',
    ),
    weapon: ['schegge lunari'],
    material: 'lamella_di_ferro_lunare',
    resistances: {'taglio': 'resistenza'},
    base: _banditAttack(
      'Scheggia di luna',
      'Lancia in linea retta un frammento di ferro lunare grande quanto il pugno.',
      'lunare',
      [6, 10, 15],
      resource: 'materia',
    ),
    special: _banditAttack(
      'Faglia gemella',
      'Separa il cristallo lungo la vena scura e proietta le due metà verso due avversari vicini.',
      'cristallo',
      [7, 12, 17],
      special: true,
      count: 2,
    ),
    tactic: _banditTactic(
      'Corazza di ricrescita',
      'Gira il dorso e fa scorrere ferro liquido nelle fessure dei cristalli.',
      'metallo',
      'difesa',
      [4, 7, 10],
      turns: 2,
      resource: 'materia',
    ),
    open: _banditFinish(
      'Eclissi di miniera',
      'I cristalli del dorso ruotano fino a oscurare la fonte di luce. Il disco metallico che ne risulta cade di taglio sulla preda.',
      'lunare',
      _banditHit(17, condition: 'vista_appannata', threshold: 11),
      cost: 4,
    ),
  ),
  _BanditScout(
    id: 'scostubandito_cisterne',
    name: 'Vedetta delle cisterne',
    english: 'Cistern Lookout',
    plane: 'affogato',
    site: 'Regno Affogato, cisterne di Eiva',
    aliases: ['Cisterne di Eiva', 'Vedetta del Regno Affogato'],
    art: 'Oculum Art delle Chiuse',
    element: 'acqua',
    level: 4,
    stats: (4, 4, 4, 5),
    look:
        'Nelle cisterne di Eiva la vedetta degli Scostubanditi trattiene il fiato dietro un oblò di rame per ascoltare la pressione nei tubi. L’acqua del Regno Affogato è respirabile. Le perle galleggiano attorno al guanto, ma la bolla maggiore scende come acqua appena tolta dal ghiaccio.',
    role:
        'Sorveglia le saracinesche e decide quale tubo aprire guardando le bollicine. Prima rallenta la preda, poi la chiude fra due correnti.',
    weak: (
      part: 'head',
      it: 'La guarnizione morbida sotto il bordo dell’oblò.',
      en: 'The soft seal beneath the rim of the porthole.',
    ),
    weapon: ['guanto a pressione'],
    material: 'guarnizione_di_rame_delle_cisterne',
    base: _banditAttack(
      'Perla d’acqua',
      'Stacca dal guanto una perla d’acqua compressa e la scaglia in linea retta.',
      'acqua',
      [4, 8, 13],
    ),
    special: _banditAttack(
      'Risacca fredda',
      'Una bolla gelida avvolge le gambe della preda e le frena il passo.',
      'gelo',
      [6, 11, 16],
      special: true,
      condition: 'rallentato',
      threshold: 10,
    ),
    tactic: _banditTactic(
      'Valvola di sfogo',
      'Apre un soffietto del guanto. L’anello di bolle scarica parte della pressione che investe un compagno.',
      'acqua',
      'difesa',
      [4, 6, 9],
      turns: 2,
      allies: 1,
      resource: 'materia',
    ),
    open: _banditFinish(
      'Due chiuse, una sola goccia',
      'Chiude due saracinesche insieme. Le correnti opposte comprimono una sola bolla attorno al bersaglio, tenendolo sospeso a mezz’acqua.',
      'acqua',
      _banditHit(12, condition: 'immobilizzato', threshold: 12),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_isole',
    name: 'Vedetta delle isole',
    english: 'Flying Isles Lookout',
    plane: 'isole',
    site: 'Passerelle delle Isole volanti',
    art: 'Oculum Art della Rosa dei Venti',
    element: 'vento',
    level: 4,
    stats: (3, 4, 5, 5),
    look:
        'Sulle Isole volanti una vedetta degli Scostubanditi saggia il vento con la punta delle orecchie. Il ventaglio di piume arancio e turchese si piega dalla parte opposta alla corrente. Al manico è legato un nodo per ogni passerella del suo giro.',
    role:
        'Sfila una piuma per il duello e cinque per la passerella. Raduna i compagni sul lato da cui soffia il vento.',
    weak: (
      part: 'arms_1',
      it: 'Il polso destro quando apre il ventaglio.',
      en: 'The right wrist as the fan opens.',
    ),
    weapon: ['ventaglio'],
    material: 'piuma_turchese_della_passerella',
    base: _banditAttack(
      'Piuma tagliente',
      'Sfila una piuma arancio e la lascia correre di taglio entro 10 m.',
      'taglio',
      [5, 9, 13],
      resource: 'materia',
    ),
    special: _banditAttack(
      'Rosa dei venti',
      'Cinque piume leggere si aprono sul ponte. Assegna ogni piuma a un avversario diverso.',
      'vento',
      [3, 5, 8],
      special: true,
      count: 5,
      cd: const [4, 4, 5],
    ),
    tactic: _banditTactic(
      'Il nodo del marinaio',
      'Tira il laccio del ventaglio verso il punto in cui ritorna la corrente. Chiude il tiro seguendo quella curva.',
      'vento',
      'modifica_sottotratto',
      [3, 5, 7],
      target: 'precisione',
    ),
    open: _banditFinish(
      'Ponte di penne',
      'Lega le piume fra loro con un filo d’aria. Un ponte si srotola sotto la squadra e le penne esterne si piegano a riparo dei fianchi.',
      'vento',
      [
        _banditBoon('difesa', 4, allies: 3),
        _banditBoon('modifica_statistica', 4, target: 'movimento', allies: 3),
      ],
    ),
  ),
  _BanditScout(
    id: 'scostubandito_ghiacci',
    name: 'Vedetta dei ghiacci',
    english: 'Icefield Lookout',
    plane: 'ghiaccio',
    site: 'Crepacci delle Terre di ghiaccio',
    aliases: ['Vedetta del ghiaccio'],
    art: 'Oculum Art del Ricamo di Brina',
    element: 'gelo',
    level: 4,
    stats: (5, 4, 3, 5),
    look:
        'Il pelo bianco nasconde la vedetta degli Scostubanditi fra i cumuli delle Terre di ghiaccio. Davanti alle zampe restano sospesi tre aghi di brina. Un filo azzurro come il bordo di una crepa li lega al polso destro.',
    role:
        'Sceglie una preda in corsa e ne accorcia il passo. Tiene sempre un ago per chi cerca di aggirarla dietro il cumulo.',
    weak: (
      part: 'legs_2',
      it: 'Il garretto sinistro, dove il pelo resta rado.',
      en: 'The left hock where the fur is thin.',
    ),
    weapon: ['aghi di brina'],
    material: 'filo_di_brina_della_vedetta',
    resistances: {'gelo': 'resistenza'},
    base: _banditAttack(
      'Ago di brina',
      'Una punta azzurra cuce la brina sull’orlo del mantello dell’avversario.',
      'gelo',
      [3, 7, 10],
      condition: 'rallentato',
      threshold: 14,
    ),
    special: _banditAttack(
      'Bora',
      'Tre aghi escono in un cono stretto. Chi si trova al centro e chi prova a passare sui lati rischiano un solo impatto a testa.',
      'gelo',
      [4, 8, 12],
      special: true,
      count: 3,
      condition: 'gelo',
      threshold: 14,
    ),
    tactic: _banditTactic(
      'Orlo di neve',
      'Cuce il pelo bagnato alla crosta di neve per staccarne una protezione sagomata.',
      'gelo',
      'scudo',
      [8, 13, 20],
      resource: 'materia',
    ),
    open: _banditFinish(
      'Il crepaccio ha una cerniera',
      'Sfila il filo di brina dal polso. I due lembi del ghiaccio si richiudono sugli stivali della preda e i denti della cucitura risalgono fino alle ginocchia.',
      'gelo',
      _banditHit(11, condition: 'gelo', threshold: 9),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_traghetto',
    name: 'Vedetta del traghetto',
    english: 'Ferry Lookout',
    plane: 'morti',
    site: 'Traghetto del Regno dei Morti',
    aliases: ['Vedetta dei Morti'],
    art: 'Oculum Art dell’Ultimo Pedaggio',
    element: 'osso',
    level: 5,
    stats: (4, 5, 4, 5),
    look:
        'Sotto il teschio della vedetta degli Scostubanditi si muovono baffi vivi. Una costola fa da spallaccio. Sulla riva del Regno dei Morti sceglie i denti che conservano ancora veleno e li infila sul filo del pedaggio.',
    role:
        'Aspetta che il traghetto si stacchi dalla riva. Mostra una moneta al passeggero più impaziente e tiene la cerbottana sotto il remo.',
    weak: (
      part: 'body',
      it: 'La spalla sinistra scoperta dalla costola.',
      en: 'The left shoulder uncovered by the rib.',
    ),
    weapon: ['cerbottana'],
    material: 'dente_cavo_del_traghetto',
    base: _banditAttack(
      'Dente di ossa',
      'Scaglia dalla cerbottana un dente cavo lungo il pontile, entro 10 m.',
      'osso',
      [5, 9, 14],
      resource: 'materia',
    ),
    special: _banditAttack(
      'Ultimo respiro',
      'Tre spine avvelenate si aprono davanti alla prua. Il veleno affievolisce la forza di chi perde Vita.',
      'veleno',
      [5, 9, 13],
      special: true,
      count: 3,
      condition: 'indebolito',
      threshold: 13,
    ),
    tactic: _banditTactic(
      'Stecca del barcaiolo',
      'Stacca una costola di riserva e la fascia al braccio di un compagno ferito.',
      'cura',
      'cura',
      [7, 12, 17],
      allies: 1,
    ),
    open: _banditFinish(
      'La riva sbagliata',
      'Percuote il fondo della barca con una moneta. Dall’altra riva risponde il rumore dei passi di chi era convinto di essere già al sicuro.',
      'spirituale',
      _banditHit(10, count: 2, condition: 'paura', threshold: 13),
    ),
  ),
  _BanditScout(
    id: 'scostubandito_coro',
    name: 'Vedetta del coro',
    english: 'Choir Lookout',
    plane: 'sacro',
    site: 'Soglia del coro del Regno sacro',
    art: 'Oculum Art dei Ceri Votivi',
    element: 'sacro',
    level: 40,
    stats: (4, 6, 4, 6),
    look:
        'Nella penombra del Regno sacro un cero acceso segue il tempo del coro. La vedetta degli Scostubanditi ha bucato una mitra d’oro per far passare entrambe le orecchie. Sul bordo della mitra è inciso il punto del canto in cui tocca a lei rispondere.',
    role:
        'Finge di cantare finché qualcuno attraversa la soglia. Salva il fiato per soccorrere in una volta i compagni del coro.',
    weak: (
      part: 'ears_1',
      it: 'L’orecchio destro che sporge dalla mitra.',
      en: 'The right ear through the mitre.',
    ),
    weapon: ['cero'],
    material: 'stoppino_del_cero_votivo',
    base: _banditAttack(
      'Luce votiva',
      'Un lume si libera dallo stoppino e cerca un avversario isolato.',
      'sacro',
      [5, 10, 15],
    ),
    special: _banditAttack(
      'Coro dei ceri',
      'Due ceri si accendono sulla stessa nota. Alla fiammata seguono due scie di fumo che velano la vista.',
      'fuoco',
      [6, 11, 16],
      special: true,
      count: 2,
      condition: 'vista_appannata',
      threshold: 12,
    ),
    tactic: _banditTactic(
      'Nota tenuta',
      'Inclina il cero sopra una ferita senza spezzare la nota. La cera tiepida ne richiude i margini.',
      'cura',
      'cura',
      [8, 14, 20],
    ),
    open: _banditFinish(
      'L’amen delle tre fiammelle',
      'Divide lo stoppino in tre capi. A ogni compagno che raccoglie una fiammella arriva una voce del coro insieme al calore.',
      'cura',
      [
        _banditBoon('cura', 10, allies: 3),
        _banditBoon('modifica_statistica', 2, target: 'cm', allies: 3),
      ],
      cost: 4,
      cd: 6,
    ),
  ),
  _BanditScout(
    id: 'scostubandito_shadow_hell',
    name: 'Vedetta di Shadow Hell',
    english: 'Shadow Hell Lookout',
    plane: 'shadow_hell',
    site: 'Specchi di Shadow Hell',
    aliases: ['Vedetta dello Shadow Hell'],
    art: 'Oculum Art del Riflesso Cieco',
    element: 'oscuro',
    level: 50,
    stats: (4, 6, 4, 6),
    look:
        'A Shadow Hell la vedetta degli Scostubanditi si serra il cappuccio sul muso finché sembra un becco. La contaminazione dell’Oblio ha lasciato nel sigillo viola due riflessi diabolici. Uno ripete i gesti del proprietario, l’altro li anticipa.',
    role:
        'Mostra il riflesso ritardato e attacca dal lato opposto. Quando la preda si gira, nasconde il sigillo nel cappuccio.',
    weak: (
      part: 'head',
      it: 'La mandibola sotto la cucitura del cappuccio.',
      en: 'The jaw under the seam of the hood.',
    ),
    weapon: ['sigillo viola'],
    material: 'argento_cieco_dello_specchio',
    base: _banditAttack(
      'Sigillo d’ombra',
      'Imprime un glifo violetto nell’aria e lo scaglia diritto davanti al cappuccio.',
      'oscuro',
      [5, 10, 15],
    ),
    special: _banditAttack(
      'Specchio rotto',
      'I due riflessi si staccano come schegge. Per un istante chi viene ferito scambia la destra con la sinistra.',
      'psichico',
      [5, 9, 14],
      special: true,
      count: 2,
      condition: 'confusione',
    ),
    tactic: _banditTactic(
      'Passo in ritardo',
      'Fa muovere il proprio riflesso dopo di sé, nascondendo il momento esatto in cui alza la guardia.',
      'oscuro',
      'modifica_statistica',
      [2, 4, 6],
      target: 'cm',
      turns: 2,
    ),
    open: _banditFinish(
      'Dalla parte sbagliata del vetro',
      'Il riflesso dell’avversario si sfila dal sigillo e gli indica dove parare. Il colpo arriva esattamente dall’altra parte, lasciando entrambe le immagini scoperte.',
      'diabolico',
      _banditHit(12, count: 2, condition: 'esposto', threshold: 12),
      cost: 4,
    ),
  ),
  _BanditScout(
    id: 'scostubandito_soglia',
    name: 'Vedetta della soglia',
    english: 'Threshold Lookout',
    plane: 'vero_inferno',
    site: 'Porta del Vero Inferno',
    aliases: ['Vedetta del Vero Inferno'],
    art: 'Oculum Art della Falena del Giudizio',
    element: 'diabolico',
    level: 100,
    stats: (5, 6, 5, 6),
    look:
        'Alla soglia del Vero Inferno la vedetta degli Scostubanditi porta un mantello di falena. Due antenne incandescenti fissate alla fibbia tracciano la traiettoria delle quattro faville. Sotto il tessuto ripiegato ci sono braccia e nessuna ala.',
    role:
        'Attende il passaggio della prima fila prima di spiegare il mantello. Richiude le pieghe sul nemico che tenta di tornare indietro.',
    weak: (
      part: 'body',
      it: 'Il petto alla base della fibbia incandescente.',
      en: 'The chest beneath the glowing clasp.',
    ),
    weapon: ['mantello di falena'],
    material: 'filo_incandescente_della_soglia',
    base: _banditAttack(
      'Favilla del giudizio',
      'Una scia di fuoco avvolge un solo avversario. Il calore ne disturba il controllo dell’Oculum.',
      'fuoco',
      [4, 9, 14],
      condition: 'oculum_instabile',
      threshold: 16,
    ),
    special: _banditAttack(
      'Ali della falena',
      'Quattro scintille si aprono a coppie sopra il disegno del mantello e lambiscono la fila di fronte alla porta.',
      'fuoco',
      [4, 7, 11],
      special: true,
      count: 4,
      condition: 'esposto',
      threshold: 16,
      cd: const [4, 4, 5],
    ),
    tactic: _banditTactic(
      'Bozzolo della porta',
      'Stringe il mantello attorno al corpo. Le nervature incandescenti si saldano per reggere il colpo.',
      'diabolico',
      'difesa',
      [6, 10, 14],
      resource: 'materia',
    ),
    open: _banditFinish(
      'Il nome scritto nella cenere',
      'Le antenne scrivono un nome sul battente. La falena del mantello piega le ali su quella sola sagoma e il sigillo le spegne la voce.',
      'diabolico',
      _banditHit(19, condition: 'silenziato', threshold: 12),
      cost: 5,
      cd: 6,
    ),
  ),
  _BanditScout(
    id: 'granscostumato_elite',
    name: 'Gran Scostumato Élite',
    english: 'Elite GranScostumato',
    plane: 'mezzano',
    site: 'Palizzata, sala finale',
    aliases: ['Gran Scostumato Elite', 'Guardiano della Palizzata'],
    art: 'Oculum Art della Palizzata',
    element: 'esplosivo',
    level: 9,
    stats: (10, 9, 11, 6),
    look:
        'Dal ballatoio della Palizzata domina la sala un roditore enorme, criniera grigio ferro, striscia ambrata sul petto e una sola spalla corazzata. Con una mano regge il corto cannone del Gran Scostumato. Con l’altra traccia sul pavimento il cerchio di caduta. È vulnerabile alle armi da fuoco.',
    role:
        'Marca le vie d’uscita, dirige le postazioni e spazza via chi raggiunge il ballatoio. Quando cade, il passaggio è libero anche se le guardie sono ancora in piedi.',
    weak: (
      part: 'arms_1',
      it: 'Il braccio destro sotto il cannone. Le armi da fuoco infliggono il 50% di danni in più.',
      en: 'The right arm under the cannon. Firearms deal 50% more damage.',
    ),
    weapon: ['cannone'],
    material: 'ghiera_del_cannone_di_guarnigione',
    base: _banditAttack(
      'Tre cannonate',
      'Segna tre cerchi a terra e batte la sala con una salva. Il Master verifica i raggi di 3,85 m e le coperture fragili. Ogni avversario subisce al massimo un impatto.',
      'esplosivo',
      [6, 10, 15],
      count: 3,
      resource: 'materia',
      cd: const [2, 3, 4],
    ),
    special: _banditAttack(
      'Spazzata del guardiano',
      'Ruota sul ballatoio col cannone di traverso e abbatte chi è entrato nel suo arco di mischia.',
      'contundente',
      [8, 14, 21],
      special: true,
      count: 2,
      condition: 'atterrato',
      threshold: 12,
      resource: 'materia',
    ),
    tactic: _banditTactic(
      'Feritoia del capoposto',
      'Appoggia il cannone sul sacco più alto e usa il cerchio disegnato a terra per correggere la mira.',
      'fisico',
      'modifica_statistica',
      [3, 5, 7],
      target: 'vc',
      turns: 2,
    ),
    open: _banditFinish(
      'La guarnigione non arretra',
      'Batte il calcio del cannone sulla ringhiera. La seconda fila passa sacchi e piastre ai difensori rimasti. Rinforza le postazioni occupate senza riportare in vita le guardie cadute.',
      'metallo',
      [
        _banditBoon('difesa', 6, allies: 3, turns: 2),
        _banditBoon(
          'modifica_statistica',
          3,
          target: 'vc',
          allies: 3,
          turns: 2,
        ),
      ],
      cost: 5,
      cd: 6,
    ),
  ),
];
