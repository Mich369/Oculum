part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member

const _oculumMasterOnlyDraft = 'masterOnlyDraft';
const _recoveredPrivate = 'recoveredUntilPublished';

extension _OculumFightCreator on _OculumHomePageState {
  bool isMasterOnlyDraft(Map? group) => group?[_oculumMasterOnlyDraft] == true;

  bool _isPrivateTurnOrder(Map? group) =>
      isMasterOnlyDraft(group) || group?[_recoveredPrivate] == true;

  bool get _privateTurnOrderActive => _isPrivateTurnOrder(
    masterInitiativeGroups
        .where((group) => group['id'] == selectedMasterInitiativeGroupId)
        .firstOrNull,
  );

  bool get activeMasterOnlyDraft => isMasterOnlyDraft(
    masterInitiativeGroups
        .where((group) => group['id'] == selectedMasterInitiativeGroupId)
        .firstOrNull,
  );

  bool isNonLethalTrainingForSheet({
    String? encounterId,
    String? participantTag,
  }) {
    final shared =
        realtimeService?.isConnected == true && !realtimeIsMasterRole;
    final id =
        encounterId ??
        (shared ? onlineCombatEncounterId : selectedMasterInitiativeGroupId);
    final group = shared
        ? [
            realtimeVisibleInitiativeSnapshot,
            ...realtimeEncounterSnapshots,
          ].where((fight) => fight['encounterId'] == id).firstOrNull
        : masterInitiativeGroups
              .where((fight) => fight['id'] == id)
              .firstOrNull;
    if (group == null ||
        group['trainingMode'] != true ||
        group['fightStarted'] != true ||
        group['combatEnded'] == true) {
      return false;
    }
    final tokens = !shared && id == selectedMasterInitiativeGroupId
        ? masterInitiativeTokens
        : group['tokens'] as List? ?? const [];
    final tag = participantTag ?? sheetTagAt(schedaCorrente);
    return tokens.whereType<Map<String, dynamic>>().any(
      (token) =>
          token['outsideFight'] != true && combatTokenMatchesSheet(token, tag),
    );
  }

  /// A generated sheet stays private even before it belongs to an encounter.
  /// Participation in an ordinary encounter retains its existing sharing rules.
  bool masterOnlyDraftSheetAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return false;
    final tag = sheetTagAt(index);
    var private = schedePersonaggio[index][_oculumMasterOnlyDraft] == true;
    for (final group in masterInitiativeGroups) {
      final Iterable<Map> tokens =
          group['id'] == selectedMasterInitiativeGroupId
          ? masterInitiativeTokens
          : (group['tokens'] as List? ?? const []).whereType<Map>();
      if (!tokens.any(
        (token) =>
            oculumSameSheetIdentity(token['sheetTag'] ?? token['id'], tag),
      )) {
        continue;
      }
      if (!_isPrivateTurnOrder(group)) return false;
      private = true;
    }
    return private;
  }

  bool get canUseFightCreator =>
      mounted &&
      oculumFightCreatorMasterAccess(
        connected: realtimeService?.isConnected == true,
        masterRole: realtimeIsMasterRole,
        coMasterRole: realtimeIsCoMasterRole,
        localMasterMode: modalitaMaster,
        localMasterHost: isMasterHost,
      );

  Widget fightCreatorPanel() => !canUseFightCreator
      ? const SizedBox.shrink()
      : gothicPanel(
          borderColor: primaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('fight-creator-open'),
                  onPressed: showFightCreator,
                  icon: const Icon(Icons.groups),
                  label: Text(
                    t(
                      'Fight Creator · Prepara uno scontro',
                      'Fight Creator · Prepare an encounter',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              smallInfoText(
                t(
                  'Salva più preparazioni sul dispositivo, anche con gli stessi PG. Confronta le squadre e cerca rinforzi per area. Solo «Pubblica Fight» condivide lo scontro.',
                  'Save multiple preparations on this device, even with the same PCs. Compare teams and find reinforcements by area. Only “Publish Fight” shares the encounter.',
                ),
              ),
            ],
          ),
        );

  List<OculumPawnGuardian> fightCreatorGuardians(Set<String> owners) => [
    for (final pawn in pawnGuardians)
      if (owners.contains(pawn.ownerTag) &&
          pawn.alive &&
          !pawn.pendingRegistration &&
          !pawn.isSummoningSlime &&
          !masterInitiativeGroups.any(
            (group) => (group['tokens'] as List? ?? const [])
                .whereType<Map>()
                .any((token) => token['pawnId'] == pawn.id),
          ))
        pawn,
  ];

  String? _creatorTeamNameError(
    List<_FightTeam> teams,
    String label, {
    String? except,
  }) {
    if (label.isEmpty || label.characters.length > 40) {
      return t('Usa da 1 a 40 caratteri.', 'Use 1 to 40 characters.');
    }
    if (teams.any(
      (team) =>
          team.id != except && team.name.toLowerCase() == label.toLowerCase(),
    )) {
      return t('Nome già usato.', 'Name already in use.');
    }
    return null;
  }

  Future<String?> _renameCreatorTeam(
    BuildContext creator,
    List<_FightTeam> teams,
    _FightTeam team,
    bool Function() permitted,
  ) {
    var label = team.name;
    return oculumShowDialogUntilClosed<String>(
      context: creator,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) {
          if (!permitted()) return const SizedBox.shrink();
          final error = _creatorTeamNameError(teams, label, except: team.id);
          void save() {
            if (permitted() &&
                _creatorTeamNameError(teams, label, except: team.id) == null) {
              Navigator.pop(dialog, label);
            }
          }

          return AlertDialog(
            scrollable: true,
            title: Text(t('Rinomina squadra', 'Rename team')),
            content: TextFormField(
              key: const ValueKey('fight-creator-team-name'),
              initialValue: team.name,
              autofocus: true,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: t('Nome della squadra', 'Team name'),
                prefixIcon: Icon(Icons.circle, color: team.color, size: 18),
                errorText: error,
              ),
              onChanged: (value) =>
                  update(() => label = normalizedFightTeamName(value)),
              onFieldSubmitted: (_) => save(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(t('Annulla', 'Cancel')),
              ),
              FilledButton(
                key: const ValueKey('fight-creator-team-save'),
                onPressed: error == null ? save : null,
                child: Text(t('Salva', 'Save')),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Only identifiers and team assignments leave the private dialog. No draft,
  /// power estimate, comparison or recommendation is persisted or broadcast.
  bool prepareFightCreatorEncounter({
    required String scope,
    required String name,
    required Map<String, String> assignments,
    required List<_FightTeam> teams,
    required Set<String> guardianIds,
    bool trainingMode = false,
    bool preserveRoster = false,
    _CreatorField field = _defaultCreatorField,
  }) {
    if (!canUseFightCreator ||
        permissionScope != scope ||
        assignments.isEmpty ||
        (preserveRoster &&
            (_selectedCreatorFightRunning ||
                _occupiedCreatorTags(assignments.keys).isNotEmpty))) {
      return false;
    }
    teams = [
      for (final team in teams)
        (
          id: team.id,
          name: normalizedFightTeamName(team.name),
          color: team.color,
        ),
    ];
    final ids = teams.map((team) => team.id).toSet();
    if (ids.length != teams.length ||
        !ids.containsAll(const ['ally', 'enemy', 'neutral']) ||
        assignments.values.any((id) => !ids.contains(id)) ||
        teams.any(
          (team) =>
              team.name.isEmpty ||
              team.name.characters.length > 40 ||
              (team.color.toARGB32() >>> 24) != 0xff,
        ) ||
        teams.map((team) => team.name.toLowerCase()).toSet().length !=
            teams.length ||
        teams.map((team) => team.color.toARGB32()).toSet().length !=
            teams.length) {
      return false;
    }
    final indexes = <String, int>{};
    for (final tag in assignments.keys) {
      final index = localSheetIndexForOculumTag(tag);
      // Local lookup tolerates aliases and case differences. Assignment below
      // uses the canonical key, so reject stale drafts before adding a group.
      if (index < 0 ||
          sheetTagAt(index) != tag ||
          !sheetCanBeAddedToMasterInitiative(index)) {
        return false;
      }
      indexes[tag] = index;
    }
    if (!validVentusDraft(assignments)) return false;
    final guardians = fightCreatorGuardians(assignments.keys.toSet());
    if (!guardians.map((pawn) => pawn.id).toSet().containsAll(guardianIds)) {
      return false;
    }
    // Validate everything before adding a group; the current fight is retained.
    addMasterInitiativeGroup(masterOnlyDraft: true);
    final encounter = selectedMasterInitiativeGroupId;
    final group = masterParticipantGroup(encounter)!;
    group['trainingMode'] = trainingMode;
    if (_eivaFields.containsKey(field.backdrop)) {
      group['eivaField'] = field.backdrop;
    }
    if (field.quick) group['eivaQuickAtStart'] = true;
    group['name'] = name.trim().isEmpty
        ? 'Scontro preparato'
        : cleanUiText(name).trim();
    final fightId = masterParticipantFightId(encounter);
    final resolved = <String, String>{};
    // Install all base labels together before allocating extra IDs. A draft
    // may swap two default names or give a vacated name to an extra team.
    final defaults = {for (final team in _fightTeamsFrom(null)) team.id: team};
    final baseTeams = teams.where((team) => defaults.containsKey(team.id));
    if (baseTeams.any((team) => team != defaults[team.id])) {
      group['fightTeams'] = [
        for (final team in baseTeams)
          {
            'id': team.id,
            'name': team.name,
            'colorArgb': team.color.toARGB32(),
            'keepTokenColors': team.color == defaults[team.id]!.color,
          },
      ];
    }
    for (final team in teams) {
      if (defaults.containsKey(team.id)) {
        resolved[team.id] = team.id;
      } else {
        // saveFightTeam generates the permanent ID and validates name/color.
        if (!saveFightTeam(
          encounter,
          name: team.name,
          color: team.color,
          expectedFightId: fightId,
        )) {
          return false;
        }
        resolved[team.id] = fightTeams(encounter)
            .firstWhere(
              (value) => value.name == team.name && value.color == team.color,
            )
            .id;
      }
    }
    for (final index in indexes.values) {
      if (preserveRoster) {
        final base = sheetRollBonusAt(index, 'iniziativa');
        updateMasterInitiativeToken(
          index: index,
          roll: 0,
          base: base,
          total: base,
        );
        continue;
      }
      addSheetToMasterInitiative(
        index,
        rollInitiative: false,
        includeGuardians: false,
        shareToRealtime: false,
      );
    }
    for (final pawn in guardians.where(
      (pawn) => guardianIds.contains(pawn.id),
    )) {
      addPawnToInitiative(pawn, rollInitiative: false);
      final owner = masterInitiativeTokens
          .where((token) => token['sheetTag'] == pawn.ownerTag)
          .firstOrNull;
      final child = masterInitiativeTokens
          .where((token) => token['pawnId'] == pawn.id)
          .firstOrNull;
      if (owner != null && child != null) {
        child['sourceTokenId'] = owner['id'] ?? owner['sheetTag'];
      }
    }
    for (final assignment in assignments.entries) {
      final token = masterInitiativeTokens.firstWhere(
        (value) => value['sheetTag'] == assignment.key,
      );
      assignFightTeam(
        encounter,
        '${token['id'] ?? token['sheetTag']}',
        resolved[assignment.value]!,
        expectedFightId: fightId,
      );
    }
    if (field.formation.isNotEmpty) {
      final ranks = <String, int>{};
      final next = <String, int>{};
      for (final tag in _creatorSeats(assignments.keys, field.formation)) {
        final team = assignments[tag]!;
        ranks[tag] = next.update(team, (rank) => rank + 1, ifAbsent: () => 0);
      }
      for (final token in masterInitiativeTokens) {
        final rank = ranks[token['sheetTag']];
        if (rank != null) token['eivaPosition'] = rank;
      }
    }
    captureActiveMasterInitiativeGroup();
    programmaSalvataggio();
    setState(() {
      risultato =
          'Bozza privata preparata in Master → Turnistica. Usa “Pubblica Fight” per condividerla; avvia il combattimento quando sei pronto.';
    });
    return true;
  }

  Widget _creatorSpecies(Map<String, dynamic> sheet, String tag) {
    if (readBoolValue(sheet['realtimeRestrictedByMaster']) ||
        campaignHasForgottenCharacter(tag)) {
      return const SizedBox.shrink();
    }
    final monster = oculumSavedMonsterBookEntryById(
      '${sheet['monsterBookSourceId'] ?? ''}',
    );
    if (monster == null) return const SizedBox.shrink();
    return Padding(
      key: ValueKey('creator-affinities-$tag'),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: _speciesFold(monster),
    );
  }

  Future<void> showFightCreator() async {
    if (!canUseFightCreator) return;
    final scope = permissionScope;
    final owner = OculumAuthService.instance.state.userId;
    final archiveKey = _creatorArchiveKey;
    final frozen = <String, _PreparedMonster>{};
    final references = <String>{};
    String? planId, savedState, openedRevision;
    var planNotice = '';
    final assignments = <String, String>{
      for (final index in masterPartyIndexes())
        if (sheetCanBeAddedToMasterInitiative(index) &&
            sheetSideAt(index) != 'enemy')
          sheetTagAt(index): sheetSideAt(index) == 'neutral'
              ? 'neutral'
              : 'ally',
    };
    final teams = _fightTeamsFrom(null).toList();
    final name = TextEditingController(text: 'Scontro preparato');
    final search = TextEditingController();
    final teamName = TextEditingController();
    String? teamError;
    final suggestionPowers = <(String, int), int>{};
    var habitat = oculumMonsterHabitats.containsKey(selectedPlaneId)
        ? selectedPlaneId
        : '';
    var catalog = false, includeGuardians = true, busy = false;
    var trainingMode = false;
    var field = _defaultCreatorField;
    _CreatorField chosenField() => (
      backdrop: field.backdrop,
      quick: field.quick,
      formation: field.formation.isEmpty
          ? const []
          : _creatorSeats(assignments.keys, field.formation),
    );
    var targetPercent = 100, suggestionLevel = 0;
    var comparisonTeam = 'ally';
    var status = '';
    BuildContext? creatorContext;
    var closing = false;
    bool permitted() =>
        canUseFightCreator &&
        permissionScope == scope &&
        OculumAuthService.instance.state.userId == owner &&
        _creatorArchiveKey == archiveKey &&
        // The Balena may take a name while a preview is already visible.
        !frozen.keys.any(campaignHasForgottenCharacter);
    String signature() => jsonEncode([
      name.text,
      assignments,
      frozen.keys.toList(),
      field.backdrop,
      field.quick,
      chosenField().formation,
      for (final team in teams) [team.id, team.name, team.color.toARGB32()],
      trainingMode,
      includeGuardians,
      targetPercent,
      suggestionLevel,
      comparisonTeam,
      habitat,
    ]);

    _FightPreparation snapshot(String id, String label) {
      final stored = <String, _PreparedMonster>{};
      for (final tag in assignments.keys) {
        if (references.contains(tag)) continue;
        final index = localSheetIndexForOculumTag(tag);
        final model =
            frozen[tag] ??
            (index < 0 || sheetTagAt(index) != tag
                ? null
                : _creatorModel(index));
        if (model != null) stored[tag] = model;
      }
      final identity = {for (final tag in stored.keys) tag: tag};
      return _FightPreparation(
        id: id,
        field: chosenField(),
        name: label,
        assignments: Map.of(assignments),
        teams: List.of(teams),
        monsters: {
          for (final entry in stored.entries)
            entry.key: _creatorStartingStats(entry.value, identity),
        },
        guardians: includeGuardians,
        training: trainingMode,
        targetPercent: targetPercent,
        suggestionLevel: suggestionLevel,
        comparisonTeam: comparisonTeam,
        habitat: habitat,
      );
    }

    void restore(_FightPreparation plan, {String? writtenRevision}) {
      planId = plan.id;
      openedRevision = writtenRevision ?? plan.revision;
      name.text = plan.name;
      assignments
        ..clear()
        ..addAll(plan.assignments);
      teams
        ..clear()
        ..addAll(plan.teams);
      field = plan.field;
      final identity = {
        for (final e in plan.monsters.entries)
          if (_creatorCanFreeze(e.value) &&
              !campaignHasForgottenCharacter(e.key))
            e.key: e.key,
      };
      frozen
        ..clear()
        ..addAll({
          // Reuse the live sheet for bound or forgotten creatures. Duplicating
          // either with a new tag would break its link to the campaign.
          for (final entry in plan.monsters.entries)
            if (identity.containsKey(entry.key))
              entry.key: _creatorStartingStats(entry.value, identity),
        });
      references
        ..clear()
        ..addAll(assignments.keys.where((tag) => !frozen.containsKey(tag)));
      trainingMode = plan.training;
      includeGuardians = plan.guardians;
      targetPercent = plan.targetPercent;
      suggestionLevel = plan.suggestionLevel;
      comparisonTeam = plan.comparisonTeam;
      habitat = plan.habitat;
      teamName.clear();
      teamError = null;
      search.clear();
      catalog = false;
      status = '';
      savedState = signature();
    }

    Future<void> archive(
      BuildContext context,
      StateSetter refresh, {
      bool open = false,
      bool duplicate = false,
    }) async {
      bool live() => context.mounted && permitted() && !closing;
      if (busy || !live()) return;
      FocusScope.of(context).unfocus();
      refresh(() {
        busy = true;
        planNotice = '';
      });
      try {
        if (activeCampaignId.isEmpty ||
            !datiCaricati ||
            salvataggioBloccatoPerErrore) {
          planNotice = t(
            'Attendi il caricamento della campagna.',
            'Wait for the campaign to load.',
          );
          return;
        }
        final raw = await _creatorArchiveRaw(archiveKey);
        final plans = raw == null
            ? <_FightPreparation>[]
            : await compute(_decodeCreatorPlans, raw);
        if (!context.mounted || !live()) return;
        if (open) {
          if (plans.isEmpty) {
            planNotice = t(
              'Nessuna preparazione salvata per questa campagna.',
              'No saved preparations in this campaign.',
            );
            return;
          }
          final choice = await _chooseCreatorPlan(context, plans, live);
          if (choice == null || !context.mounted || !live()) return;
          if (savedState != signature() &&
              !await _confirmCreatorChange(
                context,
                t(
                  'Aprire «${choice.name}» e scartare le modifiche non salvate?',
                  'Open “${choice.name}” and discard unsaved changes?',
                ),
                live,
              )) {
            return;
          }
          if (!live()) return;
          restore(choice);
          planNotice = t('Aperta · ${choice.name}', 'Opened · ${choice.name}');
          return;
        }
        final base = normalizedFightTeamName(name.text);
        if (base.isEmpty || base.characters.length > 80) {
          planNotice = t(
            'Usa un nome da 1 a 80 caratteri.',
            'Use a name of 1–80 characters.',
          );
          return;
        }
        final current = plans.where((p) => p.id == planId).firstOrNull;
        if (!duplicate &&
            planId != null &&
            (current == null || current.revision != openedRevision)) {
          planNotice = t(
            'Preparazione modificata o rimossa altrove. Riaprila oppure usa «Copia» per tenere le tue modifiche.',
            'Preparation changed or removed elsewhere. Reopen it or use Copy to keep your edits.',
          );
          return;
        }
        var label = base;
        final labels = plans
            .where((p) => duplicate || p.id != planId)
            .map((p) => normalizedFightTeamName(p.name).toLowerCase())
            .toSet();
        if (duplicate) {
          for (var suffix = 2; labels.contains(label.toLowerCase()); suffix++) {
            label = '${base.characters.take(71)} ($suffix)';
          }
        } else if (labels.contains(label.toLowerCase())) {
          planNotice = t(
            'Nome già usato. Scegline un altro.',
            'Name already used. Choose another.',
          );
          return;
        }
        if (!duplicate && current != null) {
          if (!await _confirmCreatorChange(
            context,
            t(
              'Aggiornare «${current.name}» con questa formazione? Per conservare entrambe usa «Copia».',
              'Update “${current.name}” with this roster? Use Copy to keep both.',
            ),
            live,
          )) {
            return;
          }
        }
        if (!live()) return;
        String newId() {
          String id;
          do {
            id = randomOculumTagSuffix(16);
          } while (plans.any((plan) => plan.id == id));
          return id;
        }

        final selected = snapshot(
          duplicate || current == null ? newId() : current.id,
          label,
        );
        final next = [selected, ...plans.where((p) => p.id != selected.id)];
        final revision = await _writeCreatorPlans(archiveKey, raw, next, live);
        if (revision == null) {
          planNotice = t(
            'Salvataggio non confermato. Riapri le preparazioni.',
            'Save not confirmed. Reopen preparations.',
          );
          return;
        }
        if (!live()) return;
        restore(selected, writtenRevision: revision);
        planNotice = t('Salvata · $label', 'Saved · $label');
      } catch (_) {
        planNotice = t(
          'Archivio non disponibile. La formazione resta aperta.',
          'Archive unavailable. The roster remains open.',
        );
      } finally {
        if (live()) refresh(() => busy = false);
      }
    }

    // A dialog has its own route: revoke the route as well as the entry button
    // when authoritative role or room/campaign changes while it is open.
    final permissionWatch = Timer.periodic(const Duration(milliseconds: 400), (
      _,
    ) {
      final active = creatorContext;
      if (!permitted() && active != null && active.mounted && !closing) {
        final route = ModalRoute.of(active);
        // A dismissed dialog still has a mounted context during its exit.
        // Only unwind routes when the Creator is still in the navigator.
        if (route == null || !route.isActive) return;
        closing = true;
        Navigator.of(
          active,
        ).popUntil((candidate) => identical(candidate, route));
        if (active.mounted) Navigator.of(active).pop();
      }
    });
    try {
      await oculumShowDialogUntilClosed<void>(
        context: context,
        builder: (dialogContext) {
          creatorContext = dialogContext;
          return StatefulBuilder(
            builder: (context, refresh) {
              if (!permitted()) return const SizedBox.shrink();
              Future<void> rename(_FightTeam team) async {
                if (!permitted()) return;
                final label = await _renameCreatorTeam(
                  context,
                  teams,
                  team,
                  permitted,
                );
                if (!context.mounted || !permitted() || label == null) return;
                final index = teams.indexOf(team);
                if (index < 0) return;
                refresh(() {
                  teams[index] = (id: team.id, name: label, color: team.color);
                  teamError = null;
                });
              }

              void addTeam() {
                if (!permitted()) return;
                final label = normalizedFightTeamName(teamName.text);
                refresh(() {
                  teamError = _creatorTeamNameError(teams, label);
                  if (teamError != null) return;
                  final color = HSVColor.fromAHSV(
                    1,
                    (teams.length * 137.508) % 360,
                    .65,
                    .95,
                  ).toColor();
                  teams.add((
                    id: 'draft:${teams.length}',
                    name: label,
                    color: color,
                  ));
                  teamName.clear();
                });
              }

              final pawnTags = pawnGuardians
                  .map((pawn) => pawn.creatureSheetTag)
                  .where((tag) => tag.isNotEmpty)
                  .toSet();
              final roster = <int>[
                for (var index = 0; index < schedePersonaggio.length; index++)
                  if (sheetCanBeAddedToMasterInitiative(index) &&
                      !frozen.containsKey(sheetTagAt(index)) &&
                      !isVentusCoreToken(schedePersonaggio[index]) &&
                      !pawnTags.contains(sheetTagAt(index)))
                    index,
              ];
              final available = roster.map(sheetTagAt).toSet();
              if (planId == null) {
                assignments.removeWhere((tag, _) => !available.contains(tag));
              }
              savedState ??= signature();
              final liveTags = assignments.keys
                  .where((tag) => !frozen.containsKey(tag))
                  .toSet();
              final missing = liveTags.difference(available);
              final occupied = _occupiedCreatorTags(
                liveTags.intersection(available),
              );
              final blocked =
                  missing.isNotEmpty ||
                  occupied.isNotEmpty ||
                  _selectedCreatorFightRunning;
              final guardians = includeGuardians
                  ? fightCreatorGuardians(liveTags.intersection(available))
                  : <OculumPawnGuardian>[];
              final summary = oculumFightCreatorPowerSummary([
                for (final index in roster)
                  if (assignments.containsKey(sheetTagAt(index)))
                    (
                      id: sheetTagAt(index),
                      teamId: assignments[sheetTagAt(index)]!,
                      power: scoutTotalPowerAt(index),
                    ),
                for (final entry in frozen.entries)
                  if (assignments.containsKey(entry.key))
                    (
                      id: entry.key,
                      teamId: assignments[entry.key]!,
                      power: oculumTokenDisplayTotalPower(entry.value) ?? 0,
                    ),
                for (final pawn in guardians)
                  (
                    id: 'guardian:${pawn.id}',
                    teamId: assignments[pawn.ownerTag]!,
                    power: oculumScoutPower(
                      pawn.level,
                      pawn.stats.values,
                      grade: pawn.grade,
                    ),
                  ),
              ]);
              final reference = summary.teams[comparisonTeam] ?? 0;
              final remaining = oculumFightCreatorRemainingEnemyPower(
                allyPower: reference,
                enemyPower: summary.teams['enemy'] ?? 0,
                targetPercent: targetPercent,
              );
              final query = oculumNormalizeText(search.text);
              final ventusSelected =
                  frozen.values.any(
                    (model) => model['monsterBookSourceId'] == oculumVentusId,
                  ) ||
                  roster.any(
                    (index) =>
                        assignments.containsKey(sheetTagAt(index)) &&
                        schedePersonaggio[index]['monsterBookSourceId'] ==
                            oculumVentusId,
                  );
              final suggestions =
                  (catalog ? monsterBookEntries : <MonsterBookEntry>[])
                      .where(
                        (entry) =>
                            entry.generationSide == 'enemy' &&
                            !ventusSelected &&
                            (entry.id != oculumVentusId ||
                                !assignments.containsValue('enemy')) &&
                            entry.id != 'pawn_guardiano' &&
                            oculumMonsterMatchesHabitatFilter(entry, habitat) &&
                            (query.isEmpty ||
                                oculumNormalizeText(
                                  '${entry.nameIt} ${entry.descIt}',
                                ).contains(query)),
                      )
                      .toList();
              int suggestedPower(MonsterBookEntry entry) =>
                  suggestionPowers.putIfAbsent(
                    (entry.id, suggestionLevel),
                    () => oculumScoutPower(
                      suggestionLevel,
                      oculumMonsterCreationStats(entry, suggestionLevel).values,
                      grade: oculumGradeForLevel(suggestionLevel),
                    ),
                  );
              suggestions.sort((a, b) {
                final distance = (suggestedPower(a) - remaining)
                    .abs()
                    .compareTo((suggestedPower(b) - remaining).abs());
                return distance != 0 ? distance : a.nameIt.compareTo(b.nameIt);
              });
              final visible = roster
                  .where(
                    (index) =>
                        query.isEmpty ||
                        oculumNormalizeText(
                          nomeSchedaPersonaggio(index),
                        ).contains(query),
                  )
                  .toList();
              final screen = MediaQuery.sizeOf(context);
              return AlertDialog(
                key: const ValueKey('fight-creator-dialog'),
                backgroundColor: backgroundMidColor,
                // Keep the text fields mounted as the keyboard opens. Only
                // the form scrolls out of view, never the confirmation bar.
                scrollable: true,
                insetPadding: screen.width < 600
                    ? const EdgeInsets.all(12)
                    : null,
                title: const Text('Fight Creator · Solo Master'),
                content: SizedBox(
                  width: 960,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const ValueKey('fight-creator-name'),
                        controller: name,
                        enabled: !busy,
                        decoration: const InputDecoration(
                          labelText: 'Nome dello scontro',
                        ),
                      ),
                      Wrap(
                        spacing: 4,
                        children: [
                          TextButton.icon(
                            key: const ValueKey('fight-plan-save'),
                            onPressed: busy || assignments.isEmpty
                                ? null
                                : () => archive(context, refresh),
                            icon: const Icon(Icons.save_outlined),
                            label: Text(
                              planId == null
                                  ? t('Salva preparazione', 'Save preparation')
                                  : t('Aggiorna', 'Update'),
                            ),
                          ),
                          TextButton.icon(
                            key: const ValueKey('fight-plan-open'),
                            onPressed: busy
                                ? null
                                : () => archive(context, refresh, open: true),
                            icon: const Icon(Icons.folder_open_outlined),
                            label: Text(t('Apri', 'Open')),
                          ),
                          if (planId != null)
                            TextButton.icon(
                              key: const ValueKey('fight-plan-copy'),
                              onPressed: busy || assignments.isEmpty
                                  ? null
                                  : () => archive(
                                      context,
                                      refresh,
                                      duplicate: true,
                                    ),
                              icon: const Icon(Icons.copy_outlined),
                              label: Text(t('Copia', 'Copy')),
                            ),
                        ],
                      ),
                      if (planNotice.isNotEmpty)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            planNotice,
                            key: const ValueKey('fight-plan-notice'),
                          ),
                        ),
                      smallInfoText(
                        t(
                          'Salva sul dispositivo senza cambiare Fight. «Prepara» crea e seleziona una nuova Turnistica privata.',
                          'Save on this device without changing fights. Prepare creates and selects a private initiative group.',
                        ),
                      ),
                      ListTile(
                        key: const ValueKey('fight-plan-field'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          t('Campo e posizioni', 'Field and positions'),
                        ),
                        subtitle: Text(
                          [
                            _eivaFields[field.backdrop] ??
                                t('Mostro più forte', 'Strongest monster'),
                            if (field.quick) t('Rapida · 90 s', 'Quick · 90 s'),
                          ].join(' · '),
                        ),
                        trailing: const Icon(Icons.tune),
                        onTap: busy
                            ? null
                            : () async {
                                if (!permitted()) return;
                                final next = await _chooseCreatorField(
                                  context,
                                  initial: field,
                                  teams: teams,
                                  assignments: assignments,
                                  frozen: frozen,
                                  permitted: permitted,
                                );
                                if (next != null &&
                                    context.mounted &&
                                    permitted()) {
                                  refresh(() => field = next);
                                }
                              },
                      ),
                      if (blocked && _selectedCreatorFightRunning)
                        Text(
                          t(
                            'Fight in corso. Puoi salvare e riaprire altre preparazioni.',
                            'Fight in progress. You can save and open more preparations.',
                          ),
                        ),
                      for (final tag in occupied)
                        Text(
                          t(
                            'Occupato · ${nomeSchedaPersonaggio(localSheetIndexForOculumTag(tag))}',
                            'Busy · ${nomeSchedaPersonaggio(localSheetIndexForOculumTag(tag))}',
                          ),
                        ),
                      for (final tag in missing)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            t('Scheda mancante · $tag', 'Missing sheet · $tag'),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            tooltip: t(
                              'Rimuovi dalla preparazione',
                              'Remove from preparation',
                            ),
                            onPressed: busy
                                ? null
                                : () => refresh(() {
                                    assignments.remove(tag);
                                    references.remove(tag);
                                  }),
                          ),
                        ),

                      CheckboxListTile(
                        key: const ValueKey('fight-creator-training-mode'),
                        value: trainingMode,
                        dense: true,
                        visualDensity: const VisualDensity(vertical: -3),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Allenamento non letale'),
                        secondary: Tooltip(
                          message:
                              'Stanza separata: i colpi possono mettere a terra senza tiri di morte. Alla chiusura o fuga assegna EXP dalla Potenza dei nemici morti o a terra; +150 una volta per Riposo Lungo e +100 se Difesa nemica e Danni differiscono al massimo di 6.',
                          child: const Icon(Icons.info_outline),
                        ),
                        onChanged: busy
                            ? null
                            : (value) =>
                                  refresh(() => trainingMode = value == true),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 100),
                        child: SingleChildScrollView(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Chip(
                                label: Text(
                                  'Totale ${summary.total} · ${summary.count} '
                                  '${summary.count == 1 ? 'partecipante' : 'partecipanti'}',
                                ),
                                key: const ValueKey('fight-creator-total'),
                              ),
                              for (final team in teams)
                                ActionChip(
                                  key: ValueKey(
                                    'fight-creator-rename-${team.id}',
                                  ),
                                  avatar: Icon(
                                    Icons.edit,
                                    size: 16,
                                    color: team.color,
                                  ),
                                  tooltip: t(
                                    'Rinomina ${team.name}',
                                    'Rename ${team.name}',
                                  ),
                                  onPressed: busy ? null : () => rename(team),
                                  side: BorderSide(color: team.color),
                                  label: Text(
                                    '${team.name}: ${summary.teams[team.id] ?? 0} PT',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 6,
                        children: [
                          ChoiceChip(
                            label: const Text('Schede e squadre'),
                            selected: !catalog,
                            onSelected: busy
                                ? null
                                : (_) => refresh(() {
                                    catalog = false;
                                    search.clear();
                                  }),
                          ),
                          ChoiceChip(
                            label: const Text('Suggerimenti per area'),
                            selected: catalog,
                            onSelected: busy
                                ? null
                                : (_) => refresh(() {
                                    catalog = true;
                                    search.clear();
                                  }),
                          ),
                        ],
                      ),
                      TextField(
                        controller: search,
                        onChanged: (_) => refresh(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Cerca',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                      SizedBox(
                        height: max(230.0, screen.height * .38),
                        child: catalog
                            ? ListView(
                                children: [
                                  monsterHabitatFilter(
                                    habitat,
                                    (value) => refresh(() => habitat = value),
                                  ),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 6,
                                    children: [
                                      SizedBox(
                                        width: 190,
                                        child: DropdownButtonFormField<String>(
                                          initialValue: comparisonTeam,
                                          isExpanded: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Confronta con',
                                          ),
                                          items: [
                                            for (final team in teams.where(
                                              (team) => team.id != 'enemy',
                                            ))
                                              DropdownMenuItem(
                                                value: team.id,
                                                child: Text(
                                                  team.name,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                          ],
                                          onChanged: (value) => refresh(
                                            () => comparisonTeam =
                                                value ?? 'ally',
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 120,
                                        child: TextFormField(
                                          initialValue: '$targetPercent',
                                          decoration: const InputDecoration(
                                            labelText: 'Obiettivo PT %',
                                          ),
                                          keyboardType: TextInputType.number,
                                          onChanged: (value) => refresh(
                                            () => targetPercent =
                                                (int.tryParse(value) ?? 100)
                                                    .clamp(0, 1000),
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 120,
                                        child: TextFormField(
                                          initialValue: '$suggestionLevel',
                                          decoration: const InputDecoration(
                                            labelText: 'Livello proposte',
                                          ),
                                          keyboardType: TextInputType.number,
                                          onChanged: (value) => refresh(
                                            () => suggestionLevel =
                                                (int.tryParse(value) ?? 0)
                                                    .clamp(0, 1000),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    'Riferimento $reference PT · ${teams.firstWhere((team) => team.id == 'enemy').name} ${summary.teams['enemy'] ?? 0} PT · Mancano $remaining PT all’obiettivo.',
                                  ),
                                  smallInfoText(
                                    'Proposte ordinate per vicinanza al budget nell’area scelta. La Potenza base è indicativa: equipaggiamento, effetti e personalizzazioni sono inclusi nel riepilogo dopo la creazione. Non garantisce la difficoltà dello scontro.',
                                  ),
                                  if (suggestions.isEmpty)
                                    const Text(
                                      'Nessuna creatura in quest’area. Puoi cambiare il filtro.',
                                    ),
                                  for (final entry in suggestions.take(30))
                                    ListTile(
                                      key: ValueKey(
                                        'fight-creator-suggestion-${entry.id}',
                                      ),
                                      leading: creatureRecognitionPreview(
                                        entry,
                                        canEnlarge: true,
                                      ),
                                      title: Text(entry.nameIt),
                                      subtitle: Text(
                                        'Lv $suggestionLevel · PT base ${suggestedPower(entry)}\n'
                                        '${t('Vedi affinità di specie', 'View species affinities')}  ›',
                                      ),
                                      onTap: busy
                                          ? null
                                          : () => _showSpeciesDialog(
                                              permitted: permitted,
                                              builder: (context) => AlertDialog(
                                                scrollable: true,
                                                title: Text(entry.nameIt),
                                                content: SizedBox(
                                                  width: 440,
                                                  child: _speciesSummary(entry),
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(context),
                                                    child: Text(
                                                      t('Chiudi', 'Close'),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                      trailing: IconButton(
                                        tooltip:
                                            'Imposta quantità, livello e statistiche',
                                        icon: const Icon(Icons.add),
                                        onPressed: busy
                                            ? null
                                            : () async {
                                                if (!permitted()) return;
                                                final before = schedePersonaggio
                                                    .map(
                                                      (sheet) =>
                                                          '${sheet['sheetTag']}',
                                                    )
                                                    .toSet();
                                                final previous = (
                                                  quickSheetNameController.text,
                                                  quickSheetDescriptionController
                                                      .text,
                                                  quickSheetCountController
                                                      .text,
                                                  quickSheetAddToInitiative,
                                                );
                                                refresh(() => busy = true);
                                                quickSheetAddToInitiative =
                                                    false;
                                                try {
                                                  await showMonsterBookQuickSpawnDialog(
                                                    entry,
                                                    forFightCreator: true,
                                                    initialLevel:
                                                        suggestionLevel,
                                                  );
                                                  if (!permitted()) return;
                                                  for (
                                                    var index = 0;
                                                    index <
                                                        schedePersonaggio
                                                            .length;
                                                    index++
                                                  ) {
                                                    final tag = sheetTagAt(
                                                      index,
                                                    );
                                                    if (!before.contains(tag)) {
                                                      assignments[tag] =
                                                          sheetSideAt(index);
                                                    }
                                                  }
                                                  status =
                                                      'Le schede create restano salvate anche se chiudi la bozza.';
                                                } finally {
                                                  if (mounted) {
                                                    quickSheetNameController
                                                            .text =
                                                        previous.$1;
                                                    quickSheetDescriptionController
                                                            .text =
                                                        previous.$2;
                                                    quickSheetCountController
                                                            .text =
                                                        previous.$3;
                                                    quickSheetAddToInitiative =
                                                        previous.$4;
                                                  }
                                                  if (dialogContext.mounted &&
                                                      permitted()) {
                                                    refresh(() => busy = false);
                                                  }
                                                }
                                              },
                                      ),
                                    ),
                                  if (suggestions.length > 30)
                                    const Text(
                                      'Prime 30 proposte: usa la ricerca per le altre.',
                                    ),
                                ],
                              )
                            : ListView(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: teamName,
                                          decoration: InputDecoration(
                                            labelText: 'Nuova squadra',
                                            errorText: teamError,
                                          ),
                                          onChanged: (_) {
                                            if (teamError != null) {
                                              refresh(() => teamError = null);
                                            }
                                          },
                                          maxLength: 40,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.group_add),
                                        tooltip: 'Aggiungi squadra',
                                        onPressed: busy ? null : addTeam,
                                      ),
                                    ],
                                  ),
                                  CheckboxListTile(
                                    value: includeGuardians,
                                    title: const Text(
                                      'Includi i guardiani disponibili dei partecipanti',
                                    ),
                                    subtitle: const Text(
                                      'Sono conteggiati singolarmente e seguono la squadra del proprietario. Quelli già impegnati in altri scontri non vengono aggiunti.',
                                    ),
                                    onChanged: busy
                                        ? null
                                        : (value) => refresh(
                                            () => includeGuardians =
                                                value == true,
                                          ),
                                  ),
                                  for (final entry in frozen.entries)
                                    if (query.isEmpty ||
                                        oculumNormalizeText(
                                          '${entry.value['nome']}',
                                        ).contains(query)) ...[
                                      _frozenCreatorTile(
                                        entry.key,
                                        entry.value,
                                        teams,
                                        assignments[entry.key],
                                        busy,
                                        (id) => refresh(() {
                                          if (id == null) {
                                            assignments.remove(entry.key);
                                            frozen.remove(entry.key);
                                          } else {
                                            assignments[entry.key] = id;
                                          }
                                        }),
                                      ),
                                      _creatorSpecies(entry.value, entry.key),
                                    ],
                                  for (final index in visible) ...[
                                    CheckboxListTile(
                                      key: ValueKey(
                                        'fight-creator-sheet-${sheetTagAt(index)}',
                                      ),
                                      value: assignments.containsKey(
                                        sheetTagAt(index),
                                      ),
                                      title: Text(
                                        '${nomeSchedaPersonaggio(index)} · ${scoutTotalPowerAt(index)} PT',
                                      ),
                                      subtitle: Text(
                                        '${tipoSchedaPersonaggio(index)} · Lv ${sheetCriticalLevelAt(index)} · Gr ${sheetIntValueAt(index, 'grado')}\n'
                                        '${[
                                          for (final key in ['resilienza', 'volonta', 'materia', 'oculum']) '${key.toUpperCase()}: ${index == schedaCorrente ? switch (key) {
                                                    'resilienza' => resilienzaTotale(),
                                                    'volonta' => volontaTotale(),
                                                    'materia' => materiaTotale(),
                                                    _ => oculumTotale(),
                                                  } : readIntValue(schedePersonaggio[index]['derived${key[0].toUpperCase()}${key.substring(1)}Total'], fallback: sheetIntValueAt(index, key))}',
                                        ].join(' · ')}',
                                      ),
                                      onChanged: busy
                                          ? null
                                          : (value) => refresh(() {
                                              final tag = sheetTagAt(index);
                                              if (value == true) {
                                                assignments[tag] = sheetSideAt(
                                                  index,
                                                );
                                              } else {
                                                assignments.remove(tag);
                                                references.remove(tag);
                                              }
                                            }),
                                    ),
                                    if (assignments.containsKey(
                                          sheetTagAt(index),
                                        ) &&
                                        !sheetIdentityForgotten(index))
                                      _creatorSpecies(
                                        schedePersonaggio[index],
                                        sheetTagAt(index),
                                      ),
                                    if (assignments.containsKey(
                                      sheetTagAt(index),
                                    ))
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        child: DropdownButtonFormField<String>(
                                          key: ValueKey(
                                            'creator-team-${sheetTagAt(index)}',
                                          ),
                                          initialValue:
                                              assignments[sheetTagAt(index)],
                                          isExpanded: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Squadra',
                                          ),
                                          items: [
                                            for (final team in teams)
                                              DropdownMenuItem(
                                                value: team.id,
                                                child: Text(
                                                  team.name,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                          ],
                                          onChanged: busy
                                              ? null
                                              : (value) => refresh(
                                                  () =>
                                                      assignments[sheetTagAt(
                                                            index,
                                                          )] =
                                                          value!,
                                                ),
                                        ),
                                      ),
                                  ],
                                  for (final pawn in guardians)
                                    ListTile(
                                      leading: const Icon(Icons.shield),
                                      title: Text(
                                        '${pawn.displayName} · ${oculumScoutPower(pawn.level, pawn.stats.values, grade: pawn.grade)} PT',
                                      ),
                                      subtitle: Text(
                                        'Guardiano · ${teams.firstWhere((team) => team.id == assignments[pawn.ownerTag]).name}',
                                      ),
                                    ),
                                ],
                              ),
                      ),
                      if (status.isNotEmpty) Text(status),
                      if (trainingMode)
                        smallInfoText(
                          'Stanza separata: Danni non letali; EXP alla chiusura o fuga. Bonus: +150 una volta per Riposo Lungo e +100 con Difesa entro 6 dai Danni.',
                        ),
                      smallInfoText(
                        'La bozza resta privata, anche dopo la preparazione. In Turnistica usa “Pubblica Fight” per condividerla.',
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: busy ? null : () => Navigator.pop(dialogContext),
                    child: const Text('Chiudi'),
                  ),
                  FilledButton(
                    key: const ValueKey('fight-creator-prepare'),
                    // Enabling the action must not spend the surface reveal
                    // transition blending its disabled and active text colors.
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      animationDuration: Duration.zero,
                    ),
                    onPressed: busy || blocked || assignments.isEmpty
                        ? null
                        : () {
                            if (!permitted()) return;
                            if (planId == null &&
                                !validVentusDraft(assignments)) {
                              refresh(() => status = _ventusSoloMessage);
                              return;
                            }
                            refresh(() => busy = true);
                            final prepared = planId != null
                                ? _prepareArchivedFight(
                                    snapshot(planId!, name.text),
                                    scope,
                                    guardians.map((pawn) => pawn.id).toSet(),
                                  )
                                : prepareFightCreatorEncounter(
                                    scope: scope,
                                    name: name.text,
                                    assignments: Map.of(assignments),
                                    teams: List.of(teams),
                                    guardianIds: guardians
                                        .map((pawn) => pawn.id)
                                        .toSet(),
                                    trainingMode: trainingMode,
                                    field: chosenField(),
                                    preserveRoster: true,
                                  );
                            if (prepared) {
                              Navigator.pop(dialogContext);
                            } else {
                              refresh(() {
                                busy = false;
                                status =
                                    'Le schede o i permessi sono cambiati. Ricontrolla la selezione.';
                              });
                            }
                          },
                    child: Text(
                      trainingMode ? 'Prepara allenamento' : 'Prepara scontro',
                    ),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      closing = true;
      permissionWatch.cancel();
      name.dispose();
      search.dispose();
      teamName.dispose();
    }
  }
}
