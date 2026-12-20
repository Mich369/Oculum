part of '../../main.dart';

// Stable identifiers. Passive bonuses apply at roll time, never to spent points.
const oculumLineages = {
  'umano': ('Mille mestieri', 'adattamento', 'investigazione'),
  'elfo': ('Sguardo del crepuscolo', 'percezione', 'precisione'),
  'nano': ('Radici di pietra', 'resistenza', 'valutazione'),
  'orco': ('Sangue del clan', 'forza', 'fermezza'),
  'gnomo': ('Ingranaggi mentali', 'meccanica', 'riparazioni'),
  'halfling': ('Passo tra le siepi', 'riflessi', 'sopravvivenza'),
  'mezzelfo': ('Due mondi', 'empatia', 'percezione'),
  'mezzorco': ('Tenacia del confine', 'fermezza', 'forza'),
  'doppelganger': ('Specchio vivente', 'performance', 'empatia'),
};

const oculumPassives = {
  ...oculumLineages,
  'wild': ('Istinto ferino', 'sopravvivenza', 'riflessi'),
};

Map<String, int> oculumRaceBonuses(
  OculumStarterChoice race,
  String difficulty,
) {
  final stats = race.statBonuses;
  if (!oculumLineages.containsKey(race.id)) return stats;
  final scale = difficulty == 'facile' || difficulty == 'normale' ? 2 : 1;
  return stats.map((key, value) => MapEntry(key, value * scale));
}

Map<String, int> oculumLineageBonuses(String id, int level) {
  final lineage = oculumPassives[id];
  if (lineage == null) return const {};
  return {lineage.$2: level >= 5 ? 2 : 1, if (level >= 10) lineage.$3: 1};
}

String oculumLineageLabel(String id, int level) {
  final p = oculumPassives[id]!;
  final current = oculumLineageBonuses(
    id,
    level,
  ).entries.map((e) => '+${e.value} ${e.key}').join(' · ');
  return '${p.$1} · $current${level < 5 ? "\nLivello 5 · +2 ${p.$2}" : ""}${level < 10 ? "\nLivello 10 · anche +1 ${p.$3}" : ""}';
}

extension _FantasyGuide on _OculumHomePageState {
  Set<int> get racialSlots {
    final raw = creationDraft['racialSkills_$tutorialRaceId'];
    if (raw is! List) return {};
    return raw.whereType<int>().where((s) => s >= 0 && s < 6).toSet();
  }

  bool get missingRacialSkills =>
      !tutorialGeneraMostro &&
      oculumLineages.containsKey(tutorialRaceId) &&
      (hybridDraft != null
          ? hybridTechniques().length != 2
          : racialSlots.length != 2);

  // The slot belongs to its source, even if a reroll exchanges the parents
  // or changes only the passive. Never use a translated or edited skill name.
  List<String> _racialKeys(String race, List slots, dynamic hybrid) {
    if (hybrid is Map) {
      return [
        '$race/${hybrid['first']}',
        '${hybrid['partner']}/${hybrid['second']}',
      ];
    }
    return [for (final slot in slots) '$race/$slot'];
  }

  // Match intact canonical identifiers before falling back to the original
  // order for skills whose entire effect list was edited by the player.
  Map<String, int> _racialPositions(List<String> keys, OculumTitle trait) {
    final ids = <String, String>{};
    for (final key in keys) {
      final race = key.split('/').first;
      final slot = int.tryParse(key.split('/').last);
      if (oculumLineages.containsKey(race) &&
          slot != null &&
          slot >= 0 &&
          slot < 6) {
        ids[oculumFantasySkills(race)[slot].effects.single.id] = key;
      }
    }
    final result = <String, int>{};
    for (final (i, skill) in trait.skillExtra.indexed) {
      for (final effect in skill.effects) {
        final key =
            ids[effect.id] ??
            keys
                .where(
                  (k) =>
                      k.startsWith('monster:') &&
                      effect.id.startsWith(
                        'hybrid_${k.substring(8).split('/').first}_',
                      ),
                )
                .firstOrNull;
        if (key != null && !result.containsKey(key)) {
          result[key] = i;
          break;
        }
      }
    }
    for (final (i, key) in keys.indexed) {
      if (i < trait.skillExtra.length && !result.containsValue(i)) {
        result.putIfAbsent(key, () => i);
      }
    }
    return result;
  }

  // Build a detached preview. Opening the wizard must never archive or alter
  // the live sheet. The active copies take precedence over older snapshots.
  Map<String, dynamic> _racialStore({bool commit = false}) {
    final store = Map<String, dynamic>.from(
      planarState['fantasyTechniques'] as Map? ?? {},
    );
    final origin = planarState['creationOrigin'];
    if (origin is! Map) return store;
    final race = origin['raceId'], slots = origin['racialSkillSlots'];
    if (race is! String ||
        !oculumLineages.containsKey(race) ||
        slots is! List) {
      return store;
    }
    final trait = trattiRazziali
        .where((t) => t.chiaveSistema == 'tutorial_race_$race')
        .firstOrNull;
    if (trait == null) return store;
    final keys = _racialKeys(race, slots, origin['hybrid']);
    final positions = _racialPositions(keys, trait);
    for (final entry in positions.entries) {
      store[entry.key] = trait.skillExtra[entry.value].toJson();
    }
    if (commit) {
      final archive = Map<String, dynamic>.from(
        planarState['fantasyTraits'] as Map? ?? {},
      );
      final key = '${origin['fantasyKey'] ?? race}';
      final old = archive[key];
      archive[key] = {
        'trait': trait.toJson(),
        'slots': slots,
        'extras': [
          for (final (i, s) in trait.skillExtra.indexed)
            if (!positions.containsValue(i)) s.toJson(),
        ],
        if (old is Map && old['saved'] is Map) 'saved': old['saved'],
      };
      planarState['fantasyTraits'] = archive;
      planarState['fantasyTechniques'] = store;
    }
    return store;
  }

  List<TitleExtraSkillEntry> _previewTechniques(
    List<TitleExtraSkillEntry> defaults,
    List<int> slots,
  ) {
    final store = _racialStore();
    final archive = planarState['fantasyTraits'];
    final entry = archive is Map ? archive[fantasyArchiveId] : null;
    final saved = entry is Map ? entry['saved'] : null;
    final keys = _racialKeys(tutorialRaceId, slots, hybridDraft);
    return [
      for (final (i, defaultSkill) in defaults.indexed)
        if ((store[keys[i]] ?? (saved is Map ? saved['${slots[i]}'] : null))
            case final Map data)
          TitleExtraSkillEntry.fromJson(Map<String, dynamic>.from(data))
        else
          defaultSkill,
    ];
  }

  List<TitleExtraSkillEntry> selectedRacialSkills() {
    if (tutorialGeneraMostro || !oculumLineages.containsKey(tutorialRaceId)) {
      return [];
    }
    if (hybridDraft != null) {
      return _previewTechniques(hybridTechniques(), [0, 1]);
    }
    final pool = oculumFantasySkills(tutorialRaceId);
    final slots = racialSlots.toList()..sort();
    return _previewTechniques([for (final slot in slots) pool[slot]], slots);
  }

  String get fantasyArchiveId => hybridDraft == null
      ? tutorialRaceId
      : '$tutorialRaceId/$hybridPartner/${hybridDraft?['first']}/${hybridDraft?['second']}/$hybridPassive';

  OculumTitle? prepareFantasyTrait() {
    _racialStore(commit: true);
    if (tutorialGeneraMostro || !oculumLineages.containsKey(tutorialRaceId)) {
      return null;
    }
    final archive = planarState['fantasyTraits'];
    final entry = archive is Map ? archive[fantasyArchiveId] : null;
    if (entry is! Map || entry['trait'] is! Map || entry['slots'] is! List) {
      return null;
    }
    final trait = OculumTitle.fromJson(
      Map<String, dynamic>.from(entry['trait'] as Map),
    );
    final extras = entry['extras'];
    trait.skillExtra = [
      ...selectedRacialSkills(),
      if (extras is List)
        for (final e in extras.whereType<Map>())
          TitleExtraSkillEntry.fromJson(Map<String, dynamic>.from(e))
      else
        ...trait.skillExtra.skip((entry['slots'] as List).length),
    ];
    return trait;
  }

  Widget fantasyTutorialSummary() {
    final race = sceltaTutorial(oculumStarterRaces, tutorialRaceId);
    final stat = oculumRaceBonuses(
      race,
      tutorialDifficultyId,
    ).entries.firstWhere((e) => e.value > 0);
    final names = selectedRacialSkills().map((s) => s.nome).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$hybridRaceName · +${stat.value} ${stat.key}',
            style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.bold),
          ),
          Text(
            'Passiva permanente sui tiri · ${oculumLineageLabel(hybridPassive, leggiNumero(tutorialLevelController))}',
          ),
          if (hybridPassive == 'doppelganger')
            const Text(
              'Copia innata · Una prova per Fight. Tira 1d20 + un quarto di Materia contro 5 + i livelli di vantaggio del bersaglio (massimo 20). Copi Vita attuale e massima. Se la forma muore, riemergi dopo un turno con il 25% in meno della tua Vita precedente, minimo 1.',
            ),
          const SizedBox(height: 8),
          Text(
            'Skill razziali ${names.length}/2 · ${names.isEmpty ? (hybridDraft == null ? "scegline due" : "completa la seconda origine") : names.join(" · ")}',
          ),
        ],
      ),
    );
  }

  Widget compareFantasyRaces(StateSetter update) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      leading: Icon(Icons.compare_arrows, color: tertiaryColor),
      title: Text(
        t('Confronta le nove razze fantasy', 'Compare the nine fantasy races'),
      ),
      subtitle: Text(
        t(
          'Bonus alla difficoltà scelta e crescita della passiva',
          'Starting bonus at this difficulty and passive progression',
        ),
      ),
      children: [
        for (final race in oculumFantasyRaces)
          Builder(
            builder: (context) {
              final stat = oculumRaceBonuses(
                race,
                tutorialDifficultyId,
              ).entries.firstWhere((e) => e.value > 0);
              final lineage = oculumLineages[race.id]!;
              return ListTile(
                key: ValueKey('compare_${race.id}'),
                selected: race.id == tutorialRaceId,
                contentPadding: EdgeInsets.zero,
                title: Text('${race.nome} · +${stat.value} ${stat.key}'),
                subtitle: Text('${lineage.$1} · ${lineage.$2} → ${lineage.$3}'),
                trailing: Icon(
                  race.id == tutorialRaceId
                      ? Icons.check_circle
                      : Icons.chevron_right,
                ),
                onTap: () => update(() {
                  tutorialRaceId = race.id;
                  creationDraft['raceId'] = race.id;
                  ExpansibleController.of(context).collapse();
                }),
              );
            },
          ),
      ],
    );
  }

  Widget fantasyTutorialChoices(StateSetter update) {
    final selected = racialSlots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hybridPicker(update),
        fantasyTutorialSummary(),
        if (hybridDraft == null) ...[
          const Text(
            'Indipendenti dalle tre Skill dell’Art. Per cambiare una scelta, togli prima la spunta.',
          ),
          if (selected.isEmpty)
            Wrap(
              spacing: 6,
              children: [
                for (final pair in const [
                  ('Assalto', 0, 3),
                  ('Protezione', 1, 4),
                  ('Sostegno', 2, 5),
                ])
                  ActionChip(
                    label: Text(pair.$1),
                    onPressed: () => update(
                      () => creationDraft['racialSkills_$tutorialRaceId'] = [
                        pair.$2,
                        pair.$3,
                      ],
                    ),
                  ),
              ],
            ),
          for (final (i, skill) in _previewTechniques(
            oculumFantasySkills(tutorialRaceId),
            [0, 1, 2, 3, 4, 5],
          ).indexed)
            CheckboxListTile(
              key: ValueKey('race_${tutorialRaceId}_$i'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(skill.nome),
              subtitle: Text(skill.descrizione),
              value: selected.contains(i),
              onChanged: selected.length >= 2 && !selected.contains(i)
                  ? null
                  : (v) => update(() {
                      if (v == true) {
                        selected.add(i);
                      } else {
                        selected.remove(i);
                      }
                      creationDraft['racialSkills_$tutorialRaceId'] = selected
                          .toList();
                    }),
            ),
        ],
      ],
    );
  }

  String tutorialGuideText(Set<String> chosen) {
    final step = readIntValue(creationDraft['step']);
    return switch (step) {
      0 => t(
        'Scegli difficoltà e statistiche principali. Puoi provare combinazioni diverse prima di confermare.',
        'Choose difficulty and key stats. Try different combinations before confirming.',
      ),
      1 => t(
        'Dai un nome al personaggio. Per iniziare la storia basta un obiettivo e qualcosa che temi di perdere.',
        'Name your character. Start with a goal and something you fear losing.',
      ),
      2 => t(
        'Controlla i valori di partenza. Nel riepilogo vedrai come ogni scelta modifica il totale.',
        'Check starting values. The summary shows how each choice affects your total.',
      ),
      3 => t(
        'Distribuisci 9 punti. Prova 3 punti in tre specialità oppure dividili tra più sottotratti.',
        'Spend 9 points. Try 3 points in three specialties or spread them across more subtraits.',
      ),
      4 when tutorialGeneraMostro => t(
        'Il mostro usa la sua origine. Prosegui alle Skill.',
        'Monsters use their own origin. Continue to skills.',
      ),
      4 when hybridDraft != null =>
        missingRacialSkills
            ? 'Completa la seconda origine.'
            : 'Controlla la combinazione estratta prima di confermare.',
      4 when racialSlots.length > 2 =>
        'Togli le spunte in eccesso per confermare due Skill.',
      4 =>
        missingRacialSkills
            ? t(
                'Scegli ancora ${2 - racialSlots.length} Skill di razza. La passiva è già inclusa.',
                'Choose ${2 - racialSlots.length} more racial skills. The passive is included.',
              )
            : t(
                'Il background racconta da dove vieni, la razza cosa erediti e il Fato cosa ti spinge a partire.',
                'Your background describes your past, your race your heritage and your fate your motivation.',
              ),
      5 when _tutorialSoulFighterPreset != null => t(
        'Controlla le Art della creatura.',
        'Review the creature’s Arts.',
      ),
      5 => t(
        'Skill iniziali ${chosen.length}/3. Controlla costi e recuperi. Le Skill di razza si aggiungono a parte.',
        'Starting skills ${chosen.length}/3. Check costs and cooldowns. Racial skills are separate.',
      ),
      _ => t(
        'Rivedi le scelte prima di applicarle alla scheda. Puoi tornare a ogni passo dai pulsanti qui sotto.',
        'Review your choices before applying them. Use the buttons below to revisit any step.',
      ),
    };
  }
}
