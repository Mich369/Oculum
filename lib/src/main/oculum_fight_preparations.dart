part of '../../main.dart';

typedef _PreparedMonster = Map<String, dynamic>;

// A pet, a follower or a summon has a permanent identity and a real owner.
// Check the source before the privacy filter removes private owner fields.
bool _creatorBoundCreature(_PreparedMonster sheet) =>
    readBoolValue(sheet['occhioCaduto']) ||
    readBoolValue(sheet['isSummon']) ||
    readBoolValue(sheet['oculumShadowClone']) ||
    isVentusCoreToken(sheet) ||
    _summonPlacementOwnerTag(sheet).isNotEmpty ||
    const [
      'alchemyPet',
      'alchemyPetOwnerTag',
      'meccanioOwnerTag',
      'summonKind',
      'summonInstanceId',
      _pendingSummonFolderOwnerField,
    ].any((key) => '${sheet[key] ?? ''}'.trim().isNotEmpty);

// An archive is a creature template, never a backup of the selected sheet.
// A new application preference or account flag must opt in explicitly here.
const _creatorStats = {
  'nome',
  'tipoScheda',
  'razza',
  'livello',
  'grado',
  'exp',
  'expNomePersonalizzato',
  'titoloSempreVisibileNome',
  'titoloSempreVisibileLeggenda',
  'monsterBookSourceId',
  'monsterAppearance',
  'monsterStatPoints',
  'humanoidRole',
  'weldSpiderBeamGranted',
  _oculumAnymareapGrantField,
  _slimeFormLearnedField,
  'immaginePersonaggioBase64',
  'spriteAssetPath',
  'masterSideOverride',
  'resilienza',
  'volonta',
  'materia',
  'oculum',
  'currentResilienza',
  'currentVolonta',
  'currentMateria',
  'currentOculum',
  'normalCurrentOculum',
  'temporaryOculum',
  'temporaryOculumRollsRemaining',
  'currentHp',
  'maxHp',
  'hpTemp',
  'maxOculum',
  'manualHpMaximumAdjustment',
  'oculumAddormentato',
  'oculumAddormentatoRiposiBrevi',
  'oculumAddormentatoRiposiLunghi',
  'consumoElevato',
  'conditions',
  'conditionImmunities',
  'conditionDefinitionOverrides',
  'partialAwakeningHalfHpTriggered',
  'hpTempBonusConsumati',
  'scudo',
  'scudoBonusConsumati',
  'scudoCritico',
  'scudoOculum',
  'scudoOculumMax',
  'attaccoRapido',
  'cmRapido',
  'vcRapido',
  'difesaRapida',
  'reazioni',
  'reazioniVeloci',
  'buffMalusRapidi',
  'derivedResilienzaTotal',
  'derivedVolontaTotal',
  'derivedMateriaTotal',
  'derivedOculumTotal',
  'derivedRewardTotalPower',
  'derivedMaxHp',
  'hpGradeMultiplier',
  'derivedDanno',
  'derivedDifesa',
  'derivedVC',
  'derivedCM',
  'derivedIniziativa',
  'derivedUnwoundedIniziativa',
  'derivedRiflessi',
  'derivedVelo',
  'derivedPercezione',
  'derivedMovementLevelAdjusted',
  'derivedMovementBase',
  'derivedMovementBeforeConditions',
  'derivedMovementConditionFlat',
  'derivedMovimento',
  'derivedUnwoundedMovimento',
  'derivedScudoOculum',
  'derivedScudoOculumMax',
  'derivedReazioni',
  'derivedReazioniVeloci',
  'rebirthato',
  'faunaPublic',
  'wingFlightWingsVisible',
  'wingCarryEligible',
  'evergreenDisguiseProtected',
  'banditVendetta',
  'solarFaceUncovered',
  'bottledCloudPhase',
  'minorConstructCoreExposed',
  'runicGolemCoreExposed',
  'precisionBodyParts',
  'planarRuntime',
  'skullFormHitsRemaining',
  'skullFormName',
  'coreMasteryPoints',
  'esperienzaCriticaStatistiche',
  'karma',
  'follia',
  'folliaDaMostri',
  'illnessArtSbloccata',
  'cenere',
  'statoForzaAttivo',
  'statoForzaPronto',
  'statoForzaTiriRimanenti',
  'nucleoPotenzaBonusDanniPercentuale',
  'nucleoPotenzaIntegritaPersa',
  'malusTiriOculumPostEsplosione',
  'personaggioSvenuto',
  'sottoStress',
  'sottoStressManuale',
  'personaggioCaduto',
  'feriteMorte',
  'volontaVitale',
  'tempResilienza',
  'tempVolonta',
  'tempMateria',
  'tempOculum',
  'ascensionDustTempResilienza',
  'ascensionDustTempVolonta',
  'ascensionDustTempMateria',
  'ascensionDustTempOculum',
  'ascensionDustIntegritaMassimaBonus',
  'ascensionDustSottotrattiTemporanei',
  'activeStructuredEffects',
  'schivateOculumBonus',
  'scudoSalvataggioAttivo',
  'difficoltaTiro',
  'dannoOltreDifesa',
  'friendlyFireDowned',
  'trainingDowned',
  'dannoOltreScudi',
  'dannoBonusScudoPercent',
  'titoli',
  'trattiRazziali',
  'inventario',
  'skills',
  'arti',
  'hiddenEyeStats',
  'statGemOverflow',
  'fortuna',
  'combatElementalAdaptation',
  'corruptionMasteryProgress',
  'corruptionRevenge',
  'aberrationPhase',
  'aberrationFinalPhaseTriggered',
  'fonteExpSelezionata',
  'enemyGradeExp',
  'dannoSubitoPercentuale',
  'dannoSubitoPercentualePerTipo',
  'customDamageTypes',
  'packLeaderPhaseTriggered',
  'packLeaderPhaseBaseMaxHp',
  'linkedSheetTag',
  'linkedEnemyTag',
  'linkedEnemyTags',
  'sourceTag',
  'targetTag',
};

bool _creatorCanFreeze(_PreparedMonster source) {
  final type = oculumNormalizeText('${source['tipoScheda'] ?? ''}');
  if (_requiresOculusIIRules(source) ||
      _creatorBoundCreature(source) ||
      readBoolValue(source['realtimeSharedSheet']) ||
      readBoolValue(source['realtimeRestrictedByMaster']) ||
      readBoolValue(source['realtimeReadOnlyByMaster']) ||
      '${source['sheetAssignmentReceipt'] ?? ''}'.isNotEmpty ||
      '${source['realtimeSourceSheetTag'] ?? ''}'.isNotEmpty) {
    return false;
  }
  return type.contains('mostro') ||
      type.contains('boss') ||
      type.contains('nemic') ||
      const {'npc', 'png', 'minion', 'monster'}.contains(type) ||
      (type.isEmpty && '${source['monsterBookSourceId'] ?? ''}'.isNotEmpty);
}

// Runtime data and custom abilities can contain nested metadata. Keep
// mechanics and references to this plan's creatures, not grants, receipts,
// outboxes, personal preferences, or an old combat's action/reaction state.
final _creatorPrivate = RegExp(
  r'receipt|ledger|outbox|sessionid|permission|privilege|profile|campaign|account|'
  r'credential|password|tokenaccess|realtime|grantaccess|comaster|masteronly|isMaster|'
  r'userId|userName|diary|diario|journal|^party|^quest|^role$|^identity|^ownerId|'
  r'^lastDamage|^lastPlanarFinisher|^reward|^claimed|^merchant|^pending|^loot|'
  r'^escape|^eiva|^fightInstance|^encounterId|^combatHelp|^combatDefense|'
  r'^combatRequest|^passRevision|^quickMode|^actionUsed|^actionTurn|^reactionUsed|'
  r'^reactionFastUsed|^playerReportedTurn|^skillActivationSpent|^progressionConsumption|'
  r'^progressionCollection|^turnResource|^turnHistory|^turnStamp|^activeIndex|'
  r'^turnCount|^turnNumber|^reportedTurn|^lastTurn|^private|^masterInitiative|'
  r'^saveProfile|^accessToken|^trusted|^approval|^approved|^personal|^forgotten|'
  r'^homeArtwork|^referenceOculum|^primaryColor|^oculumUsername|^logEventi|'
  r'^firstKill|^firstDefeat|^receivedParty|^artSwitch|^progression|^knownRecipe|'
  r'^turnKey|^turnSerial|^referenceTurnStamp|^auraExactObservers|^creationDraft|'
  r'^creationOrigin|^creationSkillPool|^rebirthHistory|^doppelgangerForm|'
  r'^knownPowers|^authorTag|^authorName|^lusierVitaliumFight|^oculumColor|^fight$|'
  r'^draftNotes|^textAttachments|^oculumFriends|^relay|^connectedMasterIp',
  caseSensitive: false,
);
final _creatorTagField = RegExp(r'(Tag|Tags|TokenId|SheetId)$');
final _creatorNamedTag = RegExp(
  r'^(?:[A-Z0-9_-]{2,24}OCU:[A-Z0-9]{5,}|\d{3}-[A-Z0-9]{4,})$',
  caseSensitive: false,
);

_PreparedMonster _creatorStartingStats(
  _PreparedMonster source,
  Map<String, String> remap,
) {
  final tags = {for (final e in remap.entries) e.key.toUpperCase(): e.value};
  String? mapped(String value) => tags[value.toUpperCase()];
  Object? copy(Object? node, [String key = '']) {
    if (node is List) {
      return [for (final entry in node) ?copy(entry, key)];
    }
    if (node is Map) {
      return <String, dynamic>{
        for (final e in node.entries)
          if (e.key is String &&
              !privateDiaryFields.contains(e.key) &&
              !_creatorPrivate.hasMatch(e.key) &&
              (!_creatorNamedTag.hasMatch(e.key) || mapped(e.key) != null))
            (mapped(e.key) ?? e.key as String): ?copy(e.value, e.key),
      };
    }
    if (node is String && key != 'immaginePersonaggioBase64') {
      if (key == 'spriteAssetPath' &&
          (!node.startsWith('assets/') || node.contains('..'))) {
        return null;
      }
      if (_creatorTagField.hasMatch(key) || _creatorNamedTag.hasMatch(node)) {
        return mapped(node);
      }
      if (node.length <= 64) return mapped(node) ?? node;
    }
    return node;
  }

  final result = <String, dynamic>{
    for (final key in _creatorStats)
      if (source.containsKey(key)) key: ?copy(source[key], key),
    _oculumMasterOnlyDraft: true,
    'inMasterParty': false,
    'countsForPartyStats': false,
  };
  oculumClampSheetCriticalShields(result);
  return result;
}

typedef _CreatorField = ({String backdrop, bool quick, List<String> formation});

const _defaultCreatorField = (
  backdrop: '',
  quick: false,
  formation: <String>[],
);

_CreatorField _readCreatorField(Map plan, Iterable<String> slots) {
  final ordered = (plan['formation'] as List? ?? const []).cast<String>();
  if (ordered.isNotEmpty &&
      (ordered.length != slots.length || !ordered.toSet().containsAll(slots))) {
    throw const FormatException('Unknown Fight slot');
  }
  return (
    backdrop: _eivaFields.containsKey(plan['eivaField'])
        ? plan['eivaField'] as String
        : '',
    quick: plan['quickAtStart'] == true,
    formation: ordered.toList(),
  );
}

// Display order is independent of initiative. Keep old seats while adding
// newcomers at the end and forget removed participants.
List<String> _creatorSeats(Iterable<String> slots, List<String> previous) {
  final remaining = slots.toSet();
  return [
    for (final tag in previous)
      if (remaining.remove(tag)) tag,
    ...remaining,
  ];
}

extension _CreatorFieldDialog on _OculumHomePageState {
  Future<_CreatorField?> _chooseCreatorField(
    BuildContext creator, {
    required _CreatorField initial,
    required List<_FightTeam> teams,
    required Map<String, String> assignments,
    required Map<String, _PreparedMonster> frozen,
    required bool Function() permitted,
  }) {
    final seats = _creatorSeats(assignments.keys, initial.formation);
    var backdrop = initial.backdrop;
    var quick = initial.quick;
    String label(String tag) {
      final model = frozen[tag];
      if (model != null) return '${model['nome'] ?? t('Mostro', 'Monster')}';
      final index = localSheetIndexForOculumTag(tag);
      if (index < 0) return t('Scheda mancante', 'Missing sheet');
      return nomeSchedaPersonaggio(index);
    }

    return oculumShowDialogUntilClosed<_CreatorField>(
      context: creator,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) {
          if (!permitted()) return const SizedBox.shrink();
          Widget lineup(_FightTeam team) {
            final group = seats
                .where((t) => assignments[t] == team.id)
                .toList();
            if (group.isEmpty) return const SizedBox.shrink();
            void move(int at, int to) {
              if (!permitted()) return;
              final a = seats.indexOf(group[at]);
              final b = seats.indexOf(group[to]);
              update(() {
                seats[a] = group[to];
                seats[b] = group[at];
              });
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Text(
                  team.name,
                  style: TextStyle(
                    color: team.color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                for (final (i, tag) in group.indexed)
                  Row(
                    key: ValueKey('fight-plan-position-$tag'),
                    children: [
                      Expanded(
                        child: Text(
                          '${i + 1}. ${label(tag)}',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (group.length > 1) ...[
                        IconButton(
                          key: ValueKey('fight-plan-up-$tag'),
                          tooltip: t('Sposta prima', 'Move earlier'),
                          icon: const Icon(Icons.arrow_upward),
                          onPressed: i == 0 ? null : () => move(i, i - 1),
                        ),
                        IconButton(
                          key: ValueKey('fight-plan-down-$tag'),
                          tooltip: t('Sposta dopo', 'Move later'),
                          icon: const Icon(Icons.arrow_downward),
                          onPressed: i + 1 == group.length
                              ? null
                              : () => move(i, i + 1),
                        ),
                      ],
                    ],
                  ),
              ],
            );
          }

          return AlertDialog(
            key: const ValueKey('fight-plan-field-dialog'),
            insetPadding: const EdgeInsets.all(12),
            scrollable: true,
            title: Text(t('Campo e posizioni', 'Field and positions')),
            content: SizedBox(
              width: 470,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    key: const ValueKey('fight-plan-backdrop'),
                    initialValue: backdrop,
                    isExpanded: true,
                    menuMaxHeight: 330,
                    decoration: InputDecoration(
                      labelText: t('Sfondo del Master', 'Master backdrop'),
                    ),
                    items: [
                      for (final entry in {
                        '': t('Mostro più forte', 'Strongest monster'),
                        ..._eivaFields,
                      }.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(
                            entry.value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (permitted() && v != null) update(() => backdrop = v);
                    },
                  ),
                  SwitchListTile(
                    key: const ValueKey('fight-plan-quick'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(t('Modalità rapida', 'Quick mode')),
                    subtitle: Text(
                      t(
                        '90 secondi per Azione quando avvii la Fight.',
                        '90 seconds per Action when you start the fight.',
                      ),
                    ),
                    value: quick,
                    onChanged: (v) {
                      if (permitted()) update(() => quick = v);
                    },
                  ),
                  const Divider(),
                  Text(
                    t(
                      'Ordina le posizioni in ogni squadra. Il campo si adatta allo schermo e l’iniziativa rimane invariata.',
                      'Arrange each team. The field adapts to the screen and initiative stays unchanged.',
                    ),
                  ),
                  for (final team in teams) lineup(team),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(t('Annulla', 'Cancel')),
              ),
              FilledButton(
                key: const ValueKey('fight-plan-field-apply'),
                onPressed: () {
                  if (permitted() && ModalRoute.isCurrentOf(dialog) == true) {
                    Navigator.pop(dialog, (
                      backdrop: backdrop,
                      quick: quick,
                      formation: seats,
                    ));
                  }
                },
                child: Text(t('Applica', 'Apply')),
              ),
            ],
          );
        },
      ),
    );
  }
}

// Local plans are not initiative groups. Players retain their actual sheets
// and resources, while each saved creature is an immutable starting point.
class _FightPreparation {
  const _FightPreparation({
    required this.id,
    required this.name,
    required this.assignments,
    required this.teams,
    required this.monsters,
    required this.guardians,
    required this.training,
    required this.targetPercent,
    required this.suggestionLevel,
    required this.comparisonTeam,
    required this.habitat,
    this.field = _defaultCreatorField,
    this.revision,
  });

  final String id, name, comparisonTeam, habitat;
  final String? revision;
  final int targetPercent, suggestionLevel;
  final bool training, guardians;
  final _CreatorField field;
  final Map<String, String> assignments;
  final List<_FightTeam> teams;
  final Map<String, _PreparedMonster> monsters;

  factory _FightPreparation.read(Map plan, Map models) {
    final slots = Map<String, String>.from(plan['slots'] as Map);
    final teams = <_FightTeam>[
      for (final team in plan['teams'] as List)
        (
          id: team['id'] as String,
          name: team['name'] as String,
          color: Color(team['argb'] as int),
        ),
    ];
    final ids = teams.map((team) => team.id).toSet();
    final refs = Map<String, String>.from(plan['models'] as Map);
    if (slots.isEmpty ||
        !ids.containsAll(['ally', 'enemy', 'neutral']) ||
        !ids.containsAll(slots.values) ||
        ids.length != teams.length ||
        !ids.contains(plan['comparison']) ||
        plan['comparison'] == 'enemy' ||
        refs.keys.any((key) => !slots.containsKey(key))) {
      throw const FormatException('Invalid Fight preparation');
    }
    return _FightPreparation(
      id: plan['id'] as String,
      name: plan['name'] as String,
      revision: _creatorDigest(jsonEncode(plan)),
      assignments: slots,
      field: _readCreatorField(plan, slots.keys),
      teams: teams,
      monsters: {
        for (final ref in refs.entries)
          ref.key: models[ref.value] as _PreparedMonster,
      },
      guardians: plan['guardians'] as bool,
      training: plan['training'] as bool,
      targetPercent: plan['target'] as int,
      suggestionLevel: plan['level'] as int,
      comparisonTeam: plan['comparison'] as String,
      habitat: plan['habitat'] as String,
    );
  }
}

String _creatorDigest(String raw) => base64Url
    .encode(SHA256Digest().process(utf8.encode(raw)))
    .replaceAll('=', '');

({String raw, String revision}) _encodeCreatorPlans(
  List<_FightPreparation> plans,
) {
  final models = <String, _PreparedMonster>{};
  // Different starting HP, gear or names often use the same large portrait.
  final portraits = <String, String>{};
  final manifest = <Map<String, dynamic>>[];
  for (final plan in plans) {
    final refs = <String, String>{};
    for (final entry in plan.monsters.entries) {
      final model = Map<String, dynamic>.of(entry.value);
      final image = model['immaginePersonaggioBase64'];
      if (image is String && image.isNotEmpty) {
        final key = _creatorDigest(image);
        portraits[key] = image;
        model['immaginePersonaggioBase64'] = key;
      }
      final hash = _creatorDigest(jsonEncode(model));
      models[hash] = model;
      refs[entry.key] = hash;
    }
    manifest.add({
      'id': plan.id,
      'name': plan.name,
      'slots': plan.assignments,
      'teams': [
        for (final team in plan.teams)
          {'id': team.id, 'name': team.name, 'argb': team.color.toARGB32()},
      ],
      if (plan.field.backdrop.isNotEmpty) 'eivaField': plan.field.backdrop,
      if (plan.field.quick) 'quickAtStart': true,
      if (plan.field.formation.isNotEmpty) 'formation': plan.field.formation,
      'models': refs,
      'guardians': plan.guardians,
      'training': plan.training,
      'target': plan.targetPercent,
      'level': plan.suggestionLevel,
      'comparison': plan.comparisonTeam,
      'habitat': plan.habitat,
    });
  }
  // The edited plan comes first. Its manifest covers model and portrait
  // digests without re-encoding large assets on the main isolate. Other
  // plans can change independently and do not invalidate this revision.
  return (
    revision: _creatorDigest(jsonEncode(manifest.first)),
    raw: jsonEncode({
      'version': 1,
      'plans': manifest,
      'models': models,
      'portraits': portraits,
    }),
  );
}

List<_FightPreparation> _decodeCreatorPlans(String raw) {
  final data = jsonDecode(raw) as Map;
  if (data['version'] != 1) {
    throw const FormatException('Unknown Fight archive');
  }
  final portraits = data['portraits'] as Map;
  for (final image in portraits.entries) {
    if (_creatorDigest(image.value as String) != image.key) {
      throw const FormatException('Changed Fight portrait');
    }
  }
  final models = data['models'] as Map;
  for (final entry in models.entries) {
    if (_creatorDigest(jsonEncode(entry.value)) != entry.key) {
      throw const FormatException('Changed Fight model');
    }
    final model = entry.value as Map;
    final image = model['immaginePersonaggioBase64'];
    if (image is String && image.isNotEmpty) {
      model['immaginePersonaggioBase64'] = portraits[image] as String;
    }
  }
  final plans = [
    for (final plan in data['plans'] as List)
      _FightPreparation.read(plan as Map, models),
  ];
  if (plans.map((p) => p.id).toSet().length != plans.length) {
    throw const FormatException('Duplicate Fight ID');
  }
  return plans;
}

extension _PrivateFightPreparations on _OculumHomePageState {
  // A separate atomic file (IndexedDB on web), never in a PC, a room packet,
  // the backup of a campaign, or the preferences mirror of a personal save.
  String get _creatorArchiveKey =>
      'oculum_plans_v1_${_creatorDigest(jsonEncode([oculumSaveProfile, OculumAuthService.instance.state.userId, activeCampaignId]))}';

  Future<String?> _creatorArchiveRaw(String key) async {
    if (kIsWeb) return oculumWebSaveRead(key);
    final file = await _saveBlobFileForKey(key);
    return await file.exists() ? file.readAsString() : null;
  }

  Future<String?> _writeCreatorPlans(
    String key,
    String? previous,
    List<_FightPreparation> plans,
    bool Function() permitted,
  ) async {
    final (:raw, :revision) = await compute(_encodeCreatorPlans, plans);
    if (await _creatorArchiveRaw(key) != previous ||
        !permitted() ||
        _creatorArchiveKey != key) {
      return null;
    }
    final written = kIsWeb
        ? await oculumWebSaveWrite(key, raw)
        : await _writeFileAtomically(await _saveBlobFileForKey(key), raw);
    return written && await _creatorArchiveRaw(key) == raw ? revision : null;
  }
}

// The owner identity and current stats of a PC are resolved afresh by tag.
// A team assignment, even "enemy", never turns a PC into a copyable monster.
extension _FightPreparationTools on _OculumHomePageState {
  _PreparedMonster? _creatorModel(int index) {
    final sheet = schedePersonaggio[index];
    if (!sheetIsOwnLocalSheetAt(index) ||
        sheetIdentityForgotten(index) ||
        !_creatorCanFreeze(sheet)) {
      return null;
    }
    final model = {
      ...sheet,
      if (index == schedaCorrente) ...statoCorrenteJson(),
    };
    return _creatorCanFreeze(model) ? model : null;
  }

  Set<String> _occupiedCreatorTags(Iterable<String> tags) {
    final result = <String>{};
    for (final group in masterInitiativeGroups) {
      if (group['fightStarted'] != true || group['combatEnded'] == true) {
        continue;
      }
      final tokens = group['id'] == selectedMasterInitiativeGroupId
          ? masterInitiativeTokens
          : (group['tokens'] as List? ?? const [])
                .whereType<Map<String, dynamic>>();
      for (final token in tokens) {
        if (token['outsideFight'] == true ||
            const {'fled', 'expired'}.contains(token['status'])) {
          continue;
        }
        for (final tag in tags) {
          if (combatTokenMatchesSheet(token, tag)) result.add(tag);
        }
      }
    }
    return result;
  }

  Future<_FightPreparation?> _chooseCreatorPlan(
    BuildContext parent,
    List<_FightPreparation> plans,
    bool Function() permitted,
  ) {
    return oculumShowDialogUntilClosed<_FightPreparation>(
      context: parent,
      builder: (context) => !permitted()
          ? const SizedBox.shrink()
          : AlertDialog(
              title: Text(t('Preparazioni private', 'Private preparations')),
              insetPadding: const EdgeInsets.all(14),
              contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              content: SizedBox(
                width: 510,
                height: MediaQuery.sizeOf(context).height * .55,
                child: ListView.separated(
                  itemCount: plans.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, index) {
                    final item = plans[index];
                    final counts = {
                      for (final team in item.teams)
                        team.id: item.assignments.values
                            .where((id) => id == team.id)
                            .length,
                    };
                    return ListTile(
                      key: ValueKey('fight-plan-open-${item.id}'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      leading: Icon(
                        item.training
                            ? Icons.shield_outlined
                            : Icons.groups_outlined,
                      ),
                      title: Text(item.name),
                      subtitle: Wrap(
                        spacing: 10,
                        runSpacing: 3,
                        children: [
                          for (final team in item.teams)
                            if (counts[team.id] != 0)
                              Text(
                                '${team.name} · ${counts[team.id]}',
                                style: TextStyle(color: team.color),
                              ),
                          if (item.field.backdrop.isNotEmpty)
                            Text(_eivaFields[item.field.backdrop]!),
                          if (item.field.quick) const Text('90 s'),
                          if (item.training) Text(t('Allenamento', 'Training')),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        if (permitted()) Navigator.pop(context, item);
                      },
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t('Annulla', 'Cancel')),
                ),
              ],
            ),
    );
  }

  Future<bool> _confirmCreatorChange(
    BuildContext parent,
    String message,
    bool Function() permitted,
  ) async {
    return await oculumShowDialogUntilClosed<bool>(
          context: parent,
          builder: (context) => !permitted()
              ? const SizedBox.shrink()
              : AlertDialog(
                  scrollable: true,
                  title: Text(t('Conferma modifiche', 'Confirm changes')),
                  content: Text(message),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(t('Annulla', 'Cancel')),
                    ),
                    FilledButton(
                      key: const ValueKey('fight-plan-confirm'),
                      onPressed: () {
                        if (permitted()) Navigator.pop(context, true);
                      },
                      child: Text(t('Conferma', 'Confirm')),
                    ),
                  ],
                ),
        ) ??
        false;
  }

  /// Materialize frozen creatures only on the explicit hand-off. If any
  /// canonical check fails, the preview must not leave new sheets behind.
  bool _prepareArchivedFight(
    _FightPreparation plan,
    String scope,
    Set<String> guardianIds,
  ) {
    final references = plan.assignments.keys.where(
      (tag) => !plan.monsters.containsKey(tag),
    );
    if (!canUseFightCreator ||
        scope != permissionScope ||
        _occupiedCreatorTags(references).isNotEmpty ||
        _selectedCreatorFightRunning) {
      return false;
    }
    final originalLength = schedePersonaggio.length;
    final previouslySelected = selectedMasterInitiativeGroupId;
    final groupCount = masterInitiativeGroups.length;
    final used = schedePersonaggio
        .map((sheet) => '${sheet['sheetTag']}'.toUpperCase())
        .toSet();
    // Reserve all identities before copying any linked condition or ability.
    // Forward references and cycles must refer to the new creatures only.
    used.addAll(plan.assignments.keys.map((id) => id.toUpperCase()));
    final remap = <String, String>{};
    for (final entry in plan.monsters.entries) {
      if (campaignHasForgottenCharacter(entry.key) ||
          !_creatorCanFreeze(entry.value) ||
          !plan.assignments.containsKey(entry.key)) {
        return false;
      }
      final fresh = generaTagUnicoScheda(originalLength + remap.length, used);
      used.add(fresh.toUpperCase());
      remap[entry.key] = fresh;
    }
    final selected = <String, String>{};
    var prepared = false;
    try {
      for (final entry in plan.assignments.entries) {
        final model = plan.monsters[entry.key];
        if (model == null) {
          selected[entry.key] = entry.value;
          continue;
        }
        final tag = remap[entry.key]!;
        final copy = _creatorStartingStats(model, remap);
        schedePersonaggio.add(
          copy
            ..['id'] = tag
            ..['sheetTag'] = tag
            ..[_oculumMasterOnlyDraft] = true,
        );
        selected[tag] = entry.value;
      }
      prepared = prepareFightCreatorEncounter(
        scope: scope,
        name: plan.name,
        assignments: selected,
        teams: plan.teams,
        guardianIds: guardianIds,
        trainingMode: plan.training,
        field: (
          backdrop: plan.field.backdrop,
          quick: plan.field.quick,
          formation: [
            for (final tag in plan.field.formation) remap[tag] ?? tag,
          ],
        ),
        preserveRoster: true,
      );
      return prepared;
    } finally {
      if (!prepared) {
        schedePersonaggio.removeRange(originalLength, schedePersonaggio.length);
        if (masterInitiativeGroups.length > groupCount) {
          masterInitiativeGroups.removeRange(
            groupCount,
            masterInitiativeGroups.length,
          );
          selectedMasterInitiativeGroupId = previouslySelected;
          if (masterInitiativeGroups.isNotEmpty) {
            loadSelectedMasterInitiativeGroup();
          }
        }
      }
    }
  }

  bool get _selectedCreatorFightRunning => masterInitiativeGroups.any(
    (g) =>
        g['id'] == selectedMasterInitiativeGroupId &&
        g['fightStarted'] == true &&
        g['combatEnded'] != true,
  );
}

extension _FightCreaturePreview on _OculumHomePageState {
  Widget _frozenCreatorTile(
    String tag,
    _PreparedMonster model,
    List<_FightTeam> teams,
    String? assignment,
    bool busy,
    ValueChanged<String?> edit,
  ) {
    final hp = readIntValue(model['currentHp']);
    final power = oculumTokenDisplayTotalPower(model) ?? 0;
    int stat(String name) => readIntValue(
      model['derived${name}Total'],
      fallback: readIntValue(model[name.toLowerCase()]),
    );
    return Column(
      key: ValueKey('fight-plan-monster-$tag'),
      children: [
        ListTile(
          title: Text('${model['nome']} · $power PT'),
          subtitle: Text(
            '${t('Mostro salvato · $hp PV', 'Saved monster · $hp HP')}\n'
            'Res ${stat('Resilienza')} · '
            '${t('Vol', 'Will')} ${stat('Volonta')} · '
            'Mat ${stat('Materia')} · Ocu ${stat('Oculum')}',
          ),
          trailing: IconButton(
            tooltip: t('Rimuovi dalla preparazione', 'Remove from preparation'),
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: busy ? null : () => edit(null),
          ),
        ),
        DropdownButtonFormField<String>(
          key: ValueKey('fight-plan-team-$tag'),
          initialValue: assignment,
          isExpanded: true,
          decoration: InputDecoration(labelText: t('Squadra', 'Team')),
          items: [
            for (final team in teams)
              DropdownMenuItem(
                value: team.id,
                child: Text(team.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: busy ? null : edit,
        ),
      ],
    );
  }
}
