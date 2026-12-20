part of '../../main.dart';

// L'edizione appartiene al singolo PG. Non inferirla da titolo, livello o Art.
bool oculusIsV2(Object? value) => value is Map && value['rulesEdition'] == 2;

Object? _oculusCopy(Object? value) {
  if (value is Map) return _oculusSnapshot(value);
  if (value is List) return value.map(_oculusCopy).toList();
  return value;
}

Map<String, dynamic> _oculusSnapshot(Map source) => {
  for (final entry in source.entries) '${entry.key}': _oculusCopy(entry.value),
};

List _oc2List(Object? value) => value is List ? value : const [];
Map<String, dynamic> _oc2Map(Object? value) =>
    value is Map ? _oculusSnapshot(value) : {};
String _oc2Text(Object? value) => value is String ? value : '';

const _oc2Roman = ['–', 'I', 'II', 'III'];
const _oc2LegacyDice = [
  'resilienzaDie',
  'volontaDie',
  'materiaDie',
  'oculumDie',
];

/// La logica della seconda edizione opera soltanto sul sotto-documento della
/// mod. I template, le schede di provenienza e lo zaino Oculum non sono mutati.
class OculusV2 {
  OculusV2._(this.data);
  final Map<String, dynamic> data;
  static const dice = [4, 6, 8, 10, 12, 20];
  static final stats = oculusAdventureSubtraits.keys.toList(growable: false);
  static final subs = oculusAdventureSubtraits.values
      .expand((names) => names)
      .toList(growable: false);
  static const states = {
    'Brucia': 'Dopo il prossimo gesto perdi 1 Vita, salvo se spegni il fuoco.',
    'Legato': 'Per agire altrove devi prima liberarti.',
    'Esposto': 'Il prossimo danno aumenta di 1.',
    'Velato': 'Difficile da vedere finché non attacchi o ti mostri.',
    'Fratturato': 'Ostacolo al prossimo sforzo fisico.',
  };
  static int forceAt(int level) => switch (level) {
    >= 12 => 20,
    >= 10 => 12,
    >= 6 => 10,
    >= 4 => 8,
    >= 2 => 6,
    _ => 4,
  };
  static int _die(Object? value) {
    final n = readIntValue(value);
    return dice.contains(n) ? n : 4;
  }

  static int _next(int n) => dice[min(dice.length - 1, dice.indexOf(n) + 1)];
  static int _roll(int die, Random? rng) =>
      (rng ?? Random.secure()).nextInt(die) + 1;
  static int threshold(int base, {bool help = false, bool blocked = false}) =>
      (base.clamp(2, 9) + (blocked ? 1 : 0) - (help ? 1 : 0)).clamp(2, 9);
  static String outcome(
    int personal,
    int force,
    int target, {
    required bool chaos,
    bool clone = false,
  }) {
    if (personal >= target && force >= target) return 'Riesci senza prezzo.';
    if (personal < target && force < target) {
      return 'Fallisci. Paga una sola conseguenza.';
    }
    if (clone || personal >= target) return 'Riesci e paghi il prezzo.';
    return 'Riesci. Paga o proponi un prezzo equivalente che porti ${chaos ? 'scompiglio' : 'quiete'}.';
  }

  static Map<String, dynamic> _talent(Object? item, int index) {
    final talent = _oc2Map(item);
    final forms = _oc2List(talent['forms']);
    return {
      ...talent,
      'name': _oc2Text(talent['name']).trim().isEmpty
          ? 'Skill ${'ABC'[index]}'
          : talent['name'],
      'stat': readIntValue(talent['stat']).clamp(0, 3),
      'forms': [
        for (var i = 0; i < 3; i++) i < forms.length ? _oc2Text(forms[i]) : '',
        ...forms.skip(3),
      ],
      'rank': readIntValue(talent['rank']).clamp(0, 3),
    };
  }

  /// Riaprire un salvataggio non tira dadi e non riapre risorse già usate.
  factory OculusV2.restore(Map raw) {
    if (!oculusIsV2(raw)) throw ArgumentError('Edizione non riconosciuta');
    final d = _oculusSnapshot(raw);
    final level = readIntValue(d['level']).clamp(0, 12);
    final hp = max(1, readIntValue(d['maxLife'], fallback: 4));
    final rolls = _oc2List(d['dice']);
    final spec = _oc2Map(d['subDice']);
    final talents = _oc2List(d['talents']);
    final missions = _oc2List(d['missions']);
    d.addAll({
      'entityKind': 'player',
      'level': level,
      'forceDie': forceAt(level),
      'progress': readIntValue(d['progress']).clamp(0, 2),
      'maxLife': hp,
      'life': readIntValue(d['life'], fallback: hp).clamp(0, hp),
      'activeForce': d['activeForce'] == 'chaos' ? 'chaos' : 'fato',
      'dice': [
        for (var i = 0; i < 4; i++) i < rolls.length ? _die(rolls[i]) : 4,
        ...rolls.skip(4),
      ],
      'subDice': {...spec, for (final name in subs) name: _die(spec[name])},
      'talents': [
        for (var i = 0; i < 3; i++)
          _talent(i < talents.length ? talents[i] : null, i),
        ...talents.skip(3),
      ],
      'missions': [
        for (var i = 0; i < 12; i++)
          i < missions.length ? _oc2Text(missions[i]) : '',
        ...missions.skip(12),
      ],
      for (final key in ['madness', 'red', 'purple'])
        key: readIntValue(d[key]).clamp(0, 6),
      for (final key in ['bag', 'effects', 'conditions']) key: _oc2Map(d[key]),
      for (final key in ['deeds', 'kills']) key: [..._oc2List(d[key])],
    });
    return OculusV2._(d);
  }

  /// Se si copia una scheda storica si trasferiscono solo campi narrativi
  /// e valori del PG esplicitamente ammessi, mai autorità o chiavi di stanza.
  factory OculusV2.create({
    required int firstSkill,
    required String name,
    Map? legacy,
    required List<String> specialties,
    List<String> skills = const [],
    Random? rng,
  }) => OculusV2._make(
    firstSkill: firstSkill,
    name: name,
    legacy: legacy,
    specialties: specialties,
    skills: skills,
    rng: rng,
  );
  factory OculusV2._make({
    required int firstSkill,
    String name = '',
    String? templateId,
    Map? legacy,
    List<String> specialties = const [],
    List<String> skills = const [],
    bool immune = false,
    Random? rng,
  }) {
    if (firstSkill < 0 ||
        firstSkill >= 3 ||
        templateId != null && legacy != null) {
      throw ArgumentError('Scegli una Skill e una sola origine');
    }
    final source = templateId == null
        ? null
        : oculusAdventureCharacters.firstWhere((e) => e['id'] == templateId);
    final d = <String, dynamic>{};
    // Solo i dati del personaggio, anche se il catalogo cresce in futuro.
    if (source != null) {
      for (final key in [
        'name',
        'role',
        'line',
        'race',
        'trait',
        'title',
        'gift',
        'blind',
        'art',
        'sign',
        'story',
        'equipment',
        'armor',
        'dice',
        'level',
        'token',
        'tokenText',
        'clone',
        'ashCopy',
        'redImmune',
        'open',
        'openText',
        'deed',
      ]) {
        if (source.containsKey(key)) d[key] = _oculusCopy(source[key]);
      }
      d['talents'] = [
        for (final entry in _oc2List(source['talents']).whereType<Map>())
          {
            for (final key in ['name', 'stat', 'forms'])
              key: _oculusCopy(entry[key]),
          },
      ];
    }
    if (source != null) {
      d['maxLife'] = source['hp'];
      d['life'] = d['maxLife'];
    } else if (legacy != null) {
      if (oculusIsV2(legacy)) {
        throw ArgumentError('La scheda usa già queste regole');
      }
      final old = oculusNormalizeCharacterData(legacy);
      for (final key in [
        'name',
        'player',
        'appearance',
        'forbiddenSight',
        'race',
        'title',
        'art',
        'wound',
        'desire',
        'protectedPerson',
        'activeMission',
        'notes',
      ]) {
        d[key] = _oc2Text(old[key]);
      }
      d['trait'] = [
        old['racialTraits'],
        old['raceSkill'],
      ].map(_oc2Text).where((s) => s.isNotEmpty).join('\n');
      d['gift'] = _oc2Text(old['titleReward']);
      d['level'] = old['level'];
      d['progress'] = old['progress'];
      d['missions'] = _oc2List(old['missions']).map(_oc2Text).toList();
      d['madness'] = old['madness'];
      d['activeForce'] = old['activeForce'];
      d['dice'] = [for (final key in _oc2LegacyDice) _die(old[key])];
      d['maxLife'] = readIntValue(legacy['maxLife']);
      d['life'] = readIntValue(legacy['life'], fallback: -1);
      final previous = _oc2List(old['artSkills']).whereType<Map>().toList();
      d['talents'] = [
        for (final skill in previous.take(3))
          {
            'name': _oc2Text(skill['name']),
            'forms': [
              for (final rank in ['I', 'II', 'III'])
                _oc2Text(skill['form$rank']),
            ],
          },
      ];
      d['notes'] = [
        _oc2Text(old['notes']),
        if ('${old['activeForce']}'.toLowerCase().contains('obli'))
          'Ricordo dell’Oblio',
        for (final skill in _oc2List(old['skills'])) _oc2Text(skill),
        for (final skill in previous.skip(3))
          [
            for (final key in ['name', 'formI', 'formII', 'formIII'])
              _oc2Text(skill[key]),
          ].where((s) => s.isNotEmpty).join(' · '),
      ].where((s) => s.trim().isNotEmpty).join('\n');
    }
    if (source == null) d['redImmune'] = immune;
    if (name.trim().isNotEmpty) d['name'] = name.trim();
    if (_oc2Text(d['name']).trim().isEmpty) {
      throw ArgumentError('Dai un nome al PG');
    }
    final picks = source == null
        ? specialties
        : _oc2List(source['specialties']).cast<String>();
    if (picks.toSet().length != picks.length ||
        (source == null && picks.length != 2) ||
        !picks.every(subs.contains)) {
      throw ArgumentError('Scegli due sottotratti diversi');
    }
    d.remove('specialties');
    d['subDice'] = {for (final key in picks) key: 6};
    d['rulesEdition'] = 2;
    if (readIntValue(d['maxLife']) <= 0) {
      final face = _roll(_die(_oc2List(d['dice']).firstOrNull), rng);
      d['maxLife'] = face + 3;
      d['lifeRoll'] = face;
    }
    if (readIntValue(d['life'], fallback: -1) < 0) d['life'] = d['maxLife'];
    final sheet = OculusV2.restore(d);
    for (var i = 0; i < 3; i++) {
      final skill = sheet.talent(i);
      if (source == null && i < skills.length && skills[i].trim().isNotEmpty) {
        skill['name'] = skills[i].trim();
      }
      skill['rank'] = firstSkill == i ? 1 : 0;
    }
    return sheet;
  }

  int n(String key) => readIntValue(data[key]);
  String text(String key) => _oc2Text(data[key]);
  bool flag(String key) => readBoolValue(data[key]);
  Map<String, dynamic> talent(int i) =>
      data['talents'][i] as Map<String, dynamic>;
  Map<String, dynamic> get bag => data['bag'] as Map<String, dynamic>;
  List get kills => data['kills'] as List;
  bool get awake => n('life') > 0 && !flag('retired') && !flag('out');
  bool get openUnlocked => text('openDeed').isNotEmpty;
  bool get canOpen =>
      !openUnlocked && [0, 1, 2].any((i) => talent(i)['rank'] == 3);
  bool get hasToken =>
      text('token').trim().isNotEmpty || flag('clone') || flag('ashCopy');
  bool get ashActive =>
      flag('ashCopy') &&
      !flag('clone') &&
      flag('tokenUsed') &&
      flag('ashActive');
  bool dismissAsh() {
    if (!ashActive) return false;
    data['ashActive'] = false;
    return true;
  }

  int personalLimit(int die, {bool assist = true}) =>
      die + (assist && ashActive ? die ~/ 2 : 0);
  Map<String, int> _pair(
    int personal,
    int force,
    Random? rng, {
    required bool assist,
  }) {
    final natural = _roll(personal, rng);
    final ash = assist && ashActive ? _roll(personal, rng) : 0;
    return {
      'a': natural + ash ~/ 2,
      'b': _roll(force, rng),
      if (ash > 0) ...{'natural': natural, 'ash': ash},
    };
  }

  bool get chaos => data['activeForce'] == 'chaos';
  bool has(String condition) => data['conditions'][condition] == true;
  int faces(String kind, {bool boost = false}) {
    final index = stats.indexOf(kind);
    final face = index < 0
        ? _die(data['subDice'][kind])
        : _die(data['dice'][index]);
    return boost ? _next(face) : face;
  }

  void setDie(String kind, int sides) {
    if (!dice.contains(sides)) return;
    if (stats.contains(kind)) {
      data['dice'][stats.indexOf(kind)] = sides;
    } else if (subs.contains(kind)) {
      data['subDice'][kind] = sides;
    }
  }

  bool changeTrack(String key, int delta) {
    if (!['madness', 'red', 'purple'].contains(key) ||
        delta.abs() != 1 ||
        key == 'red' && flag('redImmune') && delta > 0) {
      return false;
    }
    final next = n(key) + delta;
    if (next < 0 || next > 6) return false;
    data[key] = next;
    return true;
  }

  bool train(String deed, {int? skill}) {
    final clean = deed.trim().replaceAll(RegExp(r'\s+'), ' ');
    final deeds = data['deeds'] as List;
    if (clean.isEmpty ||
        deeds.whereType<Map>().any(
          (e) => _oc2Text(e['text']).toLowerCase() == clean.toLowerCase(),
        )) {
      return false;
    }
    if (skill == null) {
      if (!canOpen) return false;
      data['openDeed'] = clean;
    } else {
      if (skill < 0 || skill > 2 || talent(skill)['rank'] == 3) return false;
      talent(skill)['rank']++;
    }
    deeds.add({
      'text': clean,
      'skill': skill,
      'rank': skill == null ? null : talent(skill)['rank'],
    });
    return true;
  }

  bool canUse(int i, int rank) =>
      awake &&
      i >= 0 &&
      i < 3 &&
      rank > 0 &&
      rank <= talent(i)['rank'] &&
      (rank == 1 || talent(i)['enhancedUsed'] != true);
  bool useOpen() {
    if (!awake || !openUnlocked || flag('openUsed')) return false;
    data['openUsed'] = true;
    // Solo l’Open originale di Nilo disperde la copia. Un testo modificato
    // dal tavolo non eredita automaticamente questo effetto.
    if (ashActive &&
        oculusAdventureCharacters.any(
          (entry) =>
              entry['ashCopy'] == true &&
              entry['open'] == data['open'] &&
              entry['openText'] == data['openText'],
        )) {
      dismissAsh();
    }
    return true;
  }

  bool useToken() {
    if (!awake || !hasToken || flag('clone') || flag('tokenUsed')) return false;
    data['tokenUsed'] = true;
    if (flag('ashCopy')) data['ashActive'] = true;
    return true;
  }

  /// Un solo gesto. Una Skill usata in sicurezza non richiede altri tiri.
  /// Se il piano è impossibile neppure un pegno può andare perso.
  bool act(
    String kind, {
    required int base,
    bool help = false,
    bool obstacle = false,
    bool physical = false,
    bool assist = true,
    bool boost = false,
    bool clone = false,
    int? skill,
    int rank = 1,
    bool safe = false,
    Random? rng,
  }) {
    if (!awake || (!stats.contains(kind) && !subs.contains(kind))) return false;
    if (skill != null && !canUse(skill, rank)) return false;
    if (safe && skill == null) return false;
    if (clone && (skill != null || !flag('clone') || flag('tokenUsed'))) {
      return false;
    }
    // Una Skill usa sempre la Stat indicata nella scheda, anche se il
    // giocatore l’ha personalizzata dopo aver scelto la forma.
    if (skill != null) kind = stats[talent(skill)['stat']];
    final personal = faces(kind, boost: boost);
    final other = clone ? personal : n('forceDie');
    final fracture = physical && has('Fratturato');
    final target = threshold(base, help: help, blocked: obstacle || fracture);
    if (!safe && max(personalLimit(personal, assist: assist), other) < target) {
      return false;
    }
    final label = skill == null
        ? (clone ? 'Clone · $kind' : kind)
        : '${talent(skill)['name']} ${_oc2Roman[rank]} · $kind';
    if (safe) {
      data['roll'] = {'label': label, 'outcome': 'Gesto senza rischio.'};
    } else {
      final pair = _pair(personal, other, rng, assist: assist && !clone);
      data['roll'] = {
        'label': label,
        ...pair,
        'die': personal,
        'force': other,
        'power': clone
            ? 'Clone'
            : chaos
            ? 'Chaos'
            : 'Fato',
        'target': target,
        'outcome': outcome(
          pair['a']!,
          pair['b']!,
          target,
          chaos: chaos,
          clone: clone,
        ),
      };
    }
    if (fracture) data['conditions']['Fratturato'] = false;
    if (skill != null && rank > 1) talent(skill)['enhancedUsed'] = true;
    if (clone) data['tokenUsed'] = true;
    return true;
  }

  bool progress({String? stat, List<String> picks = const [], Random? rng}) {
    if (n('level') >= 12) return false;
    if (n('progress') < 2) {
      data['progress'] = n('progress') + 1;
      return true;
    }
    if (!stats.contains(stat) ||
        faces(stat!) == 20 ||
        picks.length != 2 ||
        picks.toSet().length != 2 ||
        !picks.every((key) => subs.contains(key) && faces(key) < 20)) {
      return false;
    }
    setDie(stat, _next(faces(stat)));
    for (final key in picks) {
      setDie(key, _next(faces(key)));
    }
    data['level'] = n('level') + 1;
    data['progress'] = 0;
    data['forceDie'] = forceAt(n('level'));
    if (stat == stats.first) {
      final face = _roll(faces(stat), rng);
      final gain = max(0, face + 3 - n('maxLife'));
      data['lifeRoll'] = face;
      data['maxLife'] = n('maxLife') + gain;
      data['life'] = n('life') + gain;
    }
    return true;
  }

  bool hit(int amount, {bool protect = false}) {
    if (amount <= 0 ||
        n('life') == 0 ||
        protect && (flag('protected') || text('armor').trim().isEmpty)) {
      return false;
    }
    final damage = amount + (has('Esposto') ? 1 : 0) - (protect ? 1 : 0);
    data['conditions']['Esposto'] = false;
    if (protect) data['protected'] = true;
    if (damage > 0) {
      data['life'] = max(0, n('life') - damage);
      data['injured'] = true;
    }
    return true;
  }

  bool rescue() {
    if (n('life') != 0 || flag('rescued') || flag('retired') || flag('out')) {
      return false;
    }
    data['life'] = 1;
    data['rescued'] = true;
    return true;
  }

  bool lastStand({Random? rng, bool assist = true}) {
    if (n('life') != 0 || flag('retired') || flag('out')) return false;
    final personal = faces(stats.first), other = n('forceDie');
    final pair = _pair(personal, other, rng, assist: assist);
    final ok = max(pair['a']!, pair['b']!) >= 3;
    data['life'] = ok ? 1 : 0;
    data['out'] = ok;
    data['retired'] = !ok;
    data['roll'] = {
      'label': 'Ultimo tiro',
      ...pair,
      'die': personal,
      'force': other,
      'power': chaos ? 'Chaos' : 'Fato',
      'target': 3,
      'outcome': ok
          ? 'Lascia qualcosa di insostituibile. Sei fuori dallo scontro.'
          : 'Scegli la morte o l’addio al ruolo di protagonista.',
    };
    return true;
  }

  bool pause() {
    if (!flag('canPause') || n('life') == 0 || flag('retired')) return false;
    data['life'] = min(n('life') + 2, n('maxLife'));
    data['canPause'] = false;
    return true;
  }

  void endScene({bool night = false}) {
    data['canPause'] = !night && flag('injured');
    data['injured'] = false;
    dismissAsh();
    data['protected'] = false;
    data['rescued'] = false;
    data['out'] = false;
    data['giftUsed'] = false;
    for (final key in states.keys.where((k) => k != 'Legato')) {
      data['conditions'][key] = false;
    }
    for (var i = 0; i < 3; i++) {
      talent(i)['enhancedUsed'] = false;
    }
    if (night) {
      if (n('life') > 0 && !flag('retired')) data['life'] = n('maxLife');
      data['openUsed'] = false;
    }
  }

  // Si conserva il singolo esito, non i restanti possibili drop del catalogo.
  bool _registerKill(String id) {
    final entry = oculusAdventureDrops.where((e) => e['id'] == id).firstOrNull;
    if (entry == null) return false;
    kills.add(<String, dynamic>{'id': id, 'name': entry['name']});
    return true;
  }

  int count(String item) => max(0, readIntValue(bag[item]));
  bool changeItem(String item, int delta) {
    final key = item.trim();
    if (key.isEmpty || delta == 0 || count(key) + delta < 0) return false;
    final value = count(key) + delta;
    if (value == 0) {
      bag.remove(key);
    } else {
      bag[key] = value;
    }
    data['bagVersion'] = n('bagVersion') + 1;
    return true;
  }

  Map? _kill(int index) =>
      index >= 0 && index < kills.length && kills[index] is Map
      ? kills[index] as Map
      : null;
  Map? _source(int i) =>
      oculusAdventureDrops.where((e) => e['id'] == _kill(i)?['id']).firstOrNull;
  bool _meat(int index) {
    final k = _kill(index);
    if (k == null ||
        k['taken'] == true ||
        !changeItem(_oc2Text(_source(index)?['meat']), 1)) {
      return false;
    }
    k['taken'] = true;
    return true;
  }

  bool _drop(int index, {Random? rng}) {
    final k = _kill(index);
    if (k == null || k['d6'] != null) return false;
    final face = _roll(6, rng);
    final field = switch (face) {
      4 => 'weapon',
      5 => 'armor',
      6 => 'shield',
      _ => 'material',
    };
    final prize = _oc2Text(_source(index)?[field]);
    if (prize.trim().isEmpty) return false;
    k['d6'] = face;
    k['prize'] = prize;
    if (face <= 3) {
      changeItem(prize, 1);
      k['stored'] = prize;
    }
    return true;
  }

  bool _storeDrop(int index, {required bool salvage}) {
    final k = _kill(index);
    if (k == null || readIntValue(k['d6']) < 4 || k['stored'] != null) {
      return false;
    }
    final item = _oc2Text(salvage ? (_source(index)?['material']) : k['prize']);
    if (!changeItem(item, 1)) return false;
    k['stored'] = item;
    return true;
  }

  bool canCraft(int index) {
    if (index < 0 || index >= oculusAdventureRecipes.length) return false;
    final recipe = oculusAdventureRecipes[index];
    final parts = _oc2List(
      recipe['ingredients'],
    ).map(_oc2Text).map((s) => s.trim()).toList();
    return _oc2Text(recipe['name']).trim().isNotEmpty &&
        (parts.length == 2 || parts.length == 3) &&
        parts.toSet().length == parts.length &&
        parts.every((s) => s.isNotEmpty && count(s) > 0);
  }

  bool craft(int index, {required int expectedVersion}) {
    if (n('bagVersion') != expectedVersion || !canCraft(index)) return false;
    final recipe = oculusAdventureRecipes[index];
    for (final item in _oc2List(recipe['ingredients'])) {
      changeItem(_oc2Text(item), -1);
    }
    final name = _oc2Text(recipe['name']).trim();
    changeItem(name, 1);
    data['effects'][name] = recipe['effect'];
    return true;
  }
}
