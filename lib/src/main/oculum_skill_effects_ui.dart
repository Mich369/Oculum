part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member

extension _OculumSkillEffectsUi on _OculumHomePageState {
  Iterable<TitleExtraSkillEntry> _titleAdditionalSkills(OculumTitle title) => {
    ...title.skillExtra,
    ?title.openSkillConfig,
    for (final open in title.openExtra) ?open.openSkillConfig,
  };

  OculumAbilityCooldown corruptionSkillCooldown(CharacterSkill skill) {
    skill.ensureForms();
    return skill.forme.first.cooldownStrutturato ??= OculumAbilityCooldown(
      amount: max(
        0,
        readIntValue(skill.scrollData['cooldownTurns'], fallback: 2),
      ),
      startsReady: false,
    );
  }

  Iterable<({String name, OculumAbilityCooldown cooldown})>
  namedStructuredCooldowns() sync* {
    for (final skill in skills) {
      skill.ensureForms();
      if (oculumIsCorruptionMastery(skill)) corruptionSkillCooldown(skill);
      for (final (i, form) in skill.forme.indexed) {
        if (form.cooldownStrutturato case final cooldown?) {
          yield (name: '${skill.nome} · ${i + 1}', cooldown: cooldown);
        }
      }
    }
    for (final title in {...titoli, ...trattiRazziali}) {
      if (title.skillCooldown case final cooldown?) {
        yield (name: title.nome, cooldown: cooldown);
      }
      for (final extra in _titleAdditionalSkills(title)) {
        if (extra.cooldown case final cooldown?) {
          yield (name: '${title.nome} · ${extra.nome}', cooldown: cooldown);
        }
      }
    }
    for (final item in inventario) {
      for (final (i, form) in [
        ...?item.ability?.forme,
        ...item.materialAbilities.expand((s) => s.forme),
        ...oculumItemTitleAbilities(item).expand((s) => s.forme),
      ].indexed) {
        if (form.cooldownStrutturato case final cooldown?) {
          yield (name: '${item.nome} · ${i + 1}', cooldown: cooldown);
        }
      }
    }
    for (final art in arti) {
      for (final page in art.riteGrimoire?._pages ?? const <_RitePage?>[]) {
        if (page?.copy case final copy?) {
          yield (name: '${art.nome} / ${copy.title}', cooldown: copy.cooldown);
        }
      }
      for (final skill in art.skills) {
        for (final (i, cooldown) in skill.cooldownPerLivello.indexed) {
          yield (
            name: '${art.nome} / ${skill.nome} · ${i + 1}',
            cooldown: cooldown,
          );
        }
      }
      for (final (i, cooldown) in [
        art.openDescriptionCooldown,
        art.openSkillCooldown,
        art.openBuffCooldown,
      ].indexed) {
        if (cooldown != null) {
          yield (name: '${art.nome} · Open ${i + 1}', cooldown: cooldown);
        }
      }
    }
  }

  void synchronizeFightStartCooldowns() {
    if (!currentCombatIsActive()) return;
    final group = realtimeService?.isConnected == true && !realtimeIsMasterRole
        ? realtimeVisibleInitiativeSnapshot
        : masterInitiativeGroups
              .where((group) => group['id'] == selectedMasterInitiativeGroupId)
              .firstOrNull;
    final key =
        '$permissionScope:$onlineCombatEncounterId:${readIntValue(group?['completedFightCount'])}';
    synchronizeIdentityCombat(key);
    if (planarState['posteaImmuneCondition'] != null) {
      planarState['posteaImmunityWaitingFight'] = false;
    }
    var changed = false;
    for (final entry in namedStructuredCooldowns()) {
      changed = entry.cooldown.enterCombat(key) || changed;
    }
    if (changed) programmaSalvataggio(invalidateCaches: false);
  }

  Future<void> showFightStartPreparations() async {
    if (currentCombatIsActive()) return;
    final entries = namedStructuredCooldowns()
        .where(
          (entry) =>
              !entry.cooldown.startsReady &&
              oculumTurnUnit(entry.cooldown.unit) == 'turni' &&
              entry.cooldown.amount > 0,
        )
        .toList();
    final ticks = Stream<int>.periodic(const Duration(seconds: 1), (i) => i);
    await showDialog<void>(
      context: context,
      builder: (dialog) => StreamBuilder<int>(
        stream: ticks,
        builder: (_, _) => StatefulBuilder(
          builder: (_, update) => AlertDialog(
            title: const Text('Preparazione · ricariche iniziali'),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Fuori battaglia: 6 secondi per turno di attesa. La preparazione resta salvata anche chiudendo la pagina.',
                    ),
                    for (final entry in entries)
                      ListTile(
                        title: Text(entry.name),
                        subtitle: Text(
                          entry.cooldown.outsideReadyAt == null
                              ? '${entry.cooldown.amount * 6} secondi · da preparare'
                              : entry.cooldown.ready
                              ? 'Pronta'
                              : '${entry.cooldown.secondsRemaining()} secondi',
                        ),
                        trailing: entry.cooldown.outsideReadyAt != null
                            ? null
                            : IconButton(
                                tooltip: 'Prepara',
                                icon: const Icon(Icons.hourglass_top),
                                onPressed: () {
                                  if (currentCombatIsActive()) return;
                                  update(
                                    () => entry.cooldown.prepareOutsideCombat(),
                                  );
                                  programmaSalvataggio(invalidateCaches: false);
                                },
                              ),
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
        ),
      ),
    );
  }

  bool tickStructuredAbilityCooldowns(String unit, {bool scheduleSave = true}) {
    var changed = false;
    if (oculumTurnUnit(unit) == 'turni') {
      tickMonsterPassiveHealing();
      for (var artIndex = 0; artIndex < arti.length; artIndex++) {
        final art = arti[artIndex];
        for (var skillIndex = 0; skillIndex < art.skills.length; skillIndex++) {
          final skill = art.skills[skillIndex];
          if (skill.livello <= 0 ||
              skill.activeTurnsRemaining <= 0 ||
              skill
                  .tipoPerLivello(skill.livello)
                  .toLowerCase()
                  .contains('passiv')) {
            continue;
          }
          skill.activeTurnsRemaining--;
          changed = true;
          if (skill.activeTurnsRemaining == 0) {
            unawaited(
              impostaLivelloSkillArt(
                artIndex: artIndex,
                skillIndex: skillIndex,
                nuovoLivello: 0,
              ),
            );
            aggiungiLog(
              '${art.nome} / ${skill.nome}: durata di 6 turni terminata, Skill disattivata (livello 0).',
            );
          } else {
            notifyArtSkillLevelChanged(artIndex, skillIndex);
            scheduleArtSkillLevelSave(artIndex, skillIndex);
          }
        }
      }
    }
    for (final skill in skills) {
      skill.ensureForms();
      for (final form in skill.forme) {
        changed = (form.cooldownStrutturato?.tick(unit) ?? false) || changed;
      }
    }
    for (final title in {...titoli, ...trattiRazziali}) {
      changed = (title.skillCooldown?.tick(unit) ?? false) || changed;
      for (final extra in _titleAdditionalSkills(title)) {
        changed = (extra.cooldown?.tick(unit) ?? false) || changed;
      }
    }
    for (final item in inventario) {
      for (final form in [
        ...?item.ability?.forme,
        ...item.materialAbilities.expand((s) => s.forme),
        ...oculumItemTitleAbilities(item).expand((s) => s.forme),
      ]) {
        changed = (form.cooldownStrutturato?.tick(unit) ?? false) || changed;
      }
      if (item.craftData['jumpAbility'] is Map) {
        final jump = CharacterSkill.fromJson(
          Map<String, dynamic>.from(item.craftData['jumpAbility'] as Map),
        );
        for (final form in jump.forme) {
          changed = (form.cooldownStrutturato?.tick(unit) ?? false) || changed;
        }
        item.craftData['jumpAbility'] = jump.toJson();
      }
    }
    for (final art in arti) {
      for (final page in art.riteGrimoire?._pages ?? const <_RitePage?>[]) {
        changed = (page?.copy?.cooldown.tick(unit) ?? false) || changed;
      }
      for (final skill in art.skills) {
        for (final cooldown in skill.cooldownPerLivello) {
          changed = cooldown.tick(unit) || changed;
        }
      }
      for (final cooldown in <OculumAbilityCooldown?>[
        art.openDescriptionCooldown,
        art.openSkillCooldown,
        art.openBuffCooldown,
      ]) {
        changed = (cooldown?.tick(unit) ?? false) || changed;
      }
    }
    changed = tickActiveStructuredEffects(unit) || changed;
    if (changed && scheduleSave) programmaSalvataggio(invalidateCaches: false);
    return changed;
  }

  Future<void> showReportedTurnEditor({int? masterTokenIndex}) async {
    final isMasterToken =
        masterTokenIndex != null &&
        masterTokenIndex >= 0 &&
        masterTokenIndex < masterInitiativeTokens.length;
    final current = isMasterToken
        ? max(
            0,
            readIntValue(
              masterInitiativeTokens[masterTokenIndex]['reportedTurn'],
            ),
          )
        : playerReportedTurn;
    final controller = TextEditingController(text: '$current');
    try {
      final result = await showDialog<int>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: backgroundMidColor,
          title: Text(t('Riscrivi turno', 'Rewrite turn')),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: oculumNonNegativeIntegerFormatters,
            decoration: fieldDecoration(t('Turno attuale', 'Current turn')),
            onSubmitted: (value) =>
                Navigator.pop(dialogContext, max(0, readIntValue(value))),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.pop(dialogContext, 0),
              icon: const Icon(Icons.restart_alt),
              label: Text(t('Reset', 'Reset')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('Annulla', 'Cancel')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                max(0, readIntValue(controller.text)),
              ),
              child: Text(t('Salva', 'Save')),
            ),
          ],
        ),
      );
      if (result == null || !mounted) return;
      if (isMasterToken) {
        setMasterTokenReportedTurn(masterTokenIndex, result);
      } else {
        setPlayerReportedTurn(result);
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> showAutomaticAshTurnChanceDialog() async {
    final level = max(0, leggiNumero(livelloController));
    final freeTurns = oculumAutomaticAshFreeTurns(level);
    final firstAshTurn = freeTurns + 1;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: backgroundMidColor,
        title: Text(
          t('Cenere dopo il turno $freeTurns', 'Ash after turn $freeTurns'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t(
                'Dal turno $firstAshTurn viene effettuato un controllo percentuale a ogni '
                    'nuovo turno. La probabilita cresce, senza sostituire gli '
                    'altri modi gia esistenti di ottenere Cenere. Ogni 6 livelli '
                    'il personaggio ottiene 2 turni aggiuntivi senza questo controllo.',
                'From turn $firstAshTurn a percentage check runs on every new turn. '
                    'The chance increases without replacing any existing way '
                    'to gain Ash. Every 6 levels the character gains 2 additional '
                    'turns without this check.',
              ),
            ),
            const SizedBox(height: 12),
            const Text('Facile: 5% + 5% per turno, massimo 50%'),
            const Text('Normale: 10% + 7% per turno, massimo 70%'),
            const Text('Difficile: 15% + 10% per turno, massimo 90%'),
            const Text('Oculum: 20% + 12% per turno, massimo 100%'),
            const SizedBox(height: 10),
            Text(
              t(
                'Sotto stress: +15 punti percentuali (massimo 100%).',
                'Under stress: +15 percentage points (maximum 100%).',
              ),
              style: const TextStyle(
                color: Colors.orangeAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              t(
                'Soglie Vita e probabilita base',
                'Life thresholds and base chances',
              ),
              style: TextStyle(
                color: tertiaryColor,
                fontWeight: FontWeight.w900,
              ),
            ),
            const Text(
              '75% HP: Facile 5%, Normale 10%, Difficile 20%, Oculum 30%',
            ),
            const Text(
              '50% HP: Facile 15%, Normale 20%, Difficile 30%, Oculum 40%',
            ),
            const Text(
              '25% HP: Facile 25%, Normale 30%, Difficile 40%, Oculum 50%',
            ),
            const Text(
              '0% HP: Facile 35%, Normale 40%, Difficile 50%, Oculum 60%',
            ),
            const SizedBox(height: 8),
            Text(t('Rottura Integrita Art: 50%.', 'Art Integrity break: 50%.')),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('Chiudi', 'Close')),
          ),
        ],
      ),
    );
  }

  Widget reportedTurnCard({int? masterTokenIndex, bool compact = false}) {
    final isMasterToken =
        masterTokenIndex != null &&
        masterTokenIndex >= 0 &&
        masterTokenIndex < masterInitiativeTokens.length;
    final current = isMasterToken
        ? max(
            0,
            readIntValue(
              masterInitiativeTokens[masterTokenIndex]['reportedTurn'],
            ),
          )
        : playerReportedTurn;

    void setValue(int value) {
      if (isMasterToken) {
        setMasterTokenReportedTurn(masterTokenIndex, value);
      } else {
        setPlayerReportedTurn(value);
      }
    }

    return GestureDetector(
      onLongPress: () =>
          unawaited(showReportedTurnEditor(masterTokenIndex: masterTokenIndex)),
      onSecondaryTap: () =>
          unawaited(showReportedTurnEditor(masterTokenIndex: masterTokenIndex)),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: tertiaryColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: tertiaryColor.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            IconButton(
              tooltip: t('Diminuisci turno', 'Decrease turn'),
              visualDensity: VisualDensity.compact,
              onPressed: current > 0 ? () => setValue(current - 1) : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            if (!compact)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      '${t('Turno riportato', 'Reported turn')}: $current',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${t('Turno seguente', 'Next turn')}: ${current + 1}',
                      style: TextStyle(
                        color: tertiaryColor,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      t(
                        'Pressione continua o click destro per reset/riscrittura',
                        'Long press or right click to reset/rewrite',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 10,
                      ),
                    ),
                    if (!isMasterToken)
                      TextButton.icon(
                        onPressed: () =>
                            unawaited(showAutomaticAshTurnChanceDialog()),
                        icon: const Icon(Icons.local_fire_department, size: 16),
                        label: Text(
                          current <
                                  oculumAutomaticAshFreeTurns(
                                    max(0, leggiNumero(livelloController)),
                                  )
                              ? t(
                                  'Cenere % dal turno ${oculumAutomaticAshFreeTurns(max(0, leggiNumero(livelloController))) + 1}',
                                  'Ash % from turn ${oculumAutomaticAshFreeTurns(max(0, leggiNumero(livelloController))) + 1}',
                                )
                              : '${t('Cenere turno seguente', 'Next-turn Ash')}: '
                                    '${oculumAutomaticAshChancePercent(turn: current + 1, difficulty: campaignDifficulty, level: max(0, leggiNumero(livelloController)), underStress: sottoStress)}%',
                        ),
                      ),
                  ],
                ),
              )
            else
              Flexible(
                child: Text(
                  '${t('Turno', 'Turn')} $current → ${current + 1}',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    color: tertiaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            IconButton(
              tooltip: t('Aumenta turno', 'Increase turn'),
              visualDensity: VisualDensity.compact,
              onPressed: () => setValue(current + 1),
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
      ),
    );
  }

  void setStoredCampaignTokenReportedTurn(
    int campaignIndex,
    int tokenIndex,
    int value,
  ) {
    if (campaignIndex < 0 || campaignIndex >= campagneOculum.length) return;
    final campaign = campagneOculum[campaignIndex];
    final rawTokens = campaign['masterInitiativeTokens'];
    if (rawTokens is! List ||
        tokenIndex < 0 ||
        tokenIndex >= rawTokens.length ||
        rawTokens[tokenIndex] is! Map) {
      return;
    }
    final safe = max(0, value);
    final token = Map<String, dynamic>.from(rawTokens[tokenIndex] as Map);
    token['reportedTurn'] = safe;
    token['updatedAt'] = DateTime.now().toIso8601String();
    setState(() {
      final updatedTokens = rawTokens
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: true);
      if (tokenIndex >= updatedTokens.length) return;
      updatedTokens[tokenIndex] = token;
      campaign['masterInitiativeTokens'] = updatedTokens;
      campaign['updatedAt'] = DateTime.now().toIso8601String();
    });
    programmaSalvataggio(invalidateCaches: false);
  }

  Widget masterAllBattlesTurnDashboard() {
    final campaigns = <Map<String, dynamic>>[
      for (final campaign in campagneOculum)
        Map<String, dynamic>.from(campaign),
    ];
    final activeIndex = campaigns.indexWhere(
      (campaign) => '${campaign['id'] ?? ''}' == activeCampaignId,
    );
    // This view only needs turn data. Avoid copying every sheet, diary and
    // portrait in the active campaign on each HP/turn update.
    final activeSnapshot = <String, dynamic>{
      'id': activeCampaignId,
      'name': campaignNameController.text,
      'masterInitiativeTokens': masterInitiativeTokens,
    };
    if (activeIndex >= 0) {
      campaigns[activeIndex] = activeSnapshot;
    } else {
      campaigns.add(activeSnapshot);
    }

    return ExpansionTile(
      initiallyExpanded: true,
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      leading: Icon(Icons.dashboard_customize, color: tertiaryColor),
      title: Text(
        t(
          'Turni riportati - tutte le battaglie',
          'Reported turns - all battles',
        ),
        style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.w900),
      ),
      subtitle: Text(
        t(
          'Il Master vede e gestisce il turno di ogni player in ogni campagna.',
          'The Master sees and manages every player turn in every campaign.',
        ),
      ),
      children: [
        for (final campaign in campaigns)
          Builder(
            builder: (context) {
              final campaignId = '${campaign['id'] ?? ''}';
              final isActive = campaignId == activeCampaignId;
              final rawTokens = campaign['masterInitiativeTokens'];
              final tokens = (rawTokens is List ? rawTokens : const [])
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .where(
                    (token) =>
                        '${token['type'] ?? ''}'.toLowerCase() == 'player' ||
                        '${token['sheetTag'] ?? ''}'.trim().isNotEmpty,
                  )
                  .toList(growable: false);
              final storedCampaignIndex = campagneOculum.indexWhere(
                (item) => '${item['id'] ?? ''}' == campaignId,
              );

              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: isActive
                      ? tertiaryColor.withValues(alpha: 0.1)
                      : Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: isActive
                        ? tertiaryColor
                        : Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${campaign['name'] ?? t('Campagna', 'Campaign')}${isActive ? ' (${t('attiva', 'active')})' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (tokens.isEmpty)
                      smallInfoText(
                        t(
                          'Nessun player nella turnistica salvata.',
                          'No player in the saved turn tracker.',
                        ),
                      ),
                    if (tokens.isNotEmpty)
                      SizedBox(
                        height: min(320.0, tokens.length * 48.0),
                        child: ListView.builder(
                          key: PageStorageKey('reported_turns_$campaignId'),
                          primary: false,
                          itemExtent: 48,
                          addAutomaticKeepAlives: false,
                          itemCount: tokens.length,
                          itemBuilder: (context, tokenIndex) {
                            final token = tokens[tokenIndex];
                            final current = max(
                              0,
                              readIntValue(token['reportedTurn']),
                            );
                            final liveIndex = isActive
                                ? masterInitiativeTokens.indexWhere(
                                    (item) =>
                                        '${item['id'] ?? ''}' ==
                                            '${token['id'] ?? ''}' ||
                                        ('${token['sheetTag'] ?? ''}'
                                                .trim()
                                                .isNotEmpty &&
                                            '${item['sheetTag'] ?? ''}' ==
                                                '${token['sheetTag'] ?? ''}'),
                                  )
                                : -1;
                            void update(int value) {
                              if (isActive && liveIndex >= 0) {
                                setMasterTokenReportedTurn(liveIndex, value);
                              } else if (storedCampaignIndex >= 0) {
                                final storedRaw =
                                    campagneOculum[storedCampaignIndex]['masterInitiativeTokens'];
                                final storedTokens = storedRaw is List
                                    ? storedRaw
                                    : const [];
                                final storedIndex = storedTokens.indexWhere(
                                  (item) =>
                                      item is Map &&
                                      ('${item['id'] ?? ''}' ==
                                              '${token['id'] ?? ''}' ||
                                          ('${token['sheetTag'] ?? ''}'
                                                  .trim()
                                                  .isNotEmpty &&
                                              '${item['sheetTag'] ?? ''}' ==
                                                  '${token['sheetTag'] ?? ''}')),
                                );
                                setStoredCampaignTokenReportedTurn(
                                  storedCampaignIndex,
                                  storedIndex,
                                  value,
                                );
                              }
                            }

                            return Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${token['name'] ?? 'Player'}: ${t('turno', 'turn')} $current - ${t('seguente', 'next')} ${current + 1}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: current > 0
                                      ? () => update(current - 1)
                                      : null,
                                  icon: const Icon(Icons.remove),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => update(current + 1),
                                  icon: const Icon(Icons.add),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  List<String> commandSuggestionsForText(String text) {
    final cursorText = text;
    final atIndex = cursorText.lastIndexOf('@');
    if (atIndex < 0) return const <String>[];
    final fragment = cursorText.substring(atIndex);
    if (fragment.contains(RegExp(r'[\s+\-*/=]'))) {
      return const <String>[];
    }
    final query = oculumNormalizeText(fragment).replaceAll('@', '');
    final dynamic = <String>[
      for (final stat in hiddenEyeStats.where((item) => item.unlocked))
        '@${stat.nome.trim().isEmpty ? stat.id : stat.nome.trim()}',
    ];
    final candidates = <String>{
      ...oculumCommandAutocompleteLabels,
      ...dynamic,
      '@OculumSpeso',
    };
    return candidates
        .where(
          (value) =>
              query.isEmpty ||
              oculumNormalizeText(value).replaceAll('@', '').startsWith(query),
        )
        .take(8)
        .toList(growable: false);
  }

  String commandNaturalPreview(String text) {
    if (!text.contains('@')) {
      return '';
    }
    final parsed = parseQuickCommandsDetailed(text);
    final invalid = parsed.where((command) => !command.valid).toList();
    if (invalid.isNotEmpty) {
      final error = invalid.first.error
          .replaceFirst('FormatException: ', '')
          .trim();
      return t(
        '! Parte non valida: $error Esempio corretto: @Danni+3',
        '! Invalid part: $error Correct example: @Danni+3',
      );
    }
    if (parsed.isEmpty) {
      return t(
        '! Comando non riconosciuto. Controlla il nome e usa una forma come @Difesa+2.',
        '! Command not recognized. Check its name and use a form such as @Difesa+2.',
      );
    }
    String describe(OculumFormulaCommand command) {
      final label = switch (command.key) {
        'danni' => t('Danno', 'Damage'),
        'difesa' => t('Difesa', 'Defense'),
        'hp' => t('Vita massima', 'Maximum Life'),
        'hp_temp' => t('HP temporanei', 'Temporary HP'),
        'scudo' => t('Scudo', 'Shield'),
        'oculum_spent' => t('Oculum speso', 'Spent Oculum'),
        'reazione' => t('Reazioni', 'Reactions'),
        'reazione_veloce' => t('Reazioni rapide', 'Quick reactions'),
        _ => command.key.replaceAll('_', ' '),
      };
      final sign = command.value >= 0 ? '+' : '';
      final trigger = command.triggerRaw.trim().isEmpty
          ? ''
          : ' (${command.triggerRaw})';
      return '$label $sign${command.value}$trigger';
    }

    return '${t('Anteprima', 'Preview')}: '
        '${parsed.take(4).map(describe).join(' · ')}';
  }

  Future<String?> showCommandManualInsertDialog(String currentText) async {
    final dynamicSubtraits = hiddenEyeStats
        .where((item) => item.unlocked)
        .map((item) => item.nome.trim().isEmpty ? item.id : item.nome.trim())
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    final dynamicSubtrait = dynamicSubtraits.isEmpty
        ? null
        : dynamicSubtraits.first;
    final entries =
        <
          ({
            String category,
            String name,
            String syntax,
            String example,
            String result,
            String limits,
          })
        >[
          (
            category: t('Più usati', 'Most used'),
            name: t('Aumento danno', 'Increase damage'),
            syntax: '@Danni+Valore',
            example: '@Danni+3',
            result: t('Aumenta il danno di 3.', 'Increases damage by 3.'),
            limits: t(
              'Utilizzabile nei campi che supportano @.',
              'Available in fields that support @.',
            ),
          ),
          (
            category: t('Più usati', 'Most used'),
            name: t('Aumento difesa', 'Increase defense'),
            syntax: '@Difesa+Valore',
            example: '@Difesa+2',
            result: t('Aumenta la Difesa di 2.', 'Increases Defense by 2.'),
            limits: t(
              'Può essere seguito da un tipo, per esempio Cenere.',
              'It may be followed by a type, for example Ash.',
            ),
          ),
          (
            category: t('Risorse', 'Resources'),
            name: t('Vita e HP temporanei', 'Life and temporary HP'),
            syntax: '@HP+Valore / @HPTemp+Valore',
            example: '@HPTemp+5',
            result: t('Aggiunge 5 HP temporanei.', 'Adds 5 temporary HP.'),
            limits: t(
              'Il limite degli HP temporanei resta quello del gioco.',
              'The temporary HP game limit still applies.',
            ),
          ),
          (
            category: t('Risorse', 'Resources'),
            name: t('Oculum speso', 'Spent Oculum'),
            syntax: '@OculumSpeso+Valore',
            example: '@OculumSpeso+5',
            result: t(
              'Aggiunge 5 al conteggio usato dai trigger OculumSpeso.',
              'Adds 5 to the counter used by OculumSpeso triggers.',
            ),
            limits: t(
              'Non aumenta l’Oculum disponibile.',
              'It does not increase available Oculum.',
            ),
          ),
          (
            category: t('Statistiche', 'Stats'),
            name: t('Modifica statistica', 'Change stat'),
            syntax: '@NomeStatistica±Valore',
            example: '@Volonta+2',
            result: t('Aumenta Volontà di 2.', 'Increases Will by 2.'),
            limits: t(
              'Usa nomi realmente presenti nel parser.',
              'Use names actually supported by the parser.',
            ),
          ),
          (
            category: t('Skill / Art / Open', 'Skill / Art / Open'),
            name: t(
              'Risorse immesse nella singola attivazione',
              'Resources spent in this activation',
            ),
            syntax:
                'OculumImmesso, OculumSkill, ResilienzaSkill, VolontaSkill, MateriaSkill',
            example: 'OculumImmesso*2+3',
            result: t(
              'Nella formula di un effetto strutturato usa la risorsa spesa proprio in quella Skill, Art o Open.',
              'In a structured-effect formula, uses the resource spent in that exact Skill, Art, or Open.',
            ),
            limits: t(
              'StatsSkill somma le quattro risorse spese; @StatsSkill+1 applica invece il comando rapido a tutte le quattro statistiche.',
              'StatsSkill sums the four spent resources; @StatsSkill+1 instead applies the quick command to all four main stats.',
            ),
          ),
          if (dynamicSubtrait != null)
            (
              category: t('Sottotratti', 'Subtraits'),
              name: t('Modifica sottotratto', 'Change subtrait'),
              syntax: '@NomeSottotratto±Valore',
              example: '@$dynamicSubtrait+1',
              result: t(
                'Aumenta il sottotratto $dynamicSubtrait di 1.',
                'Increases the $dynamicSubtrait subtrait by 1.',
              ),
              limits: t(
                'I sottotratti non diventano risorse consumabili.',
                'Subtraits do not become consumable resources.',
              ),
            ),
          (
            category: t('Tiri', 'Rolls'),
            name: t('Bonus ai tiri statistica', 'Stat roll bonus'),
            syntax: '@TiroStats±Valore',
            example: '@TiroStats+1',
            result: t(
              'Aggiunge 1 ai tiri delle statistiche.',
              'Adds 1 to stat rolls.',
            ),
            limits: t(
              'Non modifica direttamente il valore base.',
              'Does not directly change the base value.',
            ),
          ),
          (
            category: t('Trigger', 'Triggers'),
            name: t('Ogni Oculum speso', 'Per Oculum spent'),
            syntax: '@Effetto+Valore ogni N OculumSpeso',
            example: '@Danni+2 ogni 1 OculumSpeso',
            result: t(
              'Aggiunge 2 Danni per ogni Oculum speso.',
              'Adds 2 Damage for every Oculum spent.',
            ),
            limits: t(
              'Il conteggio usa la raccolta corrente.',
              'The count uses the current tracked total.',
            ),
          ),
          (
            category: t('Trigger', 'Triggers'),
            name: t('Quando colpisci', 'On hit'),
            syntax: '@Effetto+Valore OnHit',
            example: '@Danni+2 OnHit',
            result: t(
              'Applica il bonus quando il trigger OnHit è attivo.',
              'Applies the bonus while the OnHit trigger is active.',
            ),
            limits: t(
              'Disponibile nei testi rapidi calcolabili.',
              'Available in calculable quick-command text.',
            ),
          ),
          (
            category: t('Formule', 'Formulas'),
            name: t('Moltiplicazione', 'Multiplication'),
            syntax: '@Statistica+Variabile*Moltiplicatore',
            example: '@Danni+Volonta*2',
            result: t(
              'Somma al Danno due volte la Volontà attuale.',
              'Adds twice the current Will to Damage.',
            ),
            limits: t(
              'Usa *; moltiplicazioni e divisioni vengono calcolate prima di somme e sottrazioni.',
              'Use *; multiplication and division are evaluated before addition and subtraction.',
            ),
          ),
          (
            category: t('Formule', 'Formulas'),
            name: t('Divisione', 'Division'),
            syntax: '@Statistica+Variabile/Divisore',
            example: '@Difesa+Resilienza/2',
            result: t(
              'Somma metà Resilienza alla Difesa.',
              'Adds half Resilience to Defense.',
            ),
            limits: t(
              'Il divisore non può essere zero. I risultati vengono arrotondati con le regole del parser.',
              'The divisor cannot be zero. Results follow parser rounding rules.',
            ),
          ),
          (
            category: t('Formule', 'Formulas'),
            name: t('Percentuale di una statistica', 'Percentage of a stat'),
            syntax: '@Statistica+Percentuale%Variabile',
            example: '@Oculum+25%Materia',
            result: t(
              'Somma il 25% della Materia all’Oculum.',
              'Adds 25% of Materia to Oculum.',
            ),
            limits: t(
              'La statistica usata come base deve essere riconosciuta.',
              'The stat used as the base must be recognized.',
            ),
          ),
          (
            category: t('Formule', 'Formulas'),
            name: t('Percentuale sul bersaglio', 'Percentage of target'),
            syntax: '@Statistica±Percentuale%',
            example: '@Danni+25%',
            result: t(
              'Aumenta il Danno del 25% del suo valore di riferimento.',
              'Increases Damage by 25% of its reference value.',
            ),
            limits: t(
              'Se non esiste una base valida, il comando viene mostrato come errore e non applicato.',
              'If no valid base exists, the command is shown as an error and is not applied.',
            ),
          ),
          (
            category: t('Formule', 'Formulas'),
            name: t('Frazioni', 'Fractions'),
            syntax: '@Statistica±1/2Variabile',
            example: '@Materia-1/3Volonta',
            result: t(
              'Sottrae un terzo della Volontà dalla Materia.',
              'Subtracts one third of Will from Materia.',
            ),
            limits: t(
              'Sono accettate anche le frazioni ⅓, ¼, ½ e ¾.',
              'The fractions ⅓, ¼, ½ and ¾ are also accepted.',
            ),
          ),
          (
            category: t('Formule', 'Formulas'),
            name: t('Più comandi insieme', 'Multiple commands'),
            syntax: '@Comando1... @Comando2...',
            example: '@Danni+3, @Difesa+2; @Materia-1',
            result: t(
              'Valuta ogni comando separatamente.',
              'Evaluates every command separately.',
            ),
            limits: t(
              'Puoi separarli con spazio, virgola, punto e virgola o nuova riga. Ogni comando errato viene segnalato.',
              'Separate them with spaces, commas, semicolons, or new lines. Every invalid command is reported.',
            ),
          ),
          (
            category: t('Trigger', 'Triggers'),
            name: t('Costo che genera un bonus', 'Cost that grants a bonus'),
            syntax: '@Costo-Valore=Effetto+Valore',
            example: '@HP-10=Stats+1',
            result: t(
              'Ogni 10 HP persi aggiunge 1 alle statistiche consentite.',
              'Every 10 HP lost adds 1 to the allowed stats.',
            ),
            limits: t(
              'La statistica consumata non può rigenerare se stessa nello stesso comando.',
              'The spent stat cannot regenerate itself in the same command.',
            ),
          ),
          (
            category: t('Trigger', 'Triggers'),
            name: t(
              'Ogni totale o risorsa spesa',
              'Per total or spent resource',
            ),
            syntax: '@Effetto+Valore ogni N Sorgente',
            example: '@Danni+2 ogni 5 MateriaTotale',
            result: t(
              'Aggiunge 2 Danni per ogni blocco completo di 5 Materia totale.',
              'Adds 2 Damage for every complete block of 5 total Materia.',
            ),
            limits: t(
              'Sono supportate sorgenti totali, attuali e spese riconosciute dal parser.',
              'Parser-recognized total, current, and spent sources are supported.',
            ),
          ),
        ];
    var query = '';
    var category = t('Tutti', 'All');
    final categories = <String>{
      t('Tutti', 'All'),
      for (final entry in entries) entry.category,
    }.toList();
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final filtered = entries.where((entry) {
            final matchesCategory =
                category == t('Tutti', 'All') || entry.category == category;
            final haystack = oculumNormalizeText(
              '${entry.name} ${entry.syntax} ${entry.example} ${entry.result}',
            );
            return matchesCategory &&
                (query.isEmpty ||
                    haystack.contains(oculumNormalizeText(query)));
          }).toList();
          return AlertDialog(
            backgroundColor: backgroundMidColor,
            title: Row(
              children: [
                const Icon(Icons.menu_book_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(t('Manuale dei comandi', 'Command Manual')),
                ),
              ],
            ),
            content: SizedBox(
              width: 680,
              height: 560,
              child: Column(
                children: [
                  TextField(
                    decoration: fieldDecoration(
                      t('Cerca comando', 'Search command'),
                    ).copyWith(prefixIcon: const Icon(Icons.search)),
                    onChanged: (value) =>
                        setDialogState(() => query = value.trim()),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: fieldDecoration(t('Categoria', 'Category')),
                    items: [
                      for (final value in categories)
                        DropdownMenuItem(value: value, child: Text(value)),
                    ],
                    onChanged: (value) => setDialogState(
                      () => category = value ?? categories.first,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final entry = filtered[index];
                        return Card(
                          color: Colors.white.withValues(alpha: 0.045),
                          child: ListTile(
                            title: Text(entry.name),
                            subtitle: Text(
                              '${entry.syntax}\n'
                              '${t('Esempio', 'Example')}: ${entry.example}\n'
                              '${entry.result}\n${entry.limits}',
                            ),
                            isThreeLine: true,
                            trailing: Wrap(
                              spacing: 2,
                              children: [
                                IconButton(
                                  tooltip: t('Copia esempio', 'Copy example'),
                                  onPressed: () => Clipboard.setData(
                                    ClipboardData(text: entry.example),
                                  ),
                                  icon: const Icon(Icons.copy, size: 19),
                                ),
                                IconButton(
                                  tooltip: t(
                                    'Inserisci comando',
                                    'Insert command',
                                  ),
                                  onPressed: () => Navigator.pop(
                                    dialogContext,
                                    entry.example,
                                  ),
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(t('Chiudi', 'Close')),
              ),
            ],
          );
        },
      ),
    );
    if (selected == null || selected.trim().isEmpty) return null;
    final separator =
        currentText.isEmpty || RegExp(r'\s$').hasMatch(currentText) ? '' : ' ';
    return '$currentText$separator${selected.trim()}';
  }

  String structuredEffectTypeLabel(String type) {
    return switch (type) {
      'danno' => t('Danno', 'Damage'),
      'preparazione' => t('Preparazione e rilascio', 'Prepare and release'),
      'planar' => t('Regola speciale creatura', 'Special creature rule'),
      'danno_percentuale' => t('Danni in percentuale', 'Damage percentage'),
      'difesa_percentuale' => t('Difesa in percentuale', 'Defense percentage'),
      'costrutto' => t(
        'Costrutto con Vita propria',
        'Construct with its own HP',
      ),
      'evocazione' => t('Evoca un compagno', 'Summon a companion'),
      'difesa' => t('Difesa', 'Defense'),
      'cura' => t('Cura / rigenerazione', 'Healing / regeneration'),
      'modifica_statistica' => t(
        'Aumento/diminuzione statistica',
        'Stat change',
      ),
      'modifica_sottotratto' => t(
        'Aumento/diminuzione sottotratto',
        'Subtrait change',
      ),
      'tiro_sottotratto' => t('Tiro di sottotratto', 'Subtrait roll'),
      'velocita' => t('Velocità', 'Speed'),
      'forza' => t('Forza', 'Strength'),
      'scudo' => t('Scudo', 'Shield'),
      'hp_temporanei' => t('HP temporanei', 'Temporary HP'),
      'rimuovi_vita' => t('Rimozione Vita', 'Remove Life'),
      'rimuovi_oculum' => t('Rimozione Oculum', 'Remove Oculum'),
      'rimuovi_azioni' => t('Rimozione azioni', 'Remove actions'),
      'rimuovi_reazioni' => t('Rimozione reazioni', 'Remove reactions'),
      'rimuovi_reazioni_rapide' => t(
        'Rimozione reazioni rapide',
        'Remove quick reactions',
      ),
      'aggiungi_reazioni' => t('Aggiunta reazioni', 'Add reactions'),
      'aggiungi_reazioni_rapide' => t(
        'Aggiunta reazioni rapide',
        'Add quick reactions',
      ),
      'consumo_risorsa' => t('Consumo risorsa', 'Consume resource'),
      'conversione_risorsa' => t('Conversione risorsa', 'Resource conversion'),
      'stato' => t('Applica stato', 'Apply condition'),
      'elemental_resistance' => t(
        'Resistenza elementale',
        'Elemental resistance',
      ),
      _ => type,
    };
  }

  String structuredEffectResourceLabel(String key) {
    if (key.startsWith('item:') || key.startsWith('material:')) return key;
    return switch (oculumNormalizeEffectResource(key)) {
      'obser' => 'Obser',
      'follia' => t('Follia', 'Madness'),
      'ki_mortale' => t('Ki mortale', 'Mortal Ki'),
      'vita' => t('Vita', 'Life'),
      'fortuna' => t('Fortuna', 'Fortune'),
      'scudo' => t('Scudo', 'Shield'),
      'scudo_oculum' => t('Scudo Oculum', 'Oculum Shield'),
      'azioni' => t('Azioni', 'Actions'),
      'reazioni' => t('Reazioni', 'Reactions'),
      'reazioni_rapide' => t('Reazioni rapide', 'Quick reactions'),
      'utilizzi_skill' => t('Utilizzi Skill', 'Skill uses'),
      'materia' => 'Materia',
      'volonta' => t('Volontà', 'Will'),
      'resilienza' => t('Resilienza', 'Resilience'),
      'nessuna' => t('Nessuna', 'None'),
      _ => 'Oculum',
    };
  }

  List<String> structuredEffectTargetOptions(String type) {
    final values = <String>[];
    if (type == 'evocazione') {
      values.addAll(_structuredSummonNames.keys);
    } else if (type == 'preparazione') {
      values.addAll(['attacco', 'difesa']);
    } else if (type == 'planar') {
      values.addAll({
        ..._planarSelfRules.values,
        ..._planarTargetRules.values,
        oculumOculiathRayRule,
        oculumGreaterOculiathRayRule,
        ...oculumWeldSpiderSustainTargets,
        oculumAcuagoblinDodgeEffect,
        oculumBunnysHealSkill,
        oculumBunnysDeathHealSkill,
        'annihilation',
      });
    } else if (type == 'modifica_statistica') {
      values.addAll(<String>[
        'Resilienza',
        'Volontà',
        'Materia',
        'Oculum',
        'Danni',
        'Difesa',
        'Scudo',
        'Iniziativa',
        'CM',
        'Reazioni',
        'Reazioni rapide',
        'VC',
        'runic_reflection_percent',
        'runic_wound_penalty',
      ]);
    } else if (type == 'tiro_sottotratto') {
      values.addAll(hiddenEyeStats.map((stat) => stat.id));
    } else if (type == 'modifica_sottotratto') {
      values.addAll(
        hiddenEyeStats.where((stat) => stat.unlocked).map((stat) => stat.nome),
      );
    } else if (type == 'velocita') {
      values.addAll(<String>[
        'CM',
        'Controllo di Movimento',
        'Reazioni',
        'Reazioni rapide',
        'Iniziativa',
      ]);
    } else if (type == 'forza') {
      values.addAll(<String>['Forza', 'Danni', 'VC', 'Controlli di Forza']);
    } else if (type == 'conversione_risorsa') {
      values.addAll(<String>['Resilienza', 'Volontà', 'Materia', 'Oculum']);
    }
    return values.toSet().where((value) => value.trim().isNotEmpty).toList();
  }

  Widget structuredCooldownEditor({
    StateSetter? draftState,
    required OculumAbilityCooldown? cooldown,
    required ValueChanged<OculumAbilityCooldown> onChanged,
    String storageId = '',
  }) {
    final value = cooldown ?? OculumAbilityCooldown();

    void update({
      int? amount,
      String? unit,
      bool? startsReady,
      int? initialRemaining,
    }) {
      final nextAmount = max(0, amount ?? value.amount);
      final nextStartsReady = startsReady ?? value.startsReady;
      final initial = nextStartsReady
          ? null
          : initialRemaining ?? value.initialRemaining;
      onChanged(
        OculumAbilityCooldown(
          amount: nextAmount,
          unit: unit ?? value.unit,
          startsReady: nextStartsReady,
          initialRemaining: initial?.clamp(0, nextAmount).toInt(),
          remaining: startsReady != null || initialRemaining != null
              ? (nextStartsReady
                    ? 0
                    : (initial ?? nextAmount).clamp(0, nextAmount).toInt())
              : cooldown == null
              ? (nextStartsReady ? 0 : nextAmount)
              : value.remaining.clamp(0, nextAmount).toInt(),
        ),
      );
      if (draftState == null) programmaSalvataggio(invalidateCaches: false);
    }

    return ExpansionTile(
      key: ValueKey('structured_cooldown_$storageId'),
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      title: Text(
        t('Cooldown strutturato', 'Structured cooldown'),
        style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        value.amount <= 0
            ? t('Nessun cooldown', 'No cooldown')
            : '${value.amount} ${value.unit} · '
                  '${value.startsReady ? t('parte carico', 'starts ready') : t('parte scarico', 'starts unavailable')}',
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: campoModello(
                draftOnly: draftState != null,
                fieldKey: ValueKey('cooldown_amount_$storageId'),
                label: t('Durata cooldown', 'Cooldown duration'),
                initialValue: '${value.amount}',
                keyboardType: TextInputType.number,
                inputFormatters: oculumNonNegativeIntegerFormatters,
                enableCommandAutocomplete: false,
                onChanged: (raw) => update(amount: readIntValue(raw)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: <String>['turni', 'tiri'].contains(value.unit)
                    ? value.unit
                    : 'turni',
                isExpanded: true,
                dropdownColor: const Color(0xFF10121A),
                decoration: fieldDecoration(t('Unità', 'Unit')),
                items: <DropdownMenuItem<String>>[
                  DropdownMenuItem(
                    value: 'turni',
                    child: Text(t('Turni', 'Turns')),
                  ),
                  DropdownMenuItem(
                    value: 'tiri',
                    child: Text(t('Tiri', 'Rolls')),
                  ),
                ],
                onChanged: (next) => update(unit: next ?? 'turni'),
              ),
            ),
          ],
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: value.startsReady,
          title: Text(
            t('Cooldown inizialmente carico', 'Cooldown initially ready'),
          ),
          subtitle: Text(
            t(
              'Se disattivato, puoi scegliere quanto recupero resta all’inizio.',
              'When disabled, you can choose the remaining cooldown at the start.',
            ),
          ),
          onChanged: (next) => update(startsReady: next),
        ),
        if (!value.startsReady && value.amount > 0)
          campoModello(
            draftOnly: draftState != null,
            fieldKey: ValueKey('cooldown_initial_$storageId'),
            label: t(
              'Recupero rimanente all’inizio',
              'Cooldown remaining at start',
            ),
            initialValue: '${value.openingDelay}',
            keyboardType: TextInputType.number,
            inputFormatters: oculumNonNegativeIntegerFormatters,
            enableCommandAutocomplete: false,
            onChanged: (raw) => update(initialRemaining: readIntValue(raw)),
          ),
      ],
    );
  }

  Widget additionalCostsEditor({
    StateSetter? draftState,
    required List<OculumSkillCost> costs,
    required String storageId,
    required String primaryResource,
    required VoidCallback onChanged,
  }) {
    final maximum = primaryResource == 'nessuna' ? 4 : 3;
    void update(VoidCallback mutate) {
      (draftState ?? setState)(() {
        mutate();
        onChanged();
      });
      if (draftState == null) programmaSalvataggio();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < costs.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(
                          '$storageId-resource-$i-${costs[i].resource}',
                        ),
                        initialValue: costs[i].resource.startsWith('item:')
                            ? 'item:'
                            : costs[i].resource,
                        isExpanded: true,
                        decoration: fieldDecoration(
                          'Risorsa aggiuntiva ${i + 1}',
                        ),
                        items: [
                          for (final resource in {
                            ...oculumEffectConsumableResourceKeys.where(
                              (r) => r != 'nessuna' && r != 'hp',
                            ),
                            'item:',
                            costs[i].resource,
                          })
                            if (!resource.startsWith('item:') ||
                                resource == 'item:')
                              DropdownMenuItem(
                                value: resource,
                                child: Text(
                                  resource == 'item:'
                                      ? 'Oggetto / materiale'
                                      : structuredEffectResourceLabel(resource),
                                ),
                              ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            update(() => costs[i].resource = value);
                          }
                        },
                      ),
                    ),
                    IconButton(
                      tooltip: 'Rimuovi costo',
                      icon: const Icon(Icons.close),
                      onPressed: () => update(() => costs.removeAt(i)),
                    ),
                  ],
                ),
                if (costs[i].resource.startsWith('item:'))
                  campoModello(
                    draftOnly: draftState != null,
                    label: 'Oggetto / materiale (nome o ID)',
                    initialValue: costs[i].resource.substring(5),
                    onChanged: (value) =>
                        update(() => costs[i].resource = 'item:$value'),
                  ),
                Row(
                  children: [
                    for (final isMaximum in [false, true])
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: isMaximum ? 6 : 0,
                            right: isMaximum ? 0 : 6,
                          ),
                          child: TextFormField(
                            key: ValueKey('$storageId-$i-$isMaximum'),
                            initialValue:
                                '${isMaximum ? costs[i].maximum : costs[i].minimum}',
                            keyboardType: TextInputType.number,
                            inputFormatters: oculumNonNegativeIntegerFormatters,
                            decoration: fieldDecoration(
                              isMaximum ? 'Massimo' : 'Minimo',
                            ),
                            onChanged: (text) => update(() {
                              final value = max(0, readIntValue(text));
                              if (isMaximum) {
                                costs[i].maximum = value;
                              } else {
                                costs[i].minimum = value;
                              }
                              costs[i].variable = true;
                              costs[i].amountExpression = '${costs[i].minimum}';
                            }),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        if (costs.length < maximum)
          TextButton.icon(
            icon: const Icon(Icons.add, size: 16),
            label: Text('Aggiungi risorsa · massimo 4'),
            onPressed: () => update(() {
              final used = {
                oculumNormalizeEffectResource(primaryResource),
                ...costs.map((c) => oculumNormalizeEffectResource(c.resource)),
              };
              final next = [
                'obser',
                'oculum',
                'volonta',
                'materia',
                'fortuna',
                'vita',
              ].firstWhere((r) => !used.contains(r), orElse: () => 'item:');
              costs.add(
                OculumSkillCost(
                  resource: next,
                  variable: true,
                  minimum: 1,
                  maximum: 1,
                  amountExpression: '1',
                ),
              );
            }),
          ),
        if (costs.isNotEmpty)
          smallInfoText(
            'Tutti i costi selezionati si pagano insieme. Ogni Minimo deve essere ≤ Massimo; non ripetere la stessa risorsa.',
          ),
      ],
    );
  }

  Widget structuredCostEditor({
    StateSetter? draftState,
    required OculumSkillCost? cost,
    required String storageId,
    required ValueChanged<OculumSkillCost?> onChanged,
  }) {
    final enabled = cost != null;
    final current = cost ?? OculumSkillCost(resource: 'oculum');
    const resources = <String>[
      'oculum',
      'obser',
      'follia',
      'fortuna',
      'scudo',
      'scudo_oculum',
      'vita',
      'azioni',
      'reazioni',
      'reazioni_rapide',
      'utilizzi_skill',
      'materia',
      'volonta',
      'resilienza',
      'nessuna',
    ];

    void update(VoidCallback mutation) {
      mutation();
      onChanged(current);
      if (draftState == null) programmaSalvataggio(invalidateCaches: false);
    }

    return ExpansionTile(
      // A PageStorageKey here would also be inherited by the text fields.
      // Their scroll offset cannot read an expansion flag as a double.
      key: ValueKey<String>('structured_cost_$storageId'),
      tilePadding: EdgeInsets.zero,
      title: Text(t('Costo strutturato opzionale', 'Optional structured cost')),
      subtitle: Text(
        t(
          'Solo risorse consumabili: i sottotratti non possono essere costi.',
          'Consumable resources only: subtraits cannot be costs.',
        ),
      ),
      trailing: Switch(
        value: enabled,
        onChanged: (value) {
          onChanged(value ? current : null);
          if (draftState == null) programmaSalvataggio(invalidateCaches: false);
        },
      ),
      children: [
        if (enabled) ...[
          DropdownButtonFormField<String>(
            key: ValueKey(
              current.resource.startsWith('item:') ||
                      current.resource.startsWith('material:')
                  ? 'custom'
                  : current.resource,
            ),
            isExpanded: true,
            initialValue: current.resource,
            decoration: fieldDecoration(t('Risorsa', 'Resource')),
            items: [
              for (final resource in {...resources, current.resource})
                DropdownMenuItem(
                  value: resource,
                  child: Text(structuredEffectResourceLabel(resource)),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              update(() => current.resource = value);
            },
          ),
          const SizedBox(height: 8),
          campoModello(
            fieldKey: ValueKey('custom_cost_$storageId'),
            draftOnly: true, // update() owns persistence outside a draft, too.
            enableCommandAutocomplete: false,
            label: t(
              'Oggetto o materiale (item:Nome / material:Nome)',
              'Item or material (item:Name / material:Name)',
            ),
            helper: t(
              'Il costo verifica inventario e quantità, poi consuma l’oggetto o i grammi richiesti.',
              'The cost checks inventory and quantity, then consumes the required item or grams.',
            ),
            initialValue:
                current.resource.startsWith('item:') ||
                    current.resource.startsWith('material:')
                ? current.resource
                : '',
            onChanged: (value) {
              final dynamicResource = value.trim();
              if (dynamicResource.startsWith('item:') ||
                  dynamicResource.startsWith('material:')) {
                update(() => current.resource = dynamicResource);
              }
            },
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: current.amountExpression,
            decoration: fieldDecoration(
              t('Valore/formula del costo', 'Cost value/formula'),
            ),
            onChanged: (value) =>
                update(() => current.amountExpression = value),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: current.variable,
            title: Text(
              t('Costo scelto all attivazione', 'Cost chosen on use'),
            ),
            onChanged: (value) => update(() => current.variable = value),
          ),
          if (current.variable)
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: '${current.minimum}',
                    keyboardType: TextInputType.number,
                    inputFormatters: oculumNonNegativeIntegerFormatters,
                    decoration: fieldDecoration(t('Minimo', 'Minimum')),
                    onChanged: (value) =>
                        update(() => current.minimum = readIntValue(value)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    initialValue: '${current.maximum}',
                    keyboardType: TextInputType.number,
                    inputFormatters: oculumNonNegativeIntegerFormatters,
                    decoration: fieldDecoration(t('Massimo', 'Maximum')),
                    onChanged: (value) =>
                        update(() => current.maximum = readIntValue(value)),
                  ),
                ),
              ],
            ),
          additionalCostsEditor(
            draftState: draftState,
            costs: current.additionalCosts,
            storageId: storageId,
            primaryResource: current.resource,
            onChanged: () => onChanged(current),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: current.perTurn,
            title: Text(t('Consumo per turno', 'Cost per turn')),
            onChanged: (value) => update(() => current.perTurn = value),
          ),
        ],
      ],
    );
  }

  Future<OculumStructuredEffect?> showStructuredEffectDialog({
    OculumStructuredEffect? initial,
  }) async {
    final seed = initial == null
        ? OculumStructuredEffect()
        : OculumStructuredEffect.fromJson(initial.toJson());
    var type = oculumStructuredEffectTypes.contains(seed.type)
        ? seed.type
        : 'danno';
    var mode = seed.mode;
    var resource = oculumNormalizeEffectResource(
      seed.resource.isEmpty ? 'vita' : seed.resource,
    );
    // Legacy enemy effects and newly parsed effects use the same target
    // option; feeding 'nemico' to a dropdown without it used to assert.
    var recipient = seed.recipient == 'nemico' ? 'bersaglio' : seed.recipient;
    var durationUnit = seed.durationUnit;
    var diceDestination = seed.diceDestination;
    var enabled = seed.enabled;
    var criticalOnly = seed.criticalOnly;
    var requiresHpDamage = seed.requiresHpDamage;
    var minimumNaturalD20 = seed.minimumNaturalD20;
    bool canRequireAttackRoll() =>
        type == 'stato' && (recipient == 'bersaglio' || recipient == 'area');
    var stackable = seed.stackable;
    var includeLevel = seed.includeLevel;
    var includeGrade = seed.includeGrade;
    var bypassDefense = seed.bypassDefense;
    var bypassShields = seed.bypassShields;
    var bypassResistance = seed.bypassResistance;
    var shieldDamageBonusPercent = seed.shieldDamageBonusPercent;
    var damagePerTarget = seed.damagePerTarget;
    var killSource = seed.killSource;
    var allOpponents = seed.allOpponents;
    var advancedExpanded =
        seed.diceExpression.trim().isNotEmpty ||
        seed.includeLevel ||
        seed.includeGrade ||
        seed.minimum != null ||
        seed.maximum != null ||
        seed.stackable ||
        seed.customDisplayText.trim().isNotEmpty ||
        seed.narrativeText.trim().isNotEmpty;
    Timer? dialogRefreshTimer;
    final valueController = TextEditingController(text: seed.valueExpression);
    final targetController = TextEditingController(text: seed.target);
    final durationController = TextEditingController(text: seed.duration);
    final frequencyController = TextEditingController(text: seed.frequency);
    final diceController = TextEditingController(text: seed.diceExpression);
    final gradeValueController = TextEditingController(
      text: '${seed.gradeValue}',
    );
    final minimumController = TextEditingController(
      text: seed.minimum?.toString() ?? '',
    );
    final maximumController = TextEditingController(
      text: seed.maximum?.toString() ?? '',
    );
    final minimumTargetsController = TextEditingController(
      text: seed.minimumTargets > 0 ? '${seed.minimumTargets}' : '',
    );
    final maximumTargetsController = TextEditingController(
      text: seed.maximumTargets > 0 ? '${seed.maximumTargets}' : '',
    );
    final narrativeController = TextEditingController(text: seed.narrativeText);
    final optionController = TextEditingController(text: seed.activationOption);
    final chargeCostController = TextEditingController(
      text: '${seed.chargeOculumPerTurn}',
    );
    final chargeStepsController = TextEditingController(
      text: seed.chargeDamageSteps.join(','),
    );
    final customController = TextEditingController(
      text: seed.customDisplayText,
    );
    final elementTypeController = TextEditingController(text: seed.elementType);
    var appliedState = seed.appliedState.isEmpty
        ? 'sotto_stress'
        : seed.appliedState;
    String error = '';

    void scheduleDialogRefresh(StateSetter update) {
      dialogRefreshTimer?.cancel();
      dialogRefreshTimer = Timer(const Duration(milliseconds: 120), () {
        update(() => error = '');
      });
    }

    List<String> modesFor(String effectType) {
      return switch (effectType) {
        'cura' => <String>['immediato', 'rigenerazione'],
        'danno' || 'danno_percentuale' => <String>[
          'immediato',
          'finche_attivo',
          'prossima_azione',
        ],
        'difesa' => <String>['immediato', 'finche_attivo'],
        'modifica_statistica' ||
        'modifica_sottotratto' ||
        'velocita' ||
        'forza' => <String>['aumento', 'diminuzione'],
        _ => <String>['immediato'],
      };
    }

    OculumStructuredEffect currentEffect() {
      final summonTarget = normalizedStructuredTarget(targetController.text);
      if (type == 'evocazione' && summonTarget == _personalCloneTarget) {
        // Do not carry hidden targets, dice or HP from the previous effect.
        return OculumStructuredEffect(
          id: seed.id,
          type: type,
          target: summonTarget,
          valueExpression: '1',
          duration: durationController.text.trim(),
          enabled: enabled,
          activationOption: optionController.text.trim(),
          narrativeText: narrativeController.text,
          customDisplayText: customController.text,
          sourceScrollGrade: seed.sourceScrollGrade,
        );
      }
      final fixedSummon =
          type == 'evocazione' &&
          _structuredSummonNames.containsKey(summonTarget) &&
          summonTarget != 'clone_ombra';
      return OculumStructuredEffect(
        id: seed.id,
        sourceScrollGrade: seed.sourceScrollGrade,
        scaleMonsterWeakOpen: seed.scaleMonsterWeakOpen,
        chargeOculumPerTurn: max(
          0,
          int.tryParse(chargeCostController.text) ?? 0,
        ),
        chargeDamageSteps: chargeStepsController.text
            .split(',')
            .map((v) => int.tryParse(v.trim()))
            .whereType<int>()
            .map((v) => max(0, v))
            .take(10)
            .toList(),
        type: type,
        target: targetController.text.trim(),
        resource: resource,
        valueExpression: fixedSummon && valueController.text.trim().isEmpty
            ? '1'
            : valueController.text.trim(),
        mode: mode,
        duration: durationController.text.trim(),
        durationUnit: durationUnit,
        frequency: frequencyController.text.trim(),
        recipient: recipient,
        minimumTargets: (int.tryParse(minimumTargetsController.text) ?? 0)
            .clamp(0, 100),
        maximumTargets: max(
          int.tryParse(minimumTargetsController.text) ?? 0,
          int.tryParse(maximumTargetsController.text) ?? 0,
        ).clamp(0, 100),
        diceExpression: diceController.text.trim(),
        diceDestination: diceDestination,
        includeLevel: includeLevel,
        includeGrade: includeGrade,
        gradeValue:
            double.tryParse(gradeValueController.text.replaceAll(',', '.')) ??
            1,
        enabled: enabled,
        stackable: stackable,
        minimum: int.tryParse(minimumController.text.trim()),
        maximum: int.tryParse(maximumController.text.trim()),
        narrativeText: narrativeController.text,
        customDisplayText: customController.text,
        activationOption: optionController.text.trim(),
        elementType: elementTypeController.text.trim(),
        appliedState: appliedState,
        bypassDefense: bypassDefense,
        bypassShields: bypassShields,
        bypassResistance: bypassResistance,
        shieldDamageBonusPercent: shieldDamageBonusPercent,
        damagePerTarget: damagePerTarget,
        killSource: killSource,
        allOpponents: allOpponents,
        criticalOnly: criticalOnly,
        requiresHpDamage: requiresHpDamage,
        minimumNaturalD20: canRequireAttackRoll() ? minimumNaturalD20 : null,
      );
    }

    void applyQuickPreset(String preset, StateSetter update) {
      update(() {
        bypassDefense = false;
        bypassShields = false;
        bypassResistance = false;
        shieldDamageBonusPercent = 0;
        frequencyController.clear();
        durationController.clear();
        durationUnit = 'turni';
        diceController.clear();
        includeLevel = false;
        includeGrade = false;
        minimumController.clear();
        maximumController.clear();
        stackable = false;
        error = '';

        switch (preset) {
          case 'evocazione':
            type = 'evocazione';
            mode = 'immediato';
            recipient = 'se_stesso';
            targetController.clear();
            valueController.clear();
            elementTypeController.clear();
          case 'muro':
            type = 'scudo';
            mode = 'immediato';
            recipient = 'se_stesso';
            valueController.text = 'OculumSpeso*2+3';
            elementTypeController.text = '';
          case 'cura':
            type = 'cura';
            mode = 'immediato';
            resource = 'vita';
            recipient = 'se_stesso';
            valueController.text = '10';
            elementTypeController.text = '';
          case 'bonus':
            type = 'modifica_statistica';
            mode = 'aumento';
            targetController.text = 'Resilienza';
            recipient = 'se_stesso';
            valueController.text = '2';
            durationController.text = '3';
          case 'periodico':
            type = 'danno';
            mode = 'immediato';
            recipient = 'bersaglio';
            valueController.text = '5';
            frequencyController.text = '3';
          case 'costo':
            type = 'consumo_risorsa';
            mode = 'immediato';
            resource = 'oculum';
            recipient = 'se_stesso';
            valueController.text = '1';
          default:
            type = 'danno';
            mode = 'immediato';
            recipient = 'bersaglio';
            valueController.text = '10';
            elementTypeController.text = '';
        }
      });
    }

    try {
      return await oculumShowDialogUntilClosed<OculumStructuredEffect>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              final modes = modesFor(type);
              if (!modes.contains(mode)) mode = modes.first;
              final targetOptions = [
                ...structuredEffectTargetOptions(type),
                if (type == 'planar' && seed.target == oculumOculumTheftKind)
                  oculumOculumTheftKind,
                if (type == 'modifica_statistica' &&
                    seed.id.startsWith('oculum_theft_amplify_'))
                  'tutte',
              ];
              final needsTarget = targetOptions.isNotEmpty;
              final isHealing = type == 'cura';
              final isCost = type == 'consumo_risorsa';
              final isConversion = type == 'conversione_risorsa';
              final isState = type == 'stato';
              final isSummon = type == 'evocazione';
              final summonTarget = normalizedStructuredTarget(
                targetController.text,
              );
              final isShadowClone = isSummon && summonTarget == 'clone_ombra';
              final isPersonalClone =
                  isSummon && summonTarget == _personalCloneTarget;
              final isTimedClone = isShadowClone || isPersonalClone;
              final isOculiathRay =
                  type == 'planar' &&
                  const {
                    oculumOculiathRayRule,
                    oculumGreaterOculiathRayRule,
                  }.contains(targetController.text);
              final isGreaterOculiathRay =
                  isOculiathRay &&
                  targetController.text == oculumGreaterOculiathRayRule;
              final hasUnknownSavedSummon =
                  isSummon &&
                  seed.type == 'evocazione' &&
                  seed.target.trim().isNotEmpty &&
                  !_structuredSummonNames.containsKey(
                    normalizedStructuredTarget(seed.target),
                  );
              final unknownSavedSummon =
                  hasUnknownSavedSummon &&
                  targetController.text.trim() == seed.target.trim();
              final hasFrequency =
                  oculumStructuredEffectFrequency(frequencyController.text) > 0;
              final supportsDuration =
                  isGreaterOculiathRay ||
                  targetController.text == oculumWeldSpiderLocksPerTurn ||
                  isTimedClone ||
                  !isSummon &&
                      (mode == 'finche_attivo' ||
                          mode == 'rigenerazione' ||
                          hasFrequency ||
                          type == 'modifica_statistica' ||
                          type == 'modifica_sottotratto' ||
                          type == 'velocita' ||
                          type == 'forza' ||
                          type == 'stato');
              final preview = oculumStructuredEffectDescription(
                currentEffect(),
                subtraits: hiddenEyeStats,
                english: linguaInglese,
              );

              return AlertDialog(
                backgroundColor: backgroundMidColor,
                title: Text(
                  initial == null
                      ? t('Aggiungi effetto', 'Add effect')
                      : t('Modifica effetto', 'Edit effect'),
                ),
                content: SizedBox(
                  width: 620,
                  height: min(720, MediaQuery.sizeOf(context).height * 0.72),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          t('Configurazione rapida', 'Quick setup'),
                          style: TextStyle(
                            color: tertiaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final preset
                                in const <(String, IconData, String, String)>[
                                  ('danno', Icons.flash_on, 'Danno', 'Damage'),
                                  ('muro', Icons.shield, 'Muro', 'Wall'),
                                  ('cura', Icons.favorite, 'Cura', 'Healing'),
                                  (
                                    'evocazione',
                                    Icons.pets,
                                    'Compagno',
                                    'Companion',
                                  ),
                                  (
                                    'bonus',
                                    Icons.trending_up,
                                    'Bonus',
                                    'Bonus',
                                  ),
                                  (
                                    'periodico',
                                    Icons.update,
                                    'Ogni 3 turni',
                                    'Every 3 turns',
                                  ),
                                  (
                                    'costo',
                                    Icons.remove_circle_outline,
                                    'Costo',
                                    'Cost',
                                  ),
                                ])
                              ActionChip(
                                avatar: Icon(preset.$2, size: 17),
                                label: Text(t(preset.$3, preset.$4)),
                                onPressed: () =>
                                    applyQuickPreset(preset.$1, setDialogState),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (!isSummon &&
                            !const {
                              'danno',
                              'danno_percentuale',
                            }.contains(type))
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            value: criticalOnly,
                            title: Text(
                              t('Solo su colpo critico', 'Critical hits only'),
                            ),
                            subtitle: Text(
                              t(
                                'Gli Scudi critici bloccano questo effetto.',
                                'Critical Shields block this effect.',
                              ),
                            ),
                            onChanged: (value) =>
                                setDialogState(() => criticalOnly = value),
                          ),
                        if (!isSummon &&
                            !const {
                              'danno',
                              'danno_percentuale',
                            }.contains(type))
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            value: requiresHpDamage,
                            title: Text(
                              t(
                                'Richiede Danni alla Vita',
                                'Requires HP damage',
                              ),
                            ),
                            subtitle: Text(
                              t(
                                'Si applica dopo il colpo, soltanto se supera Difesa e Scudi e toglie Vita.',
                                'Applies after a hit only when it passes Defense and Shields and removes HP.',
                              ),
                            ),
                            onChanged: (value) => setDialogState(() {
                              requiresHpDamage = value;
                              if (value) recipient = 'bersaglio';
                            }),
                          ),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: enabled,
                          title: Text(
                            t('Effetto attivo', 'Effect enabled'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            enabled
                                ? t(
                                    'Verrà applicato quando usi questa capacità.',
                                    'It will be applied when this ability is used.',
                                  )
                                : t(
                                    'Resta salvato ma non viene applicato.',
                                    'It stays saved but is not applied.',
                                  ),
                          ),
                          onChanged: (value) =>
                              setDialogState(() => enabled = value),
                        ),
                        const Divider(height: 18),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: type,
                          dropdownColor: const Color(0xFF10121A),
                          decoration: fieldDecoration(
                            t('Tipo di effetto', 'Effect type'),
                          ),
                          items: <DropdownMenuItem<String>>[
                            for (final value in oculumStructuredEffectTypes)
                              DropdownMenuItem<String>(
                                value: value,
                                child: Text(
                                  structuredEffectTypeLabel(value),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setDialogState(() {
                              if (value == 'evocazione' && type != value) {
                                targetController.clear();
                                recipient = 'se_stesso';
                              }
                              type = value;
                              final nextModes = modesFor(type);
                              if (!nextModes.contains(mode)) {
                                mode = nextModes.first;
                              }
                              error = '';
                            });
                          },
                        ),
                        const SizedBox(height: 10),
                        if (modes.length > 1)
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: mode,
                            dropdownColor: const Color(0xFF10121A),
                            decoration: fieldDecoration(t('Modalità', 'Mode')),
                            items: <DropdownMenuItem<String>>[
                              for (final value in modes)
                                DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(
                                    value == 'rigenerazione'
                                        ? t('Rigenerazione', 'Regeneration')
                                        : value == 'prossima_azione'
                                        ? t(
                                            'Prossimo attacco (una volta)',
                                            'Next attack (once)',
                                          )
                                        : value == 'finche_attivo'
                                        ? t('Finché attivo', 'While active')
                                        : value == 'diminuzione'
                                        ? t('Diminuzione', 'Decrease')
                                        : value == 'aumento'
                                        ? t('Aumento', 'Increase')
                                        : t('Immediato', 'Immediate'),
                                  ),
                                ),
                            ],
                            onChanged: (value) => setDialogState(() {
                              mode = value ?? modes.first;
                            }),
                          ),
                        if (modes.length > 1) const SizedBox(height: 10),
                        if (type == 'danno') ...[
                          SwitchListTile.adaptive(
                            value: damagePerTarget,
                            title: const Text(
                              'Danno intero per ogni bersaglio',
                            ),
                            onChanged: (v) =>
                                setDialogState(() => damagePerTarget = v),
                          ),
                          SwitchListTile.adaptive(
                            value: allOpponents,
                            title: const Text(
                              'Tutti gli avversari dello schieramento attuale',
                            ),
                            onChanged: (v) =>
                                setDialogState(() => allOpponents = v),
                          ),
                          SwitchListTile.adaptive(
                            value: killSource,
                            title: const Text(
                              'Sacrificio: chi usa l’attacco muore',
                            ),
                            onChanged: (v) =>
                                setDialogState(() => killSource = v),
                          ),
                          TextFormField(
                            initialValue: '$shieldDamageBonusPercent',
                            keyboardType: TextInputType.number,
                            decoration: fieldDecoration(
                              t(
                                'Danni aggiuntivi agli Scudi (%)',
                                'Additional shield damage (%)',
                              ),
                            ),
                            onChanged: (value) => shieldDamageBonusPercent =
                                (int.tryParse(value) ?? 0).clamp(0, 1000),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            value: bypassDefense,
                            title: Text(t('Oltre Difesa', 'Beyond Defense')),
                            subtitle: Text(
                              t(
                                'Il danno ignora la Difesa.',
                                'Damage ignores Defense.',
                              ),
                            ),
                            onChanged: (value) => setDialogState(() {
                              bypassDefense = value;
                            }),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            value: bypassResistance,
                            title: const Text(
                              'Ignora resistenze per questo bonus',
                            ),
                            subtitle: const Text(
                              'Il resto dell’attacco segue le resistenze normali.',
                            ),
                            onChanged: (value) =>
                                setDialogState(() => bypassResistance = value),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            value: bypassShields,
                            title: Text(t('Oltre Scudi', 'Beyond Shields')),
                            subtitle: Text(
                              t(
                                'Il danno salta Scudo Oculum e Scudo.',
                                'Damage skips Oculum Shield and Shield.',
                              ),
                            ),
                            onChanged: (value) => setDialogState(() {
                              bypassShields = value;
                            }),
                          ),
                        ],
                        if (!isSummon)
                          TextField(
                            controller: elementTypeController,
                            decoration:
                                fieldDecoration(
                                  t(
                                    'Tipo / elemento opzionale',
                                    'Optional type / element',
                                  ),
                                ).copyWith(
                                  helperText: t(
                                    'Esempi: Ghiaccio, Fuoco, Cenere, Fisico',
                                    'Examples: Ice, Fire, Ash, Physical',
                                  ),
                                ),
                            onChanged: (_) =>
                                scheduleDialogRefresh(setDialogState),
                          ),
                        const SizedBox(height: 10),
                        if (isState) ...[
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: appliedState,
                            dropdownColor: const Color(0xFF10121A),
                            decoration: fieldDecoration(
                              t('Stato applicato', 'Applied condition'),
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'sotto_stress',
                                child: Text(t('Sotto stress', 'Under stress')),
                              ),
                              for (final condition
                                  in oculumConditionCatalog.where(
                                    (item) => item.id != 'sotto_stress',
                                  ))
                                DropdownMenuItem(
                                  value: condition.id,
                                  child: Text(
                                    t(condition.nameIt, condition.nameEn),
                                  ),
                                ),
                            ],
                            onChanged: (value) => setDialogState(() {
                              appliedState = value ?? 'sotto_stress';
                            }),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (isSummon) ...[
                          DropdownButtonFormField<String>(
                            key: const ValueKey('structured_effect_companion'),
                            initialValue:
                                _structuredSummonNames.containsKey(summonTarget)
                                ? summonTarget
                                : unknownSavedSummon
                                ? seed.target
                                : null,
                            isExpanded: true,
                            dropdownColor: const Color(0xFF10121A),
                            decoration: fieldDecoration(
                              t('Compagno', 'Companion'),
                            ),
                            items: [
                              for (final entry
                                  in _structuredSummonNames.entries)
                                DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(
                                    t(entry.value.$1, entry.value.$2),
                                  ),
                                ),
                              if (hasUnknownSavedSummon)
                                DropdownMenuItem(
                                  value: seed.target,
                                  child: Text(
                                    t(
                                      'Evocazione salvata · ${seed.target}',
                                      'Saved summon · ${seed.target}',
                                    ),
                                  ),
                                ),
                            ],
                            onChanged: (value) => setDialogState(() {
                              targetController.text = value ?? '';
                              if (value == _personalCloneTarget) {
                                durationController.clear();
                                durationUnit = 'turni';
                              } else if (value == 'clone_ombra') {
                                if (valueController.text.trim().isEmpty) {
                                  valueController.text = '10';
                                }
                                if (durationController.text.trim().isEmpty) {
                                  durationController.text = 'oculum';
                                }
                                durationUnit = 'turni';
                              }
                              error = '';
                            }),
                          ),
                          const SizedBox(height: 6),
                          if (_structuredSummonNames.containsKey(summonTarget))
                            smallInfoText(
                              isPersonalClone
                                  ? t(
                                      'Copia chi usa la Skill. Vita pari al 10% del massimo (minimo 1), quattro statistiche attuali dimezzate per difetto. Indica un numero intero di turni.',
                                      'Copies the caster with 10% of maximum HP (minimum 1) and half of each current stat, rounded down. Enter a whole number of turns.',
                                    )
                                  : isShadowClone
                                  ? t(
                                      'Crea una scheda temporanea. Il clone si dissolve allo scadere dei turni.',
                                      'Creates a temporary sheet. The clone disappears when its turns expire.',
                                    )
                                  : t(
                                      'Crea una scheda temporanea per il Fight, con le regole proprie del compagno.',
                                      'Creates a temporary sheet for the fight using the companion’s own rules.',
                                    ),
                            )
                          else if (unknownSavedSummon)
                            smallInfoText(
                              t(
                                'Questa evocazione è salvata, ma il gioco non la riconosce. Puoi scegliere un compagno supportato.',
                                'This summon is saved but unsupported. You can choose a supported companion.',
                              ),
                            ),
                          const SizedBox(height: 10),
                        ] else if (needsTarget) ...[
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue:
                                targetOptions.contains(targetController.text)
                                ? targetController.text
                                : null,
                            dropdownColor: const Color(0xFF10121A),
                            decoration: fieldDecoration(
                              type == 'modifica_sottotratto' ||
                                      type == 'tiro_sottotratto'
                                  ? t('Sottotratto', 'Subtrait')
                                  : isConversion
                                  ? t('Risorsa ottenuta', 'Resource gained')
                                  : t('Valore modificato', 'Changed value'),
                            ),
                            items: <DropdownMenuItem<String>>[
                              for (final value in targetOptions)
                                DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(
                                    switch (value) {
                                      _
                                          when oculumWeldSpiderSustainNames
                                              .containsKey(value) =>
                                        oculumWeldSpiderSustainNames[value]!,
                                      oculumOculumTheftKind =>
                                        'Sfera Predatrice',
                                      'tutte' => t(
                                        'Tutte le statistiche',
                                        'All stats',
                                      ),
                                      _ => value,
                                    },
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) => setDialogState(() {
                              targetController.text = value ?? '';
                            }),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (isHealing || isCost || isConversion) ...[
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: resource,
                            dropdownColor: const Color(0xFF10121A),
                            decoration: fieldDecoration(
                              isCost
                                  ? t('Risorsa consumata', 'Consumed resource')
                                  : isConversion
                                  ? t(
                                      'Risorsa trasformata',
                                      'Resource converted',
                                    )
                                  : t('Risorsa curata', 'Healed resource'),
                            ),
                            items: <DropdownMenuItem<String>>[
                              for (final value
                                  in isHealing
                                      ? const <String>['vita', 'oculum']
                                      : isConversion
                                      ? const <String>[
                                          'resilienza',
                                          'volonta',
                                          'materia',
                                          'oculum',
                                        ]
                                      : oculumEffectConsumableResourceKeys)
                                DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(
                                    structuredEffectResourceLabel(value),
                                  ),
                                ),
                            ],
                            onChanged: (value) => setDialogState(() {
                              resource = value ?? 'oculum';
                              error = '';
                            }),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (!isSummon || isShadowClone || unknownSavedSummon)
                          TextField(
                            controller: valueController,
                            decoration:
                                fieldDecoration(
                                  isOculiathRay
                                      ? t('Gittata in metri', 'Range in metres')
                                      : isState
                                      ? t(
                                          'Stadio o formula',
                                          'Stage or formula',
                                        )
                                      : isShadowClone
                                      ? t('Vita del clone', 'Clone HP')
                                      : t(
                                          'Valore o formula',
                                          'Value or formula',
                                        ),
                                ).copyWith(
                                  helperText:
                                      '10, 1d6+@Danni, @Res+1, OculumSpeso*2',
                                ),
                            onChanged: (_) =>
                                scheduleDialogRefresh(setDialogState),
                          ),
                        const SizedBox(height: 10),
                        if (!isSummon || unknownSavedSummon)
                          TextField(
                            controller: frequencyController,
                            keyboardType: TextInputType.number,
                            inputFormatters: oculumNonNegativeIntegerFormatters,
                            decoration:
                                fieldDecoration(
                                  t(
                                    'Ripeti ogni N turni/tiri (opzionale)',
                                    'Repeat every N turns/rolls (optional)',
                                  ),
                                ).copyWith(
                                  helperText: t(
                                    'Esempio: 3 = agisce al 3°, 6°, 9° turno. Lascia vuoto per agire subito una volta.',
                                    'Example: 3 = acts on turns 3, 6 and 9. Leave empty to act once immediately.',
                                  ),
                                ),
                            onChanged: (_) =>
                                scheduleDialogRefresh(setDialogState),
                          ),
                        if (supportsDuration) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: durationController,
                            decoration:
                                fieldDecoration(
                                  isGreaterOculiathRay
                                      ? t(
                                          'Riduzione raggi secondari (%)',
                                          'Secondary ray reduction (%)',
                                        )
                                      : isTimedClone
                                      ? t(
                                          'Durata del clone in turni',
                                          'Clone duration in turns',
                                        )
                                      : targetController.text ==
                                            oculumWeldSpiderLocksPerTurn
                                      ? t(
                                          'Turni completi massimi (0 = finché concentrato)',
                                          'Maximum full turns (0 = while focused)',
                                        )
                                      : t('Durata', 'Duration'),
                                ).copyWith(
                                  helperText: hasFrequency
                                      ? t(
                                          'Lascia vuoto per continuare senza una scadenza automatica.',
                                          'Leave empty to continue without an automatic expiry.',
                                        )
                                      : null,
                                ),
                            onChanged: (_) =>
                                scheduleDialogRefresh(setDialogState),
                          ),
                          const SizedBox(height: 8),
                          if (!isTimedClone && !isGreaterOculiathRay)
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue:
                                  <String>[
                                    'turni',
                                    'tiri',
                                  ].contains(durationUnit)
                                  ? durationUnit
                                  : 'turni',
                              dropdownColor: const Color(0xFF10121A),
                              decoration: fieldDecoration(
                                t('Durata misurata in', 'Duration measured in'),
                              ),
                              items: <DropdownMenuItem<String>>[
                                DropdownMenuItem(
                                  value: 'turni',
                                  child: Text(t('Turni', 'Turns')),
                                ),
                                DropdownMenuItem(
                                  value: 'tiri',
                                  child: Text(t('Tiri', 'Rolls')),
                                ),
                              ],
                              onChanged: (value) => setDialogState(() {
                                durationUnit = value ?? 'turni';
                              }),
                            ),
                        ],
                        const SizedBox(height: 10),
                        if (!isSummon || unknownSavedSummon)
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: recipient,
                            dropdownColor: const Color(0xFF10121A),
                            decoration: fieldDecoration(
                              t('Bersaglio', 'Recipient'),
                            ),
                            items: <DropdownMenuItem<String>>[
                              DropdownMenuItem(
                                value: 'se_stesso',
                                child: Text(t('Se stesso', 'Self')),
                              ),
                              DropdownMenuItem(
                                value: 'bersaglio',
                                child: Text(t('Bersaglio', 'Target')),
                              ),
                              DropdownMenuItem(
                                value: 'alleato',
                                child: Text(
                                  t('Alleati / Se stessi', 'Allies / Self'),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'area',
                                child: Text(t('Area', 'Area')),
                              ),
                            ],
                            onChanged: (value) => setDialogState(() {
                              recipient = value ?? 'se_stesso';
                            }),
                          ),
                        if (canRequireAttackRoll()) ...[
                          const SizedBox(height: 10),
                          DropdownButtonFormField<int>(
                            key: const ValueKey('effect_minimum_natural_d20'),
                            isExpanded: true,
                            initialValue: minimumNaturalD20,
                            dropdownColor: const Color(0xFF10121A),
                            decoration: fieldDecoration(
                              t(
                                'd20 naturale minimo in attacco',
                                'Minimum natural attack d20',
                              ),
                            ),
                            items: [
                              if (minimumNaturalD20?.clamp(1, 20) !=
                                  minimumNaturalD20)
                                DropdownMenuItem<int>(
                                  value: minimumNaturalD20,
                                  enabled: false,
                                  child: Text(
                                    t('Soglia non valida', 'Invalid threshold'),
                                  ),
                                ),
                              DropdownMenuItem<int>(
                                value: null,
                                child: Text(
                                  t('Nessuna soglia', 'No threshold'),
                                ),
                              ),
                              for (var face = 1; face <= 20; face++)
                                DropdownMenuItem<int>(
                                  value: face,
                                  child: Text('$face+'),
                                ),
                            ],
                            onChanged: (value) => setDialogState(() {
                              minimumNaturalD20 = value;
                            }),
                          ),
                        ],
                        const SizedBox(height: 10),
                        if (!isSummon || unknownSavedSummon)
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: minimumTargetsController,
                                  keyboardType: TextInputType.number,
                                  decoration: fieldDecoration(
                                    'Bersagli / colpi minimi (auto se vuoto)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: maximumTargetsController,
                                  keyboardType: TextInputType.number,
                                  decoration: fieldDecoration(
                                    'Bersagli / colpi massimi (auto se vuoto)',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 10),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          childrenPadding: EdgeInsets.zero,
                          initiallyExpanded: advancedExpanded,
                          onExpansionChanged: (value) {
                            advancedExpanded = value;
                          },
                          title: Text(
                            t('Opzioni avanzate', 'Advanced options'),
                            style: TextStyle(
                              color: tertiaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          children: [
                            TextField(
                              controller: diceController,
                              decoration: fieldDecoration(
                                t('Dadi all’attivazione', 'Dice on activation'),
                              ).copyWith(helperText: '1d6, 2d8+2'),
                              onChanged: (_) =>
                                  scheduleDialogRefresh(setDialogState),
                            ),
                            const SizedBox(height: 4),
                            smallInfoText(
                              t(
                                'I dadi vengono lanciati soltanto all’attivazione. I tick successivi non rilanciano mai i dadi.',
                                'Dice are rolled only on activation. Later ticks never roll dice.',
                              ),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: diceDestination,
                              dropdownColor: const Color(0xFF10121A),
                              decoration: fieldDecoration(
                                t('Il dado aumenta', 'Dice increases'),
                              ),
                              items: <DropdownMenuItem<String>>[
                                DropdownMenuItem(
                                  value: 'valore',
                                  child: Text(
                                    isHealing
                                        ? t(
                                            'La cura dello stesso effetto',
                                            'Healing of this effect',
                                          )
                                        : t(
                                            'Il valore dell’effetto',
                                            'Effect value',
                                          ),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'durata',
                                  child: Text(t('La durata', 'Duration')),
                                ),
                                DropdownMenuItem(
                                  value: 'moltiplicatore',
                                  child: Text(
                                    t(
                                      'Moltiplica il valore',
                                      'Multiply the value',
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (value) => setDialogState(() {
                                diceDestination = value ?? 'valore';
                              }),
                            ),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              value: includeLevel,
                              title: Text(t('Aggiungi Livello', 'Add Level')),
                              onChanged: (value) => setDialogState(() {
                                includeLevel = value;
                              }),
                            ),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              value: includeGrade,
                              title: Text(t('Aggiungi Grado', 'Add Grade')),
                              subtitle: Text(
                                t(
                                  'Decidi quanto vale ogni punto Grado.',
                                  'Choose the value of each Grade point.',
                                ),
                              ),
                              onChanged: (value) => setDialogState(() {
                                includeGrade = value;
                              }),
                            ),
                            if (includeGrade) ...[
                              TextField(
                                controller: gradeValueController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: fieldDecoration(
                                  t('Valore di ogni Grado', 'Value per Grade'),
                                ),
                                onChanged: (_) =>
                                    scheduleDialogRefresh(setDialogState),
                              ),
                              const SizedBox(height: 8),
                            ],
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: minimumController,
                                    keyboardType: TextInputType.number,
                                    decoration: fieldDecoration('Min'),
                                    onChanged: (_) =>
                                        scheduleDialogRefresh(setDialogState),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: maximumController,
                                    keyboardType: TextInputType.number,
                                    decoration: fieldDecoration('Max'),
                                    onChanged: (_) =>
                                        scheduleDialogRefresh(setDialogState),
                                  ),
                                ),
                              ],
                            ),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              value: stackable,
                              title: Text(t('Accumulabile', 'Stackable')),
                              onChanged: (value) => setDialogState(() {
                                stackable = value;
                              }),
                            ),
                            TextField(
                              controller: optionController,
                              decoration: fieldDecoration(
                                'Uso alternativo (es. Attacco / Fuga)',
                              ),
                              onChanged: (_) =>
                                  scheduleDialogRefresh(setDialogState),
                            ),
                            TextField(
                              controller: customController,
                              maxLines: 2,
                              decoration: fieldDecoration(
                                t(
                                  'Testo mostrato personalizzato',
                                  'Custom display text',
                                ),
                              ),
                              onChanged: (_) =>
                                  scheduleDialogRefresh(setDialogState),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: narrativeController,
                              maxLines: 3,
                              decoration: fieldDecoration(
                                t(
                                  'Testo narrativo (non modifica il comando)',
                                  'Narrative text (does not change command)',
                                ),
                              ),
                              onChanged: (_) =>
                                  scheduleDialogRefresh(setDialogState),
                            ),
                          ],
                        ),
                        if (type == 'preparazione') ...[
                          TextField(
                            controller: chargeCostController,
                            keyboardType: TextInputType.number,
                            decoration: fieldDecoration(
                              'Oculum per incremento di carica (0: nessuna carica crescente)',
                            ),
                            onChanged: (_) =>
                                scheduleDialogRefresh(setDialogState),
                          ),
                          TextField(
                            controller: chargeStepsController,
                            decoration: fieldDecoration(
                              'Danni % per carica, dalla base al massimo (es. 40,80,120,180)',
                            ),
                            onChanged: (_) =>
                                scheduleDialogRefresh(setDialogState),
                          ),
                        ],
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: tertiaryColor.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: tertiaryColor.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.visibility_outlined,
                                    size: 17,
                                    color: tertiaryColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      t('Anteprima completa', 'Full preview'),
                                      style: TextStyle(
                                        color: tertiaryColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(preview),
                              const SizedBox(height: 6),
                              Text(
                                [
                                  enabled
                                      ? t('attivo', 'enabled')
                                      : t('disattivato', 'disabled'),
                                  structuredEffectTypeLabel(type),
                                  if (!isSummon)
                                    recipient == 'se_stesso'
                                        ? t('su di te', 'on self')
                                        : recipient == 'area'
                                        ? t('in area', 'in an area')
                                        : t('sul bersaglio', 'on target'),
                                  if (hasFrequency)
                                    '${t('ogni', 'every')} ${frequencyController.text} $durationUnit',
                                  if (supportsDuration &&
                                      durationController.text.trim().isNotEmpty)
                                    '${t('durata', 'duration')}: ${durationController.text} $durationUnit',
                                ].join(' · '),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                        if (error.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            error,
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(t('Annulla', 'Cancel')),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      final effect = currentEffect();
                      if (isSummon &&
                          !_structuredSummonNames.containsKey(
                            normalizedStructuredTarget(effect.target),
                          ) &&
                          !(unknownSavedSummon &&
                              effect.target == seed.target.trim())) {
                        setDialogState(
                          () => error = t(
                            'Scegli un compagno.',
                            'Choose a companion.',
                          ),
                        );
                        return;
                      }
                      if (isPersonalClone &&
                          (int.tryParse(effect.duration) ?? 0) <= 0) {
                        setDialogState(
                          () => error = t(
                            'Inserisci un numero positivo di turni.',
                            'Enter a positive number of turns.',
                          ),
                        );
                        return;
                      }
                      if (isShadowClone && effect.duration.trim().isEmpty) {
                        setDialogState(
                          () => error = t(
                            'Inserisci la durata del clone.',
                            'Enter the clone’s duration.',
                          ),
                        );
                        return;
                      }
                      if (effect.valueExpression.trim().isEmpty &&
                          effect.diceExpression.trim().isNotEmpty) {
                        effect.valueExpression = '0';
                      }
                      if (effect.valueExpression.trim().isEmpty &&
                          !unknownSavedSummon) {
                        setDialogState(() {
                          error = t(
                            'Inserisci almeno un valore o una formula.',
                            'Enter at least one value or formula.',
                          );
                        });
                        return;
                      }
                      if (needsTarget && effect.target.trim().isEmpty) {
                        setDialogState(() {
                          error = t(
                            'Seleziona cosa modificare.',
                            'Select what to modify.',
                          );
                        });
                        return;
                      }
                      if (isCost &&
                          !oculumIsConsumableEffectResource(
                            effect.resource,
                            subtraits: hiddenEyeStats,
                          )) {
                        setDialogState(() {
                          error = t(
                            'Un sottotratto non può essere consumato.',
                            'A subtrait cannot be consumed.',
                          );
                        });
                        return;
                      }
                      if (isConversion &&
                          normalizedStructuredTarget(effect.target) ==
                              oculumNormalizeEffectResource(effect.resource)) {
                        setDialogState(() {
                          error = t(
                            'Scegli due risorse diverse per la conversione.',
                            'Choose two different resources for the conversion.',
                          );
                        });
                        return;
                      }
                      if (effect.diceExpression.trim().isNotEmpty) {
                        try {
                          oculumRollEffectDice(
                            effect.diceExpression,
                            random: Random(1),
                          );
                        } catch (exception) {
                          setDialogState(() => error = '$exception');
                          return;
                        }
                      }
                      Navigator.pop(dialogContext, effect);
                    },
                    icon: const Icon(Icons.check),
                    label: Text(t('Salva effetto', 'Save effect')),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      dialogRefreshTimer?.cancel();
      valueController.dispose();
      targetController.dispose();
      durationController.dispose();
      frequencyController.dispose();
      diceController.dispose();
      gradeValueController.dispose();
      minimumTargetsController.dispose();
      maximumTargetsController.dispose();
      minimumController.dispose();
      maximumController.dispose();
      narrativeController.dispose();
      optionController.dispose();
      chargeCostController.dispose();
      chargeStepsController.dispose();
      customController.dispose();
      elementTypeController.dispose();
    }
  }

  Widget structuredEffectsEditor({
    StateSetter? draftState,
    required List<OculumStructuredEffect> effects,
    required VoidCallback onChanged,
    String freeText = '',
    List<OculumStructuredEffect>? previousEffects,
    String storageId = '',
  }) {
    void change(VoidCallback task) {
      (draftState ?? setState)(task);
      if (draftState == null) programmaSalvataggio();
    }

    Future<void> reviewFreeText() async {
      final existing = effects.map(oculumStructuredEffectSemanticKey).toSet();
      final parsed = oculumRecognizeSkillDraft(
        freeText,
        subtraits: hiddenEyeStats,
      );
      final candidates = parsed.effects
          .where(
            (effect) =>
                !existing.contains(oculumStructuredEffectSemanticKey(effect)),
          )
          .toList();
      final selected = List<bool>.filled(candidates.length, true);
      final choice = await showDialog<List<OculumStructuredEffect>>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (_, refresh) => AlertDialog(
            title: Text(t('Riconosci testo libero', 'Recognize free text')),
            scrollable: true,
            content: SizedBox(
              width: 480,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (candidates.isEmpty)
                    Text(
                      t(
                        'Nessun nuovo effetto da aggiungere.',
                        'No new effects to add.',
                      ),
                    ),
                  for (var index = 0; index < candidates.length; index++)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: selected[index],
                      onChanged: (value) =>
                          refresh(() => selected[index] = value ?? false),
                      title: Text(
                        structuredEffectTypeLabel(candidates[index].type),
                      ),
                      subtitle: Text(
                        oculumStructuredEffectDescription(
                          candidates[index],
                          subtraits: hiddenEyeStats,
                          english: linguaInglese,
                        ),
                      ),
                    ),
                  if (parsed.unrecognizedText.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(t('Da configurare a mano', 'Configure manually')),
                    SelectableText(parsed.unrecognizedText),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialog).pop(),
                child: Text(t('Annulla', 'Cancel')),
              ),
              FilledButton(
                onPressed: selected.contains(true)
                    ? () => Navigator.of(dialog).pop([
                        for (var index = 0; index < candidates.length; index++)
                          if (selected[index]) candidates[index],
                      ])
                    : null,
                child: Text(t('Aggiungi selezionati', 'Add selected')),
              ),
            ],
          ),
        ),
      );
      if (!mounted || choice == null) return;
      final current = effects.map(oculumStructuredEffectSemanticKey).toSet();
      change(() {
        for (final effect in choice) {
          if (current.add(oculumStructuredEffectSemanticKey(effect))) {
            effects.add(effect);
          }
        }
        onChanged();
      });
    }

    Future<void> editEffect(int? index) async {
      final updated = await showStructuredEffectDialog(
        initial: index == null ? null : effects[index],
      );
      if (updated == null || !mounted) return;
      change(() {
        if (index == null) {
          effects.add(updated);
        } else {
          effects[index] = updated;
        }
        onChanged();
      });
    }

    // Existing effects can share a timestamp ID. Only disambiguate sibling
    // cards in this editor, preserving the IDs in the character sheet.
    final rowIds = <String>{};
    final editor = Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tertiaryColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.auto_fix_high, color: tertiaryColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Effetti strutturati', 'Structured effects'),
                  style: TextStyle(
                    color: tertiaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text('${effects.length}'),
            ],
          ),
          const SizedBox(height: 5),
          smallInfoText(
            t(
              'Facoltativi: il testo libero resta invariato. Gli effetti sono risolti nell’ordine mostrato.',
              'Optional: free text stays unchanged. Effects resolve in the shown order.',
            ),
          ),
          if (effects.isNotEmpty) ...[
            const SizedBox(height: 8),
            Column(
              key: ValueKey('structured_effects_$storageId'),
              mainAxisSize: MainAxisSize.min,
              children: List.generate(effects.length, (index) {
                final effect = effects[index];
                return Card(
                  key: rowIds.add(effect.id)
                      ? ValueKey('${storageId}_${effect.id}')
                      : ValueKey((storageId, effect.id, index)),
                  color: Colors.white.withValues(alpha: 0.045),
                  child: ListTile(
                    leading: Switch.adaptive(
                      value: effect.enabled,
                      onChanged: (value) {
                        change(() {
                          effect.enabled = value;
                          onChanged();
                        });
                      },
                    ),
                    title: Text(structuredEffectTypeLabel(effect.type)),
                    subtitle: Text(
                      oculumStructuredEffectDescription(
                        effect,
                        subtraits: hiddenEyeStats,
                        english: linguaInglese,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => unawaited(editEffect(index)),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) {
                        if (action == 'edit') {
                          unawaited(editEffect(index));
                          return;
                        }
                        change(() {
                          if (action == 'duplicate') {
                            effects.insert(index + 1, effect.copyWithNewId());
                          } else if (action == 'delete') {
                            effects.removeAt(index);
                          } else if (action == 'up' && index > 0) {
                            effects.insert(index - 1, effects.removeAt(index));
                          } else if (action == 'down' &&
                              index + 1 < effects.length) {
                            effects.insert(index + 1, effects.removeAt(index));
                          }
                          onChanged();
                        });
                      },
                      itemBuilder: (context) => <PopupMenuEntry<String>>[
                        if (index > 0)
                          const PopupMenuItem(
                            value: 'up',
                            child: Text('Sposta su'),
                          ),
                        if (index + 1 < effects.length)
                          const PopupMenuItem(
                            value: 'down',
                            child: Text('Sposta giù'),
                          ),
                        PopupMenuItem(
                          value: 'edit',
                          child: Text(t('Modifica', 'Edit')),
                        ),
                        PopupMenuItem(
                          value: 'duplicate',
                          child: Text(t('Duplica', 'Duplicate')),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(t('Elimina', 'Delete')),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () => unawaited(editEffect(null)),
                icon: const Icon(Icons.add),
                label: Text(t('Aggiungi effetto', 'Add effect')),
              ),
              if (previousEffects != null)
                OutlinedButton.icon(
                  onPressed: previousEffects.isEmpty
                      ? null
                      : () {
                          change(() {
                            effects
                              ..clear()
                              ..addAll(
                                previousEffects.map(
                                  (effect) => effect.copyForNextForm(),
                                ),
                              );
                            onChanged();
                          });
                        },
                  icon: const Icon(Icons.content_copy),
                  label: Text(
                    t(
                      'Copia dalla forma precedente',
                      'Copy from previous form',
                    ),
                  ),
                ),
              if (freeText.trim().isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => unawaited(reviewFreeText()),
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(
                    t('Riconosci testo libero', 'Recognize free text'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    return ExpansionTile(
      key: PageStorageKey(
        'effects_advanced_${storageId.isEmpty ? identityHashCode(effects) : storageId}',
      ),
      title: Text(
        t('Impostazioni avanzate · effetti', 'Advanced settings · effects'),
      ),
      subtitle: Text(
        '${effects.length} ${t('effetti configurati', 'configured effects')}',
      ),
      children: [editor],
    );
  }
}
