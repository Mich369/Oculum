part of '../../main.dart';

final _quickRiteDrafts = Expando<Map<String, dynamic>>();

extension _OculumRiteOutfitter on _OculumHomePageState {
  // A positive invitation exists only on a brand new tabletop character.
  // Never infer eligibility from a name, an empty inventory or a missing key.
  bool get _pendingRiteKit =>
      !oculusModActive &&
      !tutorialGeneraMostro &&
      tipoSchedaController.text == 'Personaggio' &&
      planarState[_ritePending] == true &&
      !planarState.containsKey(_riteReceipt);

  Map<String, dynamic> get _quickRiteDraft {
    final prior = _quickRiteDrafts[this];
    if (prior != null && prior['scope'] == permissionScope) return prior;
    return _quickRiteDrafts[this] = {'scope': permissionScope};
  }

  OculumRiteOutfit _creationOutfit() => _outfitFromDraft(
    creationDraft,
    level: tutorialSkillLevel,
    backgroundId: tutorialBackgroundId,
    backgroundPath: tutorialBackgroundPath,
    origin: '${creationDraft['origin'] ?? ''}',
    specialty: _creationRite?.element ?? tutorialElement,
    story: [
      for (final k in const ['story', 'goal', 'bond', 'ideal', 'personality'])
        if (creationDraft[k] is String) creationDraft[k],
    ].join(' '),
  );

  OculumRiteOutfit _outfitFromDraft(
    Map<String, dynamic> draft, {
    required int level,
    required String backgroundId,
    required String backgroundPath,
    required String origin,
    required String specialty,
    required String story,
  }) => oculumRiteOutfit(
    level,
    kitId: '${draft['riteKit'] ?? ''}',
    backgroundId: backgroundId,
    backgroundPath: backgroundPath,
    origin: origin,
    specialty: specialty,
    story: story,
    firstPiece: '${draft['ritePiece'] ?? ''}',
    weapons: (draft['weapons'] is List ? draft['weapons'] as List : const [])
        .whereType<String>(),
  );

  OculumRiteOutfit _quickOutfit(int level, String description) {
    final draft = _quickRiteDraft;
    final text = oculumNormalizeText(description);
    final origin =
        _riteOrigin('${draft['backgroundId'] ?? ''}') ??
        oculumStarterBackgrounds
            .where(
              (b) => !b.conMaster && text.contains(oculumNormalizeText(b.nome)),
            )
            .firstOrNull;
    final paths = origin?.percorsi ?? const <String>[];
    final path = paths.contains(draft['backgroundPath'])
        ? '${draft['backgroundPath']}'
        : paths
                  .where((p) => text.contains(oculumNormalizeText(p)))
                  .firstOrNull ??
              paths.firstOrNull ??
              '';
    return _outfitFromDraft(
      draft,
      level: level,
      backgroundId: origin?.id ?? '',
      backgroundPath: path,
      origin: origin?.luogo.isNotEmpty == true ? origin!.luogo : description,
      specialty: description,
      story: description,
    );
  }

  OculumRiteGrant _giveRiteOutfit(OculumRiteOutfit outfit) {
    final result = oculumGrantRiteEquipment(
      planarState: planarState,
      inventory: inventario,
      newCharacter:
          !oculusModActive &&
          tipoSchedaController.text == 'Personaggio' &&
          planarState[_ritePending] == true,
      outfit: outfit,
    );
    if (!result.granted) return result;
    obserController.text = '${leggiNumero(obserController) + result.obser}';
    invalidateDerivedDataCaches();
    for (final item in result.items) {
      if (item.equipaggiata && item.protegge) applicaScudoItemAttuale(item, 1);
    }
    aggiungiLog(
      '${t("Corredo", "Equipment")} · ${outfit.kit.name} · '
      '${result.items.map((i) => i.nome).join(", ")} · +${result.obser} Obser',
    );
    return result;
  }

  Widget _quickRiteOptions() {
    if (oculusModActive || quickSheetType != 'Personaggio') {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        quickSheetDescriptionController,
        quickSheetLevelController,
      ]),
      builder: (context, _) => StatefulBuilder(
        builder: (context, update) {
          final description = quickSheetDescriptionController.text.trim();
          final level = quickSheetLevelController.text.trim().isEmpty
              ? suggestedQuickSheetLevel(false)
              : max(0, leggiNumero(quickSheetLevelController));
          final outfit = _quickOutfit(level, description);
          final draft = _quickRiteDraft;
          final origin = _riteOrigin(outfit.backgroundId);
          final paths = origin?.percorsi ?? const <String>[];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _riteSelect(
                'quick-origin',
                t('Origine del corredo', 'Equipment origin'),
                _riteOrigin('${draft['backgroundId'] ?? ''}')?.id ?? '',
                {
                  '': t('Dalla descrizione', 'From description'),
                  for (final b in oculumStarterBackgrounds) b.id: b.nome,
                },
                (id) => update(() {
                  draft['backgroundId'] = id;
                  draft.remove('backgroundPath');
                }),
              ),
              if (paths.isNotEmpty)
                _riteSelect(
                  'quick-path',
                  t('Mestiere', 'Occupation'),
                  paths.contains(draft['backgroundPath'])
                      ? '${draft['backgroundPath']}'
                      : paths
                                .where(
                                  (p) => oculumNormalizeText(
                                    description,
                                  ).contains(oculumNormalizeText(p)),
                                )
                                .firstOrNull ??
                            paths.first,
                  {for (final p in paths) p: p},
                  (path) => update(() => draft['backgroundPath'] = path),
                ),
              _riteOutfitPicker(outfit, draft, update),
            ],
          );
        },
      ),
    );
  }

  Widget _riteOutfitPicker(
    OculumRiteOutfit outfit,
    Map<String, dynamic> draft,
    StateSetter update,
  ) {
    final kit = outfit.kit;
    final catalog = oculumRiteEquipmentCatalog(kit.level, postea: kit.postea);
    final chosen = draft['riteKit'];
    final manual = catalog.any((k) => k.id == chosen);
    final selected = _riteWeapons(
      (draft['weapons'] is List ? draft['weapons'] as List : const [])
          .whereType<String>(),
    );
    final second = selected.length == 2
        ? selected.where((w) => w != kit.weapon).firstOrNull
        : null;
    final single = kit.level < 2;
    final first = outfit._pieces.first.$2;
    final world = kit.postea ? 'Postea' : t('Regni', 'Realms');
    final bonus = switch (outfit.backgroundId) {
      'povero_citta' => ' + 1d4',
      'benestante' => ' + 1d50 + 20',
      _ => '',
    };
    final tip = t(
      'Ricevi il corredo e gli Obser una volta sola. Ai livelli 0 e 1 hai un pezzo, dal 2 due, dal 10 il set completo. '
          'Le Skill sono personali. Conta un uso pagato in Fight per pezzo e round.',
      'A one-time grant of gear and Obser. One piece at levels 0 and 1, two from 2 and a full set from 10. '
          'Personal skills gain practice from one paid use per piece per round in a Fight.',
    );
    return Container(
      key: const ValueKey('rite-outfit'),
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF60635C)),
        color: const Color(0xFF111C24),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(
          fontSize: 14,
          height: 1.35,
          color: Color(0xFFF6EDD6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.shield_outlined,
                  color: Color(0xFFFFD78B),
                  size: 21,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t('Corredo personale', 'Personal equipment'),
                    style: const TextStyle(
                      color: Color(0xFFFFD78B),
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ),
                Tooltip(
                  message: tip,
                  triggerMode: TooltipTriggerMode.tap,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      Icons.info_outline,
                      size: 20,
                      color: Color(0xFFD4D9DD),
                    ),
                  ),
                ),
              ],
            ),
            Text(
              '$world · ${t("Livello", "Level")} ${kit.level} · ${t("Grado", "Grade")} ${kit.grade}',
            ),
            Text(
              '+${outfit.levelObser}$bonus Obser',
              key: const ValueKey('rite-wallet'),
              style: const TextStyle(
                color: Color(0xFFFFD78B),
                fontWeight: FontWeight.w600,
              ),
            ),
            _riteSelect(
              'kit',
              t('Corredo', 'Set'),
              manual ? kit.id : '',
              {
                '': t('Dal passato del PG', 'From background'),
                for (final k in catalog) k.id: '${k.weapon} · ${k.name}',
              },
              (id) => update(() {
                draft['riteKit'] = id;
                draft.remove('weapons');
                draft.remove('ritePiece');
              }),
            ),
            if (kit.level < 10 && (single || second == null))
              _riteSelect(
                'piece',
                t('Pezzo distintivo', 'Signature piece'),
                first.name,
                {
                  'weapon': kit.weapon,
                  'shield': kit._cut.shield,
                  'coat': kit._cut.coat,
                },
                (v) => update(() => draft['ritePiece'] = v),
              ),
            if (!single)
              _riteSelect(
                'second-weapon',
                t('Seconda arma', 'Second weapon'),
                second ?? '',
                {
                  '': t('Nessuna', 'None'),
                  for (final k in catalog)
                    if (k.weapon != kit.weapon) k.weapon: k.weapon,
                },
                (name) => update(() {
                  if (name.isEmpty) {
                    draft.remove('weapons');
                  } else {
                    draft['weapons'] = [kit.weapon, name];
                  }
                }),
              ),
            const SizedBox(height: 10),
            Text(
              kit.name,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF9CE2D6),
              ),
            ),
            Text(kit.description),
            const SizedBox(height: 8),
            for (final item in outfit.items) _ritePiecePreview(item),
            const SizedBox(height: 5),
            Text(
              t(
                'Tratto della storia · ${outfit.aptitude}',
                'Story trait · ${outfit.aptitude}',
              ),
              key: const ValueKey('rite-aptitude'),
              style: const TextStyle(color: Color(0xFF9CE2D6)),
            ),
            Text(
              t(
                'II · Livello ${_riteUnlockLevel(kit.level, 1)} e 5 usi in Fight.\n'
                    'III · Livello ${_riteUnlockLevel(kit.level, 2)}, 15 usi, 2 combinazioni dal Fabbro e almeno il 75% di usi residui.',
                'II · Level ${_riteUnlockLevel(kit.level, 1)} and 5 Fight uses.\n'
                    'III · Level ${_riteUnlockLevel(kit.level, 2)}, 15 uses, 2 blacksmith combinations and 75% durability or more.',
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _riteEffectPreview(CharacterSkillForm form) {
    final level = readIntValue(form.livello);
    final variables = {'livello': level, 'grado': oculumGradeForLevel(level)};
    String describe(OculumStructuredEffect effect) {
      final amount = oculumEvaluateStructuredEffectValue(
        effect,
        variables: variables,
      );
      final label = switch (effect.type) {
        'cura' => t('Vita', 'HP'),
        'hp_temporanei' => t('Vita temporanea', 'temporary HP'),
        'scudo' => t('Scudo', 'Shield'),
        'difesa' => t('Difesa', 'Defense'),
        'danno' => t(
          'Danni ${oculumElementDisplayIt(effect.elementType)} al prossimo attacco',
          '${elementDisplayName(effect.elementType)} damage on the next attack',
        ),
        _ => effect.target,
      };
      final turns = readIntValue(effect.duration);
      final unit = turns == 1 ? t('turno', 'turn') : t('turni', 'turns');
      return '+$amount $label${turns > 0 ? t(" per $turns $unit", " for $turns $unit") : ''}';
    }

    return form.effettiStrutturati.map(describe).join(' · ');
  }

  Widget _ritePiecePreview(InventoryItem item) {
    final skill = item.ability!;
    final first = skill.forme.first;
    final amount = item.arma
        ? '+${oculumWeaponWearDamage(item)} ${t("Danni", "damage")} ${item.elementoDanno}'
        : '+${itemDefenseBonus(item)} ${t("Difesa", "defense")} · +${itemShieldBonus(item)} ${t("Scudo", "shield")}';
    return Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
        key: ValueKey('rite-piece-${item.craftData[_ritePieceKey]['id']}'),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 10),
        title: Text(
          item.nome,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: Color(0xFFF6EDD6),
          ),
        ),
        subtitle: Text(
          '$amount\n${skill.nome} · ${first.costo} · ${first.cooldown}',
          style: const TextStyle(fontSize: 13, color: Color(0xFFBECDD2)),
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final form in skill.forme)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${form.nome} · ${form.costo} · ${t("Liv.", "Lv.")} ${form.livello}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFFFD78B),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _riteEffectPreview(form),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFF6EDD6),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
