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
    return raw.whereType<int>().where((s) => s >= 0 && s < 6).take(2).toSet();
  }

  bool get missingRacialSkills =>
      !tutorialGeneraMostro &&
      oculumLineages.containsKey(tutorialRaceId) &&
      (hybridDraft != null
          ? hybridTechniques().length != 2
          : racialSlots.length != 2);

  List<TitleExtraSkillEntry> selectedRacialSkills() {
    if (tutorialGeneraMostro || !oculumLineages.containsKey(tutorialRaceId)) {
      return [];
    }
    if (hybridDraft != null) return hybridTechniques();
    final pool = oculumFantasySkills(tutorialRaceId);
    final slots = racialSlots;
    return [
      for (final (i, skill) in pool.indexed)
        if (slots.contains(i)) skill,
    ];
  }

  String get fantasyArchiveId => hybridDraft == null
      ? tutorialRaceId
      : '$tutorialRaceId/$hybridPartner/${hybridDraft?['first']}/${hybridDraft?['second']}/$hybridPassive';
  // Archive only the current sheet's generated trait. Slot identity survives
  // renaming, edited effect lists and subsequent changes of race.
  OculumTitle? prepareFantasyTrait() {
    final origin = planarState['creationOrigin'];
    final oldId = origin is Map ? origin['raceId'] : null;
    final oldSlots = origin is Map ? origin['racialSkillSlots'] : null;
    final archive = Map<String, dynamic>.from(
      planarState['fantasyTraits'] as Map? ?? {},
    );
    if (oculumLineages.containsKey(oldId) && oldSlots is List) {
      final trait = trattiRazziali
          .where((t) => t.chiaveSistema == 'tutorial_race_$oldId')
          .firstOrNull;
      if (trait != null) {
        final key = origin['fantasyKey'] ?? oldId;
        final old = archive[key];
        final saved = Map<String, dynamic>.from(
          old is Map && old['saved'] is Map ? old['saved'] as Map : {},
        );
        for (final (i, slot) in oldSlots.indexed) {
          if (i < trait.skillExtra.length) {
            saved['$slot'] = trait.skillExtra[i].toJson();
          }
        }
        archive['$key'] = {
          'trait': trait.toJson(),
          'slots': oldSlots,
          'saved': saved,
        };
        planarState['fantasyTraits'] = archive;
      }
    }
    if (tutorialGeneraMostro || !oculumLineages.containsKey(tutorialRaceId)) {
      return null;
    }
    final entry = archive[fantasyArchiveId];
    if (entry is! Map ||
        entry['trait'] is! Map ||
        entry['slots'] is! List ||
        entry['saved'] is! Map) {
      return null;
    }
    final trait = OculumTitle.fromJson(
      Map<String, dynamic>.from(entry['trait'] as Map),
    );
    if (hybridDraft != null) return trait;
    final prior = entry['slots'] as List;
    if (prior.length == 2 && prior.every(racialSlots.contains)) return trait;
    final saved = entry['saved'] as Map;
    final pool = oculumFantasySkills(tutorialRaceId);
    final slots = racialSlots.toList()..sort();
    trait.skillExtra = [
      for (final slot in slots)
        if (saved['$slot'] is Map)
          TitleExtraSkillEntry.fromJson(
            Map<String, dynamic>.from(saved['$slot'] as Map),
          )
        else
          pool[slot],
      ...trait.skillExtra.skip(prior.length),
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
            'Skill razziali ${names.length}/2 · ${names.isEmpty ? "scegline due" : names.join(" · ")}',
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
          for (final (i, skill) in oculumFantasySkills(tutorialRaceId).indexed)
            CheckboxListTile(
              key: ValueKey('race_${tutorialRaceId}_$i'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(skill.nome),
              subtitle: Text(skill.descrizione),
              value: selected.contains(i),
              onChanged: selected.length == 2 && !selected.contains(i)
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

  String tutorialGuideText() {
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
        'Skill iniziali ${tutorialChosenSkills.length}/3. Controlla costi e recuperi. Le Skill di razza si aggiungono a parte.',
        'Starting skills ${tutorialChosenSkills.length}/3. Check costs and cooldowns. Racial skills are separate.',
      ),
      _ => t(
        'Rivedi le scelte prima di applicarle alla scheda. Puoi tornare a ogni passo dai pulsanti qui sotto.',
        'Review your choices before applying them. Use the buttons below to revisit any step.',
      ),
    };
  }
}
