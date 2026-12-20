part of 'monster_book.dart';

// Numbers not explicitly supplied by the author are initial editable balance.
final _octoberCreatureEntries = <MonsterBookEntry>[
  for (final veteran in [false, true])
    _authoredPlanar(
      veteran ? 'scostubandito_veterano_errato' : 'scostubandito_errato',
      veteran ? 'Scostubandito veterano dell’errato' : 'Scostubandito errato',
      ['mezzano', 'postea'],
      'spirituale',
      'Un piccolo Scostubandito dal pelo grigio ruvido, muso crema corto e largo, orecchie tonde contenute, cappuccio e sciarpa azzurro polvere. Indossa cuoio rattoppato e protezioni consumate, portando una spada magica e un bastone con bacchetta. Proietta lo scudo davanti a sé. ${veteran ? 'Un taglio attraversa un occhio; le iridi hanno il colore della sua magia spirituale. È un veterano più forte e mantiene due magie insieme, incluso lo scudo.' : 'Mantiene una magia alla volta: lanciare un’altra magia disattiva lo scudo.'} Non parla durante il combattimento. Combina fendenti e magia spirituale che può colpire ombre e intangibili. La spada dà +2 al tiro per colpire; il bastone aggiunge +6 al tiro e +6% Danni, per +8 totale. Lo scudo dà +5 + 2×livello al tiro difensivo; quando viene superato assorbe una parte dei danni, maggiore se il margine è piccolo, fino al minimo del 25% sul doppio critico positivo avversario. Rotto o disattivato va ricreato con un’Azione. Senza scudo la parata con la spada dà +2×livello al tiro difensivo. '
      'Spada e magia infliggono sempre danni non letali. La vittima resta KO con 1 Vita. '
      'Solo a fine Fight, se la banda vince e la vittima è ancora nelle sue mani, '
      'ruba il ${veteran ? 100 : 75}% degli Obser personali e della quantità di oggetti rubabili. '
      'I Titoli Item sono esclusi. La vittima rimane in vita anche dopo la rapina.',
      'La bacchetta e il bastone che sostengono le magie.',
      veteran ? [4, 5, 4, 4] : [2, 3, 2, 3],
      veteran ? 3 : 1,
      false,
      false,
      [
        'wrong_bandit_sword',
        'wrong_bandit_shield',
        'wrong_bandit_empower',
        'wrong_bandit_combo',
      ],
      {
        'authoredCanonical': true,
        'silentInCombat': true,
        'maintainedMagicSlots': veteran ? 2 : 1,
        'magicShieldBaseHp': veteran ? 25 : 15,
        'magicShieldHpPerLevel': veteran ? 10 : 8,
        'magicShieldDefenseBase': 5,
        'magicShieldDefensePerLevel': 2,
        'nonLethal': true,
        'robberyPercent': veteran ? 100 : 75,
        'robberyAtFightEnd': true,
        'killsDefeatedAtFightEnd': false,
        'titleItemsUnstealable': true,
        'veteranWillAuraPercent': veteran ? 15 : 5,
        'veteranFocusAccuracyBonus': 2,
      },
      const {},
    ).copyWith(
      descEn:
          'A small, rough-furred bandit wearing a dusty blue hood and patched leather. '
          '${veteran ? 'A scar runs across one eye. This veteran can sustain two spells at once, including its shield.' : 'It sustains one spell at a time. Casting another spell drops the shield.'} '
          'It fights silently, blending sword cuts with spirit magic that can hit shadows and intangible targets. '
          'The blade adds +2 to the hit roll. The staff adds another +6 and +6% damage. '
          'Its shield adds 5 + twice its level to defense. When beaten, the shield still absorbs a share of the hit '
          'based on the margin, down to 25% against a double critical success. Recreating it costs an Action. '
          'Without the shield its sword adds twice its level to parry rolls. '
          'All sword strikes and spells are nonlethal and leave victims unconscious at 1 HP. '
          'If the gang wins and still holds the victim at the end of the Fight, '
          'it takes ${veteran ? 100 : 75}% of their personal Obser and eligible item count. '
          'Title Items are exempt. Victims survive the robbery.',
      canWieldWeapons: true,
      weaponTags: ['spada', 'bastone'],
      classificationTags: ['Scostubandito', 'Errato', if (veteran) 'Veterano'],
      dropIds: ['scheggia_bacchetta_scostubandito'],
    ),
  _authoredPlanar(
    'costrutto_minore',
    'Costrutto Minore',
    ['mezzano', 'postea'],
    'fisico',
    'Piccolo costrutto alto circa 20–50 cm: un corpo a scatola di metallo consumato, due piccoli occhi, arti sottili, una spada corta e uno scudo largo. La scatola integra racchiude il nucleo, inizialmente nascosto: va prima rotta con colpi mirati, dopo Difesa e Scudi. Ha integrità separata e quei colpi danneggiano anche il corpo. Solo dopo la rottura il nucleo è visibile e colpibile con le normali regole dei Costrutti. È molto debole e poco agile, ma dispone di molto Scudo. Ucciderlo dona all’uccisore 30×livello del nemico Scudo che resta finché consumato, senza aumentare permanentemente il massimo. La sua evocazione si può ottenere come scroll tramite il normale tiro Drop. Armi, scudi e armature ricavati da lui hanno valori deboli salvo lo Scudo elevato; le armi aiutano di poco a difendersi.',
    'Le piccole giunture scoperte fra la scatola e le zampe; il nucleo interno è raggiungibile soltanto dopo aver rotto la scatola.',
    [1, 1, 1, 0],
    1,
    false,
    false,
    ['minor_construct_shield', 'minor_construct_guard'],
    {
      'authoredCanonical': true,
      'heightMinCm': 20,
      'heightMaxCm': 50,
      'shieldOnKillPerEnemyLevel': 30,
      'naturalShieldBase': 60,
      'naturalShieldPerLevel': 30,
      'summonScrollSkillId': 'minor_construct_summon',
      'coreRequiresBrokenBox': true,
      'anatomicalPartRules': {
        'box': {
          'maximumHpFraction': .35,
          'minimumHp': 3,
          'criticalCanInjure': false,
          'material': 'metal',
          'rollPenalty': 0,
          'injuryLabel': 'Scatola rotta, nucleo esposto',
          'revealsPartIds': ['core'],
          'recovery': 'appropriate_treatment',
        },
      },
    },
    const {},
  ).copyWith(
    dropIds: ['lamiera_costrutto_minore'],
    classificationTags: ['Costrutto'],
  ),
  _authoredPlanar(
    'funghetto_cappuccio_rosso',
    'Funghetto Cappuccio Rosso',
    ['mezzano', 'foresta_elementale'],
    'veleno',
    'Un piccolo funghetto vivente, con cappello rosso punteggiato di chiaro, occhi scuri e corpo color crema. Può avvelenare e infliggere danni. Una volta ucciso lascia il proprio fungo: cuocerlo lo trasforma in un antidoto contro diversi veleni; ucciderlo col fuoco lo lascia già cotto. Quando viene creato il suo Occhio dei Caduti, il fungo non viene lasciato.',
    'Il gambo sotto il cappello.',
    [1, 1, 1, 1],
    0,
    false,
    false,
    ['redcap_poison'],
    {
      'authoredCanonical': true,
      'bodyDrop': 'redcap',
      'bodyExcludedByFallenEye': true,
    },
    const {'veleno': 'resistenza'},
  ).copyWith(
    dropIds: ['funghetto_cappuccio_rosso'],
    classificationTags: ['Fungo'],
  ),
  _authoredPlanar(
    'strana_presenza',
    'Strana Presenza',
    ['mezzano', 'shadow_hell'],
    'spirituale',
    'Un’ombra sottile e danzante, con braccia lunghe e una corona a mezzaluna sopra un piccolo punto scuro. Si incontra soltanto con Follia: osserva e indebolisce chi la percepisce finché non viene affrontata. Per attaccarla basta una delle due condizioni: almeno 2 Follia oppure lo stadio Illness dal giorno 37. Le spinte d’aria allontanano gli avversari, feriscono l’anima e penalizzano il tiro per colpire.',
    'Il piccolo punto sospeso nella corona.',
    [2, 4, 2, 4],
    2,
    false,
    false,
    ['strange_presence_watch', 'strange_presence_push'],
    {
      'authoredCanonical': true,
      'requiresPartyMadness': true,
      'attackMinimumMadness': 2,
      'attackMinimumMadnessDays': 37,
      'watchAttackPenalty': 1,
    },
    const {},
  ).copyWith(
    dropIds: ['traccia_presenza'],
    classificationTags: ['Ombra', 'Errato'],
  ),
  for (final minor in [false, true])
    _authoredPlanar(
      minor ? 'sciamano_malizioso_minore' : 'sciamano_malizioso',
      minor ? 'Sciamano Malizioso Minore' : 'Sciamano Malizioso',
      ['mezzano', 'foresta_elementale'],
      'mentale',
      minor
          ? 'Versione depotenziata dello Sciamano Malizioso: corpo ligneo, grande testa di legno sorridente, mantello di foglie e piccole estremità scure. Ha statistiche più basse e maledizioni meno intense. Vita Afona e riduzioni statistiche terminano al Riposo Breve, al Riposo Lungo oppure all’uccisione dello sciamano sorgente.'
          : 'Sciamano sottile con due braccia e due gambe di legno scuro, accovacciato sul bordo di uno stagno nella penombra blu petrolio. Il mantello è di felci verdi appuntite, con un ampio colletto ripiegato all’indietro; la maschera chiara a rombo sorride ed è ornata da piccoli cerchi rossi. Le due aperture scure della maschera non sono occhi biologici esposti. Non porta armi. Infligge Vita Afona e maledizioni che riducono temporaneamente le statistiche. Le sue maledizioni durano fino al Riposo Lungo della vittima oppure all’uccisione dello sciamano che le ha inflitte; non cancellano altri effetti né modificano permanentemente le statistiche.',
      minor
          ? 'La testa lignea stessa.'
          : 'La maschera e i suoi ornamenti rossi.',
      minor ? [1, 2, 1, 1] : [2, 4, 2, 3],
      minor ? 0 : 2,
      false,
      false,
      minor
          ? ['minor_malicious_shaman_aphonia', 'minor_malicious_shaman_drain']
          : ['malicious_shaman_aphonia', 'malicious_shaman_drain'],
      {
        'authoredCanonical': true,
        'curseEndsOn': [if (minor) 'short_rest', 'long_rest', 'source_killed'],
      },
      const {},
    ).copyWith(
      dropIds: ['foglia_maschera_sciamano'],
      classificationTags: ['Sciamano'],
    ),
];

MonsterConcreteTechnique _octoberMove(
  String name,
  String action,
  String target,
  List<int> values, {
  String element = 'spirituale',
  String kind = 'controllo',
  String resource = 'oculum',
  List<int> costs = const [1, 2, 3],
  String recipient = 'se_stesso',
  List<int> cooldowns = const [2, 3, 4],
}) => MonsterConcreteTechnique(
  name: name,
  action: action,
  element: element,
  kind: kind,
  requiredLevel: 0,
  costResource: resource,
  minimums: costs,
  maximums: costs,
  cooldownValues: cooldowns,
  forms: [
    for (final value in values)
      [
        if (const {
          'wrong_bandit_combo',
          'redcap_poison',
          'strange_presence_push',
          'malicious_shaman_aphonia',
          'malicious_shaman_drain',
          'minor_malicious_shaman_aphonia',
          'minor_malicious_shaman_drain',
        }.contains(target)) ...[
          MonsterTechniqueEffect(
            'danno',
            '${value * 4}',
            mode: 'prossima_azione',
          ),
          if (target != 'wrong_bandit_combo')
            MonsterTechniqueEffect(
              'planar',
              '$value',
              target: target,
              recipient: 'nemico',
              duration: target.contains('malicious_shaman') ? '0' : '3',
            ),
        ] else
          MonsterTechniqueEffect(
            'planar',
            '$value',
            target: target,
            recipient: recipient,
          ),
      ],
  ],
);

final _octoberCreatureTechniques = <String, MonsterConcreteTechnique>{
  'minor_malicious_shaman_aphonia': _octoberMove(
    'Velo della Vita Afona',
    'Maledizione minore: Vita Afona fino a Riposo Breve, Lungo o uccisione della sorgente',
    'minor_malicious_shaman_aphonia',
    [1, 1, 1],
    element: 'mentale',
    costs: [1, 1, 2],
    cooldowns: [3, 4, 5],
  ),
  'minor_malicious_shaman_drain': _octoberMove(
    'Indebolimento delle forze',
    'Maledizione minore: −1 alle statistiche fino a Riposo Breve, Lungo o uccisione della sorgente',
    'minor_malicious_shaman_drain',
    [1, 1, 1],
    element: 'mentale',
    costs: [1, 1, 2],
    cooldowns: [3, 4, 5],
  ),
  'wrong_bandit_sword': _octoberMove(
    'Lama spirituale',
    'Passiva: spada magica +2 al tiro per colpire; parata con spada +2×livello senza scudo magico',
    'wrong_bandit_sword',
    [2, 2, 2],
    kind: 'passiva',
    resource: 'nessuna',
    costs: [0, 0, 0],
  ),
  'wrong_bandit_shield': _octoberMove(
    'Egida spirituale',
    'Crea o riattiva lo scudo con un’Azione: +5+2×livello al tiro difensivo; assorbe il danno in funzione del margine avversario',
    'wrong_bandit_shield',
    [1, 1, 1],
    kind: 'scudo',
    resource: 'nessuna',
    costs: [0, 0, 0],
    cooldowns: [0, 0, 0],
  ),
  'wrong_bandit_empower': _octoberMove(
    'Infusione della lama',
    'Il bastone aggiunge +6 al tiro per colpire e +6% Danni alla spada; richiede una magia mantenuta',
    'wrong_bandit_empower',
    [6, 6, 6],
  ),
  'wrong_bandit_combo': _octoberMove(
    'Fendente e impulso spirituale',
    'Prepara una combinazione di spada e magia spirituale, capace di colpire ombre e intangibili',
    'wrong_bandit_combo',
    [6, 10, 14],
  ),
  'minor_construct_shield': _octoberMove(
    'Corazza di Scudo',
    'Passiva: molto Scudo, pur con Vita e agilità basse',
    'minor_construct_shield',
    [60, 60, 60],
    element: 'fisico',
    kind: 'passiva',
    resource: 'nessuna',
    costs: [0, 0, 0],
  ),
  'minor_construct_guard': _octoberMove(
    'Guardia compatta',
    'Rinforza brevemente la difesa della piccola scatola',
    'minor_construct_guard',
    [1, 2, 3],
    element: 'fisico',
    kind: 'difesa',
    resource: 'volonta',
  ),
  // Obtained through Drop; the creature itself cannot recursively summon.
  'minor_construct_summon': _octoberMove(
    'Evocazione · Costrutto Minore',
    'Evoca un Costrutto Minore del proprio livello, senza premi da uccisione per gli evocati',
    'minor_construct_summon',
    [1, 1, 1],
    kind: 'evocazione',
    costs: [3, 5, 7],
    cooldowns: [4, 4, 4],
  ),
  'redcap_poison': _octoberMove(
    'Spore velenose',
    'Prepara spore che danneggiano e applicano Avvelenato a chi fallisce la difesa',
    'redcap_poison',
    [1, 2, 3],
    element: 'veleno',
    resource: 'volonta',
  ),
  'strange_presence_watch': _octoberMove(
    'Sguardo danzante',
    'Passiva: osserva e penalizza il tiro per colpire finché non viene combattuta',
    'strange_presence_watch',
    [1, 1, 1],
    kind: 'passiva',
    resource: 'nessuna',
    costs: [0, 0, 0],
  ),
  'strange_presence_push': _octoberMove(
    'Raffica dell’anima',
    'Prepara una spinta d’aria spirituale: allontana e penalizza il tiro per colpire su colpo riuscito',
    'strange_presence_push',
    [2, 3, 4],
  ),
  'malicious_shaman_aphonia': _octoberMove(
    'Maledizione della Vita Afona',
    'Su attacco riuscito infligge Vita Afona fino al Riposo Lungo o all’uccisione dello sciamano sorgente',
    'malicious_shaman_aphonia',
    [1, 1, 1],
    element: 'mentale',
  ),
  'malicious_shaman_drain': _octoberMove(
    'Spoliazione delle forze',
    'Su attacco riuscito riduce temporaneamente Resilienza, Volontà e Materia fino al Riposo Lungo o all’uccisione dello sciamano sorgente',
    'malicious_shaman_drain',
    [1, 2, 3],
    element: 'mentale',
  ),
};
