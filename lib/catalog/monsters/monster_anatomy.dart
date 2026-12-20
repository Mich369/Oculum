part of 'monster_book.dart';

const oculumRhinoStoneguardMonsterIds = {
  oculumBabyRockRhinoId,
  'baby_rock_rhino_variante_intermedia',
  'baby_rock_rhino_variante_veterana',
};

/// Read anatomy from the physical description, never from a spell it can cast.
String oculumMonsterPhysicalDescription(MonsterBookEntry entry) => entry.descIt
    .split(
      RegExp(
        r'Ruolo in scena:|Skill per il giocatore:|Abilità per il giocatore:',
      ),
    )
    .first
    .toLowerCase();

bool oculumFateCoreReflects(MonsterBookEntry? entry, String part) =>
    entry != null &&
    (entry.id == 'fate_golem' || entry.id.startsWith('fate_golem_variante_')) &&
    part == 'fairy_core';

/// A hidden internal weak point is not revealed by opening the target picker.
/// Keep the full anatomy available to discovery and hit resolution, and never
/// reinterpret an explicit saved Master anatomy as a catalogue default.
List<Map<String, dynamic>> oculumMonsterPrecisionChoices(
  Iterable<Map<String, dynamic>> parts, {
  required MonsterBookEntry? monster,
  required bool weakPointDiscovered,
}) {
  final choices = parts.map((p) => Map<String, dynamic>.from(p)).toList();
  final custom = monster?.encounterRules['precisionBodyParts'];
  if (monster?.id.split('_variante_').first == 'cavaliere_morto' &&
      !weakPointDiscovered &&
      !(custom is List && custom.isNotEmpty)) {
    choices.removeWhere((p) => p['id'] == 'core' || p['group'] == 'core');
  }
  return choices;
}

/// An elemental vulnerability is not automatically a body location to aim at.
/// Explicit Master rules can still define a different, saved custom anatomy.
bool oculumMonsterHasAnatomicalWeakPoint(MonsterBookEntry? entry) {
  if (entry == null) return true;
  final custom = entry.encounterRules['precisionBodyParts'];
  final hasExplicitWeakPart =
      custom is List && custom.whereType<Map>().any((p) => p['weak'] == true);
  final explicit = entry.encounterRules['hasAnatomicalWeakPoint'];
  if (explicit is bool) return explicit || hasExplicitWeakPart;
  if (entry.id.split('_variante_').first != 'gigante_sabbia') return true;
  return hasExplicitWeakPart;
}

// Localize the exact authored point when no English text was provided.
// A clue from a different body part must not replace it in the English UI.
const _precisionPointEn = <String, String>{
  'Acqua: spegne le fiamme e impedisce Seconda Vita.':
      'Water extinguishes the flames and prevents Second Life.',
  'Ali sottili e fragili.': 'Thin, fragile wings.',
  'Attacco contro attacco: se il nemico vince, pareggia o perde di massimo 3 punti, il suo controattacco riceve +120% danni prima delle protezioni.':
      'Attack against attack. If the enemy wins, ties or loses by at most 3 points, their counterattack deals +120% damage before defences.',
  'Branchia destra, Branchia sinistra': 'Right gill, left gill',
  'Gola': 'Throat',
  'I giunti d’oro del collo, visibili fra le lamelle del mantello.':
      'The golden joints in the neck, visible between the layers of the mantle.',
  'Il fianco scoperto mentre carica il pugno.':
      'The flank exposed as it winds up a punch.',
  'Il grande occhio centrale.': 'The large central eye.',
  'Il nodo sensoriale dietro la cresta, scoperto durante la tecnica.':
      'The sensory node behind the crest, exposed during the technique.',
  'Il piccolo nucleo nella gola, visibile quando prepara il riparo.':
      'The small core in the throat, visible as it prepares cover.',
  'Il polso che tende la corda, privo di protezione.':
      'The unprotected wrist that draws the bowstring.',
  'Il sigillo di controllo sulla maschera.': 'The control seal on the mask.',
  'Il tendine scoperto alla radice della falce.':
      'The exposed tendon at the base of the scythe.',
  'Il tendine scoperto sotto la mascella, visibile prima dell’affondo.':
      'The exposed tendon under the jaw, visible just before the lunge.',
  'Il ventre morbido, scoperto quando si distende.':
      'The soft belly, exposed when it stretches out.',
  'La bacchetta e il bastone che sostengono le magie.':
      'The wand and staff that sustain its spells.',
  'La cerniera morbida sotto il bordo ventrale delle piastre.':
      'The soft hinge under the lower edge of the plates.',
  'La fessura priva di placche sul fianco sinistro.':
      'The unplated gap in the left flank.',
  'La giuntura fra le sfere e la schiena.':
      'The joint between the spheres and the back.',
  'La giuntura morbida tra due spicchi del guscio.':
      'The soft joint between two sections of the shell.',
  'La giuntura morbida tra il guscio e la spalla, visibile quando salta.':
      'The soft joint between shell and shoulder, visible as it jumps.',
  'La gola luminosa quando apre le fauci.':
      'The glowing throat when it opens its jaws.',
  'La gola sotto la mandibola, dove il pelo si dirada.':
      'The throat below the jaw, where the fur thins.',
  'La membrana alla base del collo quando lo estende.':
      'The membrane at the base of the neck as it stretches out.',
  'La membrana alla radice delle ali, esposta mentre prepara la cura.':
      'The membrane at the base of the wings, exposed while preparing to heal.',
  'La membrana sottile fra la gola e la base delle corna.':
      'The thin membrane between the throat and the base of the horns.',
  'La parte sottile del collo sotto le piume del mento.':
      'The thin section of the neck beneath the chin feathers.',
  'La pelle chiara sotto il grugno, non coperta dalle zolle.':
      'The pale skin beneath the snout, uncovered by clods of mud.',
  'La pelle grigia sotto la pancia, priva delle placche vulcaniche.':
      'The grey skin beneath the belly, unprotected by volcanic plates.',
  'La sutura dietro la mandibola, dove convergono le scariche.':
      'The seam behind the jaw where the discharges converge.',
  'Le giunture dell’armatura durante una torsione.':
      'The joints in the armour as it twists.',
  'Le giunture fra roccia e cristalli.':
      'The joints between rock and crystals.',
  'Le legature della maschera sotto la nuca.':
      'The mask ties at the nape of the neck.',
  'Le mani mentre intreccia la forma dello scudo.':
      'The hands as they weave the shape of the shield.',
  'Le molle sono visibili tra i segmenti delle gambe mentre le comprime.':
      'The springs visible between the segments of the legs as they compress.',
  'Le penne cave della coda, fragili alla base.':
      'The hollow tail feathers, fragile at the base.',
  'Le pieghe morbide dietro le zampe anteriori.':
      'The soft folds behind the forelegs.',
  'Le piume dei fianchi sono delicate: non è una creatura da caccia.':
      'The feathers on its flanks are delicate. It is not a creature to hunt.',
  'Le sacche tese fra le placche ossee.':
      'The taut sacs between the bony plates.',
  'Lo strato sottile sotto la gola, quando solleva il capo.':
      'The thin layer beneath the throat, exposed as it raises its head.',
  'L’occhio nella guardia della spada che controlla il cadavere.':
      'The eye in the sword guard that controls the corpse.',
  'L’occhio singolo, protetto dalle scaglie sopra la mascella.':
      'The single eye, protected by scales above the jaw.',
  'Membrana destra, Membrana sinistra': 'Right membrane, left membrane',
  'Occhio destro, Occhio sinistro': 'Right eye, left eye',
  'Punto debole: la coda alla base, poco protetta e necessaria per l’equilibrio.':
      'The base of the tail, poorly protected and essential for balance.',
  'Tutte e quattro le braccia: i colpi mirati critici possono spezzarle.':
      'All four arms. A targeted critical hit can break them.',
};

String oculumLogicalMonsterWeakPoint(
  MonsterBookEntry entry, {
  bool english = false,
}) {
  if (english && entry.weakPointIt.isNotEmpty) {
    final point = _precisionPointEn[entry.weakPointIt.trim()];
    if (point != null) return point;
  }
  // IDs use underscores between words. Match actual nouns in both IDs and
  // descriptions so spawn, rossa, morso and controllo are not anatomy.
  final base = entry.id.split('_variante_').first;
  final text =
      '${entry.id} ${entry.speciesNameIt} ${oculumMonsterPhysicalDescription(entry)}'
          .toLowerCase()
          .replaceAll('_', ' ')
          .replaceAll('occhio dei caduti', '');
  String pair(String it, String en) => english ? en : it;
  bool has(String pattern) => RegExp(pattern).hasMatch(text);
  // The confirmed target is under the larva, even with its red brood bar.
  // Explicit saved text and custom precisionBodyParts are resolved first.
  if (base == 'larva_bianca') {
    return pair(
      'Il ventre, sul lato inferiore esposto mentre striscia.',
      'The underside of its belly, exposed as it crawls.',
    );
  }
  if (base == 'larva_del_vespro' && english) {
    return 'It cannot use its veil in full light.';
  }
  // The summoned skull in the shadows is not part of the swordswoman.
  if (base == 'soul_fighter') {
    return pair(
      'Il fianco scoperto della spadaccina durante l’affondo.',
      'The swordswoman’s exposed flank as she lunges.',
    );
  }
  if (base == 'cavaliere_morto') {
    return pair(
      'La sfera di Oculum nascosta alla base della vita.',
      'The Oculum sphere hidden at the base of the waist.',
    );
  }
  if (base == 'pinepine') {
    return pair(
      'Una squama naturalmente più tenera fra le protezioni della pigna integra.',
      'A naturally softer scale among the plates of its intact pine-cone shell.',
    );
  }
  if (has(r'headless|decapitat|senza testa')) {
    return pair(
      'Il moncone del collo, dove la forza che muove il corpo rimane esposta.',
      'The neck stump, where the force animating the body is exposed.',
    );
  }
  if (has(r'\bpawn\b|meccanio|robot|automa(?!tic)|costrutto|golem')) {
    return pair(
      'La giuntura di manutenzione fra le piastre del corpo, scoperta durante il movimento.',
      'The maintenance joint between its body plates, exposed as it moves.',
    );
  }
  // These profiles previously matched "automa" in a rules sentence ending
  // in "automatica" or "automaticamente". Keep the same body + joint targets
  // for them and their saved variants, without giving them metal plates.
  if (text.contains('automatic')) {
    final organic = switch (base) {
      'weak_horror_lacrimante' => pair(
        'La giuntura sotto il corpo, tra le mani pallide che lo sorreggono.',
        'The joint beneath the body, between the pale hands holding it up.',
      ),
      'weak_horror_ciste' => pair(
        'La giuntura fra il corpo carnoso e la cartilagine, tesa prima dell’urto.',
        'The joint between flesh and cartilage, stretched just before impact.',
      ),
      'weak_horror_moscerino' => pair(
        'La giuntura sul fianco, scoperta quando il moscerino abbassa la proboscide.',
        'The joint on its flank, exposed as the gnat lowers its proboscis.',
      ),
      'weak_horror_portalanterna' => pair(
        'La giuntura fra la lanterna e la pelle dello sterno, visibile quando si apre lo sportello.',
        'The joint where the lantern meets the skin over the breastbone, visible when the hatch opens.',
      ),
      'weak_horror_mastino' => pair(
        'La giuntura della spalla sotto la pelle color cenere, esposta quando il mastino scatta.',
        'The shoulder joint beneath the ash-grey skin, exposed as the hound lunges.',
      ),
      'weak_horror_affamato' => pair(
        'La giuntura fra spalla e corpo, scoperta quando l’Affamato si allunga per graffiare.',
        'The joint between shoulder and torso, exposed as it reaches out to scratch.',
      ),
      'weak_horror_cucitore' => pair(
        'La giuntura sul fianco del fantoccio, dove il filo tiene insieme i lembi di stoffa.',
        'The seam on the puppet’s flank where the thread holds the cloth together.',
      ),
      'weak_horror_larva' => pair(
        'La giuntura fra il corpo morbido e la protezione ossea, esposta quando la larva si distende.',
        'The joint between the soft body and its bony covering, exposed as the larva stretches.',
      ),
      'weak_horror_sagrestano' => pair(
        'La giuntura sul fianco della tunica, dove si tendono le cuciture.',
        'The seam along the side of the tunic where the stitching pulls taut.',
      ),
      oculumSpineHedgehogId => pair(
        'La giuntura fra la pelle e la base degli aculei ossei, esposta quando il riccio li solleva.',
        'The joint where the bony spines meet the skin, exposed as the hedgehog raises them.',
      ),
      _ => null,
    };
    if (organic != null) return organic;
  }
  if (has(r'legno|albero|\brovo\b|radici|pianta|fungo')) {
    return pair(
      'Il nodo tenero alla base del corpo, dove si uniscono le fibre portanti.',
      'The soft knot at the base of the body where its supporting fibres meet.',
    );
  }
  if (has(r'slime|gelatina|melma|plomp|sanguisuga')) {
    return pair(
      'La parte centrale più densa del corpo, visibile quando si allunga per colpire.',
      'The denser centre of its body, visible when it stretches to strike.',
    );
  }
  if (has(r'ragno|vespa|falena|scarabeo|insetto|mantide|scorpione')) {
    return pair(
      'La membrana fra torace e addome, meno protetta mentre cambia direzione.',
      'The membrane between thorax and abdomen, exposed as it turns.',
    );
  }
  if (has(r'pesce|piranha|squalo|anguilla')) {
    return pair(
      'La fessura delle branchie, che si apre prima dello scatto.',
      'The gill slit, which opens before a sudden dart.',
    );
  }
  if (has(r'serpente|serpe|vipera')) {
    return pair(
      'Le scaglie più sottili sotto la gola, esposte quando solleva il capo.',
      'The thinner scales beneath its throat, exposed when it raises its head.',
    );
  }
  // Sharp and Sensimoss explicitly have four legs. Preserve their original
  // classification independently of the word “dorso”.
  if (base == 'sharp' ||
      base == 'sensimoss' ||
      has(
        r'mammuth|lupo|warg|cane|\b(?:orso|iena)\b|cinghiale|quadrupede|felino|leone|rinoceronte',
      )) {
    return pair(
      'La giuntura interna della zampa anteriore, scoperta durante l’affondo.',
      'The inner joint of a foreleg, exposed during a lunge.',
    );
  }
  if (has(r'incorpore|spettro|fantasma|spirito|wraith|ghost|\bombra\b')) {
    return pair(
      'Il punto in cui il contorno della sua presenza si raccoglie e rimane definito durante l’attacco.',
      'The spot where the outline of its presence gathers and stays defined during an attack.',
    );
  }
  if (has(r'elementale|fiamma compatta|acqua viva|risonanza viva')) {
    return pair(
      'Il centro di condensazione dell’elemento, esposto quando prepara la tecnica.',
      'The condensation centre of its element, exposed while preparing a technique.',
    );
  }
  if (has(
    r'\bali\b|alato|angelo|arpia|uccello|\brapace\b|grifone|drago|fata',
  )) {
    return pair(
      'L’attaccatura dell’ala, scoperta fra due battiti.',
      'The wing root, exposed between wingbeats.',
    );
  }
  if (has(r'corazz(?!are)|guscio|carapace|placca|conchiglia')) {
    return pair(
      'La giuntura fra le protezioni sul lato del corpo, esposta quando si volta.',
      'The joint between the side plates, exposed when it turns.',
    );
  }
  if (has(r'scheletro|teschio|\bossa\b|morto')) {
    return pair(
      'Le giunture che collegano le braccia al torace, meno solide delle ossa lunghe.',
      'The joints connecting the arms to the chest, weaker than the long bones.',
    );
  }
  if (has(
    r'\bumano|goblin|coboldo|gnoll|\b(?:orco|ogre|troll|gigante)\b|bandito|monaco|cavaliere|mago|demone|diavolo|vampiro|cultista|pellegrino',
  )) {
    return pair(
      'L’interno del gomito dell’arto con cui attacca, scoperto quando distende la presa.',
      'The inside of the attacking elbow, exposed when it extends its reach.',
    );
  }
  if (has(r'\bocchi(?:o)?\b')) {
    return pair(
      'Il bordo esposto dell’occhio mentre mette a fuoco il bersaglio.',
      'The exposed rim of the eye as it focuses on a target.',
    );
  }
  if (has(r'specchio|vetro|cristallo')) {
    return pair(
      'La crepa più sottile nel bordo del corpo, esposta quando ruota.',
      'The thinnest crack in the body rim, exposed when it rotates.',
    );
  }
  return pair(
    'La piega meno protetta del corpo, esposta quando cambia direzione per attaccare.',
    'The least protected fold in its body, exposed as it turns to attack.',
  );
}

const oculumOmbraIgnotaLegacyEyeIds = {'eyes_1', 'eyes_2'};
const oculumImbrytoadId = 'ciclo_rospo_gronde_marce';
const oculumImbrytoadThroatSacs = {'throat_sac_left', 'throat_sac_right'};

bool oculumIsImbrytoadSpitEffect(Object? id) =>
    '$id'.split('/').last.startsWith('${oculumImbrytoadId}_prima_forma_');

bool oculumHasDefaultOmbraIgnotaEye(MonsterBookEntry? entry) {
  if (entry == null || entry.id != 'ombra_ignota') return false;
  final custom = entry.encounterRules['precisionBodyParts'];
  return custom is! List || custom.isEmpty;
}

String oculumOmbraIgnotaEyePartId(String id) =>
    oculumOmbraIgnotaLegacyEyeIds.contains(id) ? 'eyes' : id;

/// Stable, separate hit locations. Saved Master anatomy overrides win.
List<Map<String, dynamic>> oculumMonsterPrecisionAnatomy(
  MonsterBookEntry entry, {
  bool solarFaceUncovered = false,
}) {
  final custom = entry.encounterRules['precisionBodyParts'];
  if (custom is List && custom.isNotEmpty) {
    return [
      for (final p in custom.whereType<Map>()) Map<String, dynamic>.from(p),
    ];
  }
  final pinepine =
      entry.id == 'pinepine' || entry.id.startsWith('pinepine_variante_');
  final fireShield = entry.id.split('_variante_').first == 'fire_shield';
  final rockShield = entry.id.split('_variante_').first == 'rock_shield';
  final runicGolem = entry.id.split('_variante_').first == 'golem_runico';
  final acidSapSpider =
      entry.id == 'habitat_foresta_elementale_ragno_della_linfa_acida';
  final canonicalBase = entry.id.split('_variante_').first;
  // Runycrick G: only this chosen base has confirmed individual limbs.
  // Saved precisionBodyParts above still wins; variants are not inferred.
  final reviewedPhysical = entry.id == 'base_postea_02'
      ? 'sei zampe meccaniche e due ali a membrana'
      : const {
    'custode_campana_cieca':
        'umanoide, due braccia, due gambe, testa a campana, senza occhi',
    'deadly_sins':
        'umanoide, testa con elmo chiuso senza occhi visibili, torace, due braccia, due gambe e due corna di ferro',
    'rascalume':
        'roditore quadrupede, testa, torace, quattro zampe, due occhi, due orecchie, una coda e vibrisse',
    'mirula':
        'salamandra quadrupede, testa, torace, quattro zampe, due occhi, una coda e branchie esterne',
    'colosso_prismarite':
        'colosso umanoide di pietra, testa senza occhi, torace, due braccia sulle nocche e due gambe',
    'habitat_nuvole_rocciose_golem_delle_ghiaie_orbitanti':
        'due braccia di pietra con dita lunghe, parte inferiore di vapore senza gambe',
    'ragno_putrido': 'ragno con otto occhi e otto zampe',
    'brumilio':
        'uccello, testa, becco, torace, due occhi, due ali, due zampe e una coda',
    'vendulo': 'quadrupede, testa, torace, quattro zampe e due occhi',
    'obliterated_devil':
        'umanoide, testa, torace, due braccia, due gambe, due occhi neri e due corna',
  }[canonicalBase];
  final reviewedCounts = entry.id == 'base_postea_02'
      ? const <String, int>{'legs': 6, 'wings': 2}
      : const <String, Map<String, int>>{
    'custode_campana_cieca': {'arms': 2, 'legs': 2, 'eyes': 0},
    'ciclope_del_fato': {'arms': 2, 'legs': 2, 'eyes': 1, 'wings': 2},
    'bunnys': {'legs': 4, 'eyes': 2, 'wings': 0, 'tail': 1},
    'deadly_sins': {'arms': 2, 'legs': 2, 'eyes': 0, 'horns': 2},
    'rascalume': {'legs': 4, 'eyes': 2, 'tail': 1},
    'mirula': {'legs': 4, 'eyes': 2, 'tail': 1},
    'colosso_prismarite': {'arms': 2, 'legs': 2, 'eyes': 0},
    'habitat_nuvole_rocciose_golem_delle_ghiaie_orbitanti': {'arms': 2},
    'ragno_putrido': {'eyes': 8, 'legs': 8},
    'brumilio': {'legs': 2, 'wings': 2, 'eyes': 2, 'tail': 1},
    'vendulo': {'legs': 4, 'eyes': 2},
    // The third, weak eye is a separately labelled forehead target below.
    'obliterated_devil': {'arms': 2, 'legs': 2, 'eyes': 2, 'horns': 2},
  }[canonicalBase];
  // Confirmed artwork supplies missing physical facts, never new powers or
  // weak points. An explicit saved anatomy above remains authoritative.
  final confirmedPhysical =
      reviewedPhysical ??
      (pinepine
          ? 'umanoide, due braccia, due gambe, testa e due occhi'
          : fireShield
          ? 'bipede, testa, due braccia, due zampe, due occhi e due corna'
          : rockShield
          ? 'gigante umanoide bipede, testa, due braccia e due gambe'
          : runicGolem
          ? 'costrutto umanoide, due braccia, due gambe, testa a calotta senza occhi'
          : switch (entry.id) {
              'aberrazione_oro_marmo_intermedia_solare' =>
                'bipede umanoide, due braccia, due gambe, testa a lamelle senza occhi visibili',
              'idra_base' => 'tre teste, quattro zampe e una coda',
              'snorlo_variante_corazzata' =>
                'umanoide, testa, quattro braccia, due gambe e due occhi',
              'habitat_demoniaco_regina_delle_gole_vulcaniche' =>
                'quattro zampe uncinate, due corna, due ali membranose',
              'habitat_sotterraneo_regina_delle_miniere_mute_variante_rituale' =>
                'sei zampe uncinate',
              final id when oculumRhinoStoneguardMonsterIds.contains(id) =>
                'quadrupede, quattro zampe, testa e un corno',
              'ciclope_non_morto' =>
                'umanoide, testa con un occhio centrale, torace, due braccia e due gambe',
              'inspired_sentinella_spirale' =>
                'costrutto con una lente centrale',
              'manichino_spada' || 'manichino_baghest' =>
                'umanoide, due braccia, due gambe e un occhio nella guardia della lama',
              'mostro_sabbia' =>
                'quadrupede, quattro zampe, due corna, testa e coda',
              'gigante_sabbia' =>
                'umanoide, due braccia, due gambe, due corna e coda',
              'costrutto_minore' =>
                'umanoide meccanico, due braccia, due gambe, due occhi',
              'funghetto_cappuccio_rosso' =>
                'umanoide fungino, due braccia, due gambe, testa, due occhi',
              'topino_avventuroso' =>
                'bipede umanoide, due braccia, due gambe, testa, due occhi, due orecchie e coda',
              'sharp' => 'quattro zampe, due occhi',
              'mosca_campana' => 'sei zampe, quattro ali, due occhi',
              'sciamano_malizioso' =>
                'umanoide ligneo, due braccia, due gambe, testa mascherata, senza occhi biologici',
              'mammuth_in_decomposizione' =>
                'quadrupede, quattro zampe, due occhi, due orecchie, una proboscide, due zanne e coda',
              'shadow_devil' => 'due corna, senza occhi',
              'mezzo_demone_cosciente' || 'mezzo_demone_massiccio' =>
                'umanoide, due braccia, due gambe, due corna e due occhi',
              'forest_demon' ||
              'baby_forest_demon' ||
              'forest_demon_errato' ||
              'baby_forest_demon_errato' =>
                'rettile quadrupede, quattro zampe, due occhi, tre corna e coda',
              'ciclo_forest_demon_blu' =>
                'rettile quadrupede, quattro zampe, due occhi, due corna e coda, senza ali',
              'famelico_oblio' =>
                'quadrupede, quattro zampe, due occhi, due corna, una coda',
              'saltalungo_maculato' =>
                'bipede, due braccia, due gambe, due occhi, due orecchie, una coda',
              'cloud_beast' =>
                'bipede lupino, due braccia, due gambe, due occhi, due orecchie, due corna, una coda',
              'laer' => 'umanoide, testa, due braccia, due gambe',
              'mostro_solare' =>
                'umanoide, testa, due braccia, due gambe, due occhi, un corno',
              'sciamano_malizioso_minore' =>
                'umanoide ligneo, testa, due braccia, due gambe, senza occhi biologici',
              'strana_presenza' =>
                'presenza umanoide, due braccia, due gambe, senza testa, senza occhi',
              'air_navigator' =>
                'testa, becco, due braccia, senza ali, senza gambe, senza zampe, vortice inferiore',
              'lupo_infernale_del_ghiaccio' =>
                'quadrupede, quattro zampe, testa, due occhi, due orecchie, una coda',
              _ => '',
            });
  final physical = entry.id.split('_variante_').first == 'cavaliere_morto'
      // The optional summoned woman is not a body part of the empty armour.
      ? 'armatura vuota umanoide, due braccia, due gambe, elmo chiuso senza occhi, sfera di Oculum nascosta alla base della vita'
      : '${oculumMonsterPhysicalDescription(entry)} $confirmedPhysical';
  final identity = '${entry.id} ${entry.speciesNameIt} $physical'.toLowerCase();
  final weak = entry.weakPointDescriptionIt.toLowerCase();
  bool has(String pattern) => RegExp(pattern).hasMatch(identity);
  final spherical = has(
    r'thunder_bot|observer.?s.?tear|obser_sunshine|torretta_oculum|slime|gelatina|melma|occhio_caduto|plomp',
  );
  final incorporeal =
      !pinepine &&
      has(r'incorporeo|incorporea|senza corpo|elementale|spettro|fantasma');
  final approvedQuadruped = const {
    'mostro_sabbia',
    'forest_demon',
    'baby_forest_demon',
    'forest_demon_errato',
    'baby_forest_demon_errato',
    'ciclo_forest_demon_blu',
    'famelico_oblio',
    ...oculumRhinoStoneguardMonsterIds,
  }.contains(entry.id);
  final humanoid =
      !spherical &&
      !incorporeal &&
      !approvedQuadruped &&
      has(
        r'umano|goblin|coboldo|gnoll|\borco\b|\bogre\b|troll|gigante|bandit|scostum|monaco|cavalier|mago|demone|diavolo|vampiro|scheletro|teschio|cultista|pellegrino|angelo|adoratore|feralis|manichino|pupazzo',
      );
  final quadruped =
      !spherical &&
      has(
        r'\b(?:quadrupede|mammuth|lupo|warg|cane|orso|cinghiale|iena|felino|leone|rinoceronte|grifone|drago|basilisco)\b',
      );
  final parts = <Map<String, dynamic>>[];
  const numbers = {
    'un': 1,
    'uno': 1,
    'una': 1,
    'due': 2,
    'tre': 3,
    'quattro': 4,
    'cinque': 5,
    'sei': 6,
    'sette': 7,
    'otto': 8,
    'nove': 9,
    'dieci': 10,
  };
  int count(String noun, int fallback) {
    // Do not count the same limbs twice when the description already contains
    // a number and the approved-art facts repeat it.
    final canonicalCounts =
        reviewedCounts ??
        (pinepine
            ? {'arms': 2, 'legs': 2, 'eyes': 2}
            : fireShield
            ? {'arms': 2, 'legs': 2, 'eyes': 2, 'horns': 2}
            : rockShield
            ? {'arms': 2, 'legs': 2}
            : runicGolem
            ? {'arms': 2, 'legs': 2, 'eyes': 0}
            : switch (entry.id) {
                'snorlo_variante_corazzata' => {
                  'arms': 4,
                  'legs': 2,
                  'eyes': 2,
                },
                'habitat_foresta_elementale_ragno_della_linfa_acida' => {
                  'legs': 8,
                },
                'habitat_sotterraneo_regina_delle_miniere_mute_variante_rituale' =>
                  {'legs': 6},
                final id when oculumRhinoStoneguardMonsterIds.contains(id) => {
                  'arms': 0,
                  'legs': 4,
                  'horns': 1,
                },
                'ciclope_non_morto' => {'arms': 2, 'legs': 2, 'eyes': 1},
                'inspired_sentinella_spirale' => {'eyes': 1},
                'manichino_spada' ||
                'manichino_baghest' => {'arms': 2, 'legs': 2, 'eyes': 1},
                'mostro_sabbia' => {'legs': 4, 'eyes': 2, 'horns': 2},
                'gigante_sabbia' => {
                  'arms': 2,
                  'legs': 2,
                  'eyes': 2,
                  'horns': 2,
                },
                'costrutto_minore' ||
                'funghetto_cappuccio_rosso' ||
                'topino_avventuroso' => {'arms': 2, 'legs': 2, 'eyes': 2},
                'sharp' => {'legs': 4, 'eyes': 2},
                'mosca_campana' => {'legs': 6, 'wings': 4, 'eyes': 2},
                'sciamano_malizioso' => {'arms': 2, 'legs': 2},
                'mammuth_in_decomposizione' => {'legs': 4, 'eyes': 2},
                'shadow_devil' => {'horns': 2},
                'mezzo_demone_cosciente' || 'mezzo_demone_massiccio' => {
                  'arms': 2,
                  'legs': 2,
                  'eyes': 2,
                  'horns': 2,
                },
                'nuvola_in_bottiglia' => {'eyes': 1},
                'forest_demon' ||
                'baby_forest_demon' ||
                'forest_demon_errato' ||
                'baby_forest_demon_errato' => {
                  'legs': 4,
                  'eyes': 2,
                  'horns': 3,
                  'tail': 1,
                },
                'ciclo_forest_demon_blu' => {'legs': 4, 'eyes': 2, 'horns': 2},
                'famelico_oblio' => {
                  'legs': 4,
                  'eyes': 2,
                  'horns': 2,
                  'tail': 1,
                },
                'saltalungo_maculato' => {
                  'arms': 2,
                  'legs': 2,
                  'eyes': 2,
                  'tail': 1,
                },
                'cloud_beast' => {
                  'arms': 2,
                  'legs': 2,
                  'eyes': 2,
                  'horns': 2,
                  'tail': 1,
                },
                'laer' || 'sciamano_malizioso_minore' => {'arms': 2, 'legs': 2},
                'mostro_solare' => {
                  'arms': 2,
                  'legs': 2,
                  'eyes': 2,
                  'horns': 1,
                },
                'strana_presenza' => {'arms': 2, 'legs': 2},
                'air_navigator' => {'arms': 2},
                'lupo_infernale_del_ghiaccio' => {
                  'legs': 4,
                  'eyes': 2,
                  'tail': 1,
                },
                _ => <String, int>{},
              });
    final group = switch (noun) {
      'braccia|braccio' => 'arms',
      'gambe|zampe' => 'legs',
      'occhi|occhio|lenti|lente' => 'eyes',
      'ali' => 'wings',
      'corna|corno' => 'horns',
      'code|coda' => 'tail',
      _ => noun,
    };
    if (canonicalCounts.containsKey(group)) return canonicalCounts[group]!;
    final pattern = RegExp(
      '\\b(\\d+|${numbers.keys.join('|')})\\s+(?:(coppie|coppia|paia|paio)\\s+di\\s+)?(?:piccol[ei]\\s+|grand[ei]\\s+|lunghe\\s+|corte\\s+|principali\\s+|posteriori\\s+|anteriori\\s+)?(?:$noun)\\b',
    );
    final matches = pattern.allMatches(physical).toList();
    if (matches.isEmpty) return fallback;
    return matches
        .fold<int>(
          0,
          (n, m) =>
              n +
              (numbers[m[1]] ?? int.tryParse(m[1]!) ?? fallback) *
                  (m[2] == null ? 1 : 2),
        )
        .clamp(1, 12)
        .toInt();
  }

  void add(String id, String label, String group, bool vulnerable) {
    if (parts.any((p) => p['id'] == id)) return;
    parts.add({
      'id': id,
      'label': label,
      'group': group,
      'weak': vulnerable,
      'penalty': 0,
    });
  }

  void group(
    String id,
    String singular,
    String plural,
    int n,
    String weakPattern,
  ) {
    final vulnerable = RegExp(weakPattern).hasMatch(weak);
    for (var i = 0; i < n; i++) {
      final side = i.isEven ? 'destro' : 'sinistro';
      final feminine =
          id == 'wings' ||
          id == 'gills' ||
          id == 'legs' ||
          id == 'tail' ||
          id == 'head' ||
          id == 'hands';
      final sideLabel = feminine ? (i.isEven ? 'destra' : 'sinistra') : side;
      final pair = n <= 2
          ? ''
          : n == 4
          ? (id == 'legs'
                ? (i < 2 ? ' anteriore' : ' posteriore')
                : (i < 2 ? ' superiore' : ' inferiore'))
          : ' · coppia ${i ~/ 2 + 1}';
      add(
        n == 1 ? id : '${id}_${i + 1}',
        n == 1 ? singular : '$singular $sideLabel$pair',
        id,
        vulnerable,
      );
      if (n > 1) {
        parts.last['side'] = i.isEven ? 'right' : 'left';
        parts.last['sideIndex'] = i ~/ 2 + 1;
      }
    }
  }

  add(
    'body',
    'Corpo',
    'body',
    RegExp(
      r'piega|fianco|pelle|corpo|contorno|condensazione|parte centrale',
    ).hasMatch(weak),
  );
  if (entry.id == 'idra_base') {
    add('head_1', 'Testa destra', 'head', false);
    add('head_2', 'Testa sinistra', 'head', false);
    add('head_3', 'Testa centrale', 'head', false);
  } else if (entry.id != 'mosca_campana' &&
      !spherical &&
      !has(r'headless|decapitat|senza testa|nessuna testa') &&
      (humanoid ||
          quadruped ||
          has(
            r'testa|cranio|muso|becco|insetto|ragno|vespa|falena|coniglio|nuvi|bringi',
          ))) {
    group(
      'head',
      'Testa',
      'Teste',
      count('teste|testa', 1),
      r'testa|cranio|gola|mascella|collo',
    );
  }
  if (entry.id == 'ombra_ignota') {
    group('eyes', 'Occhio', 'Occhi', 1, r'occhi|occhio|lente|pupilla');
  } else if (!has(
        r'\b(?:senza occhi|nessun occhio|non (?:ha|hanno|possiede|possiedono|presenta|presentano) (?:gli |alcun[io]? )?occhi(?:o)?|priv[oaie] di occhi)\b',
      ) &&
      has(r'occhi|occhio|lenti|lente|pupilla')) {
    group(
      'eyes',
      switch (entry.id) {
        'ciclope_non_morto' => 'Occhio centrale',
        'inspired_sentinella_spirale' => 'Lente centrale',
        _ => has(r'lenti|lente') ? 'Lente' : 'Occhio',
      },
      'Occhi',
      count(
        'occhi|occhio|lenti|lente',
        has(r'occhio inciso|occhio centrale|singolo occhio|una sola lente')
            ? 1
            : 2,
      ),
      r'occhi|occhio|lente|pupilla',
    );
  }
  if (!spherical &&
      !approvedQuadruped &&
      (humanoid || has(r'\bbraccia\b|\bbraccio\b'))) {
    group(
      'arms',
      'Braccio',
      'Braccia',
      count('braccia|braccio', 2),
      r'\b(?:braccia|braccio|gomito|polso|mani|mano|arto)\b',
    );
  }
  if (!spherical &&
      (!incorporeal || acidSapSpider) &&
      !has(r'senza gambe|senza zampe|una sola ruota') &&
      (humanoid ||
          quadruped ||
          has(
            r'gambe|zampe|ragno|scorpione|insetto|vespa|scarabeo|falena|mantide',
          ))) {
    group(
      'legs',
      humanoid ? 'Gamba' : 'Zampa',
      'Zampe',
      count(
        'gambe|zampe',
        has(r'ragno|scorpione')
            ? 8
            : has(r'vespa|insetto|scarabeo|falena|mantide')
            ? 6
            : quadruped
            ? 4
            : 2,
      ),
      r'gambe|zampa|zampe|ginocchi|piede|piedi',
    );
  }
  if (!spherical &&
      !has(r'senza ali|non ha ali|non hanno ali|nessuna ala|priv[oa] di ali') &&
      (has(
            r'\b(?:ali|alato|alata)\b|arpia|uccello|rapace|angelo|grifone|drago|fata|falena|vespa',
          ) ||
          RegExp(r'\b(?:ala|ali|alare|alari)\b').hasMatch(weak))) {
    group(
      'wings',
      'Ala',
      'Ali',
      count('ali', entry.id.startsWith('nuvi') ? 4 : 2),
      r'\b(?:ala|ali|alare|alari|piume)\b',
    );
  }
  if (!spherical && has(r'\bcoda\b|\bcode\b')) {
    group('tail', 'Coda', 'Code', count('code|coda', 1), r'coda|code');
  }
  if (RegExp(r'\bcorna\b|\bcorno\b').hasMatch(confirmedPhysical)) {
    group('horns', 'Corno', 'Corna', count('corna|corno', 2), r'corna|corno');
  }
  if (const {
        'topino_avventuroso',
        'ogle',
        'saltalungo_maculato',
        'cloud_beast',
        'lupo_infernale_del_ghiaccio',
      }.contains(entry.id) ||
      const {
        'bunnys',
        'ciclope_del_fato',
        'rascalume',
        oculumMutantRatId,
      }.contains(canonicalBase)) {
    group('ears', 'Orecchio', 'Orecchie', 2, r'orecchio|orecchie');
  }
  if (entry.id == 'funghetto_cappuccio_rosso') {
    add('cap', 'Cappello fungino', 'cap', false);
  }
  if (entry.id == 'mammuth_in_decomposizione') {
    group('ears', 'Orecchio', 'Orecchie', 2, r'orecchio|orecchie');
    group('tusks', 'Zanna', 'Zanne', 2, r'zanna|zanne');
    for (final part in parts.where((p) => p['group'] == 'tusks')) {
      part['material'] = 'bone';
    }
    add('trunk', 'Proboscide', 'trunk', weak.contains('proboscide'));
    parts.last['material'] = 'flesh';
  }
  if (canonicalBase == 'custode_campana_cieca') {
    for (final part in parts) {
      part['material'] = 'metal';
      if (part['group'] == 'head') part['label'] = 'Campana-testa';
    }
  }
  if (entry.id == 'il_doppione') {
    add('crest', 'Corona di lembi', 'crest', true);
    parts.firstWhere((p) => p['id'] == 'body')['weak'] = false;
  }
  if (entry.id == 'laer') {
    add('joint', 'Giunture dell’armatura', 'joint', true);
    for (final part in parts) {
      part['material'] = const {'mask', 'joint'}.contains(part['group'])
          ? 'metal'
          : 'flesh';
    }
  }
  if (entry.id == 'sciamano_malizioso_minore') {
    parts.removeWhere((part) => part['group'] == 'mask');
    for (final part in parts) {
      part['material'] = 'wood';
      part['weak'] = part['group'] == 'head';
    }
  }
  if (entry.id == 'strana_presenza') {
    add('suspended_point', 'Punto sospeso nella corona', 'sensor', true);
    for (final part in parts) {
      part['material'] = 'spectral';
      part['weak'] = part['id'] == 'suspended_point';
    }
  }
  if (entry.id == 'air_navigator') {
    for (final part in parts) {
      part['material'] = 'flesh';
    }
    add('lower_vortex', 'Vortice inferiore', 'vortex', false);
    parts.last['material'] = 'spectral';
  }
  if (entry.id == 'aberrazione_oro_marmo_intermedia_solare') {
    // The shoulder joint is the vulnerability, rather than the whole arm.
    for (final part in parts.where((part) => part['group'] == 'arms')) {
      part['weak'] = false;
    }
  }
  if (entry.id.startsWith('aberrazione_metallica_')) {
    for (final part in parts.where((p) => p['group'] == 'head')) {
      part['weak'] = false;
    }
    add('joint', 'Giunti d’oro del collo', 'joint', true);
    parts.last['material'] = 'metal';
  }
  if (entry.id == 'nuvola_in_bottiglia') {
    group('hands', 'Mano vaporosa', 'Mani', 2, r'mani|mano');
    group('receivers', 'Ricevitore di fulmini', 'Ricevitori', 2, r'ricevitor');
    for (final part in parts.where((p) => p['group'] == 'receivers')) {
      part['material'] = 'metal';
    }
    add('bottle', 'Bottiglia', 'bottle', true);
    parts.last['material'] = 'glass';
  }
  const details = [
    ('torso', 'Torace', r'petto|torace|costole'),
    ('belly', 'Ventre', r'pancia|ventre|addome'),
    ('core', 'Nucleo', r'nucleo|core'),
    ('heart', 'Cuore', r'cuore'),
    ('mask', 'Maschera', r'maschera'),
    ('antennae', 'Antenne', r'antenne|antenna'),
    ('gills', 'Branchie', r'branchie'),
    ('root', 'Nodo delle radici', r'radici|nodo tenero|fibre portanti'),
    ('runes', 'Rune esposte', r'rune esposte|nodo runico'),
    ('joint', 'Giuntura', r'giuntur[ae]|cernier[ae]|giunto equatoriale'),
    ('wound', 'Ferita aperta', r'ferite aperte|ferita aperta'),
    ('sensor', 'Nodo sensoriale', r'nodo sensoriale'),
    ('sac', 'Sacca', r'sacca'),
    ('rim', 'Bordo', r'bordo|crepa'),
    ('fold', 'Piega del corpo', r'piega|pieghe'),
    ('whiskers', 'Vibrisse', r'baffi|vibrisse'),
  ];
  for (final d in details) {
    final detail = RegExp('\\b(?:${d.$3})\\b');
    if (entry.id == 'piranha_mortale' && d.$1 == 'gills') {
      group('gills', 'Branchia', 'Branchie', 2, r'branchie');
      continue;
    }
    // Living among roots does not give an animal roots of its own. Keep
    // bodily roots and authored root weak points, and preserve saved anatomy
    // through the explicit override at the beginning of this function.
    if (d.$1 == 'root' &&
        !detail.hasMatch(weak) &&
        !RegExp(
          r'\b(?:corpo|pianta|tronco|arti|gambe|braccia|piedi|zampe|muschio)\b[^.!?;]*\bradici\b',
        ).hasMatch(physical)) {
      continue;
    }
    if (detail.hasMatch('$physical $weak')) {
      add(d.$1, d.$2, d.$1, detail.hasMatch(weak));
    }
  }
  if (canonicalBase == 'deadly_sins') {
    if (weak ==
        'la catena che collega il polso alla lama quando cambia forma.') {
      for (final part in parts) {
        part['weak'] = false;
      }
    }
    add(
      'weapon_chain',
      'Catena fra polso e lama',
      'chain',
      RegExp(r'\bcatena\b').hasMatch(weak),
    );
    parts.last['material'] = 'metal';
  }
  if (canonicalBase == 'colosso_prismarite') {
    for (final part in parts) {
      part['material'] = 'stone';
    }
  }
  if (canonicalBase == 'vendulo' &&
      weak == 'la pelle tenera sotto le due placche del muso.') {
    for (final part in parts) {
      part['weak'] = false;
    }
    add('facial_skin', 'Pelle sotto le placche del muso', 'skin', true);
    parts.last['material'] = 'flesh';
  }
  if (canonicalBase == 'obliterated_devil') {
    final thirdWeak = RegExp(r'\bterzo occhio\b').hasMatch(weak);
    if (weak ==
        'il margine chiaro attorno al terzo occhio, visibile durante la preparazione della sfera.') {
      for (final part in parts) {
        part['weak'] = false;
      }
    }
    add('third_eye', 'Terzo occhio sulla fronte', 'eyes', thirdWeak);
    parts.last['material'] = 'flesh';
  }
  const exactCoreWeakPoints = {
    'costrutto_prismatico': 'il nucleo prismatico nel torace.',
    'rock_cloud_golem':
        'il nucleo incassato al centro del petto, dietro la fascia di vapore.',
    'golem_runico':
        'il nucleo runico dietro le incisioni convergenti al centro del petto, mirabile soltanto dopo aver rotto le piastre frontali.',
  };
  if (weak == exactCoreWeakPoints[canonicalBase]) {
    for (final part in parts) {
      part['weak'] = part['id'] == 'core';
    }
  }
  if (canonicalBase == 'brumilio' &&
      weak == 'il petto, esposto fra due battiti d’ala.') {
    for (final part in parts) {
      part['weak'] = part['id'] == 'torso';
    }
  }
  if (canonicalBase == 'rock_shield' &&
      weak == 'le ferite aperte e la pelle sotto la pancia, tra le zampe.') {
    for (final part in parts) {
      part['weak'] = const {'belly', 'wound'}.contains(part['id']);
    }
  }
  if (canonicalBase == 'pupazzo_artigliato' &&
      weak ==
          'le molle sono visibili tra i segmenti delle gambe mentre le comprime.') {
    for (final part in parts) {
      part['weak'] = false;
    }
    add('leg_springs', 'Molle fra i segmenti delle gambe', 'joint', true);
    parts.last['material'] = 'metal';
  }
  if (canonicalBase == 'goblin_kamikaze' &&
      weak ==
          'l’innesco centrale sul ventre, da cui partono le micce verso le cariche laterali.') {
    final trigger = parts.where((p) => p['id'] == 'belly').firstOrNull;
    if (trigger != null) {
      trigger['label'] = 'Innesco centrale sul ventre';
    }
  }
  if (entry.id.split('_variante_').first == 'cavaliere_morto') {
    final sphereWeak = RegExp(r'sfera|sphere').hasMatch(weak);
    add('core', 'Sfera di Oculum alla base della vita', 'core', sphereWeak);
    for (final part in parts) {
      if (sphereWeak) part['weak'] = part['id'] == 'core';
      if (part['group'] == 'head') part['label'] = 'Elmo dell’armatura';
      part['material'] = part['id'] == 'core' ? 'oculum' : 'metal';
    }
  }
  if (pinepine) {
    add('soft_scale', 'Squama tenera', 'scale', true);
    parts.last['material'] = 'wood';
  }
  if (entry.id == 'il_doppione') {
    for (final part in parts) {
      part['weak'] = part['id'] == 'crest';
    }
  }
  if (const {
    'guardia_solare',
    'guardia_solare_elite',
    'guardiano_solare',
  }.contains(entry.id)) {
    // Lusier and Erik are confirmed personal exceptions to the full helmet.
    parts.removeWhere((p) => p['group'] == 'eyes');
    if (solarFaceUncovered) {
      group('eyes', 'Occhio', 'Occhi', 2, r'occhi|occhio');
    } else {
      add('helmet_visor', 'Visiera dell’elmo solare', 'sensor', false);
      parts.last['material'] = 'metal';
      for (final part in parts) {
        part['weak'] = false;
      }
      switch (entry.id) {
        case 'guardia_solare':
          add('shield_side_flank', 'Fianco sotto lo scudo', 'flank', true);
        case 'guardia_solare_elite':
          add('inner_elbow', 'Giuntura interna del gomito', 'joint', true);
        case 'guardiano_solare':
          add('rear_knee', 'Giuntura posteriore del ginocchio', 'joint', true);
      }
    }
  }
  if (entry.id == 'gigante_sabbia') {
    // Its only confirmed vulnerabilities are elemental, not an exposed core.
    parts.removeWhere(
      (p) => const {'core', 'heart', 'wound'}.contains(p['group']),
    );
    for (final part in parts) {
      part['weak'] = false;
    }
  }
  if (oculumFateCoreReflects(entry, 'fairy_core')) {
    parts.removeWhere((p) => p['group'] == 'core');
    add('fairy_core', 'Nucleo con fata', 'core', false);
    parts.last['reflectAttack'] = true;
  }
  if (entry.id == oculumImbrytoadId) {
    for (final part in parts) {
      part['weak'] = false;
    }
    parts.addAll([
      for (final (id, label) in const [
        ('throat_sac_left', 'Sacca sinistra della gola'),
        ('throat_sac_right', 'Sacca destra della gola'),
      ])
        {
          'id': id,
          'label': label,
          'group': 'throat_sacs',
          'penalty': 0,
          'weak': true,
        },
    ]);
  }
  return parts;
}
