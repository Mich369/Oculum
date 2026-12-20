part of '../../main.dart';

extension _OculumRiteSelector on _OculumHomePageState {
  OculumRitePath? get _creationRite => tutorialGeneraMostro
      ? null
      : OculumRitePath.read(creationDraft['ritePath']);

  void _selectRitePath(
    OculumRitePath path, {
    Random? random,
    bool suggested = false,
  }) {
    final art = path.art();
    final wasMartial = _creationRite?.martial ?? false;
    tutorialArtName = path.artName;
    if (path.martial) {
      if (!wasMartial ||
          tutorialMartialBonus < 3 ||
          tutorialMartialBonus > 12) {
        tutorialMartialBonus = oculumStarterMartialBonus(
          random ?? Random.secure(),
        );
      }
    } else {
      tutorialMartialBonus = 0;
    }
    creationDraft.addAll({
      'wizardVersion': 2,
      'ritePath': path.toJson(),
      'riteSuggested': suggested,
      'element': path.element,
      'artName': path.artName,
      'martialBonus': tutorialMartialBonus,
    });
    setTutorialChosenSkills(art.skills.map((s) => s.nome));
  }

  String get _riteSuggestion =>
      oculumRiteAffinity(tutorialBackgroundId, tutorialBackgroundPath);

  void _rerollRite({bool keepElement = false}) {
    final random = Random.secure();
    _selectRitePath(
      oculumRollRite(
        random,
        backgroundId: tutorialBackgroundId,
        path: tutorialBackgroundPath,
        element: keepElement ? _creationRite?.element : null,
      ),
      random: random,
    );
  }

  void _chooseRiteVariant({
    OculumRiteFamily? family,
    String? element,
    int? school,
    String? secondary,
    int? slot,
    int? secondSchool,
    bool? suggest,
  }) {
    final prior = _creationRite;
    final f = family ?? prior?.family ?? OculumRiteFamily.oculum;
    final e = element ?? prior?.element ?? _riteSuggestion;
    var other = secondary ?? prior?.secondary ?? '';
    if (e == other || !oculumRiteElements.contains(other)) {
      other = [_riteSuggestion, 'vento', 'cura'].firstWhere((o) => o != e);
    }
    final auto =
        suggest ??
        (element == null &&
            (prior == null || creationDraft['riteSuggested'] == true));
    _selectRitePath(
      OculumRitePath(
        family: f,
        element: e,
        school: school ?? prior?.school ?? 0,
        secondary: f == OculumRiteFamily.eyes ? other : '',
        foreignSlot: slot ?? prior?.foreignSlot ?? 2,
        secondSchool: secondSchool ?? prior?.secondSchool ?? 0,
      ),
      suggested: auto,
    );
  }

  Widget _riteSelect<T extends Object>(
    String id,
    String label,
    T selected,
    Map<T, String> options,
    ValueChanged<T> apply,
  ) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: DropdownButtonFormField<T>(
      key: ValueKey('rite-$id-$selected'),
      initialValue: selected,
      isExpanded: true,
      // Menu rows need touch padding. Reusing them inside a dense input
      // clips the bottom of the selected text, especially at larger scales.
      isDense: false,
      selectedItemBuilder: (_) => [
        for (final value in options.values)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
      ],
      menuMaxHeight: 360,
      itemHeight: null,
      dropdownColor: const Color(0xFF202431),
      decoration: InputDecoration(labelText: label),
      items: [
        for (final e in options.entries)
          DropdownMenuItem<T>(
            value: e.key,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                e.value,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
      onChanged: (v) {
        if (v != null) apply(v);
      },
    ),
  );

  Widget _riteOptions(StateSetter update) {
    final current = _creationRite;
    final suggestion = _riteSuggestion;
    final elementNames = oculumRiteElements.toList()
      ..sort((a, b) => elementDisplayName(a).compareTo(elementDisplayName(b)));
    final elements = {for (final e in elementNames) e: elementDisplayName(e)};
    final family = current?.family;
    final school = current?._primary;
    final words = current?.words ?? const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _riteSelect(
          'family',
          t('Famiglia dell’Art', 'Art family'),
          family?.name ?? 'classic',
          {
            'classic': t('Cammini originali', 'Classic paths'),
            for (final f in OculumRiteFamily.values)
              f.name: '${f.label}  ·  ${f.weight}%',
          },
          (v) => update(() {
            if (v == 'classic') {
              chooseTutorialArt(oculumStarterWaterArt().nome);
            } else {
              _chooseRiteVariant(family: OculumRiteFamily.values.byName(v));
            }
          }),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('rite-roll-all'),
              icon: const Icon(Icons.casino_outlined),
              label: Text(
                t('Sorteggia Art ed elemento', 'Roll Art and element'),
              ),
              onPressed: () => update(() => _rerollRite()),
            ),
            if (current != null)
              TextButton(
                onPressed: () => update(() => _rerollRite(keepElement: true)),
                key: const ValueKey('rite-roll-family'),
                child: Text(t('Solo la famiglia', 'Roll only the family')),
              ),
          ],
        ),
        if (current == null)
          smallInfoText(
            'Per ogni elemento puoi anche scegliere tre Oculum Art e tre Martial Art. Apri Famiglia dell’Art per cambiare cammino.',
          )
        else ...[
          const SizedBox(height: 6),
          Text(current.family.guide),
          if (current.martial)
            Text(
              'Bonus già estratto · $tutorialMartialBonus punti per RES, VOL o MAT.',
            ),
          if (family == OculumRiteFamily.emblem)
            Text(
              'Al turno 6 · +${3 + 2 * tutorialSkillLevel} Oculum e +${30 + 2 * tutorialSkillLevel} Vita al livello $tutorialSkillLevel.',
            ),
          _riteSelect(
            'element',
            t('Elemento', 'Element'),
            current.element,
            elements,
            (e) => update(() => _chooseRiteVariant(element: e)),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ActionChip(
                key: const ValueKey('rite-suggest'),
                label: Text('Origine · ${elements[suggestion]}'),
                onPressed: () => update(
                  () => _chooseRiteVariant(element: suggestion, suggest: true),
                ),
              ),
              TextButton.icon(
                key: const ValueKey('rite-roll-element'),
                icon: const Icon(Icons.shuffle),
                label: Text(t('Altro elemento', 'Another element')),
                onPressed: () => update(() {
                  final e = elementNames
                      .where((id) => id != current.element)
                      .toList();
                  _chooseRiteVariant(
                    element: e[Random.secure().nextInt(e.length)],
                  );
                }),
              ),
            ],
          ),
          _riteSelect(
            'school',
            t('Scuola e tre tecniche', 'School and three techniques'),
            current.school,
            {
              for (final (i, sch) in OculumRitePath._schools(
                current.element,
                current.martial,
              ).indexed)
                i: sch.name,
            },
            (i) => update(() => _chooseRiteVariant(school: i)),
          ),
          const SizedBox(height: 7),
          if (school != null) smallInfoText(school.story),
          if (current.mixed) ...[
            _riteSelect(
              'second-element',
              t('Secondo occhio', 'Second eye'),
              current.secondary,
              {
                for (final e in elements.entries)
                  if (e.key != current.element) e.key: e.value,
              },
              (e) => update(() => _chooseRiteVariant(secondary: e)),
            ),
            _riteSelect(
              'second-school',
              t('Scuola del secondo occhio', 'Second school'),
              current.secondSchool,
              {
                for (final (i, sch) in OculumRitePath._schools(
                  current.secondary,
                  false,
                ).indexed)
                  i: sch.name,
              },
              (i) => update(() => _chooseRiteVariant(secondSchool: i)),
            ),
            _riteSelect(
              'slot',
              t('Skill del secondo occhio', 'Skill from the second eye'),
              current.foreignSlot,
              {
                for (final (i, s) in OculumRitePath._schools(
                  current.secondary,
                  false,
                )[current.secondSchool].build(current.secondary).skills.indexed)
                  i: '${i + 1} · ${s.nome}',
              },
              (i) => update(() => _chooseRiteVariant(slot: i)),
            ),
          ],
          if (words.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Intensità II · ${runeArtFormulaCostForSelection(words: runeArtOfficialWords, selectedWordIds: words)} Oculum · +${runeArtFormulaDtForSelection(words: runeArtOfficialWords, selectedWordIds: words)} DT',
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final w in runeArtOfficialWords.where(
                  (w) => words.contains(w.id),
                ))
                  Tooltip(
                    message: runeWordEffect(w),
                    child: Chip(label: Text(runeWordLabel(w))),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Widget _ritePreview(OculumRitePath choice) {
    final a = choice.art();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Text(
          t('Tre Skill iniziali', 'Three starting skills'),
          style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.bold),
        ),
        for (final (j, skill) in a.skills.indexed)
          ExpansionTile(
            key: ValueKey('rite-skill-$j-${skill.nome}'),
            tilePadding: EdgeInsets.zero,
            title: Text(skill.nome),
            subtitle: Text(
              '${elementDisplayName(choice.mixed && j == choice.foreignSlot ? choice.secondary : choice.element)} · ${skill.tipoPerLivello(1)}',
            ),
            children: [
              for (final i in [
                1,
                2,
                3,
                if (choice.family == OculumRiteFamily.defiled) ...[4, 5],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${artLevelRoman(i)} · ${skill.testoEvoluzione(i)}\nRicarica · ${skill.cooldownPerLivello[i - 1].amount}',
                    ),
                  ),
                ),
            ],
          ),
        if (!choice.family.isBook)
          ExpansionTile(
            key: ValueKey('rite-open-${a.openName}'),
            tilePadding: EdgeInsets.zero,
            title: Text('Open · ${a.openName}'),
            children: [
              Text(
                '${a.openDescription}\n${a.openBuff}\n${a.openSkill}\nRicarica · ${a.openSkillCooldown?.amount ?? 0}',
              ),
            ],
          ),
        if (choice.family.isBook)
          Text(
            'La scuola ${choice.schoolName} occupa le prime tre pagine. Le Skill copiate mantengono le stesse ricariche anche quando cambi pagina.',
          ),
      ],
    );
  }
}
