part of '../../main.dart';

bool oculumHybridMonsterEligible(MonsterBookEntry m) =>
    m.visibleInMonsterBook &&
    m.presetType == 'Mostro' &&
    !m.isBoss &&
    !m.isMiniBoss &&
    !m.isNpc &&
    !m.isNullFateless &&
    m.skillIds.isNotEmpty;

// The inherited move is scaled to the racial budget. Never grant a monster's
// original script, inventory, HP, progression unlocks or encounter privileges.
TitleExtraSkillEntry? oculumHybridMove(MonsterBookEntry monster) {
  if (!oculumHybridMonsterEligible(monster)) return null;
  final source = oculumMonsterBookSkills(
    monster,
  ).where((s) => !s.passiva && s.nome.trim().isNotEmpty).firstOrNull;
  if (source == null) return null;
  final effects = source.forme.expand((f) => f.effettiStrutturati);
  final slot = effects.any((e) => e.type == 'cura')
      ? 5
      : effects.any((e) => e.type == 'scudo')
      ? 4
      : effects.any((e) => e.type == 'difesa')
      ? 1
      : monster.elementId.isNotEmpty && monster.elementId != 'fisico'
      ? 3
      : 0;
  final move = oculumFantasySkills('umano')[slot];
  final effect = move.effects.single;
  effect.id = 'hybrid_${monster.id}_$slot';
  if (slot == 3) effect.elementType = monster.elementId;
  move.nome = 'Eco di ${source.nome}';
  move.descrizione = slot == 3
      ? 'Al prossimo attacco aggiungi 7 danni di tipo ${monster.elementId}. Costo 2 Oculum. Recupero in 4 turni.'
      : move.descrizione;
  return move;
}

extension _HybridGuide on _OculumHomePageState {
  Map? get hybridDraft {
    if (tutorialGeneraMostro || !oculumLineages.containsKey(tutorialRaceId)) {
      return null;
    }
    final value = creationDraft['hybrid_$tutorialRaceId'];
    return value is Map ? value : null;
  }

  String get hybridPartner => '${hybridDraft?['partner'] ?? ''}';
  String get hybridPassive {
    final passive = hybridDraft?['passive'];
    if (passive == hybridPartner && oculumLineages.containsKey(passive)) {
      return '$passive';
    }
    if (hybridPartner.startsWith('monster:') && passive == 'wild') {
      return 'wild';
    }
    return tutorialRaceId;
  }

  String get hybridRaceName {
    final base = sceltaTutorial(oculumStarterRaces, tutorialRaceId).nome;
    if (hybridPartner.isEmpty) return base;
    final partner = hybridPartner.startsWith('monster:')
        ? monsterBookEntryById(hybridPartner.substring(8))?.nameIt
        : oculumFantasyRaces
              .where((r) => r.id == hybridPartner)
              .firstOrNull
              ?.nome;
    return '$base × ${partner ?? "?"}';
  }

  List<TitleExtraSkillEntry> hybridTechniques() {
    final d = hybridDraft;
    if (d == null || hybridPartner == tutorialRaceId) return [];
    final a = d['first'], b = d['second'];
    if (a is! int || b is! int || a < 0 || a >= 6 || b < 0 || b >= 6) return [];
    final first = oculumFantasySkills(tutorialRaceId)[a];
    if (oculumLineages.containsKey(hybridPartner)) {
      return [first, oculumFantasySkills(hybridPartner)[b]];
    }
    if (!hybridPartner.startsWith('monster:') ||
        b != 0 ||
        hybridPartner.length == 8) {
      return [];
    }
    final m = monsterBookEntryById(hybridPartner.substring(8));
    final other = m == null || _isTutorialMonsterVariant(m)
        ? null
        : oculumHybridMove(m);
    return other == null ? [] : [first, other];
  }

  void rollHybrid(String partner) {
    final rng = Random.secure();
    final monster = partner.startsWith('monster:');
    creationDraft['hybrid_$tutorialRaceId'] = {
      'partner': partner,
      'first': rng.nextInt(6),
      'second': monster ? 0 : rng.nextInt(6),
      'passive': rng.nextBool() ? tutorialRaceId : (monster ? 'wild' : partner),
    };
  }

  Widget hybridPicker(StateSetter update) {
    final moves = hybridDraft == null
        ? const <TitleExtraSkillEntry>[]
        : selectedRacialSkills();
    final mode = hybridDraft == null
        ? 'pure'
        : hybridPartner.startsWith('monster:')
        ? 'monster'
        : 'race';
    final races = oculumFantasyRaces
        .where((r) => r.id != tutorialRaceId)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final option in const [
              ('pure', 'Singola'),
              ('race', 'Due razze'),
              ('monster', 'Razza e mostro'),
            ])
              ChoiceChip(
                label: Text(option.$2),
                selected: mode == option.$1,
                onSelected: (yes) {
                  if (!yes) return;
                  update(() {
                    if (option.$1 == 'pure') {
                      creationDraft.remove('hybrid_$tutorialRaceId');
                    } else if (option.$1 == 'race') {
                      rollHybrid(
                        races[Random.secure().nextInt(races.length)].id,
                      );
                    } else {
                      creationDraft['hybrid_$tutorialRaceId'] = {
                        'partner': 'monster:',
                      };
                    }
                  });
                },
              ),
          ],
        ),
        if (mode != 'pure') ...[
          const Text(
            'Una tecnica per origine e una sola passiva estratta a sorte. Il bonus iniziale resta quello della prima razza.',
          ),
          if (mode == 'race')
            DropdownButton<String>(
              isExpanded: true,
              value: races.any((r) => r.id == hybridPartner)
                  ? hybridPartner
                  : null,
              items: [
                for (final race in races)
                  DropdownMenuItem(value: race.id, child: Text(race.nome)),
              ],
              onChanged: (v) {
                if (v != null && v != hybridPartner) {
                  update(() => rollHybrid(v));
                }
              },
            )
          else
            OculumMonsterPicker(
              selectedId: hybridPartner.substring(8),
              preferredElements: usableSheetSearchElements,
              entries: monsterBookEntries
                  .where(
                    (m) =>
                        oculumHybridMonsterEligible(m) &&
                        !_isTutorialMonsterVariant(m),
                  )
                  .toList(),
              onSelected: (id) {
                if ('monster:$id' != hybridPartner) {
                  update(() => rollHybrid('monster:$id'));
                }
              },
            ),
          if (moves.length == 2) ...[
            for (final move in moves)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(move.nome),
                subtitle: Text(move.descrizione),
              ),
            OutlinedButton.icon(
              onPressed: () => update(() => rollHybrid(hybridPartner)),
              icon: const Icon(Icons.casino_outlined),
              label: const Text('Ripeti il sorteggio'),
            ),
          ] else
            const Text(
              'Seleziona una creatura con una tecnica attiva compatibile.',
            ),
        ],
      ],
    );
  }
}
