part of '../../main.dart';

bool oculumRiteHasEmblem(Iterable<CharacterArt> arts) =>
    arts.any((a) => a.tipo == 'Emblem Art' && a.sbloccata);
bool oculumRiteIsIllness(CharacterArt art) => art.riteKind == 'illness';

/// The family roll is independent of origin, level, element and the number
/// of available techniques. Old drafts never roll a family when reopened.
enum OculumRiteFamily {
  oculum(25, 'Oculum Art', 'Tre Skill e un Open legati al tuo elemento.'),
  martial(
    16,
    'Martial Art',
    'Tecniche fisiche elementali. Oculum passa a zero e ricevi 1d10 + 2 punti liberi.',
  ),
  eyes(
    15,
    'Oculum Art · Occhi diversi',
    'Scegli una sola delle tre Skill da un altro elemento. L’Open resta del primo occhio.',
  ),
  grimoire(
    10,
    'Grimorio',
    'Sei pagine. Le prime tre contengono le tue tecniche iniziali. Puoi sostituirle con quelle delle tue Art.',
  ),
  rune(
    10,
    'Rune Art',
    'Una parola per sezione e Intensità II già disponibile. Puoi modificare la formula appena creata.',
  ),
  illness(
    10,
    'Illness Art',
    'Usala fin da subito. Per ogni Follia che spendi copri 4 Oculum. Puoi anche pagare il costo normale.',
  ),
  emblem(
    6,
    'Emblem Art',
    'Ogni 3 turni tuoi completati guadagni 1 Iniziativa fino a fine Fight. Ogni 6 recuperi Vita e Oculum entro i massimi.',
  ),
  defiled(
    5,
    'Defiled Art',
    'Cinque evoluzioni ai livelli 0, 3, 6, 15 e 20. Completa le tre Skill per aprire l’Open con ricarica propria.',
  ),
  tricked(
    3,
    'Grimorio truccato',
    'Tre pagine tue e tre riservate alle ultime tecniche viste dagli avversari. I costi e le ricariche rimangono validi.',
  );

  const OculumRiteFamily(this.weight, this.label, this.guide);
  final int weight;
  final String label, guide;
  bool get isBook => this == grimoire || this == tricked;
}

OculumRiteFamily oculumRiteFamilyForRoll(int roll) {
  RangeError.checkValueInInterval(roll, 1, 100, 'roll');
  var bound = 0;
  for (final f in OculumRiteFamily.values) {
    bound += f.weight;
    if (roll <= bound) return f;
  }
  throw StateError('Distribuzione incompleta del Rito');
}

// Order follows the three paths of each origin. A background influences
// suggestions, never the freedom to learn an unusual element.
const _riteAffinities = <String, List<String>>{
  'contatto_naturale': ['cura', 'natura', 'radice'],
  'povero_citta': ['metallo', 'vento', 'fuoco'],
  'benestante': ['solare', 'cristallo', 'benedizione'],
  'umano_postea': ['roccia', 'postea', 'cura'],
  'bocciolo_angelico': ['angelico', 'sonoro', 'metallo'],
  'nobile_decaduto': ['psichico', 'sonoro', 'oscuro'],
  'servitore_del_sole': ['solare', 'contundente', 'vento'],
  'studioso_delle_rune': ['magia', 'sacro', 'tempo'],
  'medico_errante': ['cura', 'pianta', 'sangue'],
  'cresciuto_nella_criminalita': ['taglio', 'veleno', 'oscuro'],
  'ex_prigioniero': ['roccia', 'acqua', 'psichico'],
  'voce_dei_condotti': ['vapium', 'sonoro', 'tecnologia'],
  'figlio_della_luna': ['metallo', 'lunare', 'spirituale'],
  'orfano_del_fato': ['energia', 'stella', 'sogno'],
  'figlio_della_guerra': ['vento', 'fuoco', 'benedizione'],
  'figlio_della_forgia': ['spirituale', 'lava', 'metallo'],
  'artigiano_di_postea': ['tecnologia', 'plasma', 'postea'],
  'mazziere_del_sole': ['solare', 'tempo', 'caos'],
  'custode_di_un_santuario': ['sonoro', 'cura', 'sacro'],
  'cercatore_di_forzieri': ['terra', 'nuvola', 'cristallo'],
  'esploratore_dei_regni': ['acqua', 'gelo', 'spazio'],
  'nato_fra_i_mostri': ['bestiale', 'pianta', 'acqua'],
  'eremita_elementale': ['natura', 'radice', 'fulmine'],
  'evocatore_di_anime': ['necrotico', 'osso', 'spirituale'],
  'sopravvissuto_all_oblio': ['vuoto', 'spazio', 'sogno'],
  'cacciatore_di_creature': ['perforante', 'gelo', 'bestiale'],
  'mercante_delle_microrealta': ['cristallo', 'spazio', 'gravita'],
  'sopravvissuto_alla_corruzione': ['cura', 'corrotto', 'benedizione'],
  'maschera_di_zucchero': ['slime', 'caos', 'cristallo'],
};

String oculumRiteAffinity(String id, [String path = '']) {
  final list = _riteAffinities[id];
  if (list == null) return 'acqua';
  final paths = oculumStarterBackgrounds
      .where((b) => b.id == id)
      .firstOrNull
      ?.percorsi;
  return list[(paths?.indexOf(path) ?? 0).clamp(0, 2)];
}

const _riteOriginsByElement = {
  'fuoco': 'flame',
  'lava': 'flame',
  'cenere': 'flame',
  'esplosivo': 'flame',
  'plasma': 'flame',
  'acqua': 'aqua',
  'gelo': 'aqua',
  'slime': 'aqua',
  'vapium': 'aqua',
  'roccia': 'stone',
  'terra': 'stone',
  'metallo': 'stone',
  'cristallo': 'stone',
  'postea': 'stone',
  'sonoro': 'wind',
  'vento': 'wind',
  'fulmine': 'wind',
  'nuvola': 'wind',
  'lunare': 'lunar',
  'stella': 'lunar',
  'tempo': 'lunar',
  'sogno': 'mind',
  'psichico': 'mind',
  'spirituale': 'mind',
  'magia': 'mind',
  'oscuro': 'shadow',
  'corrotto': 'shadow',
  'veleno': 'shadow',
  'vuoto': 'shadow',
};

List<String> _riteRuneWords(String element, int path) {
  final healing = const {
    'cura',
    'pianta',
    'natura',
    'benedizione',
    'sangue',
    'sacro',
  }.contains(element);
  return [
    'target_self_ally',
    if (healing)
      'verb_mend'
    else
      const ['verb_ward', 'verb_fortify', 'verb_purge'][path],
    'aspect_${_riteOriginsByElement[element] ?? "vital"}',
    'mod_pulse',
    'intensity_ii',
    'duration_1_action',
    if (healing)
      'trigger_below_half_hp'
    else
      const [
        'trigger_on_hit',
        'trigger_below_half_hp',
        'trigger_on_crit',
      ][path],
  ];
}

final class OculumRitePath {
  OculumRitePath({
    required this.family,
    required this.element,
    required this.school,
    this.secondary = '',
    this.foreignSlot = 2,
    this.secondSchool = 0,
  }) {
    if (!oculumRiteElements.contains(element)) {
      throw ArgumentError.value(element, 'element');
    }
    RangeError.checkValueInInterval(school, 0, 2, 'school');
    RangeError.checkValueInInterval(secondSchool, 0, 2, 'secondSchool');
    RangeError.checkValueInInterval(foreignSlot, 0, 2, 'foreignSlot');
    if (family == OculumRiteFamily.eyes &&
        (secondary == element || !oculumRiteElements.contains(secondary))) {
      throw ArgumentError.value(secondary, 'secondary');
    }
  }
  final OculumRiteFamily family;
  final String element, secondary;
  final int school, secondSchool, foreignSlot;
  bool get martial => family == OculumRiteFamily.martial;
  bool get mixed => family == OculumRiteFamily.eyes;

  static List<_RiteSchool> _schools(String element, bool martial) =>
      _riteSchools[element]!
          .where((sch) => sch.martial == martial)
          .toList(growable: false);
  _RiteSchool get _primary => _schools(element, martial)[school];
  String get schoolName => _primary.name;
  String get artName => family.isBook || family == OculumRiteFamily.rune
      ? family.label
      : schoolName;
  List<String> get words => family == OculumRiteFamily.rune
      ? _riteRuneWords(element, school)
      : const [];

  Map<String, dynamic> toJson() => {
    'version': 1,
    'family': family.name,
    'element': element,
    'school': school,
    if (mixed) ...{
      'secondary': secondary,
      'secondSchool': secondSchool,
      'slot': foreignSlot,
    },
  };

  static OculumRitePath? read(Object? data) {
    if (data is! Map || data['version'] != 1) return null;
    final f = OculumRiteFamily.values
        .where((f) => f.name == data['family'])
        .firstOrNull;
    final e = data['element'], second = data['secondary'], s = data['school'];
    bool ok(dynamic n) => n is int && n >= 0 && n <= 2;
    if (f == null ||
        e is! String ||
        !oculumRiteElements.contains(e) ||
        !ok(s)) {
      return null;
    }
    final mixed = f == OculumRiteFamily.eyes;
    if (mixed &&
        (second is! String ||
            !oculumRiteElements.contains(second) ||
            second == e ||
            !ok(data['slot']) ||
            !ok(data['secondSchool']))) {
      return null;
    }
    return OculumRitePath(
      family: f,
      element: e,
      school: s as int,
      secondary: mixed ? second as String : '',
      foreignSlot: mixed ? data['slot'] as int : 2,
      secondSchool: mixed ? data['secondSchool'] as int : 0,
    );
  }

  /// Materialise a fresh copy. Never keep mutable effects, page pointers,
  /// current resources or cooldowns on a shared template.
  CharacterArt art() {
    var a = _primary.build(element);
    if (family == OculumRiteFamily.emblem ||
        family == OculumRiteFamily.defiled) {
      a = oculumRiteEvolve(a, defiled: family == OculumRiteFamily.defiled);
      a.tipo = family.label;
      if (family == OculumRiteFamily.emblem) a.hasIntegrity = false;
    } else if (mixed) {
      final other = _schools(secondary, false)[secondSchool].build(secondary);
      a.skills[foreignSlot] = other.skills[foreignSlot];
      a.occhiCoinvolti = 'Entrambi';
      a.descrizione =
          '${a.descrizione}\nSecondo occhio · ${oculumElementDisplayIt(secondary)} · ${other.skills[foreignSlot].nome}';
    } else if (family == OculumRiteFamily.illness) {
      a.tipo = family.label;
    } else if (family == OculumRiteFamily.rune) {
      final formula = words;
      a = CharacterArt(
        nome: family.label,
        tipo: family.label,
        descrizione:
            '${a.nome} · ${a.descrizione}\n$oculumRuneBookCreativeGuide',
        skills: a.skills,
        runeWordsKnown: <String>{...runeArtBaseWordIds, ...formula}.toList(),
        runeQuickWordIds: formula,
        runeQuickWordIdsSlot2: formula,
        openName: a.openName,
        openDescription: a.openDescription,
        openDescriptionType: a.openDescriptionType,
        openDescriptionEffects: a.openDescriptionEffects,
        openBuff: a.openBuff,
        openBuffType: a.openBuffType,
        openBuffEffects: a.openBuffEffects,
        openSkill: a.openSkill,
        openSkillType: a.openSkillType,
        openSkillEffects: a.openSkillEffects,
        openSkillCooldown: a.openSkillCooldown,
      );
    } else if (family.isBook) {
      final book = oculumRiteGrimoire(
        tricked: family == OculumRiteFamily.tricked,
      );
      // The starting school belongs to the reader. Its three spells occupy
      // three of the six pages by reference and cannot be used a second time.
      book.skills = a.skills;
      book.descrizione = '${book.descrizione}\nScuola iniziale · ${a.nome}';
      for (final (i, skill) in book.skills.indexed) {
        book.riteGrimoire!._pages[i] = _RitePage.own(book, skill);
      }
      a = book;
    }
    a.riteKind = family.name;
    return a;
  }
}

OculumRitePath oculumRollRite(
  Random random, {
  String backgroundId = '',
  String path = '',
  String? element,
}) {
  final family = oculumRiteFamilyForRoll(random.nextInt(100) + 1);
  final affinities = _riteAffinities[backgroundId] ?? const [];
  final suggested = oculumRiteAffinity(backgroundId, path);
  final chosen =
      element ??
      (affinities.isEmpty || random.nextInt(10) >= 7
          ? oculumRiteElements[random.nextInt(oculumRiteElements.length)]
          : random.nextBool()
          ? suggested
          : affinities[random.nextInt(affinities.length)]);
  final alternatives = oculumRiteElements.where((i) => i != chosen).toList();
  return OculumRitePath(
    family: family,
    element: chosen,
    school: random.nextInt(3),
    secondary: family == OculumRiteFamily.eyes
        ? alternatives[random.nextInt(alternatives.length)]
        : '',
    secondSchool: family == OculumRiteFamily.eyes ? random.nextInt(3) : 0,
    foreignSlot: family == OculumRiteFamily.eyes ? random.nextInt(3) : 2,
  );
}
