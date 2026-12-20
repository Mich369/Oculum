part of '../../main.dart';

final _rawVitaliumMaterialCost = oculumNormalizeArtSkillCostResource(
  'material:$_rawVitalium',
);
final _rawVitaliumItemCost = oculumNormalizeArtSkillCostResource(
  'item:$_rawVitalium',
);

int _rawVitaliumStockGrams(Iterable<InventoryItem> stock) =>
    stock.fold<int>(0, (n, item) => n + oculumAvailableRawVitaliumGrams(item));

int oculumSpendableResilienceForSkill({
  required int currentResilience,
  required int maximumHp,
  required int currentHp,
  required int hpPerResilience,
}) {
  final unit = max(1, hpPerResilience);
  final missing = max(0, maximumHp - max(0, currentHp));
  return max(0, currentResilience - (missing + unit - 1) ~/ unit);
}

int oculumDirectSubtraitQuickBonus({
  required String subtraitId,
  required String subtraitName,
  required Iterable<String> texts,
}) {
  final targets = <String>{
    oculumDynamicFormulaKey(subtraitId),
    oculumDynamicFormulaKey(subtraitName),
  }..remove('');
  targets.addAll(targets.toList().map((key) => key.replaceAll('_', '')));
  if (targets.isEmpty) return 0;
  var total = 0;
  final command = RegExp(
    r'@\s*([A-Za-zÀ-ÖØ-öø-ÿ_]+)\s*([+-])\s*(\d+)(?![A-Za-z0-9_])',
  );
  for (final text in texts) {
    for (final match in command.allMatches(text)) {
      final key = oculumDynamicFormulaKey(match.group(1) ?? '');
      if (!targets.contains(key) &&
          !targets.contains(key.replaceAll('_', ''))) {
        continue;
      }
      final amount = int.tryParse(match.group(3) ?? '') ?? 0;
      total += match.group(2) == '-' ? -amount : amount;
    }
  }
  return total;
}

// ignore_for_file: invalid_use_of_protected_member, unused_element

String oculumRollConsumedStatKey(String raw, {String? subtraitGroup}) {
  final normalizedGroup = oculumNormalizeText(subtraitGroup ?? '');
  if (normalizedGroup.isNotEmpty) {
    return normalizedGroup == 'altro' ? 'oculum' : normalizedGroup;
  }
  final normalized = oculumNormalizeText(raw);
  if (normalized.contains('resil')) return 'resilienza';
  if (normalized.contains('volont') || normalized == 'vc') return 'volonta';
  if (normalized.contains('mater') ||
      normalized.contains('rifless') ||
      normalized == 'cm' ||
      normalized.contains('iniziativa')) {
    return 'materia';
  }
  if (normalized.contains('oculum') || normalized.contains('perce')) {
    return 'oculum';
  }
  return '';
}

int oculumCurrentStatRollMinimum(String statKey) {
  final normalized = oculumNormalizeArtSkillCostResource(statKey);
  return normalized == 'resilienza' || normalized == 'volonta' ? 1 : 0;
}

bool oculumShouldConsumeRollStat({
  required bool highConsumption,
  required String statKey,
}) {
  return highConsumption && statKey.trim().isNotEmpty;
}

bool oculumShouldApplyHalfResourceFatigue({
  required int before,
  required int after,
  required int maximum,
}) {
  if (maximum <= 0 || after >= before) return false;
  final threshold = (maximum / 2).floor();
  return before > threshold && after <= threshold;
}

int oculumFatigueRollPenalty({
  required int ash,
  required int grade,
  bool suppressPenalty = false,
}) {
  if (suppressPenalty) return 0;
  final normalizedGrade = grade < 0 ? 0 : grade;
  final normalizedAsh = ash < 0 ? 0 : ash;
  final excessAsh = normalizedAsh - (3 + normalizedGrade);
  return excessAsh > 0 ? -excessAsh : 0;
}

int oculumStatRollBonus({
  required int statValue,
  required int levelGradeBonus,
  required int quickBonus,
  int extraBonus = 0,
}) {
  return statValue ~/ 2 + levelGradeBonus + quickBonus + extraBonus;
}

({int remainingOculum, int bonus, int damageBonus}) oculumFightRollSpendResult({
  required int currentOculum,
  required int spentOculum,
}) {
  final safeCurrent = max(0, currentOculum);
  final safeSpent = spentOculum.clamp(0, safeCurrent).toInt();
  return (
    remainingOculum: safeCurrent - safeSpent,
    bonus: safeSpent * 3,
    damageBonus: safeSpent * 2,
  );
}

Iterable<String> oculumActiveTitleFormulaTexts(OculumTitle title) sync* {
  if (title.chiaveSistema.startsWith('monster_identity_') &&
      (!title.equipaggiato || !title.sempreVisibile)) {
    return;
  }
  yield title.buff;
  yield title.puntoCieco;

  if (title.evoluto && title.openAttiva) {
    yield title.openBuff;
  }

  for (final open in title.openExtra) {
    if (open.attiva) yield open.openBuff;
  }
}

int oculumHiddenEyeDerivedBonusFor({
  int level = 0,
  required String id,
  required int resilienza,
  required int volonta,
  required int materia,
  required int oculum,
  required int karma,
}) {
  return _oculumHiddenEyeBaseBonusFor(
        id: id,
        resilienza: resilienza,
        volonta: volonta,
        materia: materia,
        oculum: oculum,
        karma: karma,
      ) +
      (id == 'fortuna' ? 0 : max(0, level));
}

int _oculumHiddenEyeBaseBonusFor({
  required String id,
  required int resilienza,
  required int volonta,
  required int materia,
  required int oculum,
  required int karma,
}) {
  switch (id) {
    case 'velo':
    case 'inganno':
    case 'riflessi':
    case 'crafting':
    case 'riparazioni':
    case 'precisione':
    case 'meccanica':
    case 'alchimia':
    case 'controllo_corporeo':
    case 'pilotaggio':
    case 'demolizioni':
    case 'valutazione':
      return materia ~/ 2;
    case 'furbizia':
    case 'strategia':
    case 'sopravvivenza':
    case 'medicina':
    case 'resistenza':
    case 'adattamento':
      return resilienza ~/ 2;
    case 'forza':
    case 'schianto':
    case 'eco':
    case 'crepa':
    case 'pressione':
    case 'concentrazione':
    case 'fermezza':
    case 'empatia':
    case 'addestramento':
    case 'performance':
      return volonta ~/ 2;
    case 'nodo':
      return karma;
    case 'fortuna':
      return 0;
    case 'percezione':
    case 'sussurro':
    case 'canalizzazione':
    case 'occultismo':
    case 'presagio':
    case 'lettura_aura':
    case 'sincronia':
    case 'memoria':
      return oculum ~/ 2;
    case 'investigazione':
      return max(materia, volonta) ~/ 2;
    case 'manifestazione_potere':
      return max(materia, oculum) ~/ 2;
    default:
      return 0;
  }
}

String oculumInvestigationEffectiveStat({
  required int materia,
  required int volonta,
}) => materia >= volonta ? 'materia' : 'volonta';

String? oculumHiddenEyeStaticGroupFor(String id) {
  switch (id) {
    case 'furbizia':
    case 'strategia':
    case 'sopravvivenza':
    case 'medicina':
    case 'resistenza':
    case 'adattamento':
      return 'resilienza';
    case 'eco':
    case 'forza':
    case 'schianto':
    case 'crepa':
    case 'pressione':
    case 'fermezza':
    case 'empatia':
    case 'addestramento':
    case 'performance':
      return 'volonta';
    case 'velo':
    case 'inganno':
    case 'riflessi':
    case 'crafting':
    case 'riparazioni':
    case 'precisione':
    case 'meccanica':
    case 'alchimia':
    case 'controllo_corporeo':
    case 'pilotaggio':
    case 'demolizioni':
    case 'valutazione':
      return 'materia';
    case 'nodo':
    case 'fortuna':
    case 'investigazione':
      return 'altro';
    case 'percezione':
    case 'sussurro':
    case 'canalizzazione':
    case 'occultismo':
    case 'presagio':
    case 'lettura_aura':
    case 'sincronia':
    case 'memoria':
      return 'oculum';
    default:
      return null;
  }
}

String oculumConcentrationGroupForStatIds(Iterable<String> ids) {
  var willCount = 0;
  var resilienceCount = 0;
  for (final id in ids) {
    if (id == 'concentrazione') continue;
    final group = oculumHiddenEyeStaticGroupFor(id);
    if (group == 'volonta') willCount++;
    if (group == 'resilienza') resilienceCount++;
  }
  return willCount <= resilienceCount ? 'volonta' : 'resilienza';
}

bool oculumHiddenEyeHasLegacyDefaultDescription(String id, String description) {
  final normalized = description.trim();
  const legacyDescriptions = <String, Set<String>>{
    'drop': {
      'Cercare bottino e ricompense. Con 20 naturale apre la creazione di un Occhio dei Caduti.',
    },
    'velo': {
      'Furtivita, rapidita di mano, nascondersi, borseggio. Bonus base: Materia/2.',
    },
    'furbizia': {'Lama del Pensiero. Bonus: Resilienza/2.'},
    'inganno': {'Lama del Pensiero. Bonus: Materia/2.'},
    'strategia': {
      'Lama del Pensiero. Bonus: Resilienza/2. Se il nemico perde contro la tua strategia riceve Fragilita.',
    },
    'eco': {'Carisma, leadership, intimidazione. Bonus base: Volonta/2.'},
    'forza': {'Potenza fisica. Bonus base: Volonta/2.'},
    'nodo': {'Legami, diplomazia, alleanze. Bonus/malus: Karma totale.'},
    'crepa': {'Trauma, follia, corruzione. Bonus: Volonta/2.'},
    'pressione': {
      'Istinto. Bonus: Volonta/2. Puo imporre Fragilita o togliere azione con critico negativo.',
    },
    'riflessi': {'Istinto. Bonus: Materia/2.'},
    'percezione': {'Istinto. Bonus: Oculum/2.'},
    'sopravvivenza': {'Istinto. Bonus: Resilienza/2.'},
    'crafting': {'Mano. Bonus: Materia/2.'},
    'medicina': {'Mano. Bonus: Resilienza/2.'},
    'riparazioni': {'Mano. Bonus: Materia/2.'},
    'manifestazione_potere': {
      'Sussurro. Bonus: maggiore tra Materia e Oculum / 2.',
    },
    'sussurro': {'Segreti, linguaggi, simboli. Bonus: Oculum/2.'},
  };
  return legacyDescriptions[id]?.contains(normalized) ?? false;
}

List<HiddenEyeStat> oculumMergeHiddenEyeStatsWithDefaults({
  required Iterable<HiddenEyeStat> existing,
  required Iterable<HiddenEyeStat> defaults,
}) {
  final existingById = <String, HiddenEyeStat>{};
  for (final stat in existing) {
    if (stat.id.trim().isEmpty) continue;
    existingById.putIfAbsent(stat.id, () => stat);
  }

  final defaultList = defaults.toList(growable: false);
  final defaultIds = defaultList.map((stat) => stat.id).toSet();
  final merged = <HiddenEyeStat>[];
  for (final base in defaultList) {
    final current = existingById[base.id];
    if (current == null) {
      merged.add(base);
      continue;
    }
    if (current.nome.trim().isEmpty) current.nome = base.nome;
    if (current.descrizione.trim().isEmpty ||
        oculumHiddenEyeHasLegacyDefaultDescription(
          current.id,
          current.descrizione,
        )) {
      current.descrizione = base.descrizione;
    }
    current.unlocked = true;
    merged.add(current);
  }

  for (final stat in existingById.values) {
    if (!defaultIds.contains(stat.id)) merged.add(stat);
  }
  return merged;
}

int oculumWeaponLimit(int grade) => 3 + grade.clamp(0, 12) * 5;

int oculumWeaponStackDamage(Iterable<InventoryItem> weapons) {
  final sorted = weapons.toList()
    ..sort(
      (a, b) => oculumWeaponWearDamage(b).compareTo(oculumWeaponWearDamage(a)),
    );
  if (sorted.isEmpty) return 0;
  final main = sorted.first;
  var damage = oculumWeaponWearDamage(main);
  for (final weapon in sorted.skip(1)) {
    final extra = oculumWeaponWearDamage(weapon);
    final improved =
        weapon.livelloOggetto >= main.livelloOggetto ||
        weapon.gradoOggetto >= main.gradoOggetto;
    damage += improved ? (extra / 3).ceil() : (extra / 3).floor();
  }
  return damage;
}

extension _OculumHomeCalculations on _OculumHomePageState {
  int titleGradeStatBonus(OculumTitle title, String stat) =>
      max(0, title.gradeStatAllocation[stat] ?? 0);
  Iterable<OculumTitle> get titoliCalcolabili sync* {
    yield* titoli;
    yield* trattiRazziali;
  }

  OculumTitle? get titoloSempreVisibile {
    final all = [...titoli, ...trattiRazziali];
    oculumNormalizeAlwaysVisibleTitles(all, racialTraits: trattiRazziali);
    return oculumAlwaysVisibleTitle(all);
  }

  OculumTitle? titoloSempreVisibileSchedaAt(int index) {
    if (index == schedaCorrente) return titoloSempreVisibile;
    if (index < 0 || index >= schedePersonaggio.length) return null;
    final sheet = schedePersonaggio[index];
    final raw = sheet['titoli'];
    final titleSources = (raw is List ? raw : const <dynamic>[])
        .whereType<Map>()
        .toList();
    final titles = titleSources
        .map((json) => OculumTitle.fromJson(Map<String, dynamic>.from(json)))
        .toList();
    final racialRaw = sheet['trattiRazziali'];
    final racialSources = (racialRaw is List ? racialRaw : const <dynamic>[])
        .whereType<Map>()
        .toList();
    final racial = racialSources
        .map((json) => OculumTitle.fromJson(Map<String, dynamic>.from(json)))
        .toList();
    final all = [...titles, ...racial];
    oculumNormalizeAlwaysVisibleTitles(all, racialTraits: racial);
    void persistSelection(
      String key,
      dynamic originals,
      List<OculumTitle> parsed,
    ) {
      if (originals is! List) return;
      var i = 0;
      sheet[key] = originals.map((entry) {
        if (entry is! Map) return entry;
        final title = parsed[i++];
        return <String, dynamic>{
          ...Map<String, dynamic>.from(entry),
          'sempreVisibile': title.sempreVisibile,
          'visibleSelectionManual': title.visibleSelectionManual,
          'evolvedVisibleBonusClaimed': title.evolvedVisibleBonusClaimed,
          'evolvedVisibleBonusActive': title.evolvedVisibleBonusActive,
        };
      }).toList();
    }

    // Keep automatic selection stable when viewing a sheet without loading it.
    persistSelection('titoli', raw, titles);
    persistSelection('trattiRazziali', racialRaw, racial);
    return oculumAlwaysVisibleTitle(all) ??
        racial.where((x) => x.equipaggiato).firstOrNull;
  }

  int visibleTitleStatBonus(String stat) {
    final title = titoloSempreVisibile;
    if (title == null) return 0;
    return oculumVisibleTitleStatBonus(
          grade: leggiNumero(gradoController),
          evolvedFirstClaim: title.evoluto && title.evolvedVisibleBonusActive,
          includeOculum:
              oculumBase() +
                  buffOculum(includeVisibleTitle: false) +
                  tempOculum +
                  progressionSurge.statBonus +
                  skillFormaBonus('oculum') +
                  itemQuickBonus('oculum') +
                  globalQuickBonus('oculum') +
                  rebirthLevelBonus() >
              0,
        )[stat] ??
        0;
  }

  String visibleSheetDisplayName(int index) {
    if (sheetIdentityForgotten(index)) return oculumForgottenCharacterName;
    if (index >= 0 &&
        index < schedePersonaggio.length &&
        readBoolValue(schedePersonaggio[index]['realtimeSharedSheet'])) {
      final sheet = schedePersonaggio[index];
      final owner = '${sheet['realtimeOwnerName'] ?? ''}'.trim();
      final title =
          '${sheet['publicVisibleTitleName'] ?? titoloSempreVisibileSchedaAt(index)?.nome ?? ''}'
              .trim();
      return oculumNameWithVisibleTitle(
        nomeSchedaPersonaggio(index),
        owner.isNotEmpty && owner != '???' ? owner : title,
      );
    }
    return oculumNameWithVisibleTitle(
      nomeSchedaPersonaggio(index),
      titoloSempreVisibileSchedaAt(index)?.nome ??
          (index >= 0 && index < schedePersonaggio.length
              ? '${schedePersonaggio[index]['publicVisibleTitleName'] ?? ''}'
              : ''),
    );
  }

  // CALCOLI STATS / HP / DERIVATI
  // =====================================================

  // =====================================================
  // BUFF CONDIZIONALI / TITOLI
  // =====================================================

  int buffCondizionaleResilienza(OculumTitle titolo) {
    int totale = 0;

    for (final buff in titolo.titleConditionalBuffs) {
      if (buff.attivo) totale += buff.resilienza;
    }

    for (final buff in titolo.openConditionalBuffs) {
      if (titolo.openAttiva && buff.attivo) totale += buff.resilienza;
    }

    for (final open in titolo.openExtra) {
      for (final buff in open.conditionalBuffs) {
        if (open.attiva && buff.attivo) totale += buff.resilienza;
      }
    }

    return totale;
  }

  int buffCondizionaleVolonta(OculumTitle titolo) {
    int totale = 0;

    for (final buff in titolo.titleConditionalBuffs) {
      if (buff.attivo) totale += buff.volonta;
    }

    for (final buff in titolo.openConditionalBuffs) {
      if (titolo.openAttiva && buff.attivo) totale += buff.volonta;
    }

    for (final open in titolo.openExtra) {
      for (final buff in open.conditionalBuffs) {
        if (open.attiva && buff.attivo) totale += buff.volonta;
      }
    }

    return totale;
  }

  int buffCondizionaleMateria(OculumTitle titolo) {
    int totale = 0;

    for (final buff in titolo.titleConditionalBuffs) {
      if (buff.attivo) totale += buff.materia;
    }

    for (final buff in titolo.openConditionalBuffs) {
      if (titolo.openAttiva && buff.attivo) totale += buff.materia;
    }

    for (final open in titolo.openExtra) {
      for (final buff in open.conditionalBuffs) {
        if (open.attiva && buff.attivo) totale += buff.materia;
      }
    }

    return totale;
  }

  int buffCondizionaleOculum(OculumTitle titolo) {
    int totale = 0;

    for (final buff in titolo.titleConditionalBuffs) {
      if (buff.attivo) totale += buff.oculum;
    }

    for (final buff in titolo.openConditionalBuffs) {
      if (titolo.openAttiva && buff.attivo) totale += buff.oculum;
    }

    for (final open in titolo.openExtra) {
      for (final buff in open.conditionalBuffs) {
        if (open.attiva && buff.attivo) totale += buff.oculum;
      }
    }

    return totale;
  }

  int buffCondizionaleKarma(OculumTitle titolo) {
    int totale = 0;

    for (final buff in titolo.titleConditionalBuffs) {
      if (buff.attivo) totale += buff.karma;
    }

    for (final buff in titolo.openConditionalBuffs) {
      if (titolo.openAttiva && buff.attivo) totale += buff.karma;
    }

    for (final open in titolo.openExtra) {
      for (final buff in open.conditionalBuffs) {
        if (open.attiva && buff.attivo) totale += buff.karma;
      }
    }

    return totale;
  }

  int buffResilienza() {
    int totale = 0;

    for (final titolo in titoliCalcolabili) {
      if (titolo.equipaggiato) {
        totale += titolo.resilienza + titleGradeStatBonus(titolo, 'resilienza');
        totale += buffCondizionaleResilienza(titolo);
      }
    }

    return totale +
        visibleTitleStatBonus('resilienza') +
        titleQuickBonus('resilienza') +
        artQuickBonus('resilienza');
  }

  int buffVolonta() {
    int totale = 0;

    for (final titolo in titoliCalcolabili) {
      if (titolo.equipaggiato) {
        totale += titolo.volonta + titleGradeStatBonus(titolo, 'volonta');
        totale += buffCondizionaleVolonta(titolo);
      }
    }

    return totale +
        visibleTitleStatBonus('volonta') +
        titleQuickBonus('volonta') +
        artQuickBonus('volonta');
  }

  int buffMateria() {
    int totale = 0;

    for (final titolo in titoliCalcolabili) {
      if (titolo.equipaggiato) {
        totale += titolo.materia + titleGradeStatBonus(titolo, 'materia');
        totale += buffCondizionaleMateria(titolo);
      }
    }

    return totale +
        visibleTitleStatBonus('materia') +
        titleQuickBonus('materia') +
        artQuickBonus('materia');
  }

  int buffOculum({bool includeVisibleTitle = true}) {
    int totale = 0;

    for (final titolo in titoliCalcolabili) {
      if (titolo.equipaggiato) {
        totale += titolo.oculum + titleGradeStatBonus(titolo, 'oculum');
        totale += buffCondizionaleOculum(titolo);
      }
    }

    return totale +
        (includeVisibleTitle ? visibleTitleStatBonus('oculum') : 0) +
        titleQuickBonus('oculum') +
        artQuickBonus('oculum');
  }

  int karmaTitoli() {
    int totale = 0;

    for (final titolo in titoliCalcolabili) {
      if (titolo.equipaggiato) {
        totale += titolo.karma;
        totale += buffCondizionaleKarma(titolo);
        if (identical(titolo, titoloSempreVisibile)) {
          totale += oculumPublicTitleStatBonus(
            titolo.karma + buffCondizionaleKarma(titolo),
          );
        }
      }
    }

    return totale;
  }

  int karmaTotale() {
    return leggiNumero(karmaController) + karmaTitoli();
  }

  int resilienzaBase() => leggiNumero(resilienzaController);
  int volontaBase() => leggiNumero(volontaController);
  int materiaBase() => leggiNumero(materiaController);
  int oculumBase() => leggiNumero(oculumController);

  String artSkillActivationKey(CharacterArt art, ArtSkill skill) =>
      'art:${arti.indexOf(art)}:skill:${art.skills.indexOf(skill)}';

  String skillFormActivationKey(int skillIndex, int formIndex) =>
      'skill:$skillIndex:form:$formIndex';

  void recordSkillActivationSpent(
    String sourceKey,
    Map<String, num> resources,
  ) {
    final normalized = <String, num>{
      for (final key in const <String>[
        'resilienza',
        'volonta',
        'materia',
        'oculum',
      ])
        key: max(0, resources[oculumDynamicFormulaKey(key)] ?? 0),
    };
    final previous = skillActivationSpentResources[sourceKey];
    if (previous != null &&
        previous.length == normalized.length &&
        previous.entries.every(
          (entry) => normalized[entry.key] == entry.value,
        )) {
      return;
    }
    skillActivationSpentResources[sourceKey] = normalized;
  }

  String replaceSkillSpentTokens(String text, Map<String, num> resources) {
    final values = <String, int>{
      'oculum': max(0, resources['oculum'] ?? 0).round(),
      'resilienza': max(0, resources['resilienza'] ?? 0).round(),
      'volonta': max(0, resources['volonta'] ?? 0).round(),
      'materia': max(0, resources['materia'] ?? 0).round(),
    };
    final stats = values.values.fold<int>(0, (sum, value) => sum + value);
    int sourceValue(String raw) {
      final key = oculumNormalizeText(raw).replaceAll(' ', '');
      if (key.contains('statsskill') || key.contains('statsspes')) return stats;
      if (key.contains('resilienza')) return values['resilienza'] ?? 0;
      if (key.contains('volonta')) return values['volonta'] ?? 0;
      if (key.contains('materia')) return values['materia'] ?? 0;
      return values['oculum'] ?? 0;
    }

    // Forma compatta: @StatsSkill10=Danno+3. Il numero dopo Skill e' la
    // soglia, il valore dopo = e' il bonus per ogni soglia completata.
    var result = text.replaceAllMapped(
      RegExp(
        r'@?([a-zà-ÿ]+skill)(\d+)\s*=\s*([a-zà-ÿ_]+)\s*([+-]\s*\d+)',
        caseSensitive: false,
      ),
      (match) {
        final threshold = int.tryParse(match.group(2) ?? '') ?? 0;
        if (threshold <= 0) return match.group(0)!;
        final amount =
            int.tryParse((match.group(4) ?? '').replaceAll(' ', '')) ?? 0;
        final times = sourceValue(match.group(1) ?? '') ~/ threshold;
        return '${amount * times} ${match.group(3)!.trim()}';
      },
    );
    // Un comando del tipo "+3 Danni ogni 10 StatsSkill" e' calcolato
    // nell'esatta attivazione a cui appartiene il testo, non sul contatore
    // generale del personaggio. Vale per qualunque bersaglio del parser.
    result = result.replaceAllMapped(
      RegExp(
        r'([+-]?\d+)\s+([^,;\n]+?)\s+(?:ogni|every)\s+(\d+)\s+([a-zà-ÿ_]+)',
        caseSensitive: false,
      ),
      (match) {
        final threshold = int.tryParse(match.group(3) ?? '') ?? 0;
        if (threshold <= 0) return match.group(0)!;
        final rawSource = match.group(4) ?? '';
        if (!RegExp(
          r'(?:skill|immess|spes|utilizz)',
          caseSensitive: false,
        ).hasMatch(rawSource)) {
          return match.group(0)!;
        }
        final amount = int.tryParse(match.group(1) ?? '') ?? 0;
        final times = sourceValue(rawSource) ~/ threshold;
        return '${amount * times} ${match.group(2)!.trim()}';
      },
    );
    final replacements = <RegExp, String>{
      RegExp(r'@?oculum(?:immess\w*|skill|utilizzat\w*)', caseSensitive: false):
          '${values['oculum']}',
      RegExp(
        r'@?resilienza(?:skill|immess\w*|utilizzat\w*)',
        caseSensitive: false,
      ): '${values['resilienza']}',
      RegExp(
        r'@?volonta(?:skill|immess\w*|utilizzat\w*)',
        caseSensitive: false,
      ): '${values['volonta']}',
      RegExp(
        r'@?materia(?:skill|immess\w*|utilizzat\w*)',
        caseSensitive: false,
      ): '${values['materia']}',
      RegExp(r'@?statsskill', caseSensitive: false): '$stats',
    };
    for (final entry in replacements.entries) {
      result = result.replaceAll(entry.key, entry.value);
    }
    return result;
  }

  Iterable<String> skillQuickCommandTexts(CharacterSkill skill) sync* {
    skill.ensureForms();
    yield skill.nome;
    final skillIndex = skills.indexOf(skill);
    for (var formIndex = 0; formIndex < skill.forme.length; formIndex++) {
      final resources =
          skillActivationSpentResources[skillFormActivationKey(
            skillIndex,
            formIndex,
          )] ??
          const <String, num>{};
      for (final text in skill.forme[formIndex].quickCommandTexts(
        subtraits: hiddenEyeStats,
      )) {
        yield replaceSkillSpentTokens(text, resources);
      }
    }
  }

  int directSkillNumericBonus(String key) {
    int totale = 0;

    for (final skill in skills) {
      if (!skill.equipaggiata) continue;

      switch (key) {
        case 'resilienza':
          totale += skill.resilienza;
          break;
        case 'volonta':
          totale += skill.volonta;
          break;
        case 'materia':
          totale += skill.materia;
          break;
        case 'oculum':
          totale += skill.oculum;
          break;
        case 'danni':
          totale += skill.danni;
          break;
        case 'difesa':
          totale += skill.difesa;
          break;
      }
    }

    for (final art in arti) {
      if (!art.sbloccata || !art.inUso) continue;

      for (final skill in art.skills) {
        final livello = artSkillBonusLevel(skill);
        if (livello <= 0) continue;

        switch (key) {
          case 'resilienza':
            totale += skill.resilienza * livello;
            break;
          case 'volonta':
            totale += skill.volonta * livello;
            break;
          case 'materia':
            totale += skill.materia * livello;
            break;
          case 'oculum':
            totale += skill.oculum * livello;
            break;
          case 'danni':
            totale += skill.danni * livello;
            break;
          case 'difesa':
            totale += skill.difesa * livello;
            break;
        }
      }
    }

    return totale;
  }

  int skillTextQuickBonus(String key) {
    int total = 0;

    for (final skill in skills) {
      if (!skill.equipaggiata) continue;
      for (final text in skillQuickCommandTexts(skill)) {
        total += parseTitleQuickCommands(text)[key] ?? 0;
      }
    }

    return total;
  }

  int skillFormaBonus(String key) {
    return directSkillNumericBonus(key) + skillTextQuickBonus(key);
  }

  int rebirthLevelBonus() {
    if (!rebirthato) return 0;
    return max(0, leggiNumero(livelloController)) * 2;
  }

  int resilienzaMassimoNaturale() {
    return max(
      0,
      resilienzaBase() +
          buffResilienza() +
          tempResilienza +
          progressionSurge.statBonus +
          skillFormaBonus('resilienza') +
          itemQuickBonus('resilienza') +
          globalQuickBonus('resilienza') +
          rebirthLevelBonus(),
    );
  }

  int volontaMassimoNaturale() {
    return max(
      0,
      volontaBase() +
          buffVolonta() +
          tempVolonta +
          progressionSurge.statBonus +
          skillFormaBonus('volonta') +
          itemQuickBonus('volonta') +
          globalQuickBonus('volonta') +
          rebirthLevelBonus(),
    );
  }

  int materiaMassimoNaturale() {
    return max(
      0,
      materiaBase() +
          buffMateria() +
          tempMateria +
          progressionSurge.statBonus +
          skillFormaBonus('materia') +
          itemQuickBonus('materia') +
          globalQuickBonus('materia') +
          rebirthLevelBonus(),
    );
  }

  int oculumMassimoNaturale() {
    return max(
      0,
      oculumBase() +
          buffOculum() +
          tempOculum +
          progressionSurge.statBonus +
          skillFormaBonus('oculum') +
          itemQuickBonus('oculum') +
          globalQuickBonus('oculum') +
          rebirthLevelBonus(),
    );
  }

  int currentResilienza() => readIntValue(currentResilienzaController.text);
  int currentVolonta() => readIntValue(currentVolontaController.text);
  int currentMateria() => readIntValue(currentMateriaController.text);

  int resilienzaMassimo() => max(
    resilienzaMassimoNaturale(),
    resilienzaTotale(includeOpposingChaos: false),
  );
  int volontaMassimo() =>
      max(volontaMassimoNaturale(), volontaTotale(includeOpposingChaos: false));
  int materiaMassimo() =>
      max(materiaMassimoNaturale(), materiaTotale(includeOpposingChaos: false));

  int conditionalBuffStatBonus(String key) {
    int total = 0;

    for (final titolo in titoliCalcolabili) {
      if (!titolo.equipaggiato) continue;

      void addBuff(ConditionalBuffEntry buff) {
        if (!buff.attivo) return;

        switch (key) {
          case 'resilienza':
            total += buff.resilienza;
            break;
          case 'volonta':
            total += buff.volonta;
            break;
          case 'materia':
            total += buff.materia;
            break;
          case 'oculum':
            total += buff.oculum;
            break;
        }
      }

      for (final buff in titolo.titleConditionalBuffs) {
        addBuff(buff);
      }

      if (titolo.openAttiva) {
        for (final buff in titolo.openConditionalBuffs) {
          addBuff(buff);
        }
      }

      for (final open in titolo.openExtra) {
        if (!open.attiva) continue;
        for (final buff in open.conditionalBuffs) {
          addBuff(buff);
        }
      }
    }

    return total;
  }

  int runtimeCurrentStatBonus(String key) {
    return worldNeedStatPenalty(key) +
        (const ['resilienza', 'volonta', 'materia', 'oculum'].contains(key)
            ? worldMonsterCoreBonusAt(schedaCorrente)
            : 0) +
        (key == 'materia'
            ? readIntValue(planarState['plasmaTemporaryMatter'])
            : 0) +
        visibleTitleStatBonus(key) +
        titleQuickBonus(key) +
        artQuickBonus(key) +
        itemQuickBonus(key) +
        globalQuickBonus(key) +
        conditionalBuffStatBonus(key) +
        skillTextQuickBonus(key) +
        tempStatBonus(key) +
        merchantHerbalStatBonus(key) +
        statoForzaQuickBonus(key) +
        rebirthLevelBonus() +
        summoningEmblemBonus(key) +
        activeStructuredEffectBonus(key);
  }

  int tempStatBonus(String key) {
    switch (key) {
      case 'resilienza':
        return tempResilienza +
            ascensionDustTempResilienza +
            progressionSurge.statBonus;
      case 'volonta':
        return tempVolonta +
            ascensionDustTempVolonta +
            progressionSurge.statBonus;
      case 'materia':
        return tempMateria +
            ascensionDustTempMateria +
            progressionSurge.statBonus;
      case 'oculum':
        return tempOculum +
            ascensionDustTempOculum +
            progressionSurge.statBonus;
      default:
        return 0;
    }
  }

  int currentStatWithRuntimeBuffs(String key, int current) {
    final conditionTarget = switch (key) {
      'resilienza' => OculumConditionTarget.resilienza,
      'volonta' => OculumConditionTarget.volonta,
      'materia' => OculumConditionTarget.materia,
      'oculum' => OculumConditionTarget.oculum,
      _ => null,
    };
    final subtotal = max(
      0,
      current +
          runtimeCurrentStatBonus(key) +
          meccanioStatAdjustment(key, current) +
          chaosStatBonus(key) +
          cycleFateGiftBonus +
          dustFusionTier +
          nourishmentStatBonus(key, current) +
          (conditionTarget == null
              ? 0
              : conditionFlatModifier(conditionTarget)),
    );
    return max(
      0,
      subtotal +
          senkaMoonStatBonus(key, subtotal) -
          normalShieldBreakPenaltyFor(key),
    );
  }

  int resilienzaTotale({bool includeOpposingChaos = true, int? rawCurrent}) {
    final effective = currentStatWithRuntimeBuffs(
      'resilienza',
      rawCurrent ?? currentResilienza(),
    );
    return max(
      0,
      effective +
          planarResilienceBonus(effective) -
          planePressurePenalty +
          (includeOpposingChaos ? opposingChaosModifier('resilienza') : 0),
    );
  }

  int volontaTotale({bool includeOpposingChaos = true}) => max(
    0,
    currentStatWithRuntimeBuffs('volonta', currentVolonta()) +
        scostuVeteranWillBonus(
          currentStatWithRuntimeBuffs('volonta', currentVolonta()),
        ) -
        planePressurePenalty +
        (includeOpposingChaos ? opposingChaosModifier('volonta') : 0),
  );
  int materiaTotale({bool includeOpposingChaos = true}) => sandAdjustedMatter(
    max(
      0,
      currentStatWithRuntimeBuffs('materia', currentMateria()) -
          (planeColdUnprotected ? 1 : 0) -
          planePressurePenalty +
          (includeOpposingChaos ? opposingChaosModifier('materia') : 0),
    ),
  );
  // Oculum addormentato blocks the whole available pool, including temporary
  // and runtime bonuses. The raw controller value remains intact so waking
  // does not destroy recoveries or saved bonuses.
  int oculumTotale({
    int? storedCurrent,
    bool ignoreTemporarySuppression = false,
  }) {
    if (isMeccanio || isThunderBot) return 0;
    final subtotal = max(
      0,
      oculumVisibleTotal(
            storedCurrent: storedCurrent ?? currentOculum(),
            runtimeBonus:
                runtimeCurrentStatBonus('oculum') + cycleFateGiftBonus,
            sleeping: !ignoreTemporarySuppression && oculumAddormentato,
          ) -
          (ignoreTemporarySuppression ? 0 : planePressurePenalty),
    );
    return subtotal + senkaMoonStatBonus('oculum', subtotal);
  }

  String? titleQuickCommandKey(String rawCommand) {
    final command = rawCommand.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');

    switch (command) {
      case 'vc':
      case 'volontacombattiva':
        return 'vc';
      case 'cm':
      case 'cerchiomagico':
        return 'cm';
      case 'difesa':
      case 'def':
      case 'dif':
      case 'defense':
        return 'difesa';
      case 'reazione':
      case 'reazioni':
      case 'reaction':
      case 'reactions':
      case 'rea':
        return 'reazione';
      case 'reazioneveloce':
      case 'reazioniveloce':
      case 'reazioniveloci':
      case 'reazioeveloce':
      case 'fastreaction':
      case 'fastreactions':
      case 'quickreaction':
      case 'quickreactions':
        return 'reazione_veloce';
      case 'danno':
      case 'danni':
      case 'dan':
      case 'dmg':
      case 'damage':
        return 'danni';
      case 'hp':
      case 'vita':
      case 'life':
      case 'health':
        return 'hp';
      case 'hptemp':
      case 'hptemporanei':
      case 'hptemporaneo':
      case 'vitatemporanea':
      case 'vitetemporanee':
      case 'temp':
      case 'temporaryhp':
        return 'hp_temp';
      case 'scudo':
      case 'scu':
      case 'shield':
        return 'scudo';
      case 'scudooculum':
      case 'scudoocu':
      case 'scudooculare':
      case 'oculumshield':
      case 'eyeshield':
        return 'scudo_oculum';
      case 'schivataoculum':
      case 'schivateoculum':
      case 'schivataocu':
      case 'schivateocu':
      case 'schivataoculare':
      case 'schivateoculari':
      case 'oculumdodge':
      case 'oculumdodges':
      case 'eyedodge':
      case 'eyedodges':
        return 'schivata_oculum';
      case 'iniziativa':
      case 'ini':
      case 'initiative':
        return 'iniziativa';
      case 'mov':
      case 'move':
      case 'movement':
      case 'movimento':
        return 'movimento';
      case 'tiroattacco':
      case 'tirodiattacco':
      case 'tirovc':
      case 'tirovolontacombattiva':
      case 'attackroll':
        return 'tiro_attacco';
      case 'tirodifesa':
      case 'tirodifensivo':
      case 'tirocm':
      case 'tirocerchiomagico':
      case 'defenseroll':
        return 'tiro_difesa';
      case 'tirores':
      case 'tiroresilienza':
      case 'tiroresilience':
      case 'resroll':
        return 'tiro_resilienza';
      case 'tirovol':
      case 'tirovolont':
      case 'tirovolonta':
      case 'tirowill':
      case 'volroll':
      case 'willroll':
        return 'tiro_volonta';
      case 'tiromat':
      case 'tiromateria':
      case 'tiromatter':
      case 'matroll':
      case 'matterroll':
        return 'tiro_materia';
      case 'tiroocu':
      case 'tirooc':
      case 'tirooculum':
      case 'ocuroll':
      case 'oculumroll':
        return 'tiro_oculum';
      case 'tirostat':
      case 'tirostats':
      case 'tiroallstats':
      case 'tirostatistiche':
      case 'tiristats':
      case 'tiristatistiche':
      case 'statroll':
      case 'statsroll':
        return 'tiro_stats';
      case 'tirootherstats':
      case 'tiroaltrestats':
      case 'tiroaltrestatistiche':
      case 'otherstatsroll':
        return 'tiro_other_stats';
      case 'resilienza':
      case 'res':
        return 'resilienza';
      case 'volonta':
      case 'volont':
      case 'vol':
        return 'volonta';
      case 'materia':
      case 'mat':
        return 'materia';
      case 'oculum':
      case 'ocu':
        return 'oculum';
    }

    return null;
  }

  int quickCommandSortIndex(String key) {
    const order = [
      'danni',
      'hp',
      'hp_temp',
      'difesa',
      'reazione',
      'reazione_veloce',
      'vc',
      'cm',
      'iniziativa',
      'movimento',
      'tiro_attacco',
      'tiro_difesa',
      'tiro_resilienza',
      'tiro_volonta',
      'tiro_materia',
      'tiro_oculum',
      'scudo',
      'scudo_oculum',
      'schivata_oculum',
      'resilienza',
      'volonta',
      'materia',
      'oculum',
    ];

    final index = order.indexOf(key);
    return index < 0 ? order.length : index;
  }

  int directTitleStatBonus(String key) {
    var total = 0;

    for (final titolo in titoliCalcolabili) {
      if (!titolo.equipaggiato) continue;

      switch (key) {
        case 'resilienza':
          total +=
              titolo.resilienza + titleGradeStatBonus(titolo, 'resilienza');
          break;
        case 'volonta':
          total += titolo.volonta + titleGradeStatBonus(titolo, 'volonta');
          break;
        case 'materia':
          total += titolo.materia + titleGradeStatBonus(titolo, 'materia');
          break;
        case 'oculum':
          total += titolo.oculum + titleGradeStatBonus(titolo, 'oculum');
          break;
      }
    }

    return total;
  }

  int safeFormulaStatValue(String key, int current, int temp) {
    return max(
      0,
      current +
          conditionalBuffStatBonus(key) +
          temp +
          progressionSurge.statBonus +
          activeStructuredEffectBonus(key) -
          normalShieldBreakPenaltyFor(key),
    );
  }

  Map<String, num> dynamicFormulaValues({
    required int resilienza,
    required int volonta,
    required int materia,
    required int oculum,
  }) {
    final values = <String, num>{};
    final safeKarma = karmaTotale();

    void addAliases(Iterable<String> aliases, int value) {
      for (final alias in aliases) {
        final key = oculumDynamicFormulaKey(alias);
        if (key.isEmpty) continue;
        values[key] = value;
        values[key.replaceAll('_', '')] = value;
      }
    }

    for (final stat in hiddenEyeStats) {
      if (!stat.unlocked) continue;
      final safeTotal =
          stat.valore +
          oculumHiddenEyeDerivedBonusFor(
            level: leggiNumero(livelloController),
            id: stat.id,
            resilienza: resilienza,
            volonta: volonta,
            materia: materia,
            oculum: oculum,
            karma: safeKarma,
          ) +
          activeStructuredEffectBonus(stat.id);
      addAliases(<String>[stat.id, stat.nome], safeTotal);
    }

    final artMaximum = oculumArtMaximumValue(
      level: leggiNumero(livelloController),
      grade: leggiNumero(gradoController),
    );
    for (var i = 0; i < arti.length; i++) {
      final art = arti[i];
      if (!art.sbloccata || !art.inUso) continue;
      final value = art.integritaCorrente < 0
          ? artMaximum
          : art.integritaCorrente.clamp(0, artMaximum).toInt();
      addAliases(<String>['art_${i + 1}', art.nome], value);
    }

    return values;
  }

  /// Contesto usato dal parser delle formule @...
  ///
  /// Non deve chiamare resilienzaTotale(), volontaTotale(), titleQuickBonus(),
  /// artQuickBonus(), dannoTotale() o difesa(): quelle funzioni leggono di nuovo
  /// le formule dei Titoli/Open/Art e causano ricorsione infinita.
  ///
  /// Qui usiamo solo valori gia disponibili e bonus numerici diretti: cosi le
  /// formule tipo @Mat-⅓Vol o @Danni+Scudo restano utili, ma non possono
  /// autodistruggere la build con uno StackOverflow.
  Map<String, num> formulaValueContext() {
    final cached = formulaValueContextCache;
    if (formulaParserCacheRevision == derivedDataRevision && cached != null) {
      return cached;
    }
    final baseRes = safeFormulaStatValue(
      'resilienza',
      currentResilienza(),
      tempResilienza,
    );
    final baseVol = safeFormulaStatValue(
      'volonta',
      currentVolonta(),
      tempVolonta,
    );
    final baseMat = safeFormulaStatValue(
      'materia',
      currentMateria(),
      tempMateria,
    );
    final baseOcu = safeFormulaStatValue('oculum', currentOculum(), tempOculum);
    final res = max(0, baseRes + opposingChaosModifier('resilienza'));
    final vol = max(0, baseVol + opposingChaosModifier('volonta'));
    final mat = max(0, baseMat + opposingChaosModifier('materia'));
    final ocu = oculumAddormentato || isMeccanio || isThunderBot
        ? baseOcu
        : max(0, baseOcu + opposingChaosModifier('oculum'));
    final livelloGrado = bonusLivelloGrado();
    final malusFatica = malusFaticaTiri();
    final vantaggio = vantaggioTiroBonus();
    final dif =
        ((vol + mat) ~/ 2) +
        livelloGrado +
        bonusDifesaRapido() +
        bonusDifesaEquipaggiamento() +
        fallenEyeRareAttributeBonusFor('difesa') +
        posteaParryBonus +
        directSkillNumericBonus('difesa');
    final baseDanni =
        vol +
        bonusDannoArmi() +
        livelloGrado +
        bonusAttaccoRapidoBase() +
        livelloGrado +
        (vol ~/ 3) +
        malusFatica +
        vantaggio +
        fallenEyeRareAttributeBonusFor('danno') +
        posteaParryBonus +
        directSkillNumericBonus('danni');
    final baseHp = max(1, baseRes) * moltiplicatoreHp();
    final baseMovimento = oculumBaseMovement(
      level: leggiNumero(livelloController),
      materia: mat,
    );
    final grado = max(0, leggiNumero(gradoController));
    final baseSchivataOculum = grado ~/ 3;
    final baseReazioni = max(0, leggiNumero(reazioniController)) + (grado ~/ 6);
    final baseReazioniVeloci = max(0, leggiNumero(reazioniVelociController));
    final statRollBaseBonus = livelloGrado + malusFatica;

    final context = Map<String, num>.unmodifiable(<String, num>{
      'potenza_totale':
          baseRes +
          baseVol +
          baseMat +
          baseOcu +
          max(0, leggiNumero(livelloController)) +
          grado * 3,
      'monster_open_bonus': activeStructuredEffectBonus('monster_open_power'),
      'resilienza': res,
      'volonta': vol,
      'materia': mat,
      'oculum': ocu,
      // Standalone percentages intentionally use only the raw current pool.
      // This prevents `@Mat+200%` from recursively scaling Temp, conditions,
      // and other formula-driven bonuses that are already visible on the card.
      'resilienza_percentage_base': max(0, currentResilienza()),
      'volonta_percentage_base': max(0, currentVolonta()),
      'materia_percentage_base': max(0, currentMateria()),
      // Oculum percentages deliberately use the currently available pool,
      // rather than its internal normal component. The sleep state still
      // makes the resource unavailable to every formula.
      'oculum_percentage_base': oculumAddormentato ? 0 : max(0, baseOcu),
      'livello': max(0, leggiNumero(livelloController)),
      'grado': grado,
      'livello_grado': livelloGrado,
      'vantaggio_tiro': vantaggio,
      'vantaggio': vantaggio,
      'fatica': worldNeedsEffectiveAsh(),
      'cenere': worldNeedsEffectiveAsh(),
      'hp': max(1, baseHp),
      'hp_current': max(0, leggiNumero(currentHpController)),
      'hp_temp': max(0, leggiNumero(hpTempController)),
      'hp_temp_current': max(0, leggiNumero(hpTempController)),
      'difesa': max(0, dif),
      'resilienza_current': res,
      'volonta_current': vol,
      'materia_current': mat,
      'oculum_current': ocu,
      'resilienza_spent': max(0, raccoltaResilienzaSpesa),
      'volonta_spent': max(0, raccoltaVolontaSpesa),
      'materia_spent': max(0, raccoltaMateriaSpesa),
      'oculum_spent': max(0, raccoltaOculumSpesa),
      'stats_skill_spent': max(
        0,
        raccoltaResilienzaSpesa +
            raccoltaVolontaSpesa +
            raccoltaMateriaSpesa +
            raccoltaOculumSpesa,
      ),
      'tiro_resilienza': max(0, (res ~/ 2) + statRollBaseBonus + vantaggio),
      'tiro_volonta': max(0, (vol ~/ 2) + statRollBaseBonus + vantaggio),
      'tiro_materia': max(0, (mat ~/ 2) + statRollBaseBonus + vantaggio),
      'tiro_oculum': max(0, (ocu ~/ 2) + statRollBaseBonus + vantaggio),
      'vc': max(
        0,
        livelloGrado +
            (vol ~/ 3) +
            leggiNumero(vcRapidoController) +
            malusFatica +
            vantaggio,
      ),
      'cm': max(
        0,
        livelloGrado + (mat ~/ 2) + bonusCmRapido() + malusFatica + vantaggio,
      ),
      'iniziativa': max(0, livelloGrado + (mat ~/ 5) + malusFatica + vantaggio),
      'movimento': max(0, baseMovimento),
      'tiro_attacco': max(
        0,
        livelloGrado +
            (vol ~/ 3) +
            leggiNumero(vcRapidoController) +
            malusFatica +
            vantaggio,
      ),
      'tiro_difesa': max(
        0,
        livelloGrado + (mat ~/ 2) + bonusCmRapido() + malusFatica + vantaggio,
      ),
      'danni': max(0, baseDanni),
      'reazione': max(0, baseReazioni),
      'reazioni': max(0, baseReazioni),
      'reazione_veloce': max(0, baseReazioniVeloci),
      'reazioni_veloci': max(0, baseReazioniVeloci),
      'scudo': max(0, leggiNumero(scudoController)),
      'scudo_current': max(0, leggiNumero(scudoController)),
      'scudo_oculum': max(0, leggiNumero(scudoOculumController)),
      'scudo_oculum_current': max(0, leggiNumero(scudoOculumController)),
      'schivata_oculum': max(0, baseSchivataOculum),
      'schivate_oculum': max(0, baseSchivataOculum),
      ...dynamicFormulaValues(
        resilienza: res,
        volonta: vol,
        materia: mat,
        oculum: ocu,
      ),
    });
    formulaParserCacheRevision = derivedDataRevision;
    formulaValueContextCache = context;
    // Publish the recursion-safe context before reading real totals. Passive
    // PT commands are excluded, so PT cannot bootstrap its own statistics.
    if (schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length) {
      formulaValueContextCache = Map<String, num>.unmodifiable({
        ...context,
        'potenza_totale': scoutTotalPowerAt(schedaCorrente),
      });
    }
    return formulaValueContextCache!;
  }

  Map<String, int> parseTitleQuickCommands(String text) {
    final result = <String, int>{};
    if (text.trim().isEmpty) return result;

    for (final rawCommand in parseQuickCommandsDetailed(text)) {
      final command = oculumEffectiveFormulaCommand(rawCommand);
      if (!command.valid) continue;
      final value = triggeredFormulaCommandValue(command);
      if (value == 0) continue;
      result.update(
        command.key,
        (current) => current + value,
        ifAbsent: () => value,
      );
    }

    return result;
  }

  List<OculumFormulaCommand> parseQuickCommandsDetailed(String text) {
    if (text.trim().isEmpty) return const <OculumFormulaCommand>[];
    if (formulaParserCacheRevision != derivedDataRevision) {
      formulaValueContextCache = null;
      formulaCommandCache.clear();
      formulaParserCacheRevision = derivedDataRevision;
    }
    final cached = formulaCommandCache.remove(text);
    if (cached != null) {
      formulaCommandCache[text] = cached;
      return cached;
    }
    final parsed = List<OculumFormulaCommand>.unmodifiable(
      oculumParseFormulaCommands(
        oculumPassiveQuickTextWithoutTotalPower(text),
        formulaValueContext(),
      ),
    );
    while (formulaCommandCache.length >= 512) {
      formulaCommandCache.remove(formulaCommandCache.keys.first);
    }
    formulaCommandCache[text] = parsed;
    return parsed;
  }

  int triggeredFormulaCommandValue(OculumFormulaCommand command) {
    if (!command.valid) return 0;
    final multiplier = formulaTriggerMultiplier(command);
    if (multiplier <= 0) return 0;
    return command.value * multiplier;
  }

  int formulaTriggerMultiplier(OculumFormulaCommand command) {
    final raw = command.triggerRaw.trim();
    if (raw.isEmpty) return 1;

    final everyMultiplier = formulaEveryTriggerMultiplier(raw);
    if (everyMultiplier != null) return everyMultiplier;

    final normalized = oculumNormalizeFormulaTriggerText(raw);
    if (normalized.isEmpty) return 1;

    final eventTrigger = oculumEventTriggerCanonical(raw);
    if (eventTrigger.isNotEmpty) {
      switch (eventTrigger) {
        case 'OnHit':
          final baseHp = (formulaValueContext()['hp'] ?? 0).round();
          return hpCorrenti() < baseHp ? 1 : 0;
        case 'OnCrit':
          return tiroCriticoVenti || tiroCriticoUno ? 1 : 0;
        case 'OnMaxCrit':
          return tiroCriticoVenti ? 1 : 0;
        case 'On1Crit':
          return tiroCriticoUno ? 1 : 0;
        case 'OnShieldBreaks':
          return scudoRefullTarget() > 0 && scudo() <= 0 ? 1 : 0;
      }
    }

    final keyThenDelta = RegExp(
      r'^([A-Za-zÀ-ÖØ-öø-ÿ_]+)([+-])(.+)$',
    ).firstMatch(normalized);
    if (keyThenDelta != null) {
      return formulaTriggerDeltaMultiplier(
        keyThenDelta.group(1) ?? '',
        keyThenDelta.group(2) ?? '-',
        keyThenDelta.group(3) ?? '',
      );
    }

    final deltaThenKey = RegExp(
      r'^([+-])(.+?)([A-Za-zÀ-ÖØ-öø-ÿ_]+)$',
    ).firstMatch(normalized);
    if (deltaThenKey != null) {
      return formulaTriggerDeltaMultiplier(
        deltaThenKey.group(3) ?? '',
        deltaThenKey.group(1) ?? '-',
        deltaThenKey.group(2) ?? '',
      );
    }

    return 0;
  }

  int? formulaEveryTriggerMultiplier(String rawTrigger) {
    final spec = oculumParseEveryTriggerSpec(rawTrigger);
    if (spec == null) return null;

    final sourceValue = formulaEveryTriggerSourceValue(spec.sourceKey);
    if (sourceValue <= 0) return 0;
    return max(0, sourceValue ~/ spec.divisor);
  }

  int formulaEveryTriggerSourceValue(String sourceKey) {
    if (_formulaTriggerSourceStack.contains(sourceKey)) return 0;

    _formulaTriggerSourceStack.add(sourceKey);
    try {
      return formulaEveryTriggerSourceValueUnchecked(sourceKey);
    } finally {
      _formulaTriggerSourceStack.removeLast();
    }
  }

  int formulaEveryTriggerSourceValueUnchecked(String sourceKey) {
    if (sourceKey.endsWith('_spent')) {
      final key = sourceKey.substring(0, sourceKey.length - '_spent'.length);
      final recordedSpent = formulaRecordedStatSpentValue(key);
      if (recordedSpent != null) return recordedSpent;
      return max(
        0,
        formulaSpentBaselineValue(key) - formulaSpentCurrentValue(key),
      );
    }

    if (sourceKey.endsWith('_total')) {
      final key = sourceKey.substring(0, sourceKey.length - '_total'.length);
      return max(0, formulaTriggerBaselineValue(key));
    }

    if (sourceKey.endsWith('_current')) {
      final key = sourceKey.substring(0, sourceKey.length - '_current'.length);
      return max(0, formulaTriggerCurrentValue(key));
    }

    return 0;
  }

  int? formulaRecordedStatSpentValue(String key) {
    int directBonus(String spentKey) {
      var total = 0;
      final texts = <String>[];
      for (final titolo in titoliCalcolabili) {
        if (titolo.equipaggiato) texts.addAll(activeTitleQuickTexts(titolo));
      }
      for (final art in arti) {
        if (art.sbloccata) texts.addAll(activeArtQuickTexts(art));
      }
      for (final item in inventario) {
        if (item.equipaggiata) texts.addAll(activeItemQuickTexts(item));
      }
      for (final skill in skills) {
        if (skill.equipaggiata) texts.addAll(skillQuickCommandTexts(skill));
      }
      texts.add(buffMalusRapidiController.text);
      for (final text in texts) {
        for (final command in parseQuickCommandsDetailed(text)) {
          if (command.valid && !command.hasTrigger && command.key == spentKey) {
            total += command.value;
          }
        }
      }
      return total;
    }

    switch (key) {
      case 'resilienza':
        return max(
          0,
          raccoltaResilienzaSpesa + directBonus('resilienza_spent'),
        );
      case 'volonta':
        return max(0, raccoltaVolontaSpesa + directBonus('volonta_spent'));
      case 'materia':
        return max(0, raccoltaMateriaSpesa + directBonus('materia_spent'));
      case 'oculum':
        return max(0, raccoltaOculumSpesa + directBonus('oculum_spent'));
      default:
        return null;
    }
  }

  int formulaSpentBaselineValue(String key) {
    switch (key) {
      case 'resilienza':
      case 'volonta':
      case 'materia':
      case 'oculum':
        return statMassimo(key);
      case 'hp':
        return maxHp();
      case 'hp_temp':
        return max(
          0,
          leggiNumero(hpTempController) + max(0, runtimeQuickBonus('hp_temp')),
        );
      case 'scudo':
        return scudoRefullTarget();
      case 'scudo_oculum':
        return scudoOculumMax();
      default:
        return formulaTriggerBaselineValue(key);
    }
  }

  int formulaSpentCurrentValue(String key) {
    switch (key) {
      case 'resilienza':
      case 'volonta':
      case 'materia':
      case 'oculum':
        return currentStatValue(key);
      case 'hp':
        return hpCorrenti();
      case 'hp_temp':
        return hpTemp();
      case 'scudo':
        return scudo();
      case 'scudo_oculum':
        return scudoOculum();
      default:
        return formulaTriggerCurrentValue(key);
    }
  }

  int formulaBaseStatBaselineValue(String key) {
    int base;
    int temp;
    switch (key) {
      case 'resilienza':
        base = resilienzaBase();
        temp = tempResilienza;
        break;
      case 'volonta':
        base = volontaBase();
        temp = tempVolonta;
        break;
      case 'materia':
        base = materiaBase();
        temp = tempMateria;
        break;
      case 'oculum':
        base = oculumBase();
        temp = tempOculum;
        break;
      default:
        return (formulaValueContext()[key] ?? 0).round();
    }

    return max(
      0,
      base +
          directTitleStatBonus(key) +
          directSkillNumericBonus(key) +
          conditionalBuffStatBonus(key) +
          temp,
    );
  }

  String formulaEveryTriggerSourceLabel(String sourceKey) {
    if (sourceKey.endsWith('_spent')) {
      final key = sourceKey.substring(0, sourceKey.length - '_spent'.length);
      return '${formulaStatLabel(key)} spesi';
    }
    if (sourceKey.endsWith('_total')) {
      final key = sourceKey.substring(0, sourceKey.length - '_total'.length);
      return '${formulaStatLabel(key)} totale';
    }
    if (sourceKey.endsWith('_current')) {
      final key = sourceKey.substring(0, sourceKey.length - '_current'.length);
      return '${formulaStatLabel(key)} attuali';
    }
    return sourceKey;
  }

  String formulaStatLabel(String key) {
    switch (key) {
      case 'resilienza':
        return 'RES';
      case 'volonta':
        return 'VOL';
      case 'materia':
        return 'MAT';
      case 'oculum':
        return 'OCU';
      case 'hp':
        return 'HP';
      case 'scudo':
        return t('Scudo', 'Shield');
      case 'scudo_oculum':
        return t('Scudo Oculum', 'Oculum Shield');
      case 'danni':
        return t('Danni', 'Damage');
      case 'difesa':
        return t('Difesa', 'Defense');
      case 'iniziativa':
        return t('Iniziativa', 'Initiative');
      default:
        return key;
    }
  }

  String formulaTriggerDetail(OculumFormulaCommand command) {
    final raw = command.triggerRaw.trim();
    if (raw.isEmpty) return '';

    final spec = oculumParseEveryTriggerSpec(raw);
    if (spec != null) {
      final sourceValue = formulaEveryTriggerSourceValue(spec.sourceKey);
      final multiplier = max(0, sourceValue ~/ spec.divisor);
      return '${formulaEveryTriggerSourceLabel(spec.sourceKey)} $sourceValue / ${spec.divisor} = x$multiplier';
    }

    final multiplier = formulaTriggerMultiplier(command);
    return '$raw = x$multiplier';
  }

  int formulaTriggerDeltaMultiplier(
    String rawKey,
    String sign,
    String rawAmount,
  ) {
    final key = oculumStatKey(rawKey);
    if (key.isEmpty) return 0;

    double amountValue;
    try {
      amountValue = oculumEvaluateFormula(rawAmount, formulaValueContext());
    } catch (_) {
      return 0;
    }
    final amount = max(1, oculumRoundFormulaResult(amountValue).abs());
    final baseline = formulaTriggerBaselineValue(key);
    final current = formulaTriggerCurrentValue(key);
    final delta = sign == '-' ? baseline - current : current - baseline;
    if (delta <= 0) return 0;
    return max(0, delta ~/ amount);
  }

  int formulaTriggerBaselineValue(String key) {
    if (key.endsWith('_current')) {
      final baseKey = key.substring(0, key.length - '_current'.length);
      return formulaTriggerCurrentValue(baseKey);
    }
    if (key.endsWith('_total')) {
      final baseKey = key.substring(0, key.length - '_total'.length);
      return formulaTriggerBaselineValue(baseKey);
    }

    switch (key) {
      case 'resilienza':
      case 'volonta':
      case 'materia':
      case 'oculum':
        return formulaBaseStatBaselineValue(key);
      case 'hp':
        return max(1, formulaBaseStatBaselineValue('resilienza')) *
            moltiplicatoreHp();
      case 'hp_temp':
        return max(0, leggiNumero(hpTempController));
      case 'scudo':
        return max(0, leggiNumero(scudoController));
      case 'scudo_oculum':
        return max(0, leggiNumero(scudoOculumController));
      default:
        return (formulaValueContext()[key] ?? 0).round();
    }
  }

  int formulaTriggerCurrentValue(String key) {
    if (key.endsWith('_current')) {
      final baseKey = key.substring(0, key.length - '_current'.length);
      return formulaTriggerCurrentValue(baseKey);
    }
    if (key.endsWith('_total')) {
      final baseKey = key.substring(0, key.length - '_total'.length);
      return formulaTriggerBaselineValue(baseKey);
    }

    switch (key) {
      case 'resilienza':
        return safeFormulaStatValue(
          'resilienza',
          currentResilienza(),
          tempResilienza,
        );
      case 'volonta':
        return safeFormulaStatValue('volonta', currentVolonta(), tempVolonta);
      case 'materia':
        return safeFormulaStatValue('materia', currentMateria(), tempMateria);
      case 'oculum':
        return safeFormulaStatValue('oculum', currentOculum(), tempOculum);
      case 'hp':
        // Non usare hpCorrenti() qui: hpCorrenti() chiama maxHp(), maxHp()
        // legge i bonus rapidi e quindi puo rientrare nel parser dei comandi @.
        // Con trigger tipo @Stats+1 ogni 50 HPSpesi questo causava StackOverflow.
        // Per i trigger serve solo lo snapshot corrente scritto nella scheda.
        return max(0, leggiNumero(currentHpController));
      case 'hp_temp':
        return max(0, leggiNumero(hpTempController));
      case 'scudo':
        return max(0, leggiNumero(scudoController));
      case 'scudo_oculum':
        return max(0, leggiNumero(scudoOculumController));
      default:
        return (formulaValueContext()[key] ?? 0).round();
    }
  }

  void addTitleQuickCommands(Map<String, int> target, String text) {
    final parsed = parseTitleQuickCommands(text);
    for (final entry in parsed.entries) {
      target.update(
        entry.key,
        (current) => current + entry.value,
        ifAbsent: () => entry.value,
      );
    }
  }

  List<String> quickCommandDetailsForTexts(Iterable<String> texts, String key) {
    final details = <String>[];

    for (final text in texts) {
      for (final rawCommand in parseQuickCommandsDetailed(text)) {
        final command = oculumEffectiveFormulaCommand(rawCommand);
        if (!command.valid || command.key != key) continue;

        final multiplier = formulaTriggerMultiplier(command);
        if (multiplier <= 0) continue;

        final total = command.value * multiplier;
        if (total == 0) continue;

        final triggerDetail = formulaTriggerDetail(command);
        final sign = command.value >= 0 ? '+' : '';
        final totalSign = total >= 0 ? '+' : '';
        if (triggerDetail.isEmpty || multiplier == 1) {
          details.add(
            '@${command.key}$sign${command.value} = $totalSign$total',
          );
        } else {
          details.add(
            '@${command.key}$sign${command.value} ($triggerDetail) = $totalSign$total',
          );
        }
      }
    }

    return details;
  }

  List<String> quickCommandRuntimeDetails(String key) {
    final details = <String>[];

    void addDetails(String source, Iterable<String> texts) {
      for (final detail in quickCommandDetailsForTexts(texts, key)) {
        details.add('$source: $detail');
      }
    }

    for (final titolo in titoliCalcolabili) {
      if (!titolo.equipaggiato) continue;
      addDetails(
        titolo.nome.trim().isEmpty ? 'Titolo' : titolo.nome,
        activeTitleQuickTexts(titolo),
      );
    }

    for (final art in arti) {
      if (!art.sbloccata || !art.inUso) continue;
      addDetails(
        art.nome.trim().isEmpty ? 'Art' : art.nome,
        activeArtQuickTexts(art),
      );
    }

    for (final item in inventario) {
      if (!item.equipaggiata) continue;
      addDetails(
        item.nome.trim().isEmpty ? 'Oggetto' : item.nome,
        activeItemQuickTexts(item),
      );
    }

    for (final skill in skills) {
      if (!skill.equipaggiata) continue;
      addDetails(
        skill.nome.trim().isEmpty ? 'Skill' : skill.nome,
        skillQuickCommandTexts(skill),
      );
    }

    addDetails('Buff/Malus', [buffMalusRapidiController.text]);

    if (details.length <= 6) return details;
    return <String>[
      ...details.take(6),
      '+${details.length - 6} altri dettagli @',
    ];
  }

  Map<String, int> titleQuickBonuses(OculumTitle titolo) {
    final bonuses = <String, int>{};

    for (final text in activeTitleQuickTexts(titolo)) {
      addTitleQuickCommands(bonuses, text);
    }

    if (identical(titolo, titoloSempreVisibile)) {
      final structured = <String, int>{
        'resilienza':
            titolo.resilienza +
            titleGradeStatBonus(titolo, 'resilienza') +
            buffCondizionaleResilienza(titolo),
        'volonta':
            titolo.volonta +
            titleGradeStatBonus(titolo, 'volonta') +
            buffCondizionaleVolonta(titolo),
        'materia':
            titolo.materia +
            titleGradeStatBonus(titolo, 'materia') +
            buffCondizionaleMateria(titolo),
        'oculum':
            titolo.oculum +
            titleGradeStatBonus(titolo, 'oculum') +
            buffCondizionaleOculum(titolo),
      };
      for (final key in {...bonuses.keys, ...structured.keys}) {
        // Only numeric stat bonuses, never resources, costs or multipliers.
        if (!const {
          'resilienza',
          'volonta',
          'materia',
          'oculum',
          'danni',
          'difesa',
          'vc',
          'cm',
          'hp',
          'hp_temp',
          'iniziativa',
          'riflessi',
          'movimento',
          'scudo',
          'scudo_oculum',
          'reazione',
          'reazione_veloce',
          'tiro_attacco',
          'tiro_difesa',
          'tiro_resilienza',
          'tiro_volonta',
          'tiro_materia',
          'tiro_oculum',
          'schivata_oculum',
        }.contains(key)) {
          continue;
        }
        final raw = bonuses[key] ?? 0;
        bonuses[key] =
            raw + oculumPublicTitleStatBonus(raw + (structured[key] ?? 0));
      }
    }

    return bonuses;
  }

  String activeQuickCommandText() {
    if (activeQuickCommandTextCacheRevision == derivedDataRevision) {
      return activeQuickCommandTextCache;
    }
    final parts = <String>[];
    for (final titolo in titoli) {
      if (!titolo.equipaggiato) continue;
      parts.addAll(activeTitleQuickTexts(titolo));
    }
    // I tratti razziali sono Titoli innati: i loro comandi devono entrare
    // nella medesima sorgente dei bonus effettivi. Senza questo passaggio un
    // tratto del Monster Book come @Riflessi+5 rimaneva soltanto descrittivo.
    for (final tratto in trattiRazziali) {
      if (!tratto.equipaggiato) continue;
      parts.addAll(activeTitleQuickTexts(tratto));
    }
    for (final art in arti) {
      if (!art.sbloccata || !art.inUso) continue;
      parts.addAll(activeArtQuickTexts(art));
    }
    for (final item in inventario) {
      if (!item.equipaggiata) continue;
      parts.addAll(activeItemQuickTexts(item));
    }
    for (final skill in skills) {
      if (!skill.equipaggiata) continue;
      parts.addAll(skillQuickCommandTexts(skill));
    }
    parts.add(buffMalusRapidiController.text);
    final text = parts.where((text) => text.trim().isNotEmpty).join('\n');
    activeQuickCommandTextCacheRevision = derivedDataRevision;
    activeQuickCommandTextCache = text;
    return text;
  }

  int quickResilienzaBonusFromTexts(Iterable<String> texts) {
    var total = 0;
    for (final text in texts) {
      total += parseTitleQuickCommands(text)['resilienza'] ?? 0;
    }
    return total;
  }

  int titleQuickResilienzaBonus(OculumTitle titolo) {
    return quickResilienzaBonusFromTexts(activeTitleQuickTexts(titolo));
  }

  int skillQuickResilienzaBonus(CharacterSkill skill) {
    return quickResilienzaBonusFromTexts(skillQuickCommandTexts(skill));
  }

  int conditionalResilienzaBonus(Iterable<ConditionalBuffEntry> buffs) {
    var total = 0;
    for (final buff in buffs) {
      if (buff.attivo) total += buff.resilienza;
    }
    return total;
  }

  Iterable<String> activeTitleQuickTexts(OculumTitle titolo) sync* {
    yield* oculumActiveTitleFormulaTexts(titolo);
  }

  Map<String, int> detectedTitleQuickCommands(OculumTitle titolo) {
    final detected = <String, int>{};

    void add(String text) => addTitleQuickCommands(detected, text);

    add(titolo.buff);
    add(titolo.puntoCieco);
    add(titolo.openBuff);

    for (final open in titolo.openExtra) {
      add(open.openBuff);
    }

    return detected;
  }

  int titleQuickBonus(String key) {
    int total = 0;
    for (final titolo in titoliCalcolabili) {
      if (!titolo.equipaggiato) continue;
      total += titleQuickBonuses(titolo)[key] ?? 0;
    }
    return total;
  }

  bool isDefiledArt(CharacterArt art) {
    return oculumRecognizedArtKind(art) == 'defiled';
  }

  bool isRuneArt(CharacterArt art) {
    final normalized = oculumNormalizeText(
      cleanUiText('${art.tipo} ${art.nome}'),
    );
    return normalized.contains('rune') ||
        normalized.contains('runica') ||
        normalized.contains('runico');
  }

  int artMaxLevel(CharacterArt art) {
    if (isDefiledArt(art)) return 5;
    if (isRuneArt(art)) return 4;
    return 3;
  }

  String artLevelRoman(int level) {
    switch (level) {
      case 1:
        return 'I';
      case 2:
        return 'II';
      case 3:
        return 'III';
      case 4:
        return 'IV';
      case 5:
        return 'V';
      default:
        return '0';
    }
  }

  CharacterArt? parentArtForSkill(ArtSkill target) {
    for (final art in arti) {
      for (final skill in art.skills) {
        if (identical(skill, target)) return art;
      }
    }
    return null;
  }

  int artSkillMaxLevel(ArtSkill skill) {
    final art = parentArtForSkill(skill);
    return art == null ? 5 : artMaxLevel(art);
  }

  int artSkillBonusLevel(ArtSkill skill) {
    return skill.livello.clamp(0, artSkillMaxLevel(skill)).toInt();
  }

  bool artOpenSbloccata(CharacterArt art) {
    if (art.riteKind == 'defiled') return _riteDefiledOpenAvailable(art);
    if (oculumIsMonsterWeakOpen(art)) {
      return art.sbloccata &&
          leggiNumero(livelloController) >= _monsterWeakOpenLevel;
    }
    if (art.openName == 'Portali del nucleo') {
      return art.sbloccata && leggiNumero(livelloController) >= 6;
    }
    if (art.openDescriptionEffects.any(
      (effect) => effect.id.startsWith('monster_open_ultimate_'),
    )) {
      final required =
          int.tryParse(
            RegExp(
                  r'Richiede livello\s+(\d+)',
                  caseSensitive: false,
                ).firstMatch(art.openDescription)?.group(1) ??
                '',
          ) ??
          0;
      return art.sbloccata && leggiNumero(livelloController) >= required;
    }
    if (art.openName == 'Masso Slime' &&
        art.skills.any((skill) => skill.nome == 'Palla di Roccia Slime')) {
      return art.sbloccata && leggiNumero(livelloController) >= 15;
    }
    if (art.openName == 'Pioggia di aculei' &&
        art.skills.any((s) => s.nome == 'Armatura sottopelle')) {
      return art.sbloccata && leggiNumero(livelloController) >= 10;
    }
    return art.sbloccata && oculumArtHasDistinctThirdForms(art);
  }

  int artLivelloComune(CharacterArt art) {
    if (art.skills.isEmpty) return 0;
    return art.skills
        .map((skill) => artSkillBonusLevel(skill))
        .reduce((value, element) => min(value, element));
  }

  String artSkillActiveLevelText(ArtSkill skill) {
    return artSkillTextForLevel(skill, artSkillBonusLevel(skill));
  }

  String artSkillTextForLevel(ArtSkill skill, int level) {
    switch (level.clamp(0, 5).toInt()) {
      case 1:
        return skill.evo1;
      case 2:
        return skill.evo2;
      case 3:
        return skill.evo3;
      case 4:
        return skill.evo4;
      case 5:
        return skill.evo5;
      default:
        return '';
    }
  }

  int artSkillQuickResilienzaBonusAtLevel(ArtSkill skill, int level) {
    return quickResilienzaBonusFromTexts([artSkillTextForLevel(skill, level)]);
  }

  int artOpenQuickResilienzaBonus(CharacterArt art) {
    return quickResilienzaBonusFromTexts([art.openBuff]);
  }

  int titleOpenRuntimeResilienzaBonus(OculumTitle titolo) {
    return quickResilienzaBonusFromTexts([titolo.openBuff]) +
        conditionalResilienzaBonus(titolo.openConditionalBuffs);
  }

  int extraOpenRuntimeResilienzaBonus(TitleOpenEntry open) {
    return quickResilienzaBonusFromTexts([open.openBuff]) +
        conditionalResilienzaBonus(open.conditionalBuffs);
  }

  int activeTitleOpenRuntimeResilienzaBonus(OculumTitle titolo) {
    var total = 0;
    if (titolo.openAttiva) {
      total += titleOpenRuntimeResilienzaBonus(titolo);
    }
    for (final open in titolo.openExtra) {
      if (open.attiva) total += extraOpenRuntimeResilienzaBonus(open);
    }
    return total;
  }

  void disattivaOpenDelTitolo(OculumTitle titolo) {
    final deltaRes = titolo.equipaggiato
        ? -activeTitleOpenRuntimeResilienzaBonus(titolo)
        : 0;
    titolo.openAttiva = false;
    deactivateTitleOpenBuffCycle(titolo);
    for (final open in titolo.openExtra) {
      open.attiva = false;
      deactivateTitleOpenBuffCycle(titolo, extra: open);
    }
    if (deltaRes != 0) rimarginaHpDaAumentoResilienza(deltaRes);
  }

  String? availableTitleSlot(OculumTitle title) {
    if (title.equipaggiato || trattiRazziali.contains(title)) {
      return title.equippedSlotPool;
    }
    final preferred = normalizeTitleCategory(title.tipo);
    return oculumChooseTitleSlot(
      preferredPool: preferred,
      preferredUsed: titleSlotsUsed(preferred, including: title),
      preferredCapacity: titleSlotCapacity(preferred),
      standardUsed: titleSlotsUsed('Standard', including: title),
      standardCapacity: titleSlotCapacity('Standard') ?? 0,
    );
  }

  bool ensureTitleSlotAvailable(OculumTitle title) {
    if (title.equipaggiato || trattiRazziali.contains(title)) return true;
    final selected = availableTitleSlot(title);
    if (selected != null) {
      title.equippedSlotPool = selected;
      return true;
    }
    aggiungiLog(
      '[TITOLI] Nessuno slot dedicato o comune disponibile per ${title.nome}.',
    );
    showTitleSlots();
    return false;
  }

  void equipaggiaTitoloPerOpen(OculumTitle titolo) {
    if (titolo.equipaggiato) return;
    final runtimeRes =
        titleQuickResilienzaBonus(titolo) + buffCondizionaleResilienza(titolo);
    titolo.equipaggiato = true;
    applicaBonusTitoloAttuali(titolo, 1);
    rimarginaHpDaAumentoResilienza(runtimeRes);
  }

  void disattivaTutteLeOpen({
    OculumTitle? exceptTitle,
    TitleOpenEntry? exceptOpenExtra,
    CharacterArt? exceptArt,
    InventoryItem? exceptItem,
    CharacterSkill? exceptItemOpen,
  }) {
    clearStatOpenBuffs();
    void scanTitles(List<OculumTitle> list) {
      for (final titolo in list) {
        final keepMain =
            exceptTitle != null &&
            identical(titolo, exceptTitle) &&
            exceptOpenExtra == null;

        if (titolo.openAttiva && !keepMain) {
          if (titolo.equipaggiato) {
            rimarginaHpDaAumentoResilienza(
              -titleOpenRuntimeResilienzaBonus(titolo),
            );
          }
          titolo.openAttiva = false;
          deactivateTitleOpenBuffCycle(titolo);
        }

        for (final open in titolo.openExtra) {
          final keepExtra =
              exceptTitle != null &&
              identical(titolo, exceptTitle) &&
              exceptOpenExtra != null &&
              identical(open, exceptOpenExtra);

          if (open.attiva && !keepExtra) {
            if (titolo.equipaggiato) {
              rimarginaHpDaAumentoResilienza(
                -extraOpenRuntimeResilienzaBonus(open),
              );
            }
            open.attiva = false;
            deactivateTitleOpenBuffCycle(titolo, extra: open);
          }
        }
      }
    }

    scanTitles(titoli);
    scanTitles(trattiRazziali);

    for (final art in arti) {
      if (isDefiledArt(art)) continue;
      if (art.openAttiva && !identical(art, exceptArt)) {
        final artIndex = arti.indexOf(art);
        if (artIndex >= 0) {
          removeActiveStructuredEffectsForSourcePrefix(
            artOpenDisplayName(art, artIndex),
          );
        }
        if (art.sbloccata && artOpenSbloccata(art)) {
          rimarginaHpDaAumentoResilienza(-artOpenQuickResilienzaBonus(art));
        }
        art.openAttiva = false;
        deactivateArtOpenBuffCycle(art);
      }
    }
    deactivateItemOpenBuffs(
      exceptItem: exceptItem,
      exceptAbility: exceptItemOpen,
    );
  }

  void normalizzaOpenAttiveSingole() {
    var activeFound = false;

    void scanTitles(List<OculumTitle> list) {
      for (final titolo in list) {
        if (!titolo.evoluto || !titolo.equipaggiato) {
          if (titolo.openAttiva || titolo.openLifecycle['buffActive'] == true) {
            deactivateTitleOpenBuffCycle(titolo);
          }
          titolo.openAttiva = false;
          for (final open in titolo.openExtra) {
            if (open.attiva || open.openLifecycle['buffActive'] == true) {
              deactivateTitleOpenBuffCycle(titolo, extra: open);
            }
            open.attiva = false;
          }
          continue;
        }

        if (titolo.openAttiva) {
          if (activeFound) {
            deactivateTitleOpenBuffCycle(titolo);
            titolo.openAttiva = false;
          } else {
            activeFound = true;
          }
        }

        for (final open in titolo.openExtra) {
          if (!open.attiva) continue;
          if (activeFound) {
            deactivateTitleOpenBuffCycle(titolo, extra: open);
            open.attiva = false;
          } else {
            activeFound = true;
          }
        }
      }
    }

    scanTitles(titoli);
    scanTitles(trattiRazziali);

    for (final art in arti) {
      if (!art.sbloccata || !artOpenSbloccata(art)) {
        if (art.openAttiva || art.openLifecycle['buffActive'] == true) {
          deactivateArtOpenBuffCycle(art);
        }
        if (art.openAttiva) {
          if (art.sbloccata) {
            rimarginaHpDaAumentoResilienza(-artOpenQuickResilienzaBonus(art));
          }
          final artIndex = arti.indexOf(art);
          if (artIndex >= 0) {
            removeActiveStructuredEffectsForSourcePrefix(
              artOpenDisplayName(art, artIndex),
            );
          }
        }
        art.openAttiva = false;
        continue;
      }

      if (!art.openAttiva) continue;
      if (isDefiledArt(art)) continue;
      if (activeFound) {
        deactivateArtOpenBuffCycle(art);
        art.openAttiva = false;
        final artIndex = arti.indexOf(art);
        if (artIndex >= 0) {
          removeActiveStructuredEffectsForSourcePrefix(
            artOpenDisplayName(art, artIndex),
          );
        }
      } else {
        activeFound = true;
      }
    }
    normalizeItemOpenBuffs(anotherNormalBuffActive: activeFound);
  }

  Map<String, int> artQuickBonuses(CharacterArt art) {
    final bonuses = <String, int>{};
    if (!art.sbloccata || !art.inUso) return bonuses;

    for (final text in activeArtQuickTexts(art)) {
      addTitleQuickCommands(bonuses, text);
    }
    if (oculumRecognizedArtKind(art) == 'illness') {
      for (final key in ['resilienza', 'volonta', 'materia', 'oculum']) {
        bonuses[key] = (bonuses[key] ?? 0) + 5;
      }
    }

    return bonuses;
  }

  Iterable<String> activeArtQuickTexts(CharacterArt art) sync* {
    if (!monsterLootArtCanUse(art)) return;
    if (!art.sbloccata || !art.inUso) return;

    for (final skill in art.skills) {
      if (artSkillBonusLevel(skill) <= 0) continue;
      yield replaceSkillSpentTokens(
        artSkillActiveLevelText(skill),
        skillActivationSpentResources[artSkillActivationKey(art, skill)] ??
            const <String, num>{},
      );
    }

    if (isRuneArt(art)) {
      final runeCustomText = runeArtQuickCustomEffectText(art);
      if (runeCustomText.trim().isNotEmpty) yield runeCustomText;
    }

    if (art.openAttiva && artOpenSbloccata(art)) {
      yield art.openBuff;
    }
  }

  Map<String, int> detectedArtQuickCommands(CharacterArt art) {
    final detected = <String, int>{};
    if (!art.sbloccata) return detected;

    void add(String text) => addTitleQuickCommands(detected, text);

    for (final skill in art.skills) {
      add(skill.evo1);
      add(skill.evo2);
      add(skill.evo3);
      final maxLevel = artMaxLevel(art);
      if (maxLevel >= 4) add(skill.evo4);
      if (maxLevel >= 5) add(skill.evo5);
    }

    add(art.openBuff);

    return detected;
  }

  int artQuickBonus(String key) {
    int total = 0;
    final additionalEmblems = max(
      0,
      arti
              .where(
                (art) =>
                    art.sbloccata && oculumRecognizedArtKind(art) == 'emblem',
              )
              .length -
          1,
    );
    if (key == 'volonta') total += additionalEmblems * 3;
    if (key == 'materia') total += additionalEmblems * 2;
    for (final art in arti) {
      total += artQuickBonuses(art)[key] ?? 0;
    }
    return total;
  }

  Iterable<String> activeItemQuickTexts(InventoryItem item) sync* {
    if (!item.equipaggiata) return;
    if (!canEquipInventoryItem(item)) return;
    yield item.buff;
    if (item.craftData['active'] == true) {
      yield '${item.craftData['activeBuff'] ?? ''}';
    }
    if (item.protegge &&
        item.effettoIntegritaScudo.trim().isNotEmpty &&
        itemIntegrityEffectActive(item)) {
      yield item.effettoIntegritaScudo;
    }
  }

  Map<String, int> itemQuickBonuses(InventoryItem item) {
    final bonuses = <String, int>{};
    if (item.craftData['clothing'] == true) {
      if (!item.equipaggiata || !canEquipInventoryItem(item)) return bonuses;
      final every = max(
        1,
        readIntValue(item.craftData['growthEvery'], fallback: 3),
      );
      if (item.statCrescita != 'oculum' || leggiNumero(oculumController) > 0) {
        bonuses[item.statCrescita] = max(0, item.livelloOggetto) ~/ every;
      }
      for (final text in activeItemQuickTexts(item)) {
        addTitleQuickCommands(bonuses, text);
      }
      if (!oculumIsPosteaReactiveArmor(item) &&
          itemIntegrityShieldCurrent(item) == 0) {
        bonuses.updateAll((key, value) => value ~/ 2);
      }
      applyProtectionQuickWear(item, bonuses);
      return bonuses;
    }
    if (item.equipaggiata &&
        canEquipInventoryItem(item) &&
        item.craftData['senkaMask'] != true &&
        item.craftData['posteaTransformArmor'] != true &&
        (item.arma || item.protegge)) {
      final stat =
          const {
            'resilienza',
            'volonta',
            'materia',
            'oculum',
          }.contains(item.statCrescita)
          ? item.statCrescita
          : (item.arma ? 'volonta' : 'materia');
      if (stat != 'oculum' || leggiNumero(oculumController) > 0) {
        bonuses[stat] =
            max(0, item.livelloOggetto) * item.puntiStatPerLivello.clamp(1, 3);
      }
    }

    for (final text in activeItemQuickTexts(item)) {
      addTitleQuickCommands(bonuses, text);
    }
    applyProtectionQuickWear(item, bonuses);
    return bonuses;
  }

  void applyProtectionQuickWear(InventoryItem item, Map<String, int> bonuses) {
    if (oculumIsPosteaReactiveArmor(item)) {
      bonuses.updateAll((_, value) => oculumEquipmentWearValue(item, value));
      return;
    }
    final defense = bonuses['difesa'] ?? 0;
    if (defense <= 0 || oculumWearProtectionKind(item) == null) return;
    final direct = max(0, item.bonusDifesa + itemGrade(item) * 2);
    bonuses['difesa'] =
        oculumEquipmentWearValue(item, direct + defense) -
        oculumEquipmentWearValue(item, direct);
  }

  int itemQuickBonus(String key) {
    int total = 0;
    for (final item in inventario) {
      total += itemQuickBonuses(item)[key] ?? 0;
    }
    return total;
  }

  List<String> get titleCategoryOrder => const [
    'Titoli del Fato',
    'Titolo Azione',
    'Titolo Item',
    'Titolo Malanno',
    'Titolo Benessere',
    'Titoli Di Apprendimento',
    'Titolo Chaos',
    'Titoli Alchimia/Magia',
    'Titoli Attributo',
    'Altri Titoli',
  ];

  String normalizeTitleCategory(String rawType) {
    final type = rawType.toLowerCase().trim();

    if (type.contains('fato') || type.contains('fate')) {
      return 'Titoli del Fato';
    }
    if (type.contains('azione') || type.contains('action')) {
      return 'Titolo Azione';
    }
    if (type.contains('item') || type.contains('oggetto')) {
      return 'Titolo Item';
    }
    if (type.contains('malanno') || type.contains('illness')) {
      return 'Titolo Malanno';
    }
    if (type.contains('benessere') || type.contains('wellness')) {
      return 'Titolo Benessere';
    }
    if (type.contains('apprendimento') || type.contains('learning')) {
      return 'Titoli Di Apprendimento';
    }
    if (type.contains('chaos') || type.contains('caos')) {
      return 'Titolo Chaos';
    }
    if (type.contains('alchimia') ||
        type.contains('magia') ||
        type.contains('alchemy') ||
        type.contains('magic')) {
      return 'Titoli Alchimia/Magia';
    }
    if (type.contains('attributo') || type.contains('attribute')) {
      return 'Titoli Attributo';
    }

    return 'Altri Titoli';
  }

  String titleCategorySlug(String category) {
    return category
        .toLowerCase()
        .replaceAll('/', '_')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }

  int learningTitleSlotCapacity() =>
      oculumLearningTitleCapacity(leggiNumero(gradoController));

  String titleSlotPool(OculumTitle title) {
    if (title.equippedSlotPool.trim().isNotEmpty) {
      return title.equippedSlotPool.trim();
    }
    final category = normalizeTitleCategory(title.tipo);
    return const {
          'Titoli Di Apprendimento',
          'Titolo Malanno',
          'Titolo Benessere',
          'Titolo Chaos',
          'Titoli Alchimia/Magia',
          'Titoli Attributo',
          'Titoli del Fato',
        }.contains(category)
        ? category
        : 'Standard';
  }

  int? titleSlotCapacity(String pool) => switch (pool) {
    'Standard' => oculumStandardTitleCapacity(leggiNumero(gradoController)),
    'Titoli Di Apprendimento' => learningTitleSlotCapacity(),
    'Titolo Malanno' => max(0, resilienzaBase()) ~/ 6,
    'Titolo Chaos' => max(0, -karmaTotale()) ~/ 10,
    'Titoli Alchimia/Magia' => max(
      rebirthato ? 1 : 0,
      max(0, leggiNumero(gradoController)),
    ),
    'Titoli del Fato' =>
      fateArtSlotMilestones.length + min(3, chainedFateCompletedIds.length),
    _ => null,
  };

  int titleSlotsUsed(String pool, {OculumTitle? including}) {
    final equipped = titoli
        .where(
          (t) =>
              (t.equipaggiato || identical(t, including)) &&
              titleSlotPool(t) == pool,
        )
        .toList();
    if (pool == 'Titoli Di Apprendimento' && rebirthato) {
      return equipped.length - min(3, equipped.where((t) => t.evoluto).length);
    }
    return equipped.length;
  }

  void showTitleSlots() {
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Titoli indossati · slot disponibili'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final pool in [
                  'Standard',
                  'Titoli Di Apprendimento',
                  'Titolo Malanno',
                  'Titolo Chaos',
                  'Titoli del Fato',
                  'Titoli Alchimia/Magia',
                ])
                  ListTile(
                    title: Text(pool),
                    trailing: Text(
                      '${titleSlotsUsed(pool)} / ${titleSlotCapacity(pool)}',
                    ),
                  ),
                const Text(
                  'Standard: 6 iniziali, 7 al III, 8 al VI, 9 al IX. Apprendimento: 1 iniziale più Grado. Con Rebirth, i primi 3 Evoluti di Apprendimento non occupano slot.',
                ),
                Text(
                  'Chained Fate completati: ${chainedFateCompletedIds.length} · slot Fato ottenuti: ${min(3, chainedFateCompletedIds.length)}',
                ),
                const SizedBox(height: 8),
                const Text(
                  'Benessere non occupa slot. I titoli già salvati non vengono rimossi automaticamente se superano la nuova capacità.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
  }

  String titleCategoryRules(String category) {
    switch (category) {
      case 'Titoli del Fato':
        return t(
          'Si ottengono alla prima forma della prima skill, alla seconda forma della seconda skill e alla terza forma della terza skill. Sono molto potenti, rarissimi anche in roleplay; con Chained Fate possono avere slot unici dedicati.',
          'Earned from the first form of the first skill, the second form of the second skill, and the third form of the third skill. They are very powerful, very rare in roleplay, and Chained Fate can reserve unique slots for them.',
        );
      case 'Titolo Azione':
        return t(
          'Titoli simili ai Titoli del Fato ma meno forti, legati ad azioni importanti, stile, imprese e ricorrenze di gioco.',
          'Titles similar to Fate Titles but weaker, tied to important actions, style, deeds and repeated play patterns.',
        );
      case 'Titolo Item':
        return t(
          'Titoli simili ai Titoli del Fato ma meno forti, legati a oggetti, reliquie, strumenti, armi o item narrativamente centrali.',
          'Titles similar to Fate Titles but weaker, tied to items, relics, tools, weapons or narratively central gear.',
        );
      case 'Titolo Malanno':
        return t(
          'Titoli obbligati da stati fisici, mentali o emotivi alterati. Non si rimuovono volontariamente; ogni 6 Resilienza si ottiene 1 slot Malanno. Se gli slot sono pieni possono sostituire temporaneamente un Titolo Evoluto. Non si masterano e possono evolvere in Titoli Oscuri o Maledetti.',
          'Forced titles from altered physical, mental or emotional states. They cannot be removed voluntarily; every 6 Resilience grants 1 Illness slot. If all slots are full, one Evolved Title may be temporarily displaced. They cannot be mastered and may evolve into Dark or Cursed Titles.',
        );
      case 'Titolo Benessere':
        return t(
          'Titoli aggiuntivi momentanei da benessere mentale, equilibrio fisico o crescita spirituale. Non occupano slot, durano finché resta lo stato positivo e scompaiono con malus gravi, crisi o traumi improvvisi.',
          'Temporary extra titles from mental wellness, physical balance or spiritual growth. They do not use slots, last while the positive state remains, and vanish after severe penalties, crises or sudden trauma.',
        );
      case 'Titoli Di Apprendimento':
        return t(
          'Derivano da addestramento, mastery o tiri critici. Con Rebirth, i primi 3 se Evoluti non occupano slot. Uno slot disponibile fin da subito, più uno per ogni Grado.',
          'Come from training, mastery or critical rolls. With Rebirth, the first 3 do not use slots if Evolved. One slot is available immediately, plus one per Grade.',
        );
      case 'Titolo Chaos':
        return t(
          'Generati dall accettazione del Chaos. Arrivano già evoluti, danno buff molto potenti ma punti ciechi estremi. Possono avere slot separati tramite metodi rari e macabri; la Open e obbligatoria ma poi toglibile.',
          'Generated by accepting Chaos. They arrive already evolved, with very strong buffs and extreme blind spots. They can have separate slots through rare and grim methods; the Open is mandatory but can later be removed.',
        );
      case 'Titoli Alchimia/Magia':
        return t(
          'Legati a pratiche arcane, cerchi, elementi, Oculum e Materia. Rebirth concede uno slot gratuito; senza Rebirth si ottiene 1 slot per aumento di Grado. Non occupano slot standard. Massimo pari al Grado; con Rebirth è utilizzabile uno slot anche al Grado 0.',
          'Tied to arcane practice, circles, elements, Oculum and Materia. Rebirth grants one free slot; without Rebirth, gain 1 slot per Grade increase. They do not use standard slots and the equip cap equals Grade.',
        );
      case 'Titoli Attributo':
        return t(
          'Danno da +1 a +3 ai tiri, fino a +6 Evoluti, +7 Reforgiati, +9 Evoluti e Reforgiati, +1 per Grado e massimo +12. Se almeno 3 parole attive valgono sul tiro, il più aumenta del 25%. Le leggende possono contenere parole di Fato e parole di debolezza.',
          'Grant +1 to +3 on rolls, up to +6 Evolved, +7 Reforged, +9 Evolved and Reforged, +1 per Grade and a +12 cap. If at least 3 active words apply to a roll, the plus rises by 25%. Legends may include Fate words and weakness words.',
        );
      default:
        return t(
          'Titoli editabili liberi. Puoi rinominarli in una categoria regolata quando vuoi: tutti possono avere Open, e le Open restano modificabili.',
          'Free editable titles. You can rename them into a ruled category at any time: all can have Opens, and Opens remain editable.',
        );
    }
  }

  int oculumMassimo() => oculumMassimoNaturale();

  /// The active resource may exceed its natural cap through temporary gains.
  /// Keep the displayed denominator truthful without changing the game cap.
  int oculumDisplayMassimo() => oculumAvailableDisplayMaximum(
    available: oculumTotale(),
    naturalMaximum: oculumMassimo(),
  );

  int statsMassimeTotali() {
    return resilienzaMassimo() +
        volontaMassimo() +
        materiaMassimo() +
        oculumMassimo();
  }

  int currentOculum() => readIntValue(currentOculumController.text);

  int get _currentOculumCapacity =>
      currentStatNaturalControllerMax('oculum') +
      posteaTransformBuffer('oculum');

  int currentOculumRuntimeFloor() => -runtimeCurrentStatBonus('oculum');

  int normalCurrentOculum() {
    return max(
      currentOculumRuntimeFloor(),
      currentOculum() - max(0, temporaryOculum),
    );
  }

  TemporaryOculumState currentTemporaryOculumState() {
    return TemporaryOculumState(
      normalCurrent: normalCurrentOculum(),
      temporary: max(0, temporaryOculum),
      rollsRemaining: max(0, temporaryOculumRollsRemaining),
    );
  }

  bool applyTemporaryOculumState(
    TemporaryOculumState state, {
    bool notifyVisibleChange = true,
    bool deferDerivedCardNotifications = false,
  }) {
    final before = currentOculum();
    temporaryOculum = max(0, state.temporary);
    temporaryOculumRollsRemaining = temporaryOculum > 0
        ? max(0, state.rollsRemaining)
        : 0;
    // Il valore interno può essere negativo quanto il bonus runtime già
    // consumato. Il totale mostrato resta comunque limitato a zero.
    currentOculumController.text = state.total.toString();
    final visibleChanged = before != currentOculum();
    if (visibleChanged && notifyVisibleChange) {
      syncVisibleCurrentStatEditor('oculum');
      if (deferDerivedCardNotifications) {
        invalidateHiddenEyeDerivedCaches(notifyCards: false);
        scheduleHiddenEyeDerivedCardsRefresh();
      } else {
        invalidateHiddenEyeDerivedCaches();
      }
      notifyOculumResourceChanged();
      scheduleRealtimeOculumChanged();
    }
    return visibleChanged;
  }

  int addOculum(
    int amount, {
    Random? random,
    bool scheduleSave = true,
    bool deferDerivedCardNotifications = false,
    bool applySleepingPenalty = true,
  }) {
    if (amount <= 0) return 0;
    if (applySleepingPenalty && hasCondition('vuoto')) {
      ultimoGuadagnoOculumOriginale = amount;
      ultimoGuadagnoOculumEffettivo = 0;
      aggiungiLog(
        t(
          'Vuoto impedisce di recuperare $amount Oculum.',
          'Void prevents recovering $amount Oculum.',
        ),
      );
      return 0;
    }
    final originalAmount = amount;
    if (applySleepingPenalty) {
      amount = oculumGainWhileSleeping(amount, sleeping: oculumAddormentato);
    }
    ultimoGuadagnoOculumOriginale = originalAmount;
    ultimoGuadagnoOculumEffettivo = amount;
    if (amount <= 0) return 0;
    final before = oculumTotale();
    final normalMaximum = _currentOculumCapacity;
    final gemReserve = min(
      statGemOverflow['oculum'] ?? 0,
      max(0, currentTemporaryOculumState().normalCurrent - normalMaximum),
    );
    final next = addOculumToTemporaryState(
      state: currentTemporaryOculumState(),
      normalMaximum: normalMaximum,
      amount: amount,
      difficulty: normalizedCampaignDifficulty(),
      rollDie: (faces) => (random ?? Random()).nextInt(faces) + 1,
      minimumNormalCurrent: currentOculumRuntimeFloor(),
    );
    applyTemporaryOculumState(
      TemporaryOculumState(
        normalCurrent: next.normalCurrent + gemReserve,
        temporary: next.temporary,
        rollsRemaining: next.rollsRemaining,
      ),
      deferDerivedCardNotifications: deferDerivedCardNotifications,
    );
    final applied = max(0, oculumTotale() - before);
    showSheetStatGain('oculum', applied);
    if (scheduleSave && applied > 0) {
      recordCurrentOculumProgress();
      programmaSalvataggio(
        invalidateCaches: false,
        delay: const Duration(milliseconds: 1800),
      );
    }
    return applied;
  }

  int spendOculum(int amount, {bool scheduleSave = true}) {
    if (readIntValue(planarState['mortalKiLock']) > 0) return 0;
    if (amount <= 0) return 0;
    if (hasCondition('oculum_sigillato')) {
      aggiungiLog(
        t(
          'Oculum Sigillato impedisce di spendere Oculum.',
          'Sealed Oculum prevents spending Oculum.',
        ),
      );
      return 0;
    }
    // Costs use the same available total shown on the sheet. A runtime bonus
    // can make this positive while the internal controller is still zero.
    final before = oculumTotale();
    final spendable = min(amount, before);
    if (spendable <= 0) return 0;
    final next = spendOculumFromTemporaryState(
      state: currentTemporaryOculumState(),
      amount: spendable,
      minimumNormalCurrent: currentOculumRuntimeFloor(),
    );
    final overflow = stat35OculumOverflow;
    if (overflow > 0) {
      setStat35OculumOverflow(
        max(0, overflow - (temporaryOculum - next.temporary)),
      );
    }
    applyTemporaryOculumState(next);
    final spent = max(0, before - oculumTotale()).toInt();
    if (spent > 0) recordCombatOculumSpent(spent);
    if (scheduleSave && spent > 0) {
      recordCurrentOculumProgress();
      programmaSalvataggio(invalidateCaches: false);
    }
    return spent;
  }

  void expireTemporaryOculum() {
    if (temporaryOculum <= 0) return;
    applyTemporaryOculumState(
      TemporaryOculumState(
        normalCurrent: normalCurrentOculum(),
        temporary: 0,
        rollsRemaining: 0,
      ),
    );
  }

  String consumoElevatoStatKey(String raw, {String? subtraitGroup}) {
    return oculumRollConsumedStatKey(raw, subtraitGroup: subtraitGroup);
  }

  void applicaConsumoElevatoDopoTiro(String statKey) {
    if (!oculumShouldConsumeRollStat(
      highConsumption: consumoElevato,
      statKey: statKey,
    )) {
      return;
    }
    final before = currentSpendableStatValue(statKey);
    final spent = consumeCurrentStatForRoll(statKey);
    final after = currentSpendableStatValue(statKey);
    final label = switch (statKey) {
      'resilienza' => 'Resilienza',
      'volonta' => t('Volontà', 'Will'),
      'materia' => 'Materia',
      _ => 'Oculum',
    };
    final message = spent > 0
        ? t(
            'Consumo elevato: $label $before -> $after (-1 per il tiro).',
            'High consumption: $label $before -> $after (-1 for the roll).',
          )
        : t(
            'Consumo elevato: $label resta a $after, il minimo consentito.',
            'High consumption: $label remains at $after, its allowed minimum.',
          );
    risultato = risultato.trim().isEmpty ? message : '$risultato $message';
    aggiungiLog(message);
    programmaSalvataggio(
      invalidateCaches: false,
      delay: const Duration(milliseconds: 1800),
    );
  }

  /// Con Consumo elevato, il tiro consuma la risorsa attuale del suo gruppo;
  /// Resilienza e Volontà mantengono sempre almeno 1 punto disponibile.
  int consumeCurrentStatForRoll(String statKey) {
    final normalized = oculumNormalizeArtSkillCostResource(statKey);
    if (!const {
      'resilienza',
      'volonta',
      'materia',
      'oculum',
    }.contains(normalized)) {
      return 0;
    }
    final minimum = oculumCurrentStatRollMinimum(normalized);
    final before = currentSpendableStatValue(normalized);
    if (before <= minimum) return 0;
    if (normalized == 'oculum') {
      final spent = spendOculum(1, scheduleSave: false);
      adjustRecordedStatSpentFromDelta('oculum', -spent);
      return spent;
    }
    currentStatController(normalized).text = (before - 1).toString();
    syncVisibleCurrentStatEditor(normalized);
    notifyActiveSheetSummaryChanged();
    adjustRecordedStatSpentFromDelta(normalized, -1);
    return 1;
  }

  /// Fortuna is a separate, optional pool: it never falls back to a base stat.
  int consumeFortunaForRoll() {
    if (fortuna <= 0) return 0;
    fortuna -= 1;
    notifyActiveSheetSummaryChanged();
    return 1;
  }

  List<String> applicaStatiOculumDaTestoSkill(
    String text, {
    String source = '@effetto',
  }) {
    final normalized = oculumNormalizeText(text);
    final applied = <String>[];
    if (normalized.contains('@oculumaddormentato') ||
        normalized.contains('oculum addormentato')) {
      attivaStatoOculumAddormentato();
      applied.add(t('Oculum addormentato', 'Sleeping Oculum'));
    }
    if (normalized.contains('@consumoelevato') ||
        normalized.contains('consumo elevato')) {
      consumoElevato = true;
      applied.add(t('Consumo elevato', 'High consumption'));
    }
    applied.addAll(applyEffectCommandsFromText(text, source: source));
    return applied;
  }

  void attivaStatoOculumAddormentato() {
    if (!oculumAddormentato) {
      oculumAddormentatoRiposiBrevi = 0;
      oculumAddormentatoRiposiLunghi = 0;
    }
    oculumAddormentato = true;
    // The stored value is deliberately allowed to offset runtime buffs.  A
    // literal zero here would make every active buff reappear as available
    // Oculum the moment the sleeping state is removed.
    applyTemporaryOculumState(
      TemporaryOculumState(
        normalCurrent: currentOculumRuntimeFloor(),
        temporary: 0,
        rollsRemaining: 0,
      ),
    );
  }

  void risvegliaStatoOculumAddormentato() {
    oculumAddormentato = false;
    oculumAddormentatoRiposiBrevi = 0;
    oculumAddormentatoRiposiLunghi = 0;
  }

  bool registraRiposoOculumAddormentato({required bool lungo}) {
    if (!oculumAddormentato) return false;
    if (lungo) {
      oculumAddormentatoRiposiLunghi++;
    } else {
      oculumAddormentatoRiposiBrevi++;
    }
    final risveglio = oculumSleepingAwakensAfterRests(
      shortRests: oculumAddormentatoRiposiBrevi,
      longRests: oculumAddormentatoRiposiLunghi,
    );
    if (risveglio) {
      risvegliaStatoOculumAddormentato();
    }
    return risveglio;
  }

  void registerValidRoll({String consumoStatKey = ''}) {
    finishArtWeakPointAction();
    activeStructuredEffects.removeWhere(
      (e) => e['effectId'] == 'thunder_tp_roll',
    );
    invalidateDerivedDataCaches();
    applicaConsumoElevatoDopoTiro(consumoStatKey);
    processConditionRoll();
    final before = currentTemporaryOculumState();
    final overflow = stat35OculumOverflow;
    final ordinary = overflow == 0
        ? before
        : TemporaryOculumState(
            normalCurrent: before.normalCurrent,
            temporary: before.temporary - overflow,
            rollsRemaining: before.rollsRemaining,
          );
    final next = registerValidTemporaryOculumRoll(ordinary);
    if (identical(next, ordinary)) return;
    applyTemporaryOculumState(
      TemporaryOculumState(
        normalCurrent: next.normalCurrent,
        temporary: next.temporary + overflow,
        rollsRemaining: next.rollsRemaining,
      ),
      notifyVisibleChange: next.total + overflow != before.total,
    );
    recordCurrentOculumProgress();
    programmaSalvataggio(
      invalidateCaches: false,
      delay: const Duration(milliseconds: 2600),
    );
  }

  bool handleDifficultyChange(String difficulty) {
    final next = handleTemporaryOculumDifficultyChange(
      state: currentTemporaryOculumState(),
      difficulty: difficulty,
      minimumNormalCurrent: currentOculumRuntimeFloor(),
    );
    return applyTemporaryOculumState(next);
  }

  void restoreTemporaryOculumState(Map<String, dynamic> json) {
    final normalMaximum =
        _currentOculumCapacity + (statGemOverflow['oculum'] ?? 0);
    final restored = temporaryOculumStateFromJson(
      json: json,
      normalMaximum: normalMaximum,
      difficulty: campaignDifficulty,
      minimumNormalCurrent: currentOculumRuntimeFloor(),
    );
    applyTemporaryOculumState(restored, notifyVisibleChange: false);
    syncVisibleCurrentStatEditor('oculum');
  }

  int follia() => max(0, leggiNumero(folliaController));

  int folliaPartyTotale() {
    final party = partyStatsCountIndexes();
    final source = party.isEmpty ? <int>[schedaCorrente] : party;
    if (source.isEmpty) return follia();
    var total = 0;
    for (final index in source) {
      if (index == schedaCorrente) {
        total += follia();
      } else if (index >= 0 && index < schedePersonaggio.length) {
        total += readIntValue(schedePersonaggio[index]['follia']);
      }
    }
    return max(0, total);
  }

  bool partyHaFolliaDaMostri() {
    final party = partyStatsCountIndexes();
    final source = party.isEmpty ? <int>[schedaCorrente] : party;
    for (final index in source) {
      if (index == schedaCorrente) {
        if (follia() > 0 && folliaDaMostri) return true;
      } else if (index >= 0 && index < schedePersonaggio.length) {
        final sheet = schedePersonaggio[index];
        if (readIntValue(sheet['follia']) > 0 &&
            readBoolValue(sheet['folliaDaMostri'])) {
          return true;
        }
      }
    }
    return false;
  }

  bool folliaGeneratoreSbloccato() {
    return folliaPartyTotale() > 0 || partyHaFolliaDaMostri();
  }

  int folliaDannoPassivo() {
    if (illnessArtSbloccata) return 0;
    return follia();
  }

  int folliaIncontroPercentuale() {
    final total = folliaPartyTotale();
    if (total <= 0) return 0;
    final difficultyBonus = switch (normalizedCampaignDifficulty()) {
      'oculum' => 18,
      'difficile' => 12,
      'facile' => 4,
      _ => 8,
    };
    final monsterBonus = partyHaFolliaDaMostri() ? 12 : 0;
    return (total * 7 + difficultyBonus + monsterBonus).clamp(5, 85).toInt();
  }

  int folliaDannoConvertibile({bool totale = false}) {
    final raw = totale
        ? folliaPartyTotale()
        : (folliaPartyTotale() * 0.5).ceil();
    final mitigation = max(0, difesa() ~/ 12);
    return max(0, raw - mitigation);
  }

  int oculumTiroLimiteRegola() {
    final level = max(0, leggiNumero(livelloController));
    final grade = max(0, leggiNumero(gradoController));
    final byLevel = level ~/ 3;
    final byGrade = grade <= 0
        ? (level >= 9 ? 3 : byLevel)
        : max(3, (grade ~/ 3) * 3);
    return max(0, min(byLevel, byGrade));
  }

  int oculumTiroSpendCap() {
    return min(oculumTiroLimiteRegola(), oculumTotale());
  }

  int oculumTiroPreparato() {
    final cap = oculumTiroSpendCap();
    final value = leggiNumero(oculumTiroController).clamp(0, cap).toInt();
    if (oculumTiroController.text != value.toString()) {
      oculumTiroController.text = value.toString();
    }
    return value;
  }

  void preparaOculumTiroDelta(int delta) {
    setState(() {
      final cap = oculumTiroSpendCap();
      final next = (oculumTiroPreparato() + delta).clamp(0, cap).toInt();
      oculumTiroController.text = next.toString();
      risultato = t(
        'Oculum per prossimo tiro fight: $next/$cap.',
        'Oculum for next fight roll: $next/$cap.',
      );
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  ({int spent, int bonus, int damageBonus}) consumaOculumTiro({
    bool forAttack = false,
  }) {
    final spent = oculumTiroPreparato();
    if (spent <= 0) return (spent: 0, bonus: 0, damageBonus: 0);

    final result = oculumFightRollSpendResult(
      currentOculum: oculumTotale(),
      spentOculum: spent,
    );
    spendOculum(spent, scheduleSave: false);
    oculumTiroController.text = '0';
    invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
    scheduleHiddenEyeDerivedCardsRefresh();
    scheduleRealtimeOculumChanged();
    programmaSalvataggio(invalidateCaches: false);
    return (
      spent: spent,
      bonus: result.bonus,
      damageBonus: forAttack ? result.damageBonus : 0,
    );
  }

  String oculumTiroLogLabel(({int spent, int bonus, int damageBonus}) spend) {
    if (spend.spent <= 0) return '';
    return ' Potenziamento Oculum +${spend.bonus} al tiro (${spend.spent} pt)${spend.damageBonus > 0 ? ', +${spend.damageBonus} Danni' : ''}.';
  }

  void modificaFollia(int delta, {bool daMostro = false}) {
    final hpBeforeChange = hpCorrenti();
    setState(() {
      final before = follia();
      final effectiveDelta = delta > 0 && illnessArtSbloccata
          ? delta * 2
          : delta;
      final next = max(0, before + effectiveDelta);
      final applied = next - before;
      folliaController.text = next.toString();
      if (daMostro && applied > 0) folliaDaMostri = true;

      var damageText = '';
      if (applied > 0 && !illnessArtSbloccata) {
        final hpBefore = hpCorrenti();
        currentHpController.text = max(0, hpBefore - applied).toString();
        damageText = ' HP -$applied.';
      }

      risultato = applied >= 0
          ? 'Follia +$applied ($next).$damageText'
          : 'Follia $applied ($next).';
      aggiungiLog(risultato);
    });
    checkAutomaticAshFromHpLoss(
      hpBeforeChange,
      hpCorrenti(),
      source: t('Follia', 'Madness'),
    );
    programmaSalvataggio();
  }

  double oculumRatio() {
    final massimo = oculumMassimo();
    if (massimo <= 0) return 0;
    return (oculumTotale() / massimo).clamp(0.0, 1.0);
  }

  void syncCurrentOculumToMax({bool resetToMax = false}) {
    final massimo = _currentOculumCapacity;
    if (resetToMax) {
      final current = currentOculum();
      if (current < massimo) {
        addOculum(massimo - current, scheduleSave: false);
      } else if (current > massimo) {
        applyTemporaryOculumState(
          TemporaryOculumState(
            normalCurrent: massimo,
            temporary: 0,
            rollsRemaining: 0,
          ),
        );
      }
    } else {
      final current = currentTemporaryOculumState();
      final minimum = currentOculumRuntimeFloor();
      applyTemporaryOculumState(
        TemporaryOculumState(
          normalCurrent: current.normalCurrent
              .clamp(minimum, massimo + (statGemOverflow['oculum'] ?? 0))
              .toInt(),
          temporary: current.temporary,
          rollsRemaining: current.rollsRemaining,
        ),
      );
    }
    invalidateHiddenEyeDerivedCaches();
  }

  void syncCurrentStatsToMax({
    bool resetResilienzaToMax = false,
    bool resetVolontaToMax = false,
    bool resetMateriaToMax = false,
    bool resetOculumToMax = false,
  }) {
    if (resetResilienzaToMax) {
      currentResilienzaController.text = currentStatNaturalControllerMax(
        'resilienza',
      ).toString();
    }

    if (resetVolontaToMax) {
      currentVolontaController.text = currentStatNaturalControllerMax(
        'volonta',
      ).toString();
    }

    if (resetMateriaToMax) {
      currentMateriaController.text = currentStatNaturalControllerMax(
        'materia',
      ).toString();
    }

    syncCurrentOculumToMax(resetToMax: resetOculumToMax);
    invalidateHiddenEyeDerivedCaches();
  }

  void recuperaStatAttuale(TextEditingController controller, int massimo) {
    final current = max(0, readIntValue(controller.text));
    if (current >= massimo) {
      controller.text = current.toString();
      return;
    }

    final recupero = max(1, ((massimo - current) / 2).ceil());
    controller.text = min(massimo, current + recupero).toString();
  }

  void refullaStatsAttuali({bool forceMaximum = false}) {
    currentResilienzaController.text = currentStatNaturalControllerMax(
      'resilienza',
    ).toString();
    currentVolontaController.text = currentStatNaturalControllerMax(
      'volonta',
    ).toString();
    currentMateriaController.text = currentStatNaturalControllerMax(
      'materia',
    ).toString();
    final massimoOculum = currentStatNaturalControllerMax('oculum');
    if (forceMaximum) {
      final state = currentTemporaryOculumState();
      applyTemporaryOculumState(
        TemporaryOculumState(
          normalCurrent: massimoOculum,
          temporary: state.temporary,
          rollsRemaining: state.rollsRemaining,
        ),
      );
    } else if (currentOculum() < massimoOculum) {
      addOculum(massimoOculum - currentOculum(), scheduleSave: false);
    }
    invalidateHiddenEyeDerivedCaches();
  }

  /// Regola del riposo lungo: Resilienza recupera solo metà del divario verso
  /// il totale; Oculum, Volontà e Materia attuali tornano invece al massimo.
  void ripristinaStatsRiposoLungo({int sleepMinutes = 90}) {
    for (final key in statGemOverflow.keys.toList()) {
      if ((statGemOverflow[key] ?? 0) <= 0) continue;
      final controller = currentStatController(key);
      final maximum = currentStatNaturalControllerMax(key);
      if (key == 'oculum') {
        final current = currentTemporaryOculumState();
        applyTemporaryOculumState(
          TemporaryOculumState(
            normalCurrent: min(current.normalCurrent, maximum),
            temporary: current.temporary,
            rollsRemaining: current.rollsRemaining,
          ),
        );
      } else if (readIntValue(controller.text) > maximum) {
        controller.text = maximum.toString();
      }
    }
    statGemOverflow.clear();
    currentResilienzaController.text = oculumSleepResilienceTarget(
      readIntValue(currentResilienzaController.text),
      currentStatNaturalControllerMax('resilienza'),
      sleepMinutes,
      rules: personalSleepRecoveryRules,
    ).toString();
    currentVolontaController.text = max(
      readIntValue(currentVolontaController.text),
      currentStatNaturalControllerMax('volonta'),
    ).toString();
    currentMateriaController.text = max(
      readIntValue(currentMateriaController.text),
      currentStatNaturalControllerMax('materia'),
    ).toString();
    final massimoOculum = currentStatNaturalControllerMax('oculum');
    if (currentOculum() < massimoOculum) {
      addOculum(massimoOculum - currentOculum(), scheduleSave: false);
    }
    invalidateHiddenEyeDerivedCaches();
  }

  void recuperaStatsAttualiConRiposoBreve() {
    void recoverQuarter(TextEditingController controller, int maximum) {
      controller.text = oculumShortRestQuarterRecovery(
        current: readIntValue(controller.text),
        maximum: maximum,
      ).toString();
    }

    recoverQuarter(
      currentResilienzaController,
      currentStatNaturalControllerMax('resilienza'),
    );
    recoverQuarter(
      currentVolontaController,
      currentStatNaturalControllerMax('volonta'),
    );
    recoverQuarter(
      currentMateriaController,
      currentStatNaturalControllerMax('materia'),
    );
    recoverQuarter(
      currentOculumController,
      currentStatNaturalControllerMax('oculum'),
    );
    invalidateHiddenEyeDerivedCaches();
  }

  void applicaBonusAttuali({
    int resilienza = 0,
    int volonta = 0,
    int materia = 0,
    int oculum = 0,
    int segno = 1,
    bool notifyHiddenEyeCards = true,
  }) {
    var changed = false;
    if (resilienza != 0) {
      final before = currentResilienza();
      final next = before + resilienza * segno;
      final appliedDelta = next - before;
      currentResilienzaController.text = next.toString();
      rimarginaHpDaAumentoResilienza(appliedDelta);
      changed = changed || appliedDelta != 0;
    }

    if (volonta != 0) {
      final before = currentVolonta();
      currentVolontaController.text = (currentVolonta() + volonta * segno)
          .toString();
      changed = changed || before != currentVolonta();
    }

    if (materia != 0) {
      final before = currentMateria();
      currentMateriaController.text = (currentMateria() + materia * segno)
          .toString();
      changed = changed || before != currentMateria();
    }

    if (oculum != 0) {
      final before = currentOculum();
      final delta = oculum * segno;
      // Structural stat bonuses are not healing: grant/remove their full
      // amount while preserving consumed resources and temporary Oculum.
      final state = currentTemporaryOculumState();
      applyTemporaryOculumState(
        TemporaryOculumState(
          normalCurrent: max(
            currentOculumRuntimeFloor(),
            state.normalCurrent + delta,
          ),
          temporary: state.temporary,
          rollsRemaining: state.rollsRemaining,
        ),
      );
      changed = changed || before != currentOculum();
    }

    if (changed) {
      invalidateHiddenEyeDerivedCaches(notifyCards: notifyHiddenEyeCards);
    }
  }

  void rimarginaHpDaAumentoResilienza(int delta) {
    if (delta == 0) return;

    final hpDelta = delta * moltiplicatoreHp();
    final hpBefore = leggiNumero(currentHpController);
    final nextHp = (hpBefore + hpDelta).clamp(
      delta < 0 && hpBefore > 0 ? 1 : 0,
      maxHp(),
    );
    currentHpController.text = nextHp.toString();
  }

  TextEditingController baseStatController(String key) {
    switch (key) {
      case 'resilienza':
        return resilienzaController;
      case 'volonta':
        return volontaController;
      case 'materia':
        return materiaController;
      case 'oculum':
      default:
        return oculumController;
    }
  }

  int aumentaStatBaseEAttuale(String key, int delta) {
    if (delta == 0) return 0;

    final controller = baseStatController(key);
    final before = max(0, readIntValue(controller.text));
    final next = max(0, before + delta);
    final appliedDelta = next - before;
    controller.text = next.toString();

    switch (key) {
      case 'resilienza':
        applicaBonusAttuali(resilienza: appliedDelta);
        break;
      case 'volonta':
        applicaBonusAttuali(volonta: appliedDelta);
        break;
      case 'materia':
        applicaBonusAttuali(materia: appliedDelta);
        break;
      case 'oculum':
        applicaBonusAttuali(oculum: appliedDelta);
        if (appliedDelta != 0) scheduleRealtimeOculumChanged();
        break;
    }

    syncVisibleCurrentStatEditor(key);

    return appliedDelta;
  }

  void applicaBonusSkillAttuali(CharacterSkill skill, int segno) {
    applicaBonusAttuali(
      resilienza: skill.resilienza,
      volonta: skill.volonta,
      materia: skill.materia,
      oculum: skill.oculum,
      segno: segno,
    );
  }

  void applicaBonusTitoloAttuali(OculumTitle titolo, int segno) {
    applicaBonusAttuali(
      resilienza: titolo.resilienza + titleGradeStatBonus(titolo, 'resilienza'),
      volonta: titolo.volonta + titleGradeStatBonus(titolo, 'volonta'),
      materia: titolo.materia + titleGradeStatBonus(titolo, 'materia'),
      oculum: titolo.oculum + titleGradeStatBonus(titolo, 'oculum'),
      segno: segno,
    );
  }

  void applicaBonusArtSkillAttuali(
    ArtSkill skill,
    int segno, {
    bool notifyHiddenEyeCards = true,
  }) {
    applicaBonusAttuali(
      resilienza: skill.resilienza * segno,
      volonta: skill.volonta * segno,
      materia: skill.materia * segno,
      oculum: skill.oculum * segno,
      notifyHiddenEyeCards: notifyHiddenEyeCards,
    );
  }

  TextEditingController currentStatController(String key) {
    switch (key) {
      case 'resilienza':
        return currentResilienzaController;
      case 'volonta':
        return currentVolontaController;
      case 'materia':
        return currentMateriaController;
      case 'oculum':
      default:
        return currentOculumController;
    }
  }

  TextEditingController visibleCurrentStatController(String key) {
    switch (key) {
      case 'resilienza':
        return visibleCurrentResilienzaController;
      case 'volonta':
        return visibleCurrentVolontaController;
      case 'materia':
        return visibleCurrentMateriaController;
      case 'oculum':
      default:
        return visibleCurrentOculumController;
    }
  }

  String currentStatKeyForVisibleController(TextEditingController controller) {
    if (identical(controller, visibleCurrentResilienzaController)) {
      return 'resilienza';
    }
    if (identical(controller, visibleCurrentVolontaController)) {
      return 'volonta';
    }
    if (identical(controller, visibleCurrentMateriaController)) {
      return 'materia';
    }
    if (identical(controller, visibleCurrentOculumController)) return 'oculum';
    return '';
  }

  bool isVisibleCurrentStatController(TextEditingController controller) {
    return currentStatKeyForVisibleController(controller).isNotEmpty ||
        identical(controller, oculumPanelCurrentController);
  }

  void syncVisibleCurrentStatEditor(String key) {
    final controller = visibleCurrentStatController(key);
    final text = currentStatValue(key).toString();
    if (controller.text != text) controller.text = text;
    if (key != 'oculum' || oculumPanelCurrentFocusNode.hasFocus) return;
    if (oculumPanelCurrentController.text != text) {
      oculumPanelCurrentController.text = text;
    }
  }

  void syncVisibleCurrentStatEditors() {
    syncVisibleCurrentStatEditor('resilienza');
    syncVisibleCurrentStatEditor('volonta');
    syncVisibleCurrentStatEditor('materia');
    syncVisibleCurrentStatEditor('oculum');
  }

  void adjustRecordedStatSpentFromDelta(String key, int appliedDelta) {
    if (appliedDelta == 0) return;

    final deltaSpent = -appliedDelta;
    switch (key) {
      case 'resilienza':
        raccoltaResilienzaSpesa = max(0, raccoltaResilienzaSpesa + deltaSpent);
        break;
      case 'volonta':
        raccoltaVolontaSpesa = max(0, raccoltaVolontaSpesa + deltaSpent);
        break;
      case 'materia':
        raccoltaMateriaSpesa = max(0, raccoltaMateriaSpesa + deltaSpent);
        break;
      case 'oculum':
        raccoltaOculumSpesa = max(0, raccoltaOculumSpesa + deltaSpent);
        break;
    }
    if (deltaSpent > 0) {
      registerStressStatConsumption(key, deltaSpent);
    }
  }

  void registerStressStatConsumption(String key, int consumed) {
    if (!sottoStress || consumed <= 0) return;
    final characterLevel = max(0, leggiNumero(livelloController));
    final threshold = characterLevel + 1;
    final result = oculumStressConsumptionProgress(
      current: stressStatConsumptionProgress[key] ?? 0,
      consumed: consumed,
      level: characterLevel,
      underStress: sottoStress,
    );
    stressStatConsumptionProgress[key] = result.remainder;
    if (result.awards <= 0) return;
    for (var index = 0; index < result.awards; index++) {
      final fainting = modificaCenereControllata(1);
      final message = t(
        'Sotto stress: Cenere +1 per $threshold punti consumati in '
            '${structuredEffectResourceLabel(key)}. '
            'Progresso residuo ${result.remainder}/$threshold.',
        'Under stress: Ash +1 for spending $threshold points of '
            '${structuredEffectResourceLabel(key)}. '
            'Remaining progress ${result.remainder}/$threshold.',
      );
      aggiungiLog(fainting == null ? message : '$message\n$fainting');
    }
  }

  void setCurrentStatFromVisibleInput(
    String key,
    String value, {
    bool trackConsumption = true,
  }) {
    final before = currentStatValue(key);
    final visible = max(0, readIntValue(value));
    if (key == 'oculum') {
      final next = setTemporaryOculumFromManualVisibleValue(
        state: currentTemporaryOculumState(),
        visibleValue: visible,
        visibleBonus: runtimeCurrentStatBonus('oculum'),
        minimumNormalCurrent: currentOculumRuntimeFloor(),
      );
      applyTemporaryOculumState(next, notifyVisibleChange: false);
      final actualVisible = oculumTotale();
      if (trackConsumption) {
        adjustRecordedStatSpentFromDelta(key, actualVisible - before);
      }
      invalidateHiddenEyeDerivedCaches(notifyCards: false);
      scheduleHiddenEyeDerivedCardsRefresh();
      notifyOculumResourceChanged();
      notifyActiveSheetSummaryChanged();
      scheduleRealtimeOculumChanged();
      return;
    }
    setRawCurrentFromVisibleStat(key, visible, before);
    syncVisibleCurrentStatEditor(key);
    notifyActiveSheetSummaryChanged();
    if (trackConsumption) {
      adjustRecordedStatSpentFromDelta(key, visible - before);
    }
  }

  void setRawCurrentFromVisibleStat(String key, int value, int before) {
    final penalty = normalShieldBreakPenaltyFor(key);
    if (penalty > 0 && value == before) return;
    currentStatController(key).text =
        (value - runtimeCurrentStatBonus(key) + penalty).toString();
  }

  int currentStatValue(String key) {
    switch (key) {
      case 'resilienza':
        return resilienzaTotale(includeOpposingChaos: false);
      case 'volonta':
        return volontaTotale(includeOpposingChaos: false);
      case 'materia':
        return materiaTotale(includeOpposingChaos: false);
      case 'oculum':
      default:
        return oculumTotale();
    }
  }

  /// Quantità realmente presente nella risorsa attuale, senza massimi o buff
  /// runtime. I consumi non possono trasformare un bonus in debito negativo.
  int currentSpendableStatValue(String key) {
    switch (key) {
      case 'resilienza':
        return max(0, currentResilienza());
      case 'volonta':
        return max(0, currentVolonta());
      case 'materia':
        return max(0, currentMateria()) +
            max(0, readIntValue(planarState['plasmaTemporaryMatter']));
      case 'oculum':
      default:
        return oculumTotale();
    }
  }

  int artSkillCostResourceAvailable(String resource) {
    final normalized = oculumNormalizeArtSkillCostResource(resource);
    if (normalized == 'ki_mortale') return mortalKiLocked ? 0 : mortalKi;
    if (normalized == 'oculum' && mortalKiLocked) return 0;
    if (normalized.contains('+')) {
      final parts = normalized.split('+');
      var upper = parts.map(artSkillCostResourceAvailable).reduce(min);
      if (!parts.contains(_rawVitaliumItemCost) ||
          !parts.contains(_rawVitaliumMaterialCost)) {
        return upper;
      }
      // A unit and a gram can refer to the same pack. Find the largest
      // payable amount after reserving the units in the same order as spend.
      var lower = 0;
      while (lower < upper) {
        final count = lower + (upper - lower + 1) ~/ 2;
        if (_remainingVitaliumGramsAfterUnits(count) >= count) {
          lower = count;
        } else {
          upper = count - 1;
        }
      }
      return lower;
    }
    if (normalized == _rawVitaliumMaterialCost) {
      return _rawVitaliumStockGrams(_vitaliumStock(false));
    }
    if (normalized == _rawVitaliumItemCost) {
      return _vitaliumStock(false).fold<int>(0, (n, item) => n + item.quantita);
    }
    if (normalized.startsWith('item:')) {
      final name = normalized.substring(5);
      return inventario
          .where(
            (item) =>
                oculumNormalizeText(item.nome).replaceAll(' ', '') == name,
          )
          .fold(0, (total, item) => total + max(0, item.quantita));
    }
    if (normalized.startsWith('material:')) {
      final material = normalized.substring('material:'.length);
      return inventario
          .where(
            (item) =>
                oculumNormalizeText(item.nome).replaceAll(' ', '') == material,
          )
          .fold<int>(
            0,
            (total, item) =>
                total + (item.peso * 1000 * max(0, item.quantita)).round(),
          );
    }
    switch (normalized) {
      case 'obser':
        return max(0, leggiNumero(obserController));
      case 'follia':
        return max(0, follia());
      case 'fortuna':
        return max(0, fortuna);
      case 'hp':
        return max(0, hpCorrenti());
      case 'scudo':
        return max(0, scudo());
      case 'scudo_oculum':
        return max(0, scudoOculum());
      case 'resilienza':
        return oculumSpendableResilienceForSkill(
          currentResilience: currentSpendableStatValue('resilienza'),
          maximumHp: maxHp(),
          currentHp: hpCorrenti(),
          hpPerResilience: moltiplicatoreHp(),
        );
      case 'volonta':
        return currentSpendableStatValue('volonta');
      case 'materia':
        return currentSpendableStatValue('materia');
      case 'nessuna':
        return 0;
      case 'oculum':
      default:
        return currentStatValue('oculum');
    }
  }

  Map<String, int> normalizedArtSkillPayments(Map<String, int> payments) {
    final result = <String, int>{};
    for (final entry in payments.entries) {
      if (entry.value <= 0) continue;
      for (final resource in oculumNormalizeArtSkillCostResource(
        entry.key,
      ).split('+')) {
        if (resource == 'nessuna') continue;
        result[resource] = (result[resource] ?? 0) + entry.value;
      }
    }
    // RES changes the HP maximum, so every mixed payment uses the same order
    // as the projection below instead of depending on editor insertion order.
    // Explicit item costs still count units. Reserve them before taking grams
    // from the same supply, so a partial payment cannot create another unit.
    final mixedVitalium =
        result.containsKey(_rawVitaliumItemCost) &&
        result.containsKey(_rawVitaliumMaterialCost);
    return {
      if (result.containsKey('resilienza')) 'resilienza': result['resilienza']!,
      if (mixedVitalium) _rawVitaliumItemCost: result[_rawVitaliumItemCost]!,
      for (final entry in result.entries)
        if (entry.key != 'resilienza' &&
            (!mixedVitalium || entry.key != _rawVitaliumItemCost))
          entry.key: entry.value,
    };
  }

  int _remainingVitaliumGramsAfterUnits(int units) {
    var grams = 0;
    for (final lot in _vitaliumStock(false).toList().reversed) {
      final reserved = min(units, lot.quantita);
      units -= reserved;
      if (reserved == lot.quantita) continue;
      final rest = reserved == 0
          ? lot
          : (InventoryItem.fromJson(lot.toJson())..quantita -= reserved);
      grams += oculumAvailableRawVitaliumGrams(rest);
    }
    return grams;
  }

  // Read-only, also safe in the Fight bar and payment dialogs. Use the same
  // reservation of whole lots before loose grams as the actual transaction.
  bool _artSkillBalancesCover(Map<String, int> costs) {
    if (!costs.entries.every(
      (entry) => artSkillCostResourceAvailable(entry.key) >= entry.value,
    )) {
      return false;
    }
    final units = costs[_rawVitaliumItemCost] ?? 0;
    final grams = costs[_rawVitaliumMaterialCost] ?? 0;
    return units == 0 ||
        grams == 0 ||
        _remainingVitaliumGramsAfterUnits(units) >= grams;
  }

  bool canPayArtSkillPayments(Map<String, int> payments) {
    final costs = normalizedArtSkillPayments(payments);
    if (!_artSkillBalancesCover(costs)) return false;
    // RES can lower the HP maximum before a separate HP cost is paid. Project
    // that maximum without spending, notifying the UI, or recording any XP.
    final resilienceCost = costs['resilienza'] ?? 0;
    final hpCost = costs['hp'] ?? 0;
    if (resilienceCost > 0 && hpCost > 0) {
      final before = currentResilienzaController.value;
      final hpBefore = hpCorrenti();
      return withoutPosteaTransformResourceTracking(() {
        try {
          currentResilienzaController.text =
              '${currentResilienza() - resilienceCost}';
          invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
          return min(
                hpBefore,
                maxHp(posteaResilienceSpentForProjection: resilienceCost),
              ) >=
              hpCost;
        } finally {
          currentResilienzaController.value = before;
          invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
        }
      });
    }
    return true;
  }

  bool spendArtSkillPayments(Map<String, int> payments) {
    final costs = normalizedArtSkillPayments(payments);
    if (!canPayArtSkillPayments(costs)) return false;
    for (final entry in costs.entries) {
      if (spendArtSkillCostResource(entry.key, entry.value) != entry.value) {
        return false;
      }
    }
    return true;
  }

  int spendArtSkillCostResource(String resource, int amount) {
    final normalized = oculumNormalizeArtSkillCostResource(resource);
    if (normalized == 'ki_mortale') return spendMortalKi(amount);
    if (amount <= 0 || normalized == 'nessuna') return 0;
    if (normalized.contains('+')) {
      return spendArtSkillPayments({normalized: amount}) ? amount : 0;
    }
    if (normalized == _rawVitaliumMaterialCost) {
      final stock = _vitaliumStock(false).toList().reversed.toList();
      if (_rawVitaliumStockGrams(stock) < amount) return 0;
      oculumSpendRawVitaliumGrams(inventario, stock, amount);
      return amount;
    }
    if (normalized.startsWith('item:')) {
      if (artSkillCostResourceAvailable(normalized) < amount) return 0;
      var remaining = amount;
      final stock = normalized == _rawVitaliumItemCost
          ? _vitaliumStock(false).toList()
          : inventario.toList();
      if (normalized == _rawVitaliumItemCost) {
        _deduplicateVitaliumLots(inventario, stock);
      }
      for (final item in stock.reversed) {
        if (remaining <= 0) break;
        if (oculumNormalizeText(item.nome).replaceAll(' ', '') !=
            normalized.substring(5)) {
          continue;
        }
        final take = min(remaining, max(0, item.quantita));
        item.quantita -= take;
        remaining -= take;
        if (item.quantita == 0) inventario.remove(item);
      }
      return amount;
    }
    if (normalized == 'obser' || normalized == 'follia') {
      final controller = normalized == 'obser'
          ? obserController
          : folliaController;
      final available = leggiNumero(controller);
      if (available < amount) return 0;
      controller.text = '${available - amount}';
      return amount;
    }
    if (normalized.startsWith('material:')) {
      if (artSkillCostResourceAvailable(normalized) < amount) return 0;
      var remaining = amount;
      final material = normalized.substring('material:'.length);
      for (
        var index = inventario.length - 1;
        index >= 0 && remaining > 0;
        index--
      ) {
        final item = inventario[index];
        if (oculumNormalizeText(item.nome).replaceAll(' ', '') != material) {
          continue;
        }
        final grams = (item.peso * 1000 * max(0, item.quantita)).round();
        final consumed = min(grams, remaining);
        final left = grams - consumed;
        remaining -= consumed;
        if (left <= 0) {
          inventario.removeAt(index);
        } else {
          item
            ..quantita = 1
            ..peso = left / 1000;
        }
      }
      return remaining == 0 ? amount : 0;
    }
    if (normalized == 'fortuna') {
      if (fortuna < amount) return 0;
      fortuna -= amount;
      invalidateHiddenEyeDerivedCaches();
      return amount;
    }
    if (normalized == 'hp') {
      final before = hpCorrenti();
      if (before < amount) return 0;
      currentHpController.text = (before - amount).toString();
      return amount;
    }
    if (normalized == 'scudo') {
      final before = scudo();
      if (before < amount) return 0;
      impostaScudoTotale(before - amount);
      return amount;
    }
    if (normalized == 'scudo_oculum') {
      final before = scudoOculum();
      if (before < amount) return 0;
      modificaScudoOculum(-amount);
      return amount;
    }
    if (normalized == 'resilienza') {
      if (artSkillCostResourceAvailable(normalized) < amount) return 0;
      final beforeHp = hpCorrenti();
      currentResilienzaController.text = '${currentResilienza() - amount}';
      syncVisibleCurrentStatEditor(normalized);
      invalidateDerivedDataCaches();
      currentHpController.text = '${min(beforeHp, maxHp())}';
      notifyActiveSheetSummaryChanged();
      adjustRecordedStatSpentFromDelta(normalized, -amount);
      recordCombatStatSpent(normalized, amount);
      grantTrueSoulBurnSpendBenefits(
        spent: amount,
        source: t('Skill', 'Skill'),
      );
      return amount;
    }
    if (normalized == 'oculum') {
      if (artSkillCostResourceAvailable(normalized) < amount) return 0;
      final spent = spendOculum(amount, scheduleSave: false);
      adjustRecordedStatSpentFromDelta('oculum', -spent);
      grantTrueSoulBurnSpendBenefits(spent: spent, source: t('Skill', 'Skill'));
      return spent;
    }

    if (normalized == 'materia' &&
        readIntValue(planarState['plasmaTemporaryMatter']) > 0) {
      final temporary = readIntValue(planarState['plasmaTemporaryMatter']);
      if (currentSpendableStatValue('materia') < amount) return 0;
      final fromTemporary = min(temporary, amount);
      planarState['plasmaTemporaryMatter'] = temporary - fromTemporary;
      currentMateriaController.text =
          '${max(0, leggiNumero(currentMateriaController) - (amount - fromTemporary))}';
      invalidateDerivedDataCaches();
      notifyActiveSheetSummaryChanged();
      adjustRecordedStatSpentFromDelta('materia', -(amount - fromTemporary));
      recordCombatStatSpent('materia', amount);
      return amount;
    }
    final before = currentSpendableStatValue(normalized);
    if (before < amount) return 0;
    currentStatController(normalized).text = (before - amount).toString();
    syncVisibleCurrentStatEditor(normalized);
    notifyActiveSheetSummaryChanged();
    adjustRecordedStatSpentFromDelta(normalized, -amount);
    recordCombatStatSpent(normalized, amount);
    grantTrueSoulBurnSpendBenefits(spent: amount, source: t('Skill', 'Skill'));
    return amount;
  }

  int statMassimoNaturale(String key) {
    switch (key) {
      case 'resilienza':
        return resilienzaMassimoNaturale();
      case 'volonta':
        return volontaMassimoNaturale();
      case 'materia':
        return materiaMassimoNaturale();
      case 'oculum':
      default:
        return oculumMassimoNaturale();
    }
  }

  int currentStatNaturalControllerMax(String key) {
    final visibleMax = statMassimoNaturale(key);
    final runtimeBonus = runtimeCurrentStatBonus(key);
    // Campaign modifiers are absent from the natural maximum. Subtracting
    // them again would turn hunger into recoverable points and make Night
    // reduce the underlying capacity. Temporary plasma follows the same rule.
    final campaignRuntimeOnly =
        worldNeedStatPenalty(key) +
        (const ['resilienza', 'volonta', 'materia', 'oculum'].contains(key)
            ? worldMonsterCoreBonusAt(schedaCorrente)
            : 0);
    return max(
      0,
      visibleMax -
          runtimeBonus +
          campaignRuntimeOnly +
          (key == 'materia'
              ? readIntValue(planarState['plasmaTemporaryMatter'])
              : 0),
    );
  }

  int statMassimo(String key) {
    switch (key) {
      case 'resilienza':
        return resilienzaMassimo();
      case 'volonta':
        return volontaMassimo();
      case 'materia':
        return materiaMassimo();
      case 'oculum':
      default:
        return oculumMassimo();
    }
  }

  String statLabel(String key) {
    switch (key) {
      case 'resilienza':
        return t('Resilienza', 'Resilience');
      case 'volonta':
        return t('Volontà', 'Will');
      case 'materia':
        return 'Materia';
      case 'oculum':
      default:
        return 'Oculum';
    }
  }

  void modificaStatAttuale(String key, int delta, {bool silent = false}) {
    setState(() {
      final before = currentStatValue(key);
      final next = max(0, before + delta);
      final appliedDelta = next - before;
      if (key == 'oculum') {
        // Keep the visible total and its expiring overflow in one state.  A
        // direct controller write desynchronised them after editing/resetting
        // the value from the sheet.
        setCurrentStatFromVisibleInput(
          key,
          next.toString(),
          trackConsumption: false,
        );
      } else {
        setRawCurrentFromVisibleStat(key, next, before);
      }
      adjustRecordedStatSpentFromDelta(key, appliedDelta);
      if (key == 'resilienza') {
        rimarginaHpDaAumentoResilienza(appliedDelta);
      }
      showSheetStatGain(key, currentStatValue(key) - before);
      final massimo = statMassimo(key);
      final applyHalfResourceFatigue = oculumShouldApplyHalfResourceFatigue(
        before: before,
        after: next,
        maximum: massimo,
      );
      String? cenereMessage;
      if (applyHalfResourceFatigue) {
        cenereMessage = modificaCenereControllata(1);
      }

      if (!silent) {
        final label = statLabel(key);
        final total = currentStatValue(key);
        risultato = appliedDelta > 0
            ? '$label aumentato di $appliedDelta ($total/$massimo).'
            : appliedDelta < 0
            ? '$label ridotto di ${appliedDelta.abs()} ($total/$massimo).'
            : '$label invariato ($total/$massimo).';
        if (appliedDelta < 0 && cenereMessage != null) {
          risultato += '\n$cenereMessage';
        } else if (applyHalfResourceFatigue) {
          risultato += '\nCenere/Fatica +1: risorsa usata sotto il 50%.';
        }
        aggiungiLog(risultato);
      }
    });

    programmaSalvataggio();
    if (key == 'oculum') {
      scheduleRealtimeOculumChanged();
    }
  }

  void resetStatAttuale(String key) {
    setState(() {
      final massimo = currentStatNaturalControllerMax(key);
      final before = currentStatValue(key);
      if (key == 'oculum') {
        // Reset means exactly the normal maximum: it must not preserve a
        // previously earned temporary pool hidden behind the displayed value.
        applyTemporaryOculumState(
          resetTemporaryOculumState(
            normalMaximum: massimo,
            minimumNormalCurrent: currentOculumRuntimeFloor(),
          ),
        );
      } else {
        currentStatController(key).text = massimo.toString();
      }
      final after = currentStatValue(key);
      adjustRecordedStatSpentFromDelta(key, after - before);
      risultato = '${statLabel(key)} attuale riportata al massimo.';
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    if (key == 'oculum') {
      scheduleRealtimeOculumChanged();
    }
  }

  void modificaOculumAttuale(int delta) {
    modificaStatAttuale('oculum', delta);
  }

  void resetOculumAttuale() {
    resetStatAttuale('oculum');
  }

  int bonusLivelloGrado() {
    final livello = max(0, leggiNumero(livelloController));
    final grado = max(0, leggiNumero(gradoController));
    return livello + grado * 6 + rebirthLevelBonus();
  }

  List<MapEntry<String, int>> vantaggioTiroOptions() {
    return const [
      MapEntry('Svantaggio Oculum', -12),
      MapEntry('Ultra Svantaggio', -9),
      MapEntry('Super Svantaggio', -6),
      MapEntry('Vero Svantaggio', -5),
      MapEntry('Svantaggio', -3),
      MapEntry('Svantaggio minore', -1),
      MapEntry('Normale', 0),
      MapEntry('Vantaggio minore', 1),
      MapEntry('Vantaggio', 3),
      MapEntry('Vero Vantaggio', 5),
      MapEntry('Super Vantaggio', 6),
      MapEntry('Ultra Vantaggio', 9),
      MapEntry('Vantaggio Oculum', 12),
    ];
  }

  String canonicalVantaggioTiroName(String raw) {
    final value = cleanUiText(raw).trim().toLowerCase();
    for (final option in vantaggioTiroOptions()) {
      if (option.key.toLowerCase() == value) return option.key;
    }
    return 'Normale';
  }

  int vantaggioTiroBonus() {
    final name = canonicalVantaggioTiroName(vantaggioTiroSelezionato);
    return vantaggioTiroOptions()
        .firstWhere((option) => option.key == name)
        .value;
  }

  int sogliaFaticaSenzaMalus() {
    return 3 + max(0, leggiNumero(gradoController));
  }

  int malusFaticaTiri() {
    return oculumFatigueRollPenalty(
      ash: worldNeedsEffectiveAsh(),
      grade: leggiNumero(gradoController),
      suppressPenalty: statoForzaRimuoveMalus(),
    );
  }

  int tiroGlobaleBonus() {
    return vantaggioTiroBonus() +
        activeStructuredEffectBonus('tiro_globale') +
        malusFaticaTiri() +
        conditionGlobalRollModifier();
  }

  /// A positive DT makes every roll harder; a negative value makes it easier.
  /// It is kept separate from advantages so criticals always remain natural.
  int difficoltaTiro() {
    return int.tryParse(difficoltaTiroController.text.trim()) ?? 0;
  }

  int modificatoreDifficoltaTiro({int? difficulty}) {
    final confused = getCondition('confuso_erbe');
    final extra = confused == null || statoForzaRimuoveMalus()
        ? 0
        : readIntValue(confused.metadata['difficultyPenalty'], fallback: 2);
    return -(difficulty ?? difficoltaTiro()) - extra;
  }

  int moltiplicatoreHp() => oculumHpMultiplierForGrade(
    leggiNumero(gradoController),
    level: leggiNumero(livelloController),
  );

  int globalQuickBonus(String key) {
    return parseTitleQuickCommands(buffMalusRapidiController.text)[key] ?? 0;
  }

  int runtimeQuickBonus(String key) {
    return titleQuickBonus(key) +
        artQuickBonus(key) +
        itemQuickBonus(key) +
        skillTextQuickBonus(key) +
        globalQuickBonus(key) +
        statoForzaQuickBonus(key);
  }

  String statRollQuickBonusKey(String rawStat) {
    switch (oculumStatKey(rawStat)) {
      case 'resilienza':
      case 'resilienza_current':
        return 'tiro_resilienza';
      case 'volonta':
      case 'volonta_current':
        return 'tiro_volonta';
      case 'materia':
      case 'materia_current':
        return 'tiro_materia';
      case 'oculum':
      case 'oculum_current':
        return 'tiro_oculum';
      default:
        return '';
    }
  }

  int statRollQuickBonus(String rawStat) {
    final key = statRollQuickBonusKey(rawStat);
    return (key.isEmpty ? 0 : runtimeQuickBonus(key)) + tiroGlobaleBonus();
  }

  int reazioniBonusGrado() {
    return max(0, leggiNumero(gradoController)) ~/ 6;
  }

  int reazioniTotali() {
    if (totalPowerExhausted) return 0;
    if (!statoForzaRimuoveMalus() && hasCondition('privo_reazioni')) return 0;
    return max(
      0,
      max(0, leggiNumero(reazioniController)) +
          reazioniBonusGrado() +
          runtimeQuickBonus('reazione') +
          activeStructuredEffectBonus('reazione') +
          conditionFlatModifier(OculumConditionTarget.reazioni),
    );
  }

  int reazioniVelociTotali() {
    if (totalPowerExhausted) return 0;
    return max(
      0,
      max(0, leggiNumero(reazioniVelociController)) +
          runtimeQuickBonus('reazione_veloce') +
          activeStructuredEffectBonus('reazione_veloce'),
    );
  }

  int schivataOculumBase() {
    return max(0, leggiNumero(gradoController)) ~/ 3;
  }

  BigInt _schivateOculumConferite() =>
      BigInt.from(schivataOculumBase()) +
      BigInt.from(schivateOculumBonus) +
      BigInt.from(runtimeQuickBonus('schivata_oculum')) +
      BigInt.from(difficultyIncreaseOculumDodgeBonus()) -
      BigInt.from(schivateOculumRimosseManualmente);

  int schivateOculumTotali() {
    final granted = _schivateOculumConferite();
    if (granted.isNegative) return 0;
    return (granted > _oculumMaxDodgeInt ? _oculumMaxDodgeInt : granted)
        .toInt();
  }

  int schivateOculumDisponibili() {
    return oculumAvailableDodgeCount(
      total: schivateOculumTotali(),
      consumed: schivateOculumConsumate,
    );
  }

  int maxHp({int posteaResilienceSpentForProjection = 0}) =>
      oculumDoppelgangerMaximum(planarState) ??
      _maxHpWithoutPosteaTransform(posteaResilienceSpentForProjection) +
      posteaTransformBuffer('hp');

  int _maxHpWithoutPosteaTransform(int posteaResilienceSpentForProjection) {
    if (planarState['doppioneCopy'] == true) return 1;
    if (schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length) {
      final fixedCloneHp = oculumSheetFixedCloneHpMaximum(
        schedePersonaggio[schedaCorrente],
      );
      if (fixedCloneHp != null) return fixedCloneHp;
    }
    if (readIntValue(planarState['lavastrelloNestMaxHp']) > 0) {
      return readIntValue(planarState['lavastrelloNestMaxHp']);
    }
    if (mechaBodyMaximum > 0) return mechaBodyMaximum;
    if (isMeccanio) {
      return max(1, readIntValue(meccanioState['maximumHp'], fallback: 20));
    }
    if (isLarvalParasite) return 10;
    if (planarCloudForm) {
      return max(1, readIntValue(planarState['cloudLifeHp']));
    }
    final temporaryResilience = max(
      0,
      posteaTransformBuffer('resilienza') - posteaResilienceSpentForProjection,
    );
    return max(
      1,
      oculumMonsterIntrinsicHealth(
            faunaCurrentMonsterId,
            max(
                  1,
                  resilienzaTotale(
                    includeOpposingChaos: false,
                    rawCurrent: currentResilienza() - temporaryResilience,
                  ),
                ) *
                moltiplicatoreHp(),
          ) +
          runtimeQuickBonus('hp') +
          manualHpMaximumAdjustment,
    );
  }

  int hpCorrenti() {
    final hp = leggiNumero(currentHpController);
    final massimo = maxHp();

    if (hp < 0) return 0;
    if (hp > massimo &&
        !(isConstructCharacter && constructCore['overflowAllowed'] == true)) {
      return massimo;
    }

    return hp;
  }

  int hpTemp() {
    final bonus = runtimeQuickBonus('hp_temp');
    final spent = hpTempBonusConsumati.clamp(0, max(0, bonus)).toInt();
    return (leggiNumero(hpTempController) +
            bonus -
            spent +
            thresholdTemporaryHp())
        .clamp(0, thresholdTemporaryHpLimit())
        .toInt();
  }

  void impostaHpTempTotali(int value) {
    final requested = value.clamp(0, thresholdTemporaryHpLimit()).toInt();
    consumeThresholdTemporaryHp(max(0, hpTemp() - requested));
    final target = max(0, requested - thresholdTemporaryHp());
    final manual = max(0, leggiNumero(hpTempController));
    final bonus = runtimeQuickBonus('hp_temp');
    final positiveBonus = max(0, bonus);

    if (target >= manual) {
      hpTempBonusConsumati = (manual + positiveBonus - target)
          .clamp(0, positiveBonus)
          .toInt();
      return;
    }

    hpTempController.text = target.toString();
    hpTempBonusConsumati = positiveBonus;
  }

  int _standardMonsterShield(String type, int level, int grade) {
    final kind = cleanUiText(type).trim().toLowerCase();
    if (!kind.contains('mostro')) return 0;
    final factor = kind.contains('boss')
        ? 9
        : kind.contains('mini')
        ? 6
        : 3;
    return max(1, level) * factor + max(0, grade) * 6;
  }

  int scudoAutomaticoTipoScheda() {
    if (isLunarOrderCreature) return lunarNormalShield;
    if (faunaPassive('minor_construct_shield') != null) {
      return referenceRule('naturalShieldBase', 60) +
          max(0, leggiNumero(livelloController)) *
              referenceRule('naturalShieldPerLevel', 30);
    }
    return _standardMonsterShield(
      tipoSchedaController.text,
      leggiNumero(livelloController),
      leggiNumero(gradoController),
    );
  }

  List<HiddenEyeStat> defaultHiddenEyeStats() {
    return [
      HiddenEyeStat(
        id: 'schianto',
        nome: 'Schianto',
        descrizione:
            'Scagliare un nemico contro una parete o da un’altura. Bonus: Volonta/2. La distanza di volo è la differenza di Volontà, salvo Skill che la aumentano.',
      ),
      HiddenEyeStat(
        id: 'velo',
        nome: 'Velo',
        descrizione:
            'Nascondersi, borseggiare e agire senza farsi notare. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'furbizia',
        nome: 'Furbizia',
        descrizione:
            'Trovare soluzioni astute e aggirare ostacoli o avversari. Bonus: Resilienza/2.',
      ),
      HiddenEyeStat(
        id: 'inganno',
        nome: 'Inganno',
        descrizione:
            'Mentire, depistare, mascherare le intenzioni e raggirare gli altri. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'strategia',
        nome: 'Strategia',
        descrizione:
            'Pianificare e sfruttare punti deboli; chi perde riceve Fragilita. Bonus: Resilienza/2.',
      ),
      HiddenEyeStat(
        id: 'eco',
        nome: 'Eco',
        descrizione:
            'Convincere, guidare, ispirare o intimidire con carisma e presenza. Bonus: Volonta/2.',
      ),
      HiddenEyeStat(
        id: 'forza',
        nome: 'Forza',
        descrizione:
            'Sollevare, spingere, spezzare e compiere prove di potenza fisica. Bonus: Volonta/2.',
      ),
      HiddenEyeStat(
        id: 'nodo',
        nome: 'Nodo',
        descrizione:
            'Creare legami, trattare con diplomazia e costruire alleanze. Bonus/malus: Karma totale.',
      ),
      HiddenEyeStat(
        id: 'fortuna',
        nome: 'Fortuna',
        descrizione:
            'Totale: Karma + Fortuna magica nelle Risorse + Livello/2. Ogni punto di Fortuna magica vale +1 Fortuna. Può schivare, attenuare danni e guida i tiri drop.',
      ),
      HiddenEyeStat(
        id: 'drop',
        nome: 'Drop',
        descrizione:
            'Cercare bottino e ricompense. Con un dado naturale maggiore di 15 ottieni 1 Ascension Dust, massimo 3 fino al Riposo Lungo. Con 20 naturale apre anche la creazione di un Occhio dei Caduti.',
        category: 'altro',
      ),
      HiddenEyeStat(
        id: 'crepa',
        nome: 'Crepa',
        descrizione:
            'Affrontare trauma, follia e corruzione senza perdere il controllo. Bonus: Volonta/2.',
      ),
      HiddenEyeStat(
        id: 'pressione',
        nome: 'Pressione',
        descrizione:
            'Agire d\'istinto; puo imporre Fragilita o togliere un\'azione con critico negativo. Bonus: Volonta/2.',
      ),
      HiddenEyeStat(
        id: 'riflessi',
        nome: 'Riflessi',
        descrizione:
            'Reagire rapidamente, schivare pericoli e rispondere a eventi improvvisi. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'percezione',
        nome: 'Percezione',
        descrizione:
            'Notare dettagli, minacce, tracce e indizi nascosti nell\'ambiente. Bonus: Oculum/2.',
      ),
      HiddenEyeStat(
        id: 'sopravvivenza',
        nome: 'Sopravvivenza',
        descrizione:
            'Orientarsi, seguire tracce e trovare risorse in territori difficili. Bonus: Resilienza/2.',
      ),
      HiddenEyeStat(
        id: 'crafting',
        nome: 'Crafting',
        descrizione:
            'Creare e assemblare oggetti o strumenti lavorando materiali diversi. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'medicina',
        nome: 'Medicina',
        descrizione:
            'Diagnosticare, curare, medicare ferite e stabilizzare chi e in pericolo. Bonus: Resilienza/2.',
      ),
      HiddenEyeStat(
        id: 'riparazioni',
        nome: 'Riparazioni',
        descrizione:
            'Ripristinare equipaggiamento, strumenti e oggetti danneggiati. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'manifestazione_potere',
        nome: 'Manifestazione del Potere',
        descrizione:
            'Dare forma al proprio potere e mantenerne la manifestazione. Bonus: maggiore tra Materia e Oculum / 2.',
      ),
      HiddenEyeStat(
        id: 'sussurro',
        nome: 'Sussurro',
        descrizione:
            'Comprendere segreti, linguaggi, simboli e messaggi nascosti. Bonus: Oculum/2.',
      ),
      HiddenEyeStat(
        id: 'concentrazione',
        nome: 'Concentrazione',
        descrizione:
            'Concentrarsi durante Arti, rituali, combattimenti e situazioni di forte pressione. Bonus: Volonta/2.',
      ),
      HiddenEyeStat(
        id: 'fermezza',
        nome: 'Fermezza',
        descrizione:
            'Resistere a paura, provocazioni, manipolazione e controllo mentale. Bonus: Volonta/2.',
      ),
      HiddenEyeStat(
        id: 'resistenza',
        nome: 'Resistenza',
        descrizione:
            'Sopportare dolore, ferite, fatica e sforzi prolungati. Bonus: Resilienza/2.',
      ),
      HiddenEyeStat(
        id: 'adattamento',
        nome: 'Adattamento',
        descrizione:
            'Adattarsi ad ambienti ostili, alterazioni del corpo e situazioni nuove. Bonus: Resilienza/2.',
      ),
      HiddenEyeStat(
        id: 'precisione',
        nome: 'Precisione',
        descrizione:
            'Mirare, lanciare e compiere lavori di coordinazione e accuratezza. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'meccanica',
        nome: 'Meccanica',
        descrizione:
            'Costruire, smontare e modificare congegni, trappole, serrature e armi. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'alchimia',
        nome: 'Alchimia',
        descrizione:
            'Preparare pozioni, reagenti, antidoti, veleni e composti. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'controllo_corporeo',
        nome: 'Controllo corporeo',
        descrizione:
            'Controllare in battaglia Materia generata, appendici, costrutti, copie o entita collegate. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'canalizzazione',
        nome: 'Canalizzazione',
        descrizione:
            'Dirigere l\'Oculum e stabilizzare Arti prolungate e poteri complessi. Bonus: Oculum/2.',
      ),
      HiddenEyeStat(
        id: 'investigazione',
        nome: 'Investigazione',
        descrizione:
            'Ricostruire eventi e collegare indizi gia trovati senza sostituire Percezione. Bonus: maggiore tra Materia e Volonta / 2.',
      ),
      HiddenEyeStat(
        id: 'empatia',
        nome: 'Empatia',
        descrizione:
            'Comprendere emozioni, tensioni e intenzioni senza persuadere come Eco. Bonus: Volonta/2.',
      ),
      HiddenEyeStat(
        id: 'occultismo',
        nome: 'Occultismo',
        descrizione:
            'Riconoscere anomalie, entita, maledizioni e fenomeni dell Oculum. Bonus: Oculum/2.',
      ),
      HiddenEyeStat(
        id: 'presagio',
        nome: 'Presagio',
        descrizione:
            'Interpretare visioni, sogni e segnali di eventi futuri. Bonus: Oculum/2.',
      ),
      HiddenEyeStat(
        id: 'pilotaggio',
        nome: 'Pilotaggio',
        descrizione:
            'Controllare veicoli, cavalcature e macchine in movimento. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'demolizioni',
        nome: 'Demolizioni',
        descrizione:
            'Usare esplosivi, provocare crolli controllati e individuare punti strutturali deboli. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'addestramento',
        nome: 'Addestramento',
        descrizione:
            'Calmare, guidare e comprendere creature. Bonus: Volonta/2.',
      ),
      HiddenEyeStat(
        id: 'performance',
        nome: 'Performance',
        descrizione:
            'Musica, recitazione, danza e intrattenimento. Bonus: Volonta/2.',
      ),
      HiddenEyeStat(
        id: 'valutazione',
        nome: 'Valutazione',
        descrizione:
            'Riconoscere valore, qualita, autenticita e provenienza degli oggetti. Bonus: Materia/2.',
      ),
      HiddenEyeStat(
        id: 'lettura_aura',
        nome: 'Lettura dell Aura',
        descrizione:
            'Percepire potere, condizioni e alterazioni soprannaturali. Bonus: Oculum/2. Da +20 conosci la tua Potenza totale esatta, confronti automaticamente gli altri e aggiorni i numeri già scoperti; la prima scoperta degli altri richiede una lettura riuscita.',
      ),
      HiddenEyeStat(
        id: 'sincronia',
        nome: 'Sincronia',
        descrizione:
            'Coordinarsi con evocazioni, copie, compagni o entita collegate. Bonus: Oculum/2.',
      ),
      HiddenEyeStat(
        id: 'memoria',
        nome: 'Memoria',
        descrizione:
            'Ricordare dettagli, testi, luoghi e informazioni apprese. Bonus: Oculum/2.',
      ),
    ];
  }

  List<ReputationEntry> defaultReputations() {
    final karma = karmaTotale();
    return [
      ReputationEntry(
        cityName: 'Vaitern',
        value: (75 + karma).clamp(-100, 100).toInt(),
        baseValue: 75,
        lastKarmaApplied: karma,
      ),
      ReputationEntry(
        cityName: 'Virelion',
        value: (-25 + karma).clamp(-100, 100).toInt(),
        baseValue: -25,
        lastKarmaApplied: karma,
      ),
      ReputationEntry(
        cityName: 'Monster Forest',
        value: (10 + karma).clamp(-100, 100).toInt(),
        baseValue: 10,
        lastKarmaApplied: karma,
      ),
    ];
  }

  void ensureHiddenEyeDefaults() {
    final merged = oculumMergeHiddenEyeStatsWithDefaults(
      existing: hiddenEyeStats,
      defaults: defaultHiddenEyeStats(),
    );
    hiddenEyeStats
      ..clear()
      ..addAll(merged);
    invalidateHiddenEyeDerivedCaches(notifyCards: false);
  }

  bool hiddenEyeDefaultsReady() {
    final defaults = defaultHiddenEyeStats();
    if (hiddenEyeStats.length < defaults.length) return false;

    final byId = {for (final stat in hiddenEyeStats) stat.id: stat};
    for (final base in defaults) {
      final existing = byId[base.id];
      if (existing == null) return false;
      if (existing.nome.trim().isEmpty ||
          existing.descrizione.trim().isEmpty ||
          !existing.unlocked) {
        return false;
      }
    }

    return true;
  }

  String hiddenEyeStatGroup(String id) {
    for (final stat in hiddenEyeStats) {
      if (stat.id == id && stat.category.trim().isNotEmpty) {
        return stat.category.trim().toLowerCase();
      }
    }
    final cached = hiddenEyeStatGroupCache[id];
    if (cached != null) return cached;

    late final String group;
    switch (id) {
      case 'furbizia':
      case 'strategia':
      case 'sopravvivenza':
      case 'medicina':
      case 'resistenza':
      case 'adattamento':
        group = 'resilienza';
        break;
      case 'eco':
      case 'forza':
      case 'schianto':
      case 'crepa':
      case 'pressione':
      case 'fermezza':
      case 'empatia':
      case 'addestramento':
      case 'performance':
        group = 'volonta';
        break;
      case 'velo':
      case 'inganno':
      case 'riflessi':
      case 'crafting':
      case 'riparazioni':
      case 'precisione':
      case 'meccanica':
      case 'alchimia':
      case 'controllo_corporeo':
      case 'pilotaggio':
      case 'demolizioni':
      case 'valutazione':
        group = 'materia';
        break;
      case 'nodo':
      case 'fortuna':
      case 'investigazione':
        group = 'altro';
        break;
      case 'percezione':
      case 'sussurro':
      case 'canalizzazione':
      case 'occultismo':
      case 'presagio':
      case 'lettura_aura':
      case 'sincronia':
      case 'memoria':
        group = 'oculum';
        break;
      case 'concentrazione':
        group = oculumConcentrationGroupForStatIds(
          hiddenEyeStats.map((stat) => stat.id),
        );
        break;
      case 'manifestazione_potere':
        group = materiaTotale() >= oculumCombatStatTotal()
            ? 'materia'
            : 'oculum';
        break;
      default:
        group = 'materia';
    }
    hiddenEyeStatGroupCache[id] = group;
    return group;
  }

  List<HiddenEyeStat> hiddenEyeStatsForGroup(String group) {
    final cached = hiddenEyeStatsByGroupCache[group];
    if (cached != null) return cached;

    final stats = hiddenEyeStats
        .where((stat) => hiddenEyeStatGroup(stat.id) == group)
        .toList(growable: false);
    hiddenEyeStatsByGroupCache[group] = stats;
    return stats;
  }

  String hiddenEyeGroupLabel(String group) {
    switch (group) {
      case 'resilienza':
        return 'Resilienza';
      case 'volonta':
        return t('Volonta', 'Will');
      case 'materia':
        return 'Materia';
      case 'oculum':
        return 'Oculum';
      case 'karma':
        return 'Karma';
      case 'altro':
        return t('Altro', 'Other');
      default:
        return group;
    }
  }

  void ensureReputationDefaults() {
    if (reputationsManuallyCleared) return;
    if (reputations.isEmpty) {
      reputations.addAll(defaultReputations());
      return;
    }
    syncReputationsWithKarma();
  }

  void syncReputationsWithKarma() {
    final karma = karmaTotale();
    for (final entry in reputations) {
      if (entry.userModified) continue;
      if (entry.baseValue == 0 && entry.lastKarmaApplied != 0) {
        entry.baseValue = entry.value - entry.lastKarmaApplied;
      }
      entry.value = (entry.baseValue + karma).clamp(-100, 100).toInt();
      entry.lastKarmaApplied = karma;
    }
  }

  Map<String, int> hiddenEyeDerivedStatsSnapshot() {
    final cached = hiddenEyeDerivedStatsCache;
    if (cached != null) return cached;

    final snapshot = <String, int>{
      'resilienza': resilienzaTotale(),
      'volonta': volontaTotale(),
      'materia': materiaTotale(),
      'oculum': oculumCombatStatTotal(),
      'karma': karmaTotale(),
    };
    hiddenEyeDerivedStatsCache = snapshot;
    return snapshot;
  }

  int hiddenEyeDerivedBonus(String id) {
    final cached = hiddenEyeDerivedBonusCache[id];
    if (cached != null) return cached;

    if (id == 'fortuna') {
      final total =
          karmaTotale() + fortuna + max(0, leggiNumero(livelloController)) ~/ 2;
      hiddenEyeDerivedBonusCache[id] = total;
      return total;
    }
    final stats = hiddenEyeDerivedStatsSnapshot();
    final bonus = oculumHiddenEyeDerivedBonusFor(
      level: leggiNumero(livelloController),
      id: id,
      resilienza: stats['resilienza'] ?? 0,
      volonta: stats['volonta'] ?? 0,
      materia: stats['materia'] ?? 0,
      oculum: stats['oculum'] ?? 0,
      karma: stats['karma'] ?? 0,
    );

    hiddenEyeDerivedBonusCache[id] = bonus;
    return bonus;
  }

  int hiddenEyeTotal(HiddenEyeStat stat) {
    final dustBonus =
        ascensionDustSottotrattiTemporanei[hiddenEyeStatGroup(stat.id)] ?? 0;
    // I comandi rapidi dei Titoli, Art, oggetti e Skill possono rivolgersi
    // direttamente a un sottotratto (@Riflessi+5). Non passiamo dal parser
    // completo qui: quello legge il contesto dei sottotratti e ricorserebbe
    // dentro hiddenEyeTotal. I bonus numerici diretti sono invece sicuri e
    // diventano parte del totale effettivamente tirato e mostrato.
    final quickBonus = directSubtraitQuickBonus(stat);
    final structuredBonus =
        (stat.id == 'riflessi' && faunaCurrentMonsterId == 'laer' ? 15 : 0) +
        (stat.id == 'empatia'
            ? readIntValue(
                monsterBookEntryById(
                  faunaCurrentMonsterId,
                )?.encounterRules['empathyBonus'],
              )
            : 0) +
        (stat.id == 'resistenza'
            ? oculumConfirmedConstructResistanceBonus(
                leggiNumero(livelloController),
                referenceRule('variantShieldResistancePerTwelve', 0),
              )
            : 0) +
        activeStructuredEffectBonus(stat.id) +
        roleSubtraitBonus(stat.id) +
        summoningEmblemBonus(stat.id, subtrait: true) +
        merchantHerbalSubtraitBonus(stat.id) +
        inventario
            .where(
              (item) =>
                  item.craftData['clothing'] == true &&
                  item.equipaggiata &&
                  canEquipInventoryItem(item) &&
                  item.statCrescita == stat.id,
            )
            .fold<int>(0, (total, item) {
              final growth =
                  max(0, item.livelloOggetto) ~/
                  max(
                    1,
                    readIntValue(item.craftData['growthEvery'], fallback: 2),
                  );
              return total +
                  (itemIntegrityShieldCurrent(item) == 0
                      ? growth ~/ 2
                      : growth);
            }) +
        conditionSubtraitBonus(stat.id);
    final cacheBase = stat.valore + dustBonus + quickBonus + structuredBonus;
    final cachedBase = hiddenEyeTotalBaseCache[stat.id];
    final cachedValue = hiddenEyeTotalValueCache[stat.id];
    if (cachedBase == cacheBase && cachedValue != null) {
      return applyWillKingdomBonus(
        stat.id == 'fortuna'
            ? cachedValue + difficultyIncreaseFortunaBonus(cachedValue)
            : cachedValue,
        subtrait: true,
      );
    }

    final total =
        (stat.id == 'fortuna'
            ? hiddenEyeDerivedBonus(stat.id)
            : stat.valore + hiddenEyeDerivedBonus(stat.id)) +
        dustBonus +
        quickBonus +
        structuredBonus;
    hiddenEyeTotalBaseCache[stat.id] = cacheBase;
    hiddenEyeTotalValueCache[stat.id] = total;
    return applyWillKingdomBonus(
      stat.id == 'fortuna'
          ? total + difficultyIncreaseFortunaBonus(total)
          : total,
      subtrait: true,
    );
  }

  int directSubtraitQuickBonus(HiddenEyeStat stat) {
    return oculumDirectSubtraitQuickBonus(
      subtraitId: stat.id,
      subtraitName: stat.nome,
      texts: <String>[activeQuickCommandText()],
    );
  }

  int hiddenEyeStatRollQuickBonus(HiddenEyeStat stat) {
    if (stat.id == 'nodo') return 0;
    final rollGroup = stat.id == 'investigazione'
        ? oculumInvestigationEffectiveStat(
            materia: materiaTotale(),
            volonta: volontaTotale(),
          )
        : hiddenEyeStatGroup(stat.id);
    final key = statRollQuickBonusKey(rollGroup);
    return key.isEmpty ? 0 : runtimeQuickBonus(key);
  }

  String karmaStateLabel() {
    final value = karmaTotale();
    if (value >= 50) return t('Benedetto', 'Blessed');
    if (value >= 10) return t('Positivo', 'Positive');
    if (value > -10) return t('Neutrale', 'Neutral');
    if (value > -25) return t('Macchiato', 'Stained');
    if (value > -50) return t('Corrotto', 'Corrupted');
    if (value > -75) return t('Maledetto', 'Cursed');
    return t('Sfiorato dal Vuoto', 'Void Touched');
  }

  String reputationLabel(int value) {
    if (value >= 100) return t('Idolatrato', 'Idolized');
    if (value >= 75) return t('Amato', 'Loved');
    if (value >= 50) return t('Apprezzato', 'Appreciated');
    if (value >= 25) return t('Conosciuto', 'Known');
    if (value > -25) return t('Neutrale', 'Neutral');
    if (value > -50) return t('Sospetto', 'Suspicious');
    if (value > -75) return t('Malvisto', 'Disliked');
    if (value > -100) return t('Ricercato', 'Wanted');
    return t('Nemico Giurato', 'Sworn Enemy');
  }

  int get _normalShieldBonus =>
      runtimeQuickBonus('scudo') + scudoAutomaticoTipoScheda();

  int scudo() {
    final bonus = _normalShieldBonus;
    final spent = scudoBonusConsumati.clamp(0, max(0, bonus)).toInt();
    return max(0, leggiNumero(scudoController) + bonus - spent) +
        posteaTransformShieldRemaining +
        volenterosiShieldRemaining +
        stoneguardShieldRemaining;
  }

  int scudoRefullTarget() {
    return max(
      0,
      bonusScudoEquipaggiamento() +
          scudoAutomaticoTipoScheda() +
          max(0, runtimeQuickBonus('scudo')),
    );
  }

  int get normalShieldBreakPenalty {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return 0;
    }
    final runtime = schedePersonaggio[schedaCorrente]['planarRuntime'];
    return runtime is Map
        ? readIntValue(runtime['normalShieldBreakPenalty']).clamp(0, 2).toInt()
        : 0;
  }

  int normalShieldBreakPenaltyFor(String key) =>
      key == 'volonta' || key == 'materia' ? normalShieldBreakPenalty : 0;

  void setNormalShieldBreakPenalty(int value) {
    if (normalShieldBreakPenalty == value) return;
    if (value == 0) {
      planarState.remove('normalShieldBreakPenalty');
    } else {
      planarState['normalShieldBreakPenalty'] = value;
    }
    invalidateDerivedDataCaches();
    syncVisibleCurrentStatEditor('volonta');
    syncVisibleCurrentStatEditor('materia');
    notifyActiveSheetSummaryChanged();
  }

  void clearNormalShieldBreakPenaltyIfProtected() {
    if (normalShieldBreakPenalty > 0 && scudo() > 0) {
      setNormalShieldBreakPenalty(0);
    }
  }

  void advanceNormalShieldBreakPenalty() {
    final penalty = normalShieldBreakPenalty;
    if (penalty > 0) {
      setNormalShieldBreakPenalty(scudo() > 0 ? 0 : penalty - 1);
    }
  }

  void impostaScudoTotale(int value, {int? stoneguardDamageSpent}) {
    final stoneguardBefore = stoneguardShieldRemaining;
    var target = normalShieldTargetAfterPosteaTransform(max(0, value));
    target = normalShieldTargetAfterVolenterosi(target);
    if (stoneguardBefore > 0) {
      target = normalShieldTargetAfterStoneguard(
        target,
        scudo() - posteaTransformShieldRemaining - volenterosiShieldRemaining,
        damageSpent: stoneguardDamageSpent,
      );
    }
    final manual = max(0, leggiNumero(scudoController));
    final bonus = max(0, _normalShieldBonus);

    if (target >= manual) {
      scudoBonusConsumati = (manual + bonus - target).clamp(0, bonus).toInt();
    } else {
      scudoController.text = target.toString();
      progressionSurge.shield = max(
        0,
        progressionSurge.shield - (manual - target),
      );
      scudoBonusConsumati = bonus;
    }
    clearNormalShieldBreakPenaltyIfProtected();
    if (stoneguardBefore > 0 &&
        stoneguardShieldRemaining == 0 &&
        oculumRhinoStoneguardMonsterIds.contains(faunaCurrentMonsterId)) {
      publishReferenceCreatureAnatomyState();
    }
  }

  int scudoOculumBonusMassimo() {
    return runtimeQuickBonus('scudo_oculum') +
        bonusScudoOculumEquipaggiamento();
  }

  int scudoOculumMassimoManuale() {
    return max(0, leggiNumero(scudoOculumMaxController));
  }

  int scudoOculumMax() {
    return max(0, scudoOculumMassimoManuale() + scudoOculumBonusMassimo());
  }

  int scudoOculum() {
    final massimo = scudoOculumMax();
    if (massimo <= 0) return 0;
    return max(0, leggiNumero(scudoOculumController)).clamp(0, massimo).toInt();
  }

  bool hasScudoOculum() {
    return scudoOculumMax() > 0 ||
        max(0, leggiNumero(scudoOculumController)) > 0;
  }

  bool shouldShowScudoOculum() {
    return mostraSempreScudoOculum || hasScudoOculum();
  }

  void ricaricaScudoOculum() {
    final massimo = scudoOculumMax();
    if (massimo > 0) {
      scudoOculumController.text = massimo.toString();
      for (final item in oculumShieldEquipment()) {
        if (itemOculumShieldBonus(item) > 0) {
          oculumRechargeInventoryOculumIntegrity(
            item,
            maximum: itemOculumShieldBonus(item),
          );
        }
      }
    }
  }

  void ripristinaScudoIntegritaOculum(int amount) {
    var remaining = max(0, amount);
    if (remaining <= 0) return;
    for (final item in oculumShieldEquipment()) {
      if (remaining <= 0) break;
      final maximum = itemOculumShieldBonus(item);
      if (maximum <= 0) continue;
      final current = itemIntegrityOculumShieldCurrent(item);
      final restored = min(maximum - current, remaining);
      if (restored <= 0) continue;
      item.scudoIntegritaOculumCorrente = current + restored;
      remaining -= restored;
    }
  }

  void modificaScudoOculum(int delta) {
    if (delta == 0) return;
    final current = scudoOculum();
    final next = max(0, current + delta);
    final massimo = scudoOculumMax();
    if (next > massimo) {
      final bonus = scudoOculumBonusMassimo();
      scudoOculumMaxController.text = max(0, next - bonus).toString();
    }
    scudoOculumController.text = next.toString();
    if (next > current) {
      ripristinaScudoIntegritaOculum(next - current);
    } else {
      reconcileTrackedOculumShield();
    }
  }

  // Formula contexts must not read maxHp: HP itself resolves these formulas.
  int bonusAttaccoRapidoBase() =>
      leggiNumero(attaccoRapidoController) + ascensionDustCombat.attackBonus;

  int bonusAttaccoRapido() {
    final base = bonusAttaccoRapidoBase();
    if (currentHumanoidRole != 'Glass cannon') return base;
    return base +
        oculumGlassCannonBonus(
          role: currentHumanoidRole,
          hp: leggiNumero(currentHpController),
          maximum: maxHp(),
          baseAttack: base,
        );
  }

  int bonusDifesaRapido() {
    return leggiNumero(difesaRapidaController) +
        ascensionDustCombat.defenseBonus;
  }

  int bonusCmRapido() {
    return leggiNumero(cmRapidoController);
  }

  int vitaTotaleVisuale() {
    return maxHp() + hpTemp() + scudo() + scudoOculum() + scudoCritico();
  }

  double hpRatio() {
    final totale = vitaTotaleVisuale();
    if (totale <= 0) return 0;
    return hpCorrenti() / totale;
  }

  double tempRatio() {
    final totale = vitaTotaleVisuale();
    if (totale <= 0) return 0;
    return hpTemp() / totale;
  }

  double shieldRatio() {
    final totale = vitaTotaleVisuale();
    if (totale <= 0) return 0;
    return scudo() / totale;
  }

  double oculumShieldRatio() {
    final totale = vitaTotaleVisuale();
    if (totale <= 0) return 0;
    return scudoOculum() / totale;
  }

  double criticalShieldRatio() {
    final totale = vitaTotaleVisuale();
    if (totale <= 0) return 0;
    return scudoCritico() / totale;
  }

  int difesa() {
    if (isThunderBot) return 0;
    activateHeroicNurseBuffForCurrentBattle();
    final beforeConditions =
        referenceHaloDefense +
        posteaParryBonus +
        cycleNaturalFlightBonus +
        spineMaterialDefense +
        maskedShadowDefense +
        meccanioVariantValue('defenseBonus') +
        ((volontaTotale() + materiaTotale()) ~/ 2) +
        bonusLivelloGrado() +
        bonusDifesaRapido() +
        bonusDifesaEquipaggiamento() +
        fallenEyeRareAttributeBonusFor('difesa') +
        titleQuickBonus('difesa') +
        artQuickBonus('difesa') +
        itemQuickBonus('difesa') +
        globalQuickBonus('difesa') +
        skillFormaBonus('difesa') +
        (activeStructuredEffectBonus('difesa') +
            parasiteHostBonus('defenseBonus'));
    final conditioned = applyConditionDerivedValue(
      OculumConditionTarget.difesa,
      beforeConditions + feralisFuryDefense,
    );
    final defense = applyFleshGolemLifeLossBonus(
      applyWillKingdomBonus(
        oculumDamageWithPercentage(
          conditioned,
          activeStructuredEffectBonus('difesa_percentuale') +
              (dustFusionTier * 5),
        ),
      ),
    );
    return max(0, defense - highRollDefenseWear);
  }

  String formulaDifesaDettagliata() {
    final volonta = volontaTotale();
    final materia = materiaTotale();
    final livelloGrado = bonusLivelloGrado();
    final baseStats = (volonta + materia) ~/ 2;
    final rareBonus = fallenEyeRareAttributeBonusFor('difesa');
    final base = baseStats + livelloGrado + rareBonus;
    final bonusTitoli = titleQuickBonus('difesa');
    final bonusArt = artQuickBonus('difesa');
    final bonusItem = itemQuickBonus('difesa');
    final bonusGlobal = globalQuickBonus('difesa');
    final bonusSkill = skillFormaBonus('difesa');
    final bonusEquip = bonusDifesaEquipaggiamento();
    final bonusRapido = bonusDifesaRapido();
    final beforeConditions =
        base +
        bonusRapido +
        bonusEquip +
        bonusTitoli +
        bonusArt +
        bonusItem +
        bonusGlobal +
        bonusSkill +
        (activeStructuredEffectBonus('difesa') +
            parasiteHostBonus('defenseBonus'));
    final conditionDelta =
        applyConditionDerivedValue(
          OculumConditionTarget.difesa,
          beforeConditions,
        ) -
        beforeConditions;
    final details = quickCommandRuntimeDetails('difesa');
    final detailText = details.isEmpty ? '' : ' | ${details.join('; ')}';
    final percentBonus = activeStructuredEffectBonus('difesa_percentuale');
    return '(VOL $volonta + MAT $materia) / 2 = $baseStats + Lv/Gr $livelloGrado + Attributo raro $rareBonus = $base + Rapido $bonusRapido + Equip $bonusEquip + Titoli $bonusTitoli + Art/Open $bonusArt + Oggetti @ $bonusItem + Buff/Malus @ $bonusGlobal + Skill/Forme $bonusSkill + Condizioni ${conditionDelta >= 0 ? '+' : ''}$conditionDelta${percentBonus == 0 ? '' : ' + $percentBonus% Refull'} = ${difesa()}$detailText';
  }

  List<InventoryItem> armiEquipaggiate() {
    final armi = inventario
        .where(
          (item) =>
              item.arma &&
              item.equipaggiata &&
              max(0, leggiNumero(gradoController)) >= requiredItemGrade(item),
        )
        .toList();
    armi.sort((a, b) => itemAttackBonus(b).compareTo(itemAttackBonus(a)));
    return armi.take(oculumWeaponLimit(leggiNumero(gradoController))).toList();
  }

  int bonusDannoArmi({InventoryItem? armaSpecificata}) {
    final armi = armaSpecificata == null
        ? armiEquipaggiate()
        : [armaSpecificata];
    final guanti = protezioniEquipaggiate().where(
      (item) =>
          !item.arma &&
          item.craftData['eivaWeaponId'] == oculumLamaOrbitaGauntletId,
    );
    return oculumWeaponStackDamage(armi) +
        guanti.fold<int>(0, (total, item) => total + itemAttackBonus(item)) +
        protezioniEquipaggiate().fold<int>(
          0,
          (total, item) => total + oculumFusedShieldDamageBonus(item),
        );
  }

  InventoryItem? armaPiuForteEquipaggiata() {
    final armi = armiEquipaggiate();
    return armi.isEmpty ? null : armi.first;
  }

  List<InventoryItem> protezioniEquipaggiate() {
    return inventario
        .where(
          (item) =>
              item.protegge && item.equipaggiata && canEquipInventoryItem(item),
        )
        .toList();
  }

  int bonusDifesaEquipaggiamento() {
    return protezioniEquipaggiate().fold(
      0,
      (somma, item) => somma + itemDefenseBonus(item),
    );
  }

  int bonusScudoEquipaggiamento() {
    return protezioniEquipaggiate().fold(
      0,
      (somma, item) => somma + itemShieldBonus(item),
    );
  }

  int bonusScudoOculumEquipaggiamento() {
    return oculumShieldEquipment().fold(
      0,
      (somma, item) => somma + itemOculumShieldBonus(item),
    );
  }

  Iterable<InventoryItem> oculumShieldEquipment() => inventario.where(
    (item) =>
        item.equipaggiata &&
        (item.protegge || oculumDustInfusionBonuses(item).shield > 0) &&
        canEquipInventoryItem(item),
  );

  bool inventoryOculumShieldTracked(InventoryItem item) =>
      oculumDustInfusionBonuses(item).shield > 0 ||
      item.craftData['clothing'] == true ||
      item.craftData['titleItem'] == true ||
      item.craftData['senkaMask'] == true ||
      item.effettoIntegritaScudo.trim().isNotEmpty ||
      item.effettoRotturaScudo.isNotEmpty;

  void reconcileTrackedOculumShield() {
    final items = oculumShieldEquipment()
        .where(inventoryOculumShieldTracked)
        .toList(growable: false);
    var debt =
        items.fold<int>(
          0,
          (sum, item) => sum + itemIntegrityOculumShieldCurrent(item),
        ) -
        max(0, leggiNumero(scudoOculumController));
    for (final item in items) {
      if (debt <= 0) break;
      final current = itemIntegrityOculumShieldCurrent(item);
      final spent = min(debt, current);
      if (spent <= 0) continue;
      item.scudoIntegritaOculumCorrente = (current - spent).toInt();
      debt -= spent;
    }
  }

  void applicaScudoItemAttuale(InventoryItem item, int segno) {
    if (!canEquipInventoryItem(item)) return;
    final titleItem = item.craftData['titleItem'] == true;
    final infusedShield = oculumDustInfusionBonuses(item).shield > 0;
    if (!item.protegge && !infusedShield) return;
    if (item.protegge && titleItem) {
      item.scudoIntegritaCorrente = itemIntegrityShieldCurrent(item);
    }
    if (titleItem || infusedShield) {
      // Removing equipment preserves what was left of its tracked shield.
      if (segno < 0) reconcileTrackedOculumShield();
      item.scudoIntegritaOculumCorrente = itemIntegrityOculumShieldCurrent(
        item,
      );
    }
    final typed = oculumWearProtectionKind(item) != null;
    final attributed = protectionShieldContributionTracked(item);
    final shieldBonus = !item.protegge
        ? 0
        : titleItem
        ? item.scudoIntegritaCorrente
        : attributed
        ? min(
            itemIntegrityShieldCurrent(item),
            segno > 0
                ? max(0, itemShieldBonus(item))
                : max(0, leggiNumero(scudoController)),
          )
        : typed && segno < 0
        ? _itemBaseShieldBonus(item)
        : itemShieldBonus(item);
    if (item.protegge && !titleItem && segno > 0 && (attributed || typed)) {
      item.scudoIntegritaCorrente = max(0, shieldBonus);
      item.craftData = {...item.craftData, 'wearNormalShieldTracked': true};
    }
    if (shieldBonus != 0) {
      scudoController.text = max(
        0,
        leggiNumero(scudoController) + shieldBonus * segno,
      ).toString();
    }
    final oculumShieldBonus = titleItem || infusedShield
        ? item.scudoIntegritaOculumCorrente
        : itemOculumShieldBonus(item);
    if (oculumShieldBonus != 0) {
      scudoOculumController.text = max(
        0,
        leggiNumero(scudoOculumController) + oculumShieldBonus * segno,
      ).toString();
    }
  }

  int itemGrade(InventoryItem item) => item.gradoOggetto.clamp(0, 12).toInt();

  int requiredItemGrade(InventoryItem item) =>
      max(item.gradoOggetto, item.gradoRichiesto).clamp(0, 12).toInt();

  int itemAttackBonus(InventoryItem item) => oculumWeaponWearDamage(item);

  int itemDefenseBonus(InventoryItem item) {
    final base = item.bonusDifesa + itemGrade(item) * 2;
    return oculumWearProtectionKind(item) == null
        ? base
        : oculumEquipmentWearValue(item, base);
  }

  int _itemBaseShieldBonus(InventoryItem item) =>
      item.craftData['cyberWorn'] == true
      ? 0
      : item.bonusScudo +
            (item.bonusScudoIncludeGrado ? 0 : itemGrade(item) * 5);

  int itemShieldBonus(InventoryItem item) {
    final base = _itemBaseShieldBonus(item);
    return oculumWearProtectionKind(item) == null
        ? base
        : oculumEquipmentWearValue(item, base);
  }

  bool protectionShieldContributionTracked(InventoryItem item) =>
      item.craftData['wearNormalShieldTracked'] == true ||
      (oculumWearProtectionKind(item) != null &&
          item.scudoIntegritaCorrente >= 0);

  void changeInventoryItemShieldBonus(InventoryItem item, int bonus) {
    final before = itemShieldBonus(item);
    final attributed = protectionShieldContributionTracked(item);
    final previousContribution = attributed
        ? itemIntegrityShieldCurrent(item)
        : 0;
    item.bonusScudo = bonus;
    if (!item.equipaggiata || !item.protegge) return;
    final difference = itemShieldBonus(item) - before;
    if (difference == 0) return;
    if (attributed) {
      item.scudoIntegritaCorrente = (previousContribution + difference)
          .clamp(0, itemTrackedNormalShieldMaximum(item))
          .toInt();
    }
    final change = attributed
        ? item.scudoIntegritaCorrente - previousContribution
        : difference;
    scudoController.text = '${max(0, leggiNumero(scudoController) + change)}';
  }

  int itemOculumShieldBonus(InventoryItem item) {
    final base = item.protegge ? max(0, item.bonusScudoOculum) : 0;
    final itemBonus = oculumIsPosteaReactiveArmor(item)
        ? oculumEquipmentWearValue(item, base)
        : base;
    return itemBonus + oculumDustInfusionBonuses(item).shield;
  }

  int itemTrackedNormalShieldMaximum(InventoryItem item) {
    final base = max(0, _itemBaseShieldBonus(item));
    return oculumIsPosteaReactiveArmor(item) ? base * 190 ~/ 100 : base;
  }

  int itemIntegrityShieldCurrent(InventoryItem item) {
    // Wear reduces future shield capacity. Existing granted points are
    // consumed only by the normal shield resolution or explicit removal.
    final maximum = itemTrackedNormalShieldMaximum(item);
    return oculumInventoryIntegrityCurrent(
      item.scudoIntegritaCorrente,
      maximum,
    );
  }

  int itemIntegrityOculumShieldCurrent(InventoryItem item) {
    final maximum = itemOculumShieldBonus(item);
    return oculumInventoryIntegrityCurrent(
      item.scudoIntegritaOculumCorrente,
      maximum,
    );
  }

  bool itemIntegrityEffectActive(InventoryItem item) {
    // Do not call scudo()/scudoOculum() here: those totals evaluate active
    // item parsers, including this integrity effect. A parser in the effect
    // would otherwise re-enter this method until Flutter shows the error
    // screen. Integrity only needs the already stored shield amounts.
    return oculumInventoryIntegrityEffectActive(
      item,
      normalMaximum: max(0, itemShieldBonus(item)),
      oculumMaximum: itemOculumShieldBonus(item),
      normalAvailable: max(0, leggiNumero(scudoController)),
      oculumAvailable: max(0, leggiNumero(scudoOculumController)),
    );
  }

  bool canEquipInventoryItem(InventoryItem item) {
    if (oculumSwordBreakerDropped(item)) return false;
    final bladeInstance = item.craftData[_swordBreakerInstanceKey];
    if (bladeInstance != null &&
        item.craftData['titleItem'] != true &&
        activeConditions.any(
          (condition) =>
              condition.conditionType == 'disarmato' &&
              condition.metadata[_swordBreakerInstanceKey] == bladeInstance,
        )) {
      return false;
    }
    final requiredGrade = max(item.gradoOggetto, requiredItemGrade(item));
    if (max(0, leggiNumero(gradoController)) < requiredGrade) return false;
    if (item.arma && item.equipaggiata && inventario.contains(item)) {
      return armiEquipaggiate().contains(item);
    }
    return true;
  }

  bool weaponEquipLimitReached(InventoryItem item) =>
      item.arma &&
      !item.equipaggiata &&
      armiEquipaggiate().length >=
          oculumWeaponLimit(leggiNumero(gradoController));

  String nomeArmaPiuForteEquipaggiata() {
    final arma = armaPiuForteEquipaggiata();
    if (arma == null) {
      return t('Nessuna arma equipaggiata', 'No equipped weapon');
    }
    return arma.nome;
  }

  int dannoTotaleBaseSenzaComandi({InventoryItem? armaSpecificata}) {
    return volontaTotale() +
        bonusDannoArmi(armaSpecificata: armaSpecificata) +
        bonusLivelloGrado() +
        bonusAttaccoRapido() +
        vc() +
        fallenEyeRareAttributeBonusFor('danno');
  }

  int dannoTotale({InventoryItem? armaSpecificata}) {
    if (planarState['doppioneCopy'] == true) {
      return max(
        0,
        readIntValue(planarState['doppioneDamage']) - highRollDamageWear,
      );
    }
    activateHeroicNurseBuffForCurrentBattle();
    final beforeConditions =
        dannoTotaleBaseSenzaComandi(armaSpecificata: armaSpecificata) +
        posteaParryBonus +
        natureThornWhipDamage +
        titleQuickBonus('danni') +
        artQuickBonus('danni') +
        itemQuickBonus('danni') +
        globalQuickBonus('danni') +
        skillFormaBonus('danni') +
        activeStructuredEffectBonus('danni') +
        parasiteHostBonus('damageBonus');
    final conditioned = applyConditionDerivedValue(
      OculumConditionTarget.danno,
      beforeConditions,
    );
    final damage = oculumFeralisDamage(
      scostuWeaponDamage(
        applyWillKingdomBonus(
          oculumDamageWithPercentage(
            applicaBonusDanniPotenzaNucleo(conditioned + maskedShadowDamage),
            activeStructuredEffectBonus('danni_percentuale') +
                (isWrongBandit && planarState['wrongBanditEmpowered'] == true
                    ? 6
                    : 0) +
                (dustFusionTier * 5),
          ),
        ),
      ),
      readIntValue(planarState['feralisFuryPaidTurns']),
      feralisFuryActive,
    );
    return max(0, applyFleshGolemLifeLossBonus(damage) - highRollDamageWear);
  }

  /// Flat Danni modifiers are kept outside an area's shared base packet so
  /// each selected hit receives the complete modifier.
  int bonusDannoPiatto() {
    final flatBonus =
        titleQuickBonus('danni') +
        artQuickBonus('danni') +
        itemQuickBonus('danni') +
        globalQuickBonus('danni') +
        skillFormaBonus('danni') +
        activeStructuredEffectBonus('danni');
    final beforeConditions = dannoTotaleBaseSenzaComandi() + flatBonus;
    final conditionDelta =
        applyConditionDerivedValue(
          OculumConditionTarget.danno,
          beforeConditions,
        ) -
        beforeConditions;
    return flatBonus + conditionDelta - highRollDamageWear;
  }

  String formulaDannoDettagliata() {
    final base = dannoTotaleBaseSenzaComandi();
    final bonusTitoli = titleQuickBonus('danni');
    final bonusArt = artQuickBonus('danni');
    final bonusItem = itemQuickBonus('danni');
    final bonusGlobal = globalQuickBonus('danni');
    final bonusSkill = skillFormaBonus('danni');
    final beforeConditions =
        base +
        bonusTitoli +
        bonusArt +
        bonusItem +
        bonusGlobal +
        bonusSkill +
        activeStructuredEffectBonus('danni');
    final conditioned = applyConditionDerivedValue(
      OculumConditionTarget.danno,
      beforeConditions,
    );
    final conditionDelta = conditioned - beforeConditions;
    final corePowerBonus = nucleoPotenzaMoltiplicatoreDanniPercentuale();
    final corePowerText = corePowerBonus <= 0
        ? ''
        : ' + Potenza nucleo $corePowerBonus%';
    final details = quickCommandRuntimeDetails('danni');
    final detailText = details.isEmpty ? '' : ' | ${details.join('; ')}';
    final rareBonus = fallenEyeRareAttributeBonusFor('danno');
    return 'VOL ${volontaTotale()} + Arma ${bonusDannoArmi()} + Lv/Gr ${bonusLivelloGrado()} + Bonus Attacco ${bonusAttaccoRapido()} + VC ${vc()} + Attributo raro $rareBonus = $base + Titoli $bonusTitoli + Art/Open $bonusArt + Oggetti @ $bonusItem + Buff/Malus @ $bonusGlobal + Skill/Forme $bonusSkill + Condizioni ${conditionDelta >= 0 ? '+' : ''}$conditionDelta$corePowerText = ${dannoTotale()}$detailText';
  }

  String activeTypeSwitchElement() {
    final text = buffMalusRapidiController.text;
    if (text.trim().isEmpty) return '';

    final match = RegExp(
      r'@(?:type\s*switch|typeswitch|tipo\s*switch|cambio\s*tipo)\s*[:=]?\s*([^@,;\n]+)',
      caseSensitive: false,
    ).firstMatch(text);
    if (match == null) return '';

    final raw = cleanUiText(match.group(1) ?? '').trim();
    if (raw.isEmpty) return '';
    final id = oculumNormalizeElementId(raw);
    return allDamageElementIds().contains(id) ? id : '';
  }

  Map<String, int> danniPerElemento({bool applyTypeSwitch = true}) {
    final result = <String, int>{};

    void add(String element, int value) {
      if (value <= 0) return;
      final id = oculumNormalizeElementId(element.isEmpty ? 'Fisico' : element);
      result.update(id, (current) => current + value, ifAbsent: () => value);
    }

    add(
      armaPiuForteEquipaggiata()?.elementoDanno ?? 'Fisico',
      volontaTotale() +
          bonusDannoArmi() +
          bonusLivelloGrado() +
          bonusAttaccoRapido() +
          vc(),
    );

    for (final titolo in titoliCalcolabili) {
      if (!titolo.equipaggiato) continue;
      for (final text in activeTitleQuickTexts(titolo)) {
        for (final command in parseQuickCommandsDetailed(text)) {
          if (command.valid && command.key == 'danni') {
            final value = triggeredFormulaCommandValue(command);
            add(
              command.elementId.isEmpty ? 'Fisico' : command.elementId,
              value,
            );
          }
        }
      }
    }

    for (final art in arti) {
      for (final text in activeArtQuickTexts(art)) {
        for (final command in parseQuickCommandsDetailed(text)) {
          if (command.valid && command.key == 'danni') {
            final value = triggeredFormulaCommandValue(command);
            add(command.elementId.isEmpty ? 'Magia' : command.elementId, value);
          }
        }
      }
    }

    for (final item in inventario) {
      if (!item.equipaggiata) continue;
      for (final text in activeItemQuickTexts(item)) {
        for (final command in parseQuickCommandsDetailed(text)) {
          if (command.valid && command.key == 'danni') {
            final value = triggeredFormulaCommandValue(command);
            add(
              command.elementId.isEmpty
                  ? item.elementoDanno
                  : command.elementId,
              oculumIsPosteaReactiveArmor(item)
                  ? oculumEquipmentWearValue(item, value)
                  : value,
            );
          }
        }
      }
    }

    for (final command in parseQuickCommandsDetailed(
      buffMalusRapidiController.text,
    )) {
      if (command.valid && command.key == 'danni') {
        final value = triggeredFormulaCommandValue(command);
        add(command.elementId.isEmpty ? 'Fisico' : command.elementId, value);
      }
    }

    final skillDamage = directSkillNumericBonus('danni');
    if (skillDamage > 0) add('Magia', skillDamage);
    for (final skill in skills) {
      if (!skill.equipaggiata) continue;
      for (final text in skillQuickCommandTexts(skill)) {
        for (final command in parseQuickCommandsDetailed(text)) {
          if (command.valid && command.key == 'danni') {
            final value = triggeredFormulaCommandValue(command);
            add(command.elementId.isEmpty ? 'Magia' : command.elementId, value);
          }
        }
      }
    }

    oculumReconcileElementTotals(
      result,
      expectedTotal: dannoTotale(),
      fallbackElement: armaPiuForteEquipaggiata()?.elementoDanno ?? 'Fisico',
    );

    final switchedElement = applyTypeSwitch ? activeTypeSwitchElement() : '';
    if (switchedElement.isNotEmpty && result.isNotEmpty) {
      return <String, int>{switchedElement: dannoTotale()};
    }
    return result;
  }

  String elementoDannoDominante() {
    final specific = specificStructuredActionElement();
    if (specific.isNotEmpty) return specific;
    final manual = activeTypeSwitchElement();
    if (manual.isNotEmpty) return manual;
    final parts = danniPerElemento();
    if (parts.isEmpty) return 'sconosciuto';
    final typed = parts.entries.where(
      (e) => !const {'fisico', 'magia', 'sconosciuto'}.contains(e.key),
    );
    final entries = typed.isEmpty ? parts.entries : typed;
    var best = entries.first;
    for (final entry in entries.skip(1)) {
      if (entry.value > best.value) best = entry;
    }
    return best.key;
  }

  String elementiDannoTesto() {
    final keys = danniPerElemento().keys.toList();
    if (keys.isEmpty) return elementDisplayName('sconosciuto');
    if (keys.length > 3) {
      return '${keys.take(3).map(elementDisplayName).toSet().join(' • ')} • +${keys.length - 3}';
    }
    return keys.map(elementDisplayName).toSet().join(' • ');
  }

  Map<String, int> difesaPerElemento() {
    final result = <String, int>{};

    void add(String element, int value) {
      if (value <= 0) return;
      final id = oculumNormalizeElementId(element.isEmpty ? 'Fisico' : element);
      result.update(id, (current) => current + value, ifAbsent: () => value);
    }

    final base =
        ((materiaTotale() + volontaTotale() + bonusLivelloGrado()) ~/ 2) +
        bonusDifesaRapido();
    add('Fisico', base);
    for (final item in protezioniEquipaggiate()) {
      add(
        item.elementoDanno.isEmpty ? 'Fisico' : item.elementoDanno,
        oculumIsPosteaReactiveArmor(item)
            ? itemDefenseBonus(item)
            : item.bonusDifesa,
      );
    }

    for (final titolo in titoliCalcolabili) {
      if (!titolo.equipaggiato) continue;
      for (final text in activeTitleQuickTexts(titolo)) {
        for (final command in parseQuickCommandsDetailed(text)) {
          if (command.valid && command.key == 'difesa') {
            final value = triggeredFormulaCommandValue(command);
            add(
              command.elementId.isEmpty ? 'Fisico' : command.elementId,
              value,
            );
          }
        }
      }
    }

    for (final art in arti) {
      for (final text in activeArtQuickTexts(art)) {
        for (final command in parseQuickCommandsDetailed(text)) {
          if (command.valid && command.key == 'difesa') {
            final value = triggeredFormulaCommandValue(command);
            add(command.elementId.isEmpty ? 'Magia' : command.elementId, value);
          }
        }
      }
    }

    for (final item in inventario) {
      if (!item.equipaggiata) continue;
      for (final text in activeItemQuickTexts(item)) {
        for (final command in parseQuickCommandsDetailed(text)) {
          if (command.valid && command.key == 'difesa') {
            final value = triggeredFormulaCommandValue(command);
            add(
              command.elementId.isEmpty
                  ? item.elementoDanno
                  : command.elementId,
              oculumIsPosteaReactiveArmor(item)
                  ? oculumEquipmentWearValue(item, value)
                  : value,
            );
          }
        }
      }
    }

    for (final command in parseQuickCommandsDetailed(
      buffMalusRapidiController.text,
    )) {
      if (command.valid && command.key == 'difesa') {
        final value = triggeredFormulaCommandValue(command);
        add(command.elementId.isEmpty ? 'Fisico' : command.elementId, value);
      }
    }

    final skillDifesa = directSkillNumericBonus('difesa');
    if (skillDifesa > 0) add('Fisico', skillDifesa);
    for (final skill in skills) {
      if (!skill.equipaggiata) continue;
      for (final text in skillQuickCommandTexts(skill)) {
        for (final command in parseQuickCommandsDetailed(text)) {
          if (command.valid && command.key == 'difesa') {
            final value = triggeredFormulaCommandValue(command);
            add(
              command.elementId.isEmpty ? 'Fisico' : command.elementId,
              value,
            );
          }
        }
      }
    }

    oculumReconcileElementTotals(
      result,
      expectedTotal: difesa(),
      fallbackElement: 'Fisico',
    );
    return result;
  }

  String elementoDifesaDominante() {
    final specific = specificStructuredActionElement(defense: true);
    if (specific.isNotEmpty) return specific;
    final parts = difesaPerElemento();
    if (parts.isEmpty || (parts.length == 1 && parts.containsKey('fisico'))) {
      return '';
    }
    final visibleParts = parts.entries.where((entry) => entry.key != 'fisico');
    final entries = visibleParts.isEmpty ? parts.entries : visibleParts;
    var best = entries.first;
    for (final entry in entries.skip(1)) {
      if (entry.value > best.value) best = entry;
    }
    return best.key;
  }

  /// A prepared technique's element belongs to that action. Generic equipment
  /// bonuses and manual selections cannot change a Fire skill into Ice.
  String specificStructuredActionElement({bool defense = false}) {
    for (final row in activeStructuredEffects.reversed) {
      if (row['type'] == 'pending_target' && row['effect'] is Map) {
        final effect = row['effect'] as Map;
        final type = '${effect['type'] ?? ''}';
        if (!defense &&
            const {'danno', 'danno_percentuale', 'planar'}.contains(type)) {
          final element = '${effect['elementType'] ?? ''}'.trim();
          if (element.isNotEmpty) return oculumNormalizeElementId(element);
        }
      }
      if (row['mode'] != 'prossima_azione') continue;
      if (!(defense
          ? row['type'] == 'difesa'
          : const {'danno', 'danno_percentuale'}.contains(row['type']))) {
        continue;
      }
      final element = '${row['element'] ?? ''}'.trim();
      if (element.isNotEmpty) return oculumNormalizeElementId(element);
    }
    return '';
  }

  String resolveCombatDefenseElement(Map request) {
    final specific = specificStructuredActionElement(defense: true);
    if (specific.isNotEmpty) return specific;
    final chosen = '${request['defenseElement'] ?? ''}'.trim();
    if (chosen.isNotEmpty) return oculumNormalizeElementId(chosen);
    final automatic = elementoDifesaDominante();
    return automatic.isEmpty ? 'fisico' : automatic;
  }

  String elementiDifesaTesto() {
    final keys = difesaPerElemento().keys.where((k) => k != 'fisico').toList();
    if (keys.isEmpty) return '';
    if (keys.length > 3) {
      return '${keys.take(3).map(elementDisplayName).toSet().join(' • ')} • +${keys.length - 3}';
    }
    return keys.map(elementDisplayName).toSet().join(' • ');
  }

  int iniziativa() {
    return oculumWoundedInitiative(
      iniziativaNonFerita(),
      hp: hpCorrenti(),
      maxHp: maxHp(),
    );
  }

  int iniziativaNonFerita() {
    return max(
      0,
      (coreMasteryPoints['iniziativa'] ?? 0) +
          bonusLivelloGrado() +
          materiaTotale() ~/ 5 +
          runtimeQuickBonus('iniziativa') +
          vantaggioTiroBonus() +
          malusFaticaTiri() +
          conditionFlatModifier(OculumConditionTarget.iniziativa) -
          (planeColdUnprotected ? 2 : 0),
    );
  }

  int movimento() {
    return oculumWoundedMovement(
      movimentoNonFerito(),
      hp: hpCorrenti(),
      maxHp: maxHp(),
    );
  }

  int movimentoBase() => oculumMonsterBaseMovement(
    monsterId: faunaCurrentMonsterId,
    level: leggiNumero(livelloController),
    materia: materiaTotale(),
  );

  int movimentoPrimaCondizioni() =>
      movimentoBase() +
      cycleNaturalFlightBonus +
      runtimeQuickBonus('movimento') +
      activeStructuredEffectBonus('movimento') -
      (planeColdUnprotected ? 1 : 0);

  int movimentoNonFerito() => applyConditionDerivedValue(
    OculumConditionTarget.movimento,
    movimentoPrimaCondizioni(),
  );

  int vc() {
    if (planarState['doppioneCopy'] == true) {
      return readIntValue(planarState['doppioneAttackBonus']);
    }
    return lunarAttackBonus +
        referenceAttackBonus +
        (coreMasteryPoints['vc'] ?? 0) +
        bonusLivelloGrado() +
        leggiNumero(vcRapidoController) +
        (volontaTotale() ~/ 3) +
        activeStructuredEffectBonus('vc') +
        titleQuickBonus('vc') +
        artQuickBonus('vc') +
        globalQuickBonus('vc') +
        skillTextQuickBonus('vc') +
        runtimeQuickBonus('tiro_attacco') +
        vantaggioTiroBonus() +
        malusFaticaTiri() +
        difficultyIncreaseFightPenalty();
  }

  int cm() {
    if (planarState['doppioneCopy'] == true) {
      return readIntValue(planarState['doppioneCm']);
    }
    return lunarDefenseRollBonus +
        armadilloCmBonus +
        referenceDefenseRollBonus +
        referenceRule('variantShieldCm', 0) +
        (faunaCurrentMonsterId == 'torretta_oculum' ? -9 : 0) +
        (coreMasteryPoints['cm'] ?? 0) +
        bonusLivelloGrado() +
        (materiaTotale() ~/ 2) +
        activeStructuredEffectBonus('cm') +
        bonusCmRapido() +
        titleQuickBonus('cm') +
        artQuickBonus('cm') +
        globalQuickBonus('cm') +
        skillTextQuickBonus('cm') +
        runtimeQuickBonus('tiro_difesa') +
        vantaggioTiroBonus() +
        malusFaticaTiri() +
        difficultyIncreaseFightPenalty();
  }

  double pesoMassimo() {
    return volontaTotale() * 3;
  }

  double pesoUsato() {
    return willKingdomWeight +
        inventario.fold(
          0.0,
          (somma, item) => somma + (item.peso * item.quantita),
        );
  }

  double pesoRimanente() {
    return pesoMassimo() - pesoUsato();
  }

  int expCorrente() {
    final exp = leggiNumero(expController);

    if (exp < 0) return 0;
    if (exp > 999999) return 999999;

    return exp;
  }

  void refullaHp() {
    currentHpController.text = maxHp().toString();
  }

  // =====================================================
  // KARMA VISIVO
  // =====================================================

  double intensitaKarma(int karma) {
    final assoluto = karma.abs();

    if (assoluto <= 0) return 0;

    return (0.18 + (assoluto * 0.09)).clamp(0.18, 0.85);
  }

  Color coloreTestoKarma(int karma) {
    if (karma < 0) {
      return const Color(0xFF7A1026);
    }

    if (karma > 0) {
      return Colors.white;
    }

    return Colors.grey;
  }

  Color coloreBordoKarma(int karma) {
    if (karma < 0) {
      return const Color(0xFF7A1026);
    }

    if (karma > 0) {
      return tertiaryColor;
    }

    return Colors.grey.shade700;
  }

  List<Shadow> ombraKarma(int karma) {
    final intensita = intensitaKarma(karma);

    if (karma < 0) {
      return [
        Shadow(
          color: Colors.black.withValues(alpha: intensita),
          blurRadius: 8 + karma.abs().clamp(1, 8) * 2.4,
        ),
        Shadow(
          color: const Color(0xFF22000A).withValues(alpha: intensita * 0.75),
          blurRadius: 14 + karma.abs().clamp(1, 8) * 2.8,
        ),
      ];
    }

    if (karma > 0) {
      return [
        Shadow(
          color: tertiaryColor.withValues(alpha: intensita),
          blurRadius: 8 + karma.abs().clamp(1, 8) * 2.6,
        ),
        Shadow(
          color: const Color(0xFFFFD36A).withValues(alpha: intensita * 0.65),
          blurRadius: 16 + karma.abs().clamp(1, 8) * 3.0,
        ),
      ];
    }

    return [Shadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 4)];
  }

  String descrizioneKarmaVisivo(int karma) {
    if (karma < 0) {
      return t(
        'Karma negativo: a pelle senti qualcosa di storto o pericoloso, ma il Karma può essere illuso. Non è una prova.',
        'Negative Karma: your gut feels something twisted or dangerous, but Karma can be deceived. It is not proof.',
      );
    }

    if (karma > 0) {
      return t(
        'Karma positivo: a pelle senti fiducia, favore o calore del Fato, ma anche questa sensazione può essere falsata.',
        'Positive Karma: your gut feels trust, favor, or warmth from Fate, but even this feeling can be falsified.',
      );
    }

    return t(
      'Karma neutro: non senti segnali forti. Potrebbe essere equilibrio, maschera o semplice silenzio.',
      'Neutral Karma: you feel no strong signal. It may be balance, a mask, or simple silence.',
    );
  }

  // =====================================================
}
