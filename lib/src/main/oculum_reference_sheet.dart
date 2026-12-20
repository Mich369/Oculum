part of '../../main.dart';

class _OculumZoomableImage extends StatefulWidget {
  const _OculumZoomableImage({required this.child});

  final Widget child;

  @override
  State<_OculumZoomableImage> createState() => _OculumZoomableImageState();
}

class _OculumZoomableImageState extends State<_OculumZoomableImage> {
  final _transform = TransformationController();
  Offset _doubleTapPosition = Offset.zero;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTapDown: (details) => _doubleTapPosition = details.localPosition,
      onDoubleTap: () {
        if (_transform.value.getMaxScaleOnAxis() > 1.01) {
          _transform.value = Matrix4.identity();
        } else {
          _transform.value = Matrix4.diagonal3Values(2, 2, 1)
            ..setTranslationRaw(
              -_doubleTapPosition.dx,
              -_doubleTapPosition.dy,
              0,
            );
        }
      },
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1,
        maxScale: 5,
        trackpadScrollCausesScale: true,
        child: widget.child,
      ),
    );
  }
}

String oculumReferenceEncounterInitiativeText(Map token) {
  final rollRaw = token['initiativeRoll'];
  final baseRaw = token['initiativeBase'];
  final roll = readIntValue(rollRaw);
  final base = readIntValue(baseRaw);
  final total = readIntValue(token['initiativeTotal']);
  if (rollRaw == null ||
      baseRaw == null ||
      (roll == 0 && base == 0 && total != 0)) {
    return 'Iniziativa ${max(0, total)}';
  }
  return 'Iniziativa $roll + $base = ${max(0, total)}';
}

String oculumReferenceEncounterTokenName(Map token) {
  if (token['forgottenByBalena'] == true) return oculumForgottenCharacterName;
  for (final key in const ['name', 'visibleTitleName', 'sheetTag', 'id']) {
    final value = '${token[key] ?? ''}'.trim();
    if (value.isNotEmpty && value != '???') return value;
  }
  final type = '${token['type'] ?? ''}'.trim();
  return type.isEmpty || type == '???' ? 'Partecipante' : type;
}

String oculumReferenceEncounterResourceUsage(
  Map token, {
  required int round,
  required String activeTurnKey,
}) {
  return oculumReferenceEncounterResourceUsageBadges(
    token,
    round: round,
    activeTurnKey: activeTurnKey,
  ).map((badge) => badge.key).join(' · ');
}

List<MapEntry<String, String>> oculumReferenceEncounterResourceUsageBadges(
  Map token, {
  required int round,
  required String activeTurnKey,
}) {
  final used = <MapEntry<String, String>>[];
  if (readBoolValue(token['actionUsed'])) {
    used.add(const MapEntry('A:1', 'Azioni usate 1'));
  }
  final normalReactionCount = readIntValue(token['reactionUsed']);
  final reactionUsedRound = readIntValue(
    token['reactionUsedRound'],
    fallback: round,
  );
  if (normalReactionCount > 0 && reactionUsedRound == round) {
    used.add(
      MapEntry('R:$normalReactionCount', 'Reazioni usate $normalReactionCount'),
    );
  }
  final fastReactionCount = readIntValue(token['reactionFastUsed']);
  final fastReactionTurnKey = '${token['reactionFastTurnKey'] ?? ''}';
  if (fastReactionCount > 0 &&
      (fastReactionTurnKey == activeTurnKey ||
          (activeTurnKey.isNotEmpty &&
              fastReactionTurnKey.startsWith('$activeTurnKey:')))) {
    used.add(
      MapEntry(
        'RV:$fastReactionCount',
        'Reazioni veloci usate $fastReactionCount',
      ),
    );
  }
  return used;
}

int oculumReactionRefreshRollBonus({
  required int pendingBonus,
  required int normalMaximum,
  required int normalUsed,
  required int fastMaximum,
  required int fastUsed,
  int maximumBonus = 12,
  int bonusPerUnusedReaction = 3,
  Random? random,
}) {
  final unusedNormal = max(0, normalMaximum - normalUsed).toInt();
  final unusedFast = max(0, fastMaximum - fastUsed).toInt();
  var bonus =
      max(0, pendingBonus).toInt() +
      unusedNormal * max(0, bonusPerUnusedReaction).toInt();
  bonus += unusedFast * 9;
  return min(max(0, maximumBonus).toInt(), bonus).toInt();
}

// ignore_for_file: invalid_use_of_protected_member

extension _OculumReferenceSheet on _OculumHomePageState {
  Widget visibleTitleIdentitySelector({
    bool compact = true,
    bool includeName = true,
  }) {
    return PopupMenuButton<OculumTitle>(
      tooltip: t('Scegli titolo visibile', 'Choose visible title'),
      color: secondaryColor,
      onSelected: (title) {
        setState(() {
          final previous = titoloSempreVisibile?.nome ?? '';
          final all = [...titoli, ...trattiRazziali];
          for (final other in all) {
            other.sempreVisibile = identical(other, title);
            other.visibleSelectionManual = identical(other, title);
          }
          oculumNormalizeAlwaysVisibleTitles(all, racialTraits: trattiRazziali);
          aggiungiLog(
            'Titolo visibile: [$previous] → [${titoloSempreVisibile?.nome ?? ""}].',
          );
          invalidateDerivedDataCaches();
        });
        syncMasterInitiativeVisibleTitle(schedaCorrente);
        programmaSalvataggio();
      },
      itemBuilder: (_) {
        final all = [...titoli, ...trattiRazziali]
          ..sort((a, b) => (b.evoluto ? 1 : 0).compareTo(a.evoluto ? 1 : 0));
        final hasEvolved = all.any((title) => title.evoluto);
        return [
          for (final title in all)
            PopupMenuItem<OculumTitle>(
              value: title,
              enabled:
                  (!hasEvolved || title.evoluto) &&
                  oculumTitleCanBeAlwaysVisible(title, all),
              child: Text(
                '${title.nome}${hasEvolved && !title.evoluto
                    ? " · ${t('evoluzione necessaria', 'evolution required')}"
                    : !title.equipaggiato
                    ? " · ${t('da equipaggiare', 'equip first')}"
                    : ""}',
                style: TextStyle(
                  color: hasEvolved && !title.evoluto || !title.equipaggiato
                      ? primaryColor.withValues(alpha: .35)
                      : primaryColor,
                ),
              ),
            ),
        ];
      },
      child: GestureDetector(
        onSecondaryTap: openVisibleTitleIdentity,
        onLongPress: openVisibleTitleIdentity,
        child: Text(
          '${includeName ? "${nomeController.text.trim().isEmpty ? t('Il tuo personaggio', 'Your character') : nomeController.text} | " : ""}${titoloSempreVisibile?.nome ?? t('Scegli titolo', 'Choose title')}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: compact ? 22 : 30,
            fontFamily: 'serif',
            fontWeight: FontWeight.w600,
            color: primaryColor,
          ),
        ),
      ),
    );
  }

  Future<void> openVisibleTitleIdentity([OculumTitle? selected]) async {
    final title = selected ?? titoloSempreVisibile;
    if (title == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: secondaryColor,
        title: Text(title.nome, style: TextStyle(color: primaryColor)),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                campoModello(
                  label: t('Nome Titolo', 'Title name'),
                  initialValue: title.nome,
                  onChanged: (value) {
                    setState(() => title.nome = value);
                    syncMasterInitiativeVisibleTitle(schedaCorrente);
                    programmaSalvataggio();
                  },
                ),
                SizedBox(height: 12),
                campoModello(
                  label: t('Leggenda', 'Legend'),
                  initialValue: title.leggenda,
                  maxLines: 5,
                  onChanged: (value) {
                    setState(() => title.leggenda = value);
                    syncMasterInitiativeVisibleTitle(schedaCorrente);
                    programmaSalvataggio();
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              final racial = trattiRazziali.any(
                (item) => identical(item, title),
              );
              final index = (racial ? trattiRazziali : titoli).indexOf(title);
              _expandedFunctionSections.add(
                '${racial ? "racial_trait" : "title"}_${currentSheetScrollId()}_$index',
              );
              vaiAllaFunzione(
                page: 2,
                anchorId: titleEditorAnchorId(title, trattoRazziale: racial),
                logTitle: title.nome,
              );
            },
            child: Text(t('Apri scheda', 'Open entry')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('Chiudi', 'Close')),
          ),
        ],
      ),
    );
  }

  Widget referenceCombatDetails() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      gothicPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            sectionTitle(
              t('Attacco, difesa e bonus', 'Attack, defense and bonuses'),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in <(String, int, IconData)>[
                  ('VC', vc(), Icons.flash_on),
                  ('CM', cm(), Icons.shield_outlined),
                  (
                    t('Danni inflitti', 'Damage dealt'),
                    dannoTotale(),
                    Icons.sports_martial_arts,
                  ),
                  (t('Difesa', 'Defense'), difesa(), Icons.security),
                ])
                  OutlinedButton.icon(
                    onPressed: () => rollSheetValue(
                      entry.$1,
                      entry.$2,
                      applyGlobalRollModifier: false,
                    ),
                    icon: Icon(entry.$3),
                    label: Text('${entry.$1}: ${entry.$2}'),
                  ),
              ],
            ),
            SizedBox(height: 14),
            for (final entry in <(String, TextEditingController)>[
              ('Bonus danno', attaccoRapidoController),
              ('Bonus VC', vcRapidoController),
              ('Bonus CM', cmRapidoController),
              ('Bonus difesa', difesaRapidaController),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: campoTesto(label: entry.$1, controller: entry.$2),
              ),
          ],
        ),
      ),
      combatOverviewPanel(dense: false),
    ],
  );

  Widget referenceTurnControls() => ListenableBuilder(
    listenable: Listenable.merge([
      diceOverlayRevision,
      activeSheetSummaryRevision,
    ]),
    builder: (_, _) => referenceTurnControlsBody(),
  );

  Widget referenceTurnControlsBody() {
    final remote = !referenceUsesLocalTurnState;
    final encounter = referenceTurnEncounter();
    final encounterId = '${encounter['encounterId'] ?? ''}';
    final hasFight = (encounter['tokens'] as List? ?? const []).isNotEmpty;
    final inRole = _roleTurnLabel(encounter, sheetTagAt(schedaCorrente)) != null;
    final round = readIntValue(encounter['round']);
    final label = hasFight
        ? referenceTurnStatusText()
        : t('Turno $playerReportedTurn', 'Turn $playerReportedTurn');
    final cynervailPhase = hasFight && !inRole
        ? cynervailFightPhaseLabel(encounter)
        : null;
    final canStep = !remote || realtimeIsCoMasterRole;
    void step(int delta) {
      if (hasFight) {
        stepReferenceTurn(delta, encounterId);
      } else {
        setPlayerReportedTurn(playerReportedTurn + delta);
      }
    }

    final turnBar = Container(
      key: const ValueKey('reference_combat_turn_status'),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: Color(0xff14212e),
        border: Border.all(color: Color(0xff51718f)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        children: [
          realmIndicator(),
          worldClockBar(),
          IconButton(
            tooltip: !canStep
                ? 'Il Master gestisce il turno'
                : 'Turno precedente',
            visualDensity: VisualDensity.compact,
            onPressed: canStep ? () => step(-1) : null,
            icon: Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Tooltip(
              message: label,
              child: turnResetGesture(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, softWrap: true),
                    if (hasFight && !inRole)
                      Text(
                        t('Round $round', 'Round $round'),
                        style: TextStyle(
                          fontSize: 11,
                          color: primaryColor.withValues(alpha: .7),
                        ),
                      ),
                    if (cynervailPhase != null)
                      Text(
                        cynervailPhase,
                        style: const TextStyle(fontSize: 11),
                      ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: !canStep
                ? 'Il Master gestisce il turno'
                : 'Turno successivo',
            visualDensity: VisualDensity.compact,
            onPressed: canStep ? () => step(1) : null,
            icon: Icon(Icons.chevron_right),
          ),
          if (canManageFightTeams(encounterId))
            IconButton(
              key: const ValueKey('reference_fight_teams'),
              tooltip: t('Squadre del Fight', 'Fight teams'),
              visualDensity: VisualDensity.compact,
              onPressed: () => showReferenceFightTeams(encounterId),
              icon: const Icon(Icons.groups_outlined),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (_, constraints) {
        final remaining = currentSheetInitiativeRemaining(compact: true);
        if (hasFight && _eivaAnchor(encounterId) != null) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              turnBar,
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                children: [remaining, eivaLaunchButton(encounterId)],
              ),
            ],
          );
        }
        if (constraints.maxWidth < 560) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              turnBar,
              const SizedBox(height: 6),
              Align(alignment: Alignment.centerRight, child: remaining),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: turnBar),
            const SizedBox(width: 10),
            remaining,
          ],
        );
      },
    );
  }

  Widget referenceSubtraitsPanel() => ValueListenableBuilder<int>(
    valueListenable: activeSheetSummaryRevision,
    builder: (context, revision, child) => gothicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sectionTitle(t('Sottotratti', 'Subtraits')),
          if (oculumStarterSubtraitPointsRemaining(
                appliedTutorialSubtraitPoints,
              ) >
              0)
            OutlinedButton.icon(
              onPressed: showStarterSubtraitPointsDialog,
              icon: Icon(Icons.add_circle_outline),
              label: Text(
                'Punti iniziali disponibili: ${oculumStarterSubtraitPointsRemaining(appliedTutorialSubtraitPoints)} · massimo 3 per sottotratto',
              ),
            ),
          if (assignableSubtraitPoints > 0) ...[
            Text('Punti da assegnare: $assignableSubtraitPoints'),
            for (final stat in hiddenEyeStats.where((s) => s.id != 'fortuna'))
              ListTile(
                title: Text(stat.nome),
                trailing: IconButton(
                  tooltip: 'Assegna un punto',
                  icon: Icon(Icons.add),
                  onPressed: () {
                    setState(() {
                      stat.valore++;
                      assignableSubtraitPoints--;
                    });
                    notifyHiddenEyeStatChanged(stat);
                    programmaSalvataggio();
                    notifyActiveSheetSummaryChanged();
                  },
                ),
              ),
          ],
          if (haPermessiMaster)
            TextButton.icon(
              onPressed: () async {
                final controller = TextEditingController(text: '0');
                final amount = await showDialog<int>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('Assegna punti sottotratti'),
                    content: TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Punti concessi dal Master',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text('Annulla'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(
                          ctx,
                          max(0, readIntValue(controller.text)),
                        ),
                        child: Text('Aggiungi'),
                      ),
                    ],
                  ),
                );
                if (amount != null && mounted) {
                  setState(() => assignableSubtraitPoints += amount);
                  programmaSalvataggio();
                  notifyActiveSheetSummaryChanged();
                }
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => controller.dispose(),
                );
              },
              icon: Icon(Icons.stars_outlined),
              label: Text('Concedi punti'),
            ),

          for (final group in [
            'resilienza',
            'volonta',
            'materia',
            'oculum',
            'altro',
          ]) ...[
            if (hiddenEyeStats.any(
              (stat) => hiddenEyeStatGroup(stat.id) == group,
            ))
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  hiddenEyeGroupLabel(group),
                  style: TextStyle(
                    color: statFormulaColor(group),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final stat in hiddenEyeStats.where(
                  (stat) => hiddenEyeStatGroup(stat.id) == group,
                ))
                  Tooltip(
                    waitDuration: Duration(milliseconds: 450),
                    constraints: BoxConstraints(
                      maxWidth: min(360, MediaQuery.sizeOf(context).width - 32),
                    ),
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xff19131b), Color(0xff0b0a0e)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: statFormulaColor(group).withValues(alpha: .72),
                      ),
                      boxShadow: [
                        BoxShadow(color: Colors.black87, blurRadius: 16),
                      ],
                    ),
                    textStyle: TextStyle(
                      fontFamily: 'Poppins',
                      color: Color(0xffeadfc8),
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                    richMessage: TextSpan(
                      children: [
                        TextSpan(
                          text: '${stat.nome} — A cosa serve\n',
                          style: TextStyle(
                            color: statFormulaColor(group),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextSpan(
                          text:
                              '${stat.descrizione.split('Bonus:').first.trim()}\n\n',
                        ),
                        TextSpan(
                          text: 'Formula\n',
                          style: TextStyle(
                            color: Color(0xffcda86c),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextSpan(text: subtraitFormulaHelp(stat)),
                      ],
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: statFormulaColor(group).withValues(alpha: .62),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: statFormulaColor(
                              group,
                            ).withValues(alpha: .10),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          minimumSize: Size(0, 34),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => rollSheetSubtrait(stat),
                        child: Text(
                          '${stat.nome} · ${hiddenEyeTotal(stat) >= 0 ? '+' : ''}${hiddenEyeTotal(stat)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
  );

  Future<void> mostraRitrattoIngrandito() async {
    final bytes = immaginePersonaggio;
    final asset =
        oculumMemoryEyeAsset(portraitEyeRole) ?? 'assets/icon/oculum_eye.png';
    await oculumShowDialogUntilClosed<void>(
      context: context,
      builder: (dialogContext) {
        final size = MediaQuery.sizeOf(dialogContext);
        final side = max(
          80.0,
          min(600.0, min(size.width - 64, size.height - 180)),
        );
        return AlertDialog(
          key: const ValueKey('portrait-enlarged-dialog'),
          title: Text(t('Ritratto ingrandito', 'Enlarged portrait')),
          content: SizedBox.square(
            dimension: side,
            child: GestureDetector(
              onTap: bytes == null ? null : mostraAzioniImmaginePersonaggio,
              child: _OculumZoomableImage(
                child: bytes == null
                    ? Image.asset(asset, fit: BoxFit.contain)
                    : Image.memory(
                        bytes,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
              ),
            ),
          ),
          actions: [
            if (bytes != null)
              TextButton.icon(
                onPressed: copiaImmaginePersonaggioNegliAppunti,
                icon: const Icon(Icons.copy),
                label: const Text('Copia'),
              ),
            if (bytes != null)
              TextButton.icon(
                onPressed: scaricaImmaginePersonaggio,
                icon: const Icon(Icons.download),
                label: const Text('Scarica'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('Chiudi', 'Close')),
            ),
          ],
        );
      },
    );
  }

  Widget referenceCharacterPage() {
    final requested = referenceRequestedAnchor;
    String groupFor(String anchor) => switch (anchor) {
      'sheet_image' => 'portrait',
      'sheet_identity' => 'identity',
      'sheet_subtraits' => 'subtraits',
      'sheet_initiative' => 'initiative',
      'sheet_race' => 'race',
      'sheet_exp' => 'experience',
      'sheet_party' => 'party',
      'sheet_command_center' => 'commands',
      'sheet_combat_values' => 'combat',
      'sheet_values' => 'values',
      'sheet_stats' => 'stats',
      _ when anchor.startsWith('sheet_editable') => 'editable',
      _
          when anchor.startsWith('sheet_hp') ||
              anchor.startsWith('sheet_shield') =>
        'health',
      _
          when anchor.startsWith('sheet_damage') ||
              anchor.startsWith('sheet_heal') =>
        'damage',
      _
          when anchor.startsWith('sheet_attack') ||
              anchor.startsWith('sheet_defense') =>
        'combat',
      _ => '',
    };
    Widget fold(
      String id,
      String label,
      String anchor,
      IconData icon,
      Widget Function() content,
    ) => (id == 'editable' && !requested.startsWith('sheet_editable'))
        ? const SizedBox.shrink()
        : (referenceSheetSection == 'statistics' &&
                      !{
                        'stats',
                        'editable',
                        'health',
                        'oculum',
                        'values',
                      }.contains(id) ||
                  referenceSheetSection == 'general' &&
                      {'stats', 'values', 'editable'}.contains(id)) &&
              groupFor(requested) != id
        ? const SizedBox.shrink()
        : referenceDetailTile(
            label,
            anchor,
            icon,
            content,
            requested: groupFor(requested) == id,
          );
    Widget meter(
      String name,
      String label,
      int current,
      int maximum,
      Color color, {
      bool hidden = false,
      bool shields = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                shields ? Icons.favorite_outline : Icons.visibility_outlined,
                size: 15,
                color: color,
              ),
              const SizedBox(width: 6),
              Expanded(child: Text(name)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        label,
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (shields && !hidden && vitalMemoryPendingHealing() > 0)
                      Text(
                        'Ricordo Vitale +${vitalMemoryPendingHealing()}',
                        style: TextStyle(
                          fontSize: 10,
                          color: vitalMemoryThemeColor(),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 5),
          if (!hidden)
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: backgroundBottomColor,
                border: Border.all(color: color.withValues(alpha: .35)),
                borderRadius: BorderRadius.circular(5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  children: [
                    TweenAnimationBuilder<double>(
                      key: ValueKey(
                        'reference-meter-$shields-${currentSheetScrollId()}',
                      ),
                      tween: Tween(
                        end: maximum > 0
                            ? (current / maximum).clamp(0.0, 1.0)
                            : 0.0,
                      ),
                      duration:
                          MediaQuery.disableAnimationsOf(context) ||
                              oculumThemePresentation.value.motion ==
                                  OculumThemeMotion.disabled
                          ? Duration.zero
                          : const Duration(milliseconds: 380),
                      curve: Curves.easeOutCubic,
                      builder: (context, fraction, _) {
                        final palette = lifeBarGradient(
                          stileBarraVita,
                          oculumHealthColor(fraction),
                        );
                        return LinearProgressIndicator(
                          value: fraction,
                          minHeight: 8,
                          color: shields ? palette[palette.length ~/ 2] : color,
                          backgroundColor: color.withValues(alpha: .15),
                        );
                      },
                    ),
                    if (shields &&
                        maximum > 0 &&
                        maximum > current &&
                        vitalMemoryPendingHealing() > 0)
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor:
                                ((max(0, current) +
                                            vitalMemoryPendingHealing()) /
                                        maximum)
                                    .clamp(0.0, 1.0),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FractionallySizedBox(
                                widthFactor:
                                    min(
                                      vitalMemoryPendingHealing(),
                                      maximum - max(0, current),
                                    ) /
                                    min(
                                      maximum,
                                      max(0, current) +
                                          vitalMemoryPendingHealing(),
                                    ),
                                child: ColoredBox(
                                  color: vitalMemoryThemeColor().withValues(
                                    alpha: .72,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (shields && scudo() > 0)
                      LinearProgressIndicator(
                        key: ValueKey('reference_shield_bar'),
                        value: maximum > 0
                            ? (scudo() / maximum).clamp(0.0, 1.0)
                            : 0,
                        minHeight: 8,
                        color: Color(0xFF44A7FF),
                        backgroundColor: Colors.transparent,
                      ),
                    if (shields && scudoOculum() > 0)
                      LinearProgressIndicator(
                        key: ValueKey('reference_oculum_shield_bar'),
                        value: maximum > 0
                            ? (scudoOculum() / maximum).clamp(0.0, 1.0)
                            : 0,
                        minHeight: 8,
                        color: eyePupilGlowColor,
                        backgroundColor: Colors.transparent,
                      ),
                  ],
                ),
              ),
            ),
          if (shields && !hidden && broodMaximumHp() > 0)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.bug_report_outlined,
                        size: 13,
                        color: Color(0xFFE44D5E),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          t('Nidiata · larve', 'Brood · larvae'),
                          style: const TextStyle(
                            color: Color(0xFFE44D5E),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${broodRemainingHp()}/${broodMaximumHp()}',
                        key: const ValueKey('larval_brood_health_label'),
                        style: const TextStyle(
                          color: Color(0xFFE44D5E),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      key: const ValueKey('larval_brood_health_bar'),
                      value: (broodRemainingHp() / broodMaximumHp()).clamp(
                        0.0,
                        1.0,
                      ),
                      minHeight: 8,
                      color: const Color(0xFFE44D5E),
                      backgroundColor: const Color(0xFF4A1720),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    final hero = gothicPanel(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 500;
          final portrait = SizedBox(
            key: const ValueKey('reference_portrait_frame'),
            width: compact ? 88 : 128,
            height: compact ? 72 : 104,
            child: OculumThemeSheetFrame(
              role: OculumThemeFrameRole.portrait,
              sheetId: currentSheetScrollId(),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: tertiaryColor.withValues(alpha: .65),
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: GestureDetector(
                    onTap: mostraRitrattoIngrandito,
                    onLongPress: immaginePersonaggio == null
                        ? null
                        : mostraAzioniImmaginePersonaggio,
                    onSecondaryTap: immaginePersonaggio == null
                        ? null
                        : copiaImmaginePersonaggioNegliAppunti,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (portraitShowEyeBehind ||
                            immaginePersonaggio == null)
                          Center(
                            child: Image.asset(
                              oculumMemoryEyeAsset(portraitEyeRole) ??
                                  'assets/icon/oculum_eye.png',
                              width: compact ? 54 : 82,
                            ),
                          ),
                        if (immaginePersonaggio != null)
                          Image.memory(
                            immaginePersonaggio!,
                            fit: BoxFit.contain,
                            cacheWidth: 320,
                          ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: IconButton(
                            key: const ValueKey('portrait-enlarge'),
                            tooltip: t('Ingrandisci immagine', 'Enlarge image'),
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            icon: const Icon(Icons.open_in_full, size: 15),
                            onPressed: mostraRitrattoIngrandito,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              portrait,
              SizedBox(width: compact ? 12 : 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: visibleTitleIdentitySelector(compact: compact),
                        ),
                        TextButton(
                          onPressed: () => vaiAllaFunzione(
                            page: 0,
                            anchorId: 'sheet_identity',
                          ),
                          child: Text(t('Modifica', 'Edit')),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${tipoSchedaPersonaggio(schedaCorrente)} · ${t('Livello', 'Level')} ${leggiNumero(livelloController)} · ${t('Grado', 'Grade')} ${leggiNumero(gradoController)}',
                          style: TextStyle(
                            color: primaryColor.withValues(alpha: .72),
                            fontSize: 12,
                          ),
                        ),
                        knownPowerBadge(
                          sheetTagAt(schedaCorrente),
                          showMasterReserve: true,
                        ),
                      ],
                    ),
                    racialCapabilitiesPanel(),
                    meter(
                      healthShieldLabel(),
                      hpReadoutProtetto(),
                      hpCorrenti(),
                      maxHp(),
                      statFormulaColor('resilienza'),
                      hidden: vitaAfonaAttiva(),
                      shields: true,
                    ),
                    if (referenceOculumFlames) referenceOculumFlameBar(),
                    if (!referenceOculumFlames)
                      meter(
                        'Oculum',
                        '${oculumTotale()}/${oculumDisplayMassimo()}',
                        oculumTotale(),
                        oculumDisplayMassimo(),
                        statFormulaColor('oculum'),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
    return OculumThemeSheetBackdrop(
      sheetId: currentSheetScrollId(),
      // The shell paints one continuous background behind this page and menu.
      paintScene: false,
      child: SingleChildScrollView(
        key: sheetScrollKey('sheet'),
        padding: responsivePagePadding(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!modalitaDesktop || phoneCompactUi)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final section in [
                      ('general', t('Generale', 'General')),
                      ('statistics', t('Statistiche', 'Statistics')),
                    ])
                      ChoiceChip(
                        label: Text(section.$2),
                        selected: referenceSheetSection == section.$1,
                        onSelected: (_) => setState(() {
                          referenceSheetSection = section.$1;
                          referenceRequestedAnchor = '';
                        }),
                      ),
                    if (!phoneCompactUi)
                      TextButton.icon(
                        onPressed: () => vaiAllaFunzione(page: 3),
                        icon: Icon(Icons.auto_awesome_outlined),
                        label: Text('Oculum Art'),
                      ),
                    if (!phoneCompactUi)
                      TextButton.icon(
                        onPressed: () => vaiAllaFunzione(page: 6),
                        icon: Icon(Icons.inventory_2_outlined),
                        label: Text(t('Inventario', 'Inventory')),
                      ),
                    if (!phoneCompactUi)
                      TextButton.icon(
                        onPressed: () => vaiAllaFunzione(page: 5),
                        icon: Icon(Icons.menu_book_outlined),
                        label: Text(t('Diario', 'Diary')),
                      ),
                    if (!phoneCompactUi)
                      TextButton.icon(
                        onPressed: openResistanceDetails,
                        icon: Icon(Icons.shield_outlined),
                        label: Text('Resistenze'),
                      ),
                  ],
                ),
              ),
            OculumThemeSheetFrame(sheetId: currentSheetScrollId(), child: hero),
            OculumThemeRelicBanner(
              dense: phoneCompactUi,
              sheetId: currentSheetScrollId(),
              onChoose: chooseCurrentSheetRelic,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  setState(
                    () => referenceOculumFlames = !referenceOculumFlames,
                  );
                  programmaSalvataggio();
                },
                icon: Icon(
                  referenceOculumFlames
                      ? Icons.view_agenda_outlined
                      : Icons.local_fire_department_outlined,
                  size: 16,
                ),
                label: Text(
                  referenceOculumFlames
                      ? t('Oculum: usa la barra', 'Oculum: use the bar')
                      : t('Oculum: usa le fiammelle', 'Oculum: use the flames'),
                ),
              ),
            ),
            if (!phoneCompactUi) referenceStatStrip(),
            if (referenceSheetSection == 'statistics')
              referenceStatisticsEditor(),
            if (referenceSheetSection == 'general')
              gothicPanel(
                actionGroup: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          t('Tiri e azioni', 'Rolls and actions'),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: tertiaryColor,
                          ),
                        ),
                        referenceTurnControls(),
                        onlineAttackButton(),
                        if (isMountedInMecha)
                          OutlinedButton.icon(
                            key: const ValueKey('exit_mecha'),
                            onPressed: () => unawaited(exitMecha()),
                            icon: const Icon(Icons.logout),
                            label: const Text('Esci dal mecha · Azione'),
                          ),
                      ],
                    ),
                    SizedBox(height: 10),
                    responsiveBattleActions([
                      if (parasiteOwnerLocked) parasiteEscapePanel(),
                      if (!parasiteOwnerLocked) ...[
                        FilledButton.icon(
                          key: const ValueKey('mobile-attack'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Color(0xff491c24),
                            foregroundColor: Color(0xffffddd4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                              side: BorderSide(color: Color(0xffad5559)),
                            ),
                          ),
                          onPressed: () => showCombatActionPanel(
                            OculumCombatAbilityRole.attack,
                          ),
                          icon: Icon(Icons.casino_outlined),
                          label: Text(t('Attacco', 'Attack')),
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('mobile-defense'),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Color(0xff142a40),
                            foregroundColor: Color(0xffd6eaff),
                            side: BorderSide(color: Color(0xff517dab)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          onPressed: () => showCombatActionPanel(
                            OculumCombatAbilityRole.defense,
                          ),
                          icon: Icon(Icons.shield_outlined),
                          label: Text(t('Difesa', 'Defense')),
                        ),
                        schivataOculumActionButton(),
                        advantageActionButton(),
                        ...dustFusionButtons(),
                        if (oculumTiroLimiteRegola() > 0)
                          rollEmpowermentButton(),
                        if (hasGrowingPreparedSkill)
                          OutlinedButton.icon(
                            key: const ValueKey('prepared_skill_grow'),
                            onPressed: growPreparedSkill,
                            icon: const Icon(Icons.bolt),
                            label: Text(
                              'Carica · +${(planarState['preparedSkill'] as Map)['power']}% Danni',
                            ),
                          ),
                        OutlinedButton.icon(
                          key: const ValueKey('mobile-support'),
                          onPressed: () => showCombatActionPanel(
                            OculumCombatAbilityRole.support,
                          ),
                          icon: Icon(Icons.volunteer_activism_outlined),
                          label: Text(
                            t('Supporto e utilità', 'Support and utility'),
                          ),
                        ),
                        if (bestCombatScoutStat() != null)
                          OutlinedButton.icon(
                            onPressed: scoutCombatTarget,
                            icon: const Icon(Icons.search),
                            label: Text(
                              '${bestCombatScoutStat()!.nome} +${hiddenEyeTotal(bestCombatScoutStat()!)}',
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => rollSheetValue(
                            'Iniziativa',
                            iniziativa(),
                            applyGlobalRollModifier: false,
                          ),
                          icon: Icon(Icons.bolt_outlined),
                          label: Text(
                            '${t('Iniziativa', 'Initiative')} +${iniziativa()}',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tertiaryColor,
                            side: BorderSide(color: tertiaryColor),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => apriDannoCuraDalCentroPartita(),
                          icon: Icon(Icons.favorite_outline),
                          label: Text(
                            t(
                              'Danni subiti e cura',
                              'Damage taken and healing',
                            ),
                          ),
                        ),
                      ],
                    ]),
                    SizedBox(height: 8),
                    masterRequestedRollsPanel(),
                    onlineCombatRequestsPanel(),
                    escapeRequestsPanel(),
                    criticalEscapeRescuePanel(),
                    corruptionCommandsPanel(),
                    Text(
                      '${t('Danni inflitti', 'Damage dealt')}: ${dannoTotale()} · ${t('Difesa totale', 'Total defense')}: ${difesa()} · ${t('I Sottotratti sono tiri alternativi', 'Subtraits are alternative rolls')}',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            if (phoneCompactUi) referenceStatStrip(),
            if (referenceSheetSection == 'general')
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  fold(
                    'subtraits',
                    t('Sottotratti', 'Subtraits'),
                    'sheet_subtraits',
                    Icons.visibility_outlined,
                    referenceSubtraitsPanel,
                  ),
                  fold(
                    'initiative',
                    t('Turnistica', 'Turn order'),
                    'sheet_initiative',
                    Icons.swap_vert,
                    referenceEncounterSlots,
                  ),
                ],
              ),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                fold(
                  'commands',
                  t('Centro combattimento', 'Combat center'),
                  'sheet_command_center',
                  Icons.auto_stories_outlined,
                  sheetCommandCenter,
                ),
                fold(
                  'combat',
                  t('Attacco, difesa e bonus', 'Attack, defense and bonuses'),
                  'sheet_combat_values',
                  Icons.shield_outlined,
                  referenceCombatDetails,
                ),
                fold(
                  'health',
                  t('Vita, scudi e condizioni', 'HP, shields and conditions'),
                  'sheet_hp',
                  Icons.favorite_outline,
                  hpModePanel,
                ),
                referenceDetailTile(
                  'Occhi dei Caduti attivi · ${occhiCaduti.where((eye) => '${eye['ownerSheetId'] ?? ''}' == sheetTagAt(schedaCorrente) && readBoolValue(eye['active']) && !oculumFallenEyeIsDead(eye)).length}',
                  'sheet_fallen_eyes_active',
                  Icons.visibility,
                  fallenEyesPage,
                ),
                fold(
                  'damage',
                  t('Danni subiti e cura', 'Damage taken and healing'),
                  'sheet_damage_heal',
                  Icons.healing_outlined,
                  damageHealPanel,
                ),
                fold(
                  'values',
                  t('Valori e formule', 'Values and formulas'),
                  'sheet_values',
                  Icons.functions,
                  () => mainValuesOverviewPanel(dense: true),
                ),
                fold(
                  'editable',
                  t('Modifica statistiche', 'Edit stats'),
                  'sheet_editable_values',
                  Icons.tune,
                  editableMainValuesDropdown,
                ),
                fold(
                  'experience',
                  t('Esperienza e progressione', 'Experience and progression'),
                  'sheet_exp',
                  Icons.auto_awesome_outlined,
                  experiencePanel,
                ),
                fold(
                  'identity',
                  t('Nome e identità', 'Name and identity'),
                  'sheet_identity',
                  Icons.badge_outlined,
                  () => sheetIdentityEditorPanel(dense: true),
                ),
                fold(
                  'race',
                  t('Stirpe e origine', 'Lineage and origin'),
                  'sheet_race',
                  Icons.history_edu_outlined,
                  raceIdentityPanel,
                ),
                fold(
                  'portrait',
                  t('Ritratto e Occhio', 'Portrait and Eye'),
                  'sheet_image',
                  Icons.portrait_outlined,
                  () => Center(
                    child: ConstrainedBox(
                      key: ValueKey('reference_portrait_preview'),
                      constraints: BoxConstraints(maxWidth: 390),
                      child: oculumEyeBox(),
                    ),
                  ),
                ),
                fold(
                  'party',
                  t('Party e alleati', 'Party and allies'),
                  'sheet_party',
                  Icons.groups_outlined,
                  partyPanel,
                ),
                referenceDetailTile(
                  t('Dadi rapidi', 'Quick dice'),
                  'sheet_dice_quick',
                  Icons.casino_outlined,
                  () => sheetDiceDropdownPanel(dense: true),
                ),
                if (!referenceOculumFlames)
                  fold(
                    'oculum',
                    t('Oculum completo e fiammelle', 'Full Oculum and flames'),
                    'reference_oculum_full',
                    Icons.local_fire_department_outlined,
                    oculumResourcePanel,
                  ),
                fold(
                  'stats',
                  t('Dettagli delle statistiche', 'Stat details'),
                  'sheet_stats',
                  Icons.insights_outlined,
                  () => statsOverviewPanel(dense: true),
                ),
                if (referenceSheetSection == 'general')
                  fold(
                    'tools',
                    t('Azioni e consultazione', 'Actions and reference'),
                    'sheet_quick_glance',
                    Icons.explore_outlined,
                    () => Column(
                      children: [
                        occhiataVeloceRaWidget(),
                        quickLoreButtonsPanel(),
                        manualQuickToolsPanel(),
                        gradeBonusActionButton(),
                      ],
                    ),
                  ),
              ],
            ),
            ValueListenableBuilder<int>(
              valueListenable: diceResultRevision,
              builder: (context, revision, child) =>
                  dadoMostrato.isEmpty && sheetRollReview == null
                  ? sheetWeakPointSummary()
                  : diceResultPanel(),
            ),
          ],
        ),
      ),
    );
  }

  Widget referenceStatStrip() => OculumHoverSurface(
    secondaryControls: true,
    builder: (context, opacity) => ValueListenableBuilder<int>(
      valueListenable: activeSheetSummaryRevision,
      builder: (context, revision, child) => LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          final stats = [
            ('resilienza', t('Resilienza', 'Resilience'), resilienzaTotale()),
            ('volonta', t('Volontà', 'Will'), volontaTotale()),
            ('materia', t('Materia', 'Matter'), materiaTotale()),
            ('oculum', 'Oculum', oculumTotale()),
          ];
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                for (var i = 0; i < stats.length; i++) ...[
                  if (i > 0) SizedBox(width: 6),
                  Expanded(
                    child: OculumThemeSheetFrame(
                      role: OculumThemeFrameRole.statistics,
                      sheetId: currentSheetScrollId(),
                      child: Material(
                        animationDuration: oculumSurfaceAnimationDurationOf(
                          context,
                        ),
                        color: oculumSurfaceColor(
                          backgroundBottomColor,
                          opacity,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(
                            color: statFormulaColor(
                              stats[i].$1,
                            ).withValues(alpha: .55),
                          ),
                        ),
                        child: Ink(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                oculumSurfaceColor(
                                  Color.lerp(
                                    backgroundBottomColor,
                                    statFormulaColor(stats[i].$1),
                                    .09,
                                  )!,
                                  opacity,
                                ),
                                oculumSurfaceColor(
                                  backgroundBottomColor,
                                  opacity,
                                ),
                              ],
                            ),
                          ),
                          child: InkWell(
                            key: ValueKey('sheet_stat_roll_${stats[i].$1}'),
                            borderRadius: BorderRadius.circular(8),
                            hoverColor: statFormulaColor(
                              stats[i].$1,
                            ).withValues(alpha: .09),
                            splashColor: statFormulaColor(
                              stats[i].$1,
                            ).withValues(alpha: .18),
                            onTap: () =>
                                rollSheetStat(stats[i].$2, stats[i].$3),
                            onLongPress: () => vaiAllaFunzione(
                              page: 0,
                              anchorId: 'sheet_editable_values_${stats[i].$1}',
                            ),
                            child: Semantics(
                              button: true,
                              label:
                                  '${stats[i].$2} ${stats[i].$3}. ${t('Tocca per tirare; tieni premuto per modificare.', 'Tap to roll; hold to edit.')}',
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: compact ? 4 : 12,
                                  vertical: compact ? 9 : 10,
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      switch (stats[i].$1) {
                                        'resilienza' => Icons.favorite_outline,
                                        'volonta' =>
                                          Icons.local_fire_department_outlined,
                                        'materia' => Icons.shield_outlined,
                                        _ => Icons.visibility_outlined,
                                      },
                                      size: compact ? 15 : 18,
                                      color: statFormulaColor(stats[i].$1),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      stats[i].$2,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: compact ? 10 : 13,
                                        color: primaryColor,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      '${stats[i].$3}',
                                      style: TextStyle(
                                        fontSize: compact ? 21 : 28,
                                        fontWeight: FontWeight.w700,
                                        color: statFormulaColor(stats[i].$1),
                                      ),
                                    ),
                                    Text(
                                      t('Tira', 'Roll'),
                                      style: TextStyle(
                                        fontSize: compact ? 10 : 11,
                                        color: primaryColor.withValues(
                                          alpha: .7,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    ),
  );
}

extension _OculumReferenceEncounters on _OculumHomePageState {
  static const _fightTeamPalette = [
    (Color(0xFFEFD055), 'Giallo', 'Yellow'),
    (Color(0xFF69ACFF), 'Blu', 'Blue'),
    (Color(0xFFBC91FB), 'Viola', 'Purple'),
    (Color(0xFF43D2D9), 'Ciano', 'Cyan'),
    (Color(0xFFF78AC1), 'Rosa', 'Pink'),
    (Color(0xFFFC9B59), 'Arancio', 'Orange'),
    (Color(0xFF8FDC7A), 'Verde chiaro', 'Light green'),
    (Color(0xFFDCD7E7), 'Argento', 'Silver'),
  ];

  String _fightTeamColorHex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Color? _fightTeamColorFromHex(String value) {
    final rgb = value.trim().replaceFirst(RegExp(r'^#'), '');
    if (rgb.length != 6 || !RegExp(r'^[\da-fA-F]+$').hasMatch(rgb)) {
      return null;
    }
    return Color(0xFF000000 | int.parse(rgb, radix: 16));
  }

  void _showFightTeamUpdateError() {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          t(
            'Impossibile aggiornare la squadra. Riapri il menu del Fight.',
            'Could not update the team. Reopen the Fight menu.',
          ),
        ),
      ),
    );
  }

  Future<bool> _editReferenceFightTeam(
    String encounterId,
    String expectedFightId, {
    _FightTeam? team,
    eiva_settings.FightPanels? panels,
    bool Function()? stillValid,
  }) async {
    if (!canManageFightTeams(encounterId) ||
        masterParticipantFightId(encounterId) != expectedFightId ||
        stillValid?.call() == false) {
      return false;
    }
    final scope = permissionScope;
    final campaign = activeCampaignId;
    final otherTeams = fightTeams(
      encounterId,
    ).where((other) => other.id != team?.id).toList();
    final usedColors = {for (final other in otherTeams) other.color.toARGB32()};
    final usedNames = {
      for (final other in otherTeams) normalizedFightTeamName(other.name).toLowerCase(),
    };
    final suggestions = _fightTeamPalette
        .where((item) => !usedColors.contains(item.$1.toARGB32()))
        .toList();
    final suggested = suggestions.firstOrNull?.$1 ?? _fightTeamPalette.first.$1;
    var name = team?.name ?? '';
    var hex = _fightTeamColorHex(team?.color ?? suggested);
    var hexFieldRevision = 0;
    final result = await showDialog<({String name, Color color})>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) {
          if (panels?.track(dialog) == false) return const SizedBox.shrink();
          final color = _fightTeamColorFromHex(hex);
          final used = color != null && usedColors.contains(color.toARGB32());
          final label = normalizedFightTeamName(name);
          final duplicateName = usedNames.contains(label.toLowerCase());
          return AlertDialog(
            scrollable: true,
            title: Text(
              team == null
                  ? t('Nuova squadra', 'New team')
                  : t('Modifica squadra', 'Edit team'),
            ),
            content: SizedBox(
              width: 440,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (panels != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        t(
                          'Il nome e il colore di base valgono per tutti. Le sfumature personali restano su ogni dispositivo.',
                          'The name and base colour are shared. Each device keeps its own gradients.',
                        ),
                        key: const ValueKey('eiva_shared_notice'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  TextFormField(
                    key: const ValueKey('reference_fight_team_name'),
                    initialValue: name,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 40,
                    decoration: InputDecoration(
                      labelText: t('Nome della squadra', 'Team name'),
                      hintText: t('Es. Custodi del Guado', 'E.g. Wardens'),
                      errorText: duplicateName
                          ? t('Nome già usato.', 'Name already in use.')
                          : null,
                    ),
                    onChanged: (value) => refresh(() => name = value),
                  ),
                  const SizedBox(height: 12),
                  if (suggestions.isNotEmpty) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (swatch, italian, english) in suggestions)
                          ChoiceChip(
                            avatar: Icon(Icons.circle, color: swatch, size: 16),
                            label: Text(t(italian, english)),
                            selected: color?.toARGB32() == swatch.toARGB32(),
                            onSelected: (_) => refresh(() {
                              hex = _fightTeamColorHex(swatch);
                              hexFieldRevision++;
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    key: ValueKey('reference_fight_team_hex_$hexFieldRevision'),
                    initialValue: hex,
                    decoration: InputDecoration(
                      labelText: t('Colore personalizzato', 'Custom color'),
                      hintText: '#RRGGBB',
                      prefixIcon: Icon(Icons.circle, color: color, size: 20),
                      errorText: color == null
                          ? t('Usa il formato #RRGGBB.', 'Use #RRGGBB format.')
                          : used
                          ? t('Colore già usato.', 'Color already in use.')
                          : null,
                    ),
                    onChanged: (value) => refresh(() => hex = value),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(t('Annulla', 'Cancel')),
              ),
              FilledButton(
                style: oculumFightActionStyle(),
                onPressed:
                    color == null ||
                        used ||
                        duplicateName ||
                        label.isEmpty ||
                        label.characters.length > 40
                    ? null
                    : () {
                        final selectedColor = _fightTeamColorFromHex(hex);
                        final selectedName = normalizedFightTeamName(name);
                        if (selectedColor == null ||
                            usedColors.contains(selectedColor.toARGB32()) ||
                            selectedName.isEmpty ||
                            usedNames.contains(selectedName.toLowerCase())) {
                          return;
                        }
                        Navigator.pop(dialog, (
                          name: selectedName,
                          color: selectedColor,
                        ));
                      },
                child: Text(t('Salva', 'Save')),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted || result == null || scope != permissionScope ||
        campaign != activeCampaignId || stillValid?.call() == false) {
      return false;
    }
    final saved = saveFightTeam(
      encounterId,
      teamId: team?.id,
      name: result.name,
      color: result.color,
      expectedFightId: expectedFightId,
    );
    if (!saved) _showFightTeamUpdateError();
    return saved;
  }

  Future<bool> chooseReferenceParticipantFightTeam(
    String encounterId,
    Map<String, dynamic> token, {
    String? expectedFightId,
    eiva_settings.FightPanels? panels,
    bool Function()? stillValid,
  }) async {
    if (!canManageFightTeams(encounterId) ||
        masterInitiativeTokenIsTemporary(token)) {
      return false;
    }
    final fightId = expectedFightId ?? masterParticipantFightId(encounterId);
    if (fightId != masterParticipantFightId(encounterId)) return false;
    final scope = permissionScope;
    final campaign = activeCampaignId;
    final currentTeamId = combatParticipantTeamId(token);
    final selected = await showDialog<String>(
      context: context,
      builder: (dialog) => panels?.track(dialog) == false
          ? const SizedBox.shrink()
          : SimpleDialog(
        title: Text(oculumReferenceEncounterTokenName(token)),
        children: [
          for (final team in fightTeams(encounterId))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, team.id),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 16, color: team.color),
                  const SizedBox(width: 10),
                  Expanded(child: Text(team.name)),
                  if (team.id == currentTeamId)
                    const Icon(Icons.check, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
    if (!mounted || selected == null || selected == currentTeamId ||
        scope != permissionScope || campaign != activeCampaignId ||
        stillValid?.call() == false) {
      return false;
    }
    final assigned = assignFightTeam(
      encounterId,
      '${token['id'] ?? token['sheetTag'] ?? ''}',
      selected,
      expectedFightId: fightId,
    );
    if (!assigned) _showFightTeamUpdateError();
    return assigned;
  }

  Future<void> showReferenceFightTeams(
    String encounterId, {
    eiva_settings.FightPanels? panels,
    bool Function()? stillValid,
  }) async {
    if (!canManageFightTeams(encounterId)) return;
    final fightId = masterParticipantFightId(encounterId);
    final scope = permissionScope;
    final campaign = activeCampaignId;
    bool current() => mounted && scope == permissionScope &&
        campaign == activeCampaignId && canManageFightTeams(encounterId) &&
        masterParticipantFightId(encounterId) == fightId &&
        (stillValid?.call() ?? true);
    await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) {
          if (panels?.track(dialog) == false) return const SizedBox.shrink();
          final teams = fightTeams(encounterId);
          final teamById = {for (final team in teams) team.id: team};
          final tokens = masterParticipantTokens(encounterId);
          return AlertDialog(
            scrollable: true,
            title: Text(t('Squadre del Fight', 'Fight teams')),
            content: SizedBox(
              width: 460,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (panels != null)
                    Text(
                      t(
                        'Qui gestisci le squadre per tutti. Per cambiare solo la tua visuale, apri Colori del Fight.',
                        'Manage teams for everyone here. To edit your own view, open Fight colours.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  for (final team in teams)
                    ListTile(
                      key: ValueKey('reference_fight_team_edit_${team.id}'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.circle, color: team.color, size: 18),
                      title: Text(team.name),
                      trailing: const Icon(Icons.edit_outlined, size: 18),
                      onTap: () async {
                        if (await _editReferenceFightTeam(
                              encounterId,
                              fightId,
                              team: team,
                              panels: panels,
                              stillValid: current,
                            ) &&
                            context.mounted) {
                          refresh(() {});
                        }
                      },
                    ),
                  TextButton.icon(
                    key: const ValueKey('reference_fight_team_add'),
                    onPressed: () async {
                      if (await _editReferenceFightTeam(encounterId, fightId, panels: panels, stillValid: current) &&
                          context.mounted) {
                        refresh(() {});
                      }
                    },
                    icon: const Icon(Icons.add),
                    label: Text(t('Nuova squadra', 'New team')),
                  ),
                  if (tokens.isNotEmpty) ...[
                    const Divider(),
                    Text(t('Partecipanti', 'Participants')),
                    for (final token in tokens)
                      Builder(
                        builder: (context) {
                          final temporary = masterInitiativeTokenIsTemporary(
                            token,
                          );
                          final team = teamById[combatParticipantTeamId(token)];
                          return ListTile(
                            key: ValueKey(
                              "reference_fight_team_participant_${token['id'] ?? token['sheetTag']}",
                            ),
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.circle,
                              color: combatParticipantSideColor(token),
                              size: 16,
                            ),
                            title: Text(
                              oculumReferenceEncounterTokenName(token),
                            ),
                            subtitle: Text(
                              team?.name ?? '${token['teamName'] ?? ''}',
                            ),
                            trailing: temporary
                                ? null
                                : const Icon(Icons.swap_horiz, size: 18),
                            onTap: temporary
                                ? null
                                : () async {
                                    if (!current()) return;
                                    if (await chooseReferenceParticipantFightTeam(
                                          encounterId,
                                          token,
                                          expectedFightId: fightId,
                                          panels: panels,
                                          stillValid: current,
                                        ) &&
                                        context.mounted) {
                                      refresh(() {});
                                    }
                                  },
                          );
                        },
                      ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(t('Chiudi', 'Close')),
              ),
            ],
          );
        },
      ),
    );
  }

  Map<String, int> currentSheetTurnResourceCounts() {
    final tag = sheetTagAt(schedaCorrente);
    final encounter = referenceTurnEncounter();
    final raw = encounter['tokens'];
    if (tag.isEmpty || raw is! List) return const {};
    final tokens = raw.whereType<Map>().toList();
    final index = tokens.indexWhere(
      (token) => oculumSameSheetIdentity(token['sheetTag'] ?? token['id'], tag),
    );
    if (index < 0) return const {};
    final token = Map<String, dynamic>.from(tokens[index]);
    final activeIndex = readIntValue(encounter['activeIndex'], fallback: -1);
    final round = readIntValue(encounter['round']);
    final activeTurnKey = '$round';
    final actionRemaining =
        index == activeIndex &&
            !masterInitiativeActionUsed(token) &&
            token['mechaReactionOnly'] != true &&
            token['meccanioReactionsOnly'] != true &&
            masterInitiativeTokenCanAct(token) &&
            artDebtForToken(token, 'action') == 0
        ? (readBoolValue(token['actionUsed']) ? 0 : 1) +
              max(0, readIntValue(token['kiExtraActions']))
        : 0;
    final canReact =
        masterInitiativeTokenCanAct(token) &&
        !masterInitiativeTokenIsTemporary(token) &&
        artDebtForToken(token, 'reaction') == 0;
    final normalRemaining = canReact
        ? masterInitiativeNormalReactionRemaining(token, round: round)
        : 0;
    final fastRemaining = canReact
        ? max(
            0,
            masterInitiativeFastReactionMax(token) -
                masterInitiativeFastReactionUsedThisTurn(
                  token,
                  turnKey: activeTurnKey,
                ),
          )
        : 0;
    return {
      'actions': actionRemaining.toInt(),
      'reactions': normalRemaining,
      'fast': fastRemaining,
    };
  }

  Widget currentSheetInitiativeRemaining({bool compact = false}) {
    final counts = currentSheetTurnResourceCounts();
    if (counts.isEmpty) return const SizedBox.shrink();
    final actionRemaining = counts['actions']!;
    final normalRemaining = counts['reactions']!;
    final fastRemaining = counts['fast']!;
    final resources =
        'A$actionRemaining / R$normalRemaining / RV$fastRemaining';
    return Tooltip(
      message: t(
        'Risorse rimanenti della tua scheda: Azioni $actionRemaining, Reazioni $normalRemaining, Reazioni veloci $fastRemaining.',
        'Remaining resources for your sheet: Actions $actionRemaining, Reactions $normalRemaining, Fast reactions $fastRemaining.',
      ),
      child: Container(
        key: const ValueKey('current_sheet_turn_resources'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xff14212e),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: tertiaryColor.withValues(alpha: 0.35)),
        ),
        child: Text(
          compact ? resources : 'Le tue rimanenti · $resources',
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 11 : 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  void enterLocalReferenceEncounter(String id) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    setState(() => selectMasterInitiativeGroup(id));
    final tag = sheetTagAt(schedaCorrente);
    if (!masterInitiativeTokens.any(
      (token) => '${token['sheetTag'] ?? token['id'] ?? ''}' == tag,
    )) {
      addSheetToMasterInitiative(schedaCorrente, rollInitiative: true);
    }
    programmaSalvataggio();
  }

  Widget referenceEncounterSlots() {
    final local = realtimeIsMasterRole || realtimeService?.isConnected != true;
    if (local) {
      captureActiveMasterInitiativeGroup();
    }
    final groups = local
        ? masterInitiativeGroups.take(5).toList()
        : realtimeEncounterSnapshots.take(5).toList();
    return gothicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          sectionTitle('Turnistiche'),
          Text(
            'Cinque scontri indipendenti. Apri una tendina per vedere i partecipanti.',
          ),
          const SizedBox(height: 6),
          currentSheetInitiativeRemaining(),
          for (var index = 0; index < 5; index++)
            Builder(
              builder: (context) {
                final group = index < groups.length
                    ? groups[index]
                    : <String, dynamic>{
                        'name': 'Scontro ${index + 1}',
                        'tokens': [],
                      };
                final id = '${group[local ? 'id' : 'encounterId'] ?? ''}';
                final tokens = (group['tokens'] as List? ?? [])
                    .whereType<Map>()
                    .toList();
                final labelFor = _fightTeamLabel(group);
                final round = readIntValue(group['round']);
                final activeIndex = tokens.isEmpty
                    ? 0
                    : readIntValue(
                        group['activeIndex'],
                      ).clamp(0, tokens.length - 1);
                final activeTurnKey = tokens.isEmpty
                    ? '$round:'
                    : '$round:${tokens[activeIndex]['id'] ?? tokens[activeIndex]['sheetTag'] ?? ''}';
                final selected =
                    id.isNotEmpty &&
                    id ==
                        (local
                            ? selectedMasterInitiativeGroupId
                            : realtimeSelectedEncounterId);
                return ExpansionTile(
                  key: ValueKey(
                    'encounter_slot_${haPermessiMaster ? "master" : "player"}_$index',
                  ),
                  leading: Icon(
                    selected ? Icons.visibility : Icons.circle_outlined,
                    color: selected ? tertiaryColor : primaryColor,
                  ),
                  title: Text(
                    '${group['name'] ?? "Scontro ${index + 1}"} · ${tokens.length} partecipanti',
                  ),
                  subtitle: Text(
                    id.isEmpty
                        ? 'In attesa del Master'
                        : 'Round ${group['round'] ?? 0}${selected ? " · selezionato" : ""}',
                  ),
                  children: [
                    if (haPermessiMaster)
                      TextFormField(
                        initialValue:
                            '${group['name'] ?? "Scontro ${index + 1}"}',
                        decoration: InputDecoration(
                          labelText: 'Nome dello scontro',
                        ),
                        onChanged: (value) {
                          group['name'] = value.trim().isEmpty
                              ? 'Scontro ${index + 1}'
                              : value.trim();
                          programmaSalvataggio(invalidateCaches: false);
                        },
                      ),
                    if (tokens.isNotEmpty)
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: 420.0),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: tokens.length,
                          separatorBuilder: (context, row) => Divider(
                            height: 1,
                            color: primaryColor.withValues(alpha: 0.18),
                          ),
                          itemBuilder: (context, row) {
                            final token = tokens[row];
                            final wound = oculumCombatTokenHealthLabel(token);
                            final teamName = labelFor(token);
                            return masterParticipantContextArea(
                              encounterId: id,
                              token: Map<String, dynamic>.from(token),
                              includeFightTeam: true,
                              child: ListTile(
                                dense: false,
                                minVerticalPadding: 8,
                                visualDensity: VisualDensity.standard,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                leading: Tooltip(
                                  message:
                                      'Apri immagine di ${oculumReferenceEncounterTokenName(token)}',
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => showInitiativeTokenPortrait(
                                      Map<String, dynamic>.from(token),
                                    ),
                                    child: SizedBox(
                                      width: 62,
                                      height: 62,
                                      child: Center(
                                        child: initiativeTokenAvatar(
                                          Map<String, dynamic>.from(token),
                                          sizeOverride: 58,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                title: Text(
                                  '${oculumReferenceEncounterTokenName(token)}'
                                  '${wound.isEmpty ? '' : ' · $wound'}',
                                ),
                                trailing: canRemoveOwnEncounterToken(token)
                                    ? IconButton(
                                        tooltip: 'Esci dallo scontro',
                                        icon: Icon(
                                          Icons.person_remove_outlined,
                                        ),
                                        onPressed: () =>
                                            removeReferenceEncounterMember(
                                              id,
                                              token,
                                              local: local,
                                            ),
                                      )
                                    : null,
                                subtitle: Wrap(
                                  spacing: 6,
                                  runSpacing: 5,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    knownPowerBadge(
                                      '${token['sheetTag'] ?? token['id'] ?? ''}',
                                    ),
                                    Text(
                                      [
                                        '${token['type'] ?? "Partecipante"}',
                                        teamName,
                                        oculumReferenceEncounterInitiativeText(
                                          token,
                                        ),
                                        'Riflessi ${readIntValue(token['reflexes'])}',
                                        masterInitiativeStatusLabel(
                                          "${token['status'] ?? 'ready'}",
                                        ),
                                      ].where((value) => value.isNotEmpty).join(' · '),
                                      softWrap: true,
                                    ),
                                    for (final badge
                                        in oculumReferenceEncounterResourceUsageBadges(
                                          token,
                                          round: round,
                                          activeTurnKey: activeTurnKey,
                                        ))
                                      Tooltip(
                                        message: badge.value,
                                        child: Chip(
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          labelPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 4,
                                              ),
                                          side: BorderSide(
                                            color: tertiaryColor.withValues(
                                              alpha: 0.55,
                                            ),
                                          ),
                                          backgroundColor: tertiaryColor
                                              .withValues(alpha: 0.10),
                                          label: Text(
                                            badge.key,
                                            style: TextStyle(
                                              color: tertiaryColor,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    if (tokens.isEmpty)
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('Nessun partecipante assegnato.'),
                      ),
                    if (local)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                          onPressed: () => enterLocalReferenceEncounter(id),
                          child: Text('Entra con questa scheda'),
                        ),
                      ),
                    encounterRoleFolder(group, id, local: local),
                    if (selected) eivaLaunchButton(id),
                    if (canManageFightTeams(id))
                      TextButton.icon(
                        key: ValueKey('reference_fight_teams_$id'),
                        onPressed: () => showReferenceFightTeams(id),
                        icon: const Icon(Icons.groups_outlined),
                        label: Text(t('Squadre del Fight', 'Fight teams')),
                      ),
                    if (local)
                      TextButton.icon(
                        onPressed: () => encounterFightStarted(id)
                            ? finishEncounter(id)
                            : startEncounterFight(id),
                        icon: const Icon(Icons.flag_outlined),
                        label: Text(
                          encounterFightStarted(id)
                              ? _reviewFightLabel(id)
                              : 'Inizia fight',
                        ),
                      ),
                    if (local) ..._firstKillReviewButtons(id),
                    if (local)
                      TextButton.icon(
                        onPressed: () => requestPlayerRolls(id),
                        icon: const Icon(Icons.casino_outlined),
                        label: const Text('Richiedi tiri'),
                      ),
                    if (local)
                      TextButton.icon(
                        onPressed: () => manageChainedFate(id),
                        icon: const Icon(Icons.link),
                        label: const Text('Chained Fate'),
                      ),
                    if (local)
                      TextButton.icon(
                        onPressed: () => mergeMasterEncounters(id),
                        icon: const Icon(Icons.merge),
                        label: const Text('Unisci altri scontri qui'),
                      ),
                    if (local)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          OutlinedButton(
                            onPressed: () {
                              setState(() => selectMasterInitiativeGroup(id));
                            },
                            child: Text('Seleziona'),
                          ),
                          OutlinedButton(
                            onPressed: () async {
                              setState(() => selectMasterInitiativeGroup(id));
                              await mostraAggiungiSchedaIniziativa();
                            },
                            child: Text('Aggiungi PG / NPC / mostro'),
                          ),
                          OutlinedButton(
                            onPressed: () {
                              setState(() => selectMasterInitiativeGroup(id));
                              openReferenceDetail(
                                'Turnistica — ${group['name']}',
                                'encounter_$id',
                                masterInitiativeTrackerPanel,
                              );
                            },
                            child: Text('Gestisci turni'),
                          ),
                          if (realtimeService?.isConnected == true)
                            OutlinedButton(
                              onPressed: () {
                                setState(() => selectMasterInitiativeGroup(id));
                                publishRealtimeInitiativeSnapshot();
                              },
                              child: Text('Pubblica online'),
                            ),
                        ],
                      )
                    else if (!local)
                      FilledButton(
                        onPressed:
                            id.isEmpty || realtimeService?.isConnected != true
                            ? null
                            : () => joinSharedMasterEncounter(
                                Map<String, dynamic>.from(group),
                              ),
                        child: Text(
                          realtimeService?.isConnected == true
                              ? realtimeIsCoMasterRole
                                    ? 'Apri scontro condiviso'
                                    : 'Entra nello scontro'
                              : 'Online non connesso',
                        ),
                      ),
                    SizedBox(height: 8),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

/// Read-only view shared by the Book, the sheet and adaptive attacks.
/// Authored entries win over anatomy. Within each layer, an exact element ID
/// wins over its aliases, then the first alias in the saved order wins.
/// Keep the original keys and preset spellings untouched for round trips.
Map<String, String> oculumMonsterResolvedDamagePresets(
  MonsterBookEntry monster,
) {
  final resolved = <String, String>{};
  void include(Map<String, String> presets) {
    for (final entry in presets.entries) {
      if (entry.key.trim().isEmpty) continue;
      final id = oculumNormalizeElementId(entry.key);
      resolved.putIfAbsent(id, () => presets[id] ?? entry.value);
    }
  }

  include(monster.damageResistancePresets);
  include(monster.incomingDamageResistancePresets);
  return Map.unmodifiable(resolved);
}

extension _OculumReferenceResistanceDetails on _OculumHomePageState {
  String selectedIncomingDamageElement() => oculumNormalizeElementId(
    incomingDamageElement.isEmpty
        ? elementoDannoDominante()
        : incomingDamageElement,
  );

  MonsterBookEntry? get _incomingResistanceMonster =>
      faunaCurrentMonsterId.isEmpty
      ? null
      : oculumSavedMonsterBookEntryById(faunaCurrentMonsterId);

  Map<String, String> get _catalogueIncomingDamagePresets {
    final monster = _incomingResistanceMonster;
    return monster == null
        ? const {}
        : oculumMonsterResolvedDamagePresets(monster);
  }

  String configuredIncomingDamagePreset([
    String? element,
    Map<String, String>? catalogue,
  ]) {
    final elementId = element == null
        ? selectedIncomingDamageElement()
        : oculumNormalizeElementId(element);
    final explicit = oculumIncomingResistanceIsExplicit(
      elementId: elementId,
      savedPresets: incomingDamagePresets,
      savedPercentages: dannoSubitoPercentPerTipo,
      legacyPercentage: dannoSubitoPercentController.text,
    );
    final saved = canonicalDamageModifierName(
      (explicit
              ? incomingDamagePresets[elementId]
              : (catalogue ?? _catalogueIncomingDamagePresets)[elementId]) ??
          'Normale',
    );
    final temporary = activeStructuredEffects
        .where(
          (effect) =>
              effect['type'] == 'elemental_resistance' &&
              effect['element'] == elementId &&
              // -1 is the persisted value for an effect without expiry.
              readIntValue(effect['remaining']) != 0,
        )
        .map((effect) => canonicalDamageModifierName('${effect['preset']}'))
        .toList();
    final physical = stat20PhysicalResistancePreset(elementId);
    if (physical != null) temporary.add(physical);
    temporary.addAll(
      automaticMonsterPassiveEffects()
          .where(
            (effect) =>
                effect.type == 'elemental_resistance' &&
                (oculumNormalizeElementId(effect.elementType) == elementId ||
                    effect.elementType == 'tutti' ||
                    effect.elementType == 'tutti i danni'),
          )
          .map(
            (effect) => canonicalDamageModifierName(effect.customDisplayText),
          ),
    );
    temporary.addAll(
      merchantHerbalEffects
          .where(
            (effect) =>
                effect['type'] == 'resistance' &&
                effect['element'] == elementId &&
                readIntValue(effect['shortRestsRemaining']) > 0,
          )
          .map((effect) => canonicalDamageModifierName('${effect['preset']}')),
    );
    final spineArmor = spineArmorPreset();
    if (spineVariant == 'legno' &&
        oculumNormalizeElementId(elementId) == 'fuoco') {
      return 'Fragilità';
    }
    if (spineArmor.isNotEmpty) temporary.add(spineArmor);
    // A precise volley exposes the caster even when the passive armor is on.
    if (oculumNormalizeElementId(elementId) == 'perforante' &&
        activeStructuredEffects.any((effect) {
          return effect['effectId'] == 'spine_piercing_weakness' &&
              readIntValue(effect['remaining']) > 0;
        })) {
      return 'Fragilità';
    }
    if (temporary.isEmpty) return saved;
    final temporaryPreset = temporary.reduce(
      (strongest, candidate) =>
          modificatoreDannoDaNome(candidate).multiplier <
              modificatoreDannoDaNome(strongest).multiplier
          ? candidate
          : strongest,
    );
    return modificatoreDannoDaNome(temporaryPreset).multiplier <
            modificatoreDannoDaNome(saved).multiplier
        ? temporaryPreset
        : saved;
  }

  // Compare the same percentage or preset as an incoming hit, without
  // changing the selected element or spending any on-hit effects.
  double _adaptiveIncomingMultiplier(
    String element,
    Map<String, String> catalogue,
  ) {
    final id = oculumNormalizeElementId(element);
    return oculumIncomingDamagePercentMultiplier(
          configuredIncomingDamagePercentForType(id),
        ) ??
        modificatoreDannoDaNome(
          configuredIncomingDamagePreset(id, catalogue),
        ).multiplier;
  }

  void openResistanceDetails() => openReferenceDetail(
    'Resistenze',
    'sheet_resistances',
    resistanceDetailsPanel,
  );

  Widget incomingElementSelector() {
    final selected = selectedIncomingDamageElement();
    final ids = {
      ...allDamageElementIds(),
      ..._catalogueIncomingDamagePresets.keys,
      if (selected.isNotEmpty) selected,
    }.toList();
    return DropdownButtonFormField<String>(
      key: ValueKey('incoming_element_$selected'),
      initialValue: ids.contains(selected) ? selected : ids.first,
      isExpanded: true,
      decoration: fieldDecoration('Elemento del danno ricevuto'),
      items: [
        for (final id in ids)
          DropdownMenuItem(value: id, child: Text(elementDisplayName(id))),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() => incomingDamageElement = value);
        programmaSalvataggio();
        notifyActiveSheetSummaryChanged();
      },
    );
  }

  Widget resistanceDetailsPanel() => ValueListenableBuilder<int>(
    valueListenable: activeSheetSummaryRevision,
    builder: (context, _, child) => gothicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          sectionTitle('Resistenze'),
          Text(
            'Affinità: +3% per Skill, Art e Titolo equipaggiati/in uso; forme contate una volta, Art e Skill separate, massimo 90% complessivo. Gli equipaggiamenti normali non contano.',
          ),
          for (final row in abilityElementResistanceSources())
            Text(
              '${row.source}: ${row.elements.map(elementDisplayName).join(', ')} +3%',
            ),
          Text(
            'Fragilità, resistenze, immunità e rigenerazione sono salvate per elemento. Una percentuale libera sostituisce il preset di quell’elemento.',
          ),
          SizedBox(height: 12),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: resistanceElementSearchController,
            builder: (context, search, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: ValueKey('resistance_element_search'),
                  controller: resistanceElementSearchController,
                  decoration: fieldDecoration('Cerca elemento').copyWith(
                    prefixIcon: Icon(Icons.search),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Cancella ricerca',
                            onPressed: resistanceElementSearchController.clear,
                            icon: Icon(Icons.clear),
                          ),
                  ),
                ),
                SizedBox(height: 12),
                _filteredResistanceCards(search.text),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _filteredResistanceCards(String search) {
    final needle = search.trim().toLowerCase();
    final catalogue = _catalogueIncomingDamagePresets;
    final ids =
        {
              ...allDamageElementIds(),
              ...catalogue.keys,
              ...incomingDamagePresets.keys,
              ...dannoSubitoPercentPerTipo.keys,
            }
            .where(
              (id) =>
                  needle.isEmpty ||
                  elementDisplayName(id).toLowerCase().contains(needle) ||
                  id.toLowerCase().contains(needle),
            )
            .toList();
    if (ids.isEmpty) return Text('Nessun elemento trovato.');
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final columns = max(
          1,
          min(3, ((constraints.maxWidth + gap) / 260).floor()),
        );
        final cardWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;
        return OculumElementMotifClock(
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final id in ids)
                SizedBox(
                  width: cardWidth,
                  child: _resistanceElementCard(id, catalogue),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _resistanceElementCard(String id, Map<String, String> catalogue) {
    final color = elementColor(id);
    final preset = configuredIncomingDamagePreset(id, catalogue);
    return Container(
      key: ValueKey('resistance_element_$id'),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: .82), width: 1.25),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: .10), blurRadius: 9),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              OculumElementSigil(elementId: id, color: color),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  elementDisplayName(id),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          SizedBox(height: 7),
          DropdownButtonFormField<String>(
            key: ValueKey('resistance_${id}_$preset'),
            initialValue: preset,
            isExpanded: true,
            decoration: fieldDecoration('Stato'),
            items: [
              for (final option in modificatoriDanno)
                DropdownMenuItem(value: option.name, child: Text(option.name)),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                incomingDamagePresets[id] = value;
                dannoSubitoPercentPerTipo.remove(id);
                if (id == selectedIncomingDamageElement()) {
                  dannoSubitoPercentController.clear();
                }
              });
              programmaSalvataggio();
              notifyActiveSheetSummaryChanged();
            },
          ),
          SizedBox(height: 6),
          TextFormField(
            key: ValueKey('resistance_percent_${id}_$preset'),
            initialValue: dannoSubitoPercentPerTipo[id] ?? '',
            decoration: fieldDecoration(
              'Modifica libera (%)',
            ).copyWith(hintText: '+25% fragilità · −20% resistenza'),
            keyboardType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
            onChanged: (value) {
              if (value.trim().isEmpty) {
                dannoSubitoPercentPerTipo.remove(id);
              } else {
                dannoSubitoPercentPerTipo[id] = value.trim();
              }
              programmaSalvataggio(invalidateCaches: false);
            },
            validator: (value) =>
                (value ?? '').trim().isEmpty ||
                    oculumIncomingDamagePercentMultiplier(value ?? '') != null
                ? null
                : 'Percentuale non valida',
          ),
          SizedBox(height: 4),
          Text(
            damageDescription(modificatoreDannoDaNome(preset)),
            style: TextStyle(fontSize: 11, height: 1.2),
          ),
        ],
      ),
    );
  }

  String subtraitFormulaHelp(HiddenEyeStat stat) {
    final group = hiddenEyeStatGroup(stat.id);
    final baseFormula = switch (stat.id) {
      'fortuna' => 'Karma + Fortuna nelle Risorse + floor(Livello/2)',
      'nodo' => 'Karma + Livello',
      'investigazione' => 'floor(max(Materia, Volontà)/2) + Livello',
      'manifestazione_potere' => 'floor(max(Materia, Oculum)/2) + Livello',
      'concentrazione' => 'floor(Volontà/2) + Livello',
      _ =>
        group == 'altro'
            ? 'Livello'
            : 'floor(${hiddenEyeGroupLabel(group)}/2) + Livello',
    };
    final total = hiddenEyeTotal(stat);
    final derived = hiddenEyeDerivedBonus(stat.id);
    final other = total - derived - (stat.id == 'fortuna' ? 0 : stat.valore);
    return '$baseFormula = $derived\nPunti assegnati: ${stat.id == 'fortuna' ? 0 : stat.valore} · altri bonus/malus: $other\nTiro: 1d20 + $total${hiddenEyeStatRollQuickBonus(stat) == 0 ? '' : ' + modificatore tiro ${hiddenEyeStatRollQuickBonus(stat)}'}';
  }

  Widget turnResetGesture(Widget child) => GestureDetector(
    onLongPress: requestEncounterReset,
    onSecondaryTap: requestEncounterReset,
    child: Tooltip(
      message: 'Tieni premuto o fai clic destro per resettare round e turni',
      child: child,
    ),
  );

  bool canRemoveOwnEncounterToken(Map token) {
    if (canActWithoutMasterApproval) return true;
    final tokenTag = '${token['sheetTag'] ?? token['id'] ?? ''}'.trim();
    if (tokenTag == sheetTagAt(schedaCorrente)) return true;
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return false;
    }
    final ownSheet = schedePersonaggio[schedaCorrente];
    final ownTags = <String>{
      '${ownSheet['sheetTag'] ?? ownSheet['id'] ?? ''}'.trim(),
      '${ownSheet['realtimeSourceSheetTag'] ?? ''}'.trim(),
      '${ownSheet['realtimeLocalSheetTag'] ?? ''}'.trim(),
    }..remove('');
    return ownTags.contains(tokenTag);
  }

  Future<void> requestEncounterReset() async {
    final encounterId =
        '${referenceTurnEncounter()['encounterId'] ?? selectedMasterInitiativeGroupId}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reset round e turni'),
        content: Text(
          'Riporta lo scontro al round 0 e i contatori personali a 0. Le schede rimangono nello scontro.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      requestMasterAction(
        'encounter_reset',
        'Reset round e turni',
        encounterId: encounterId,
      );
    }
  }

  void removeReferenceEncounterMember(
    String id,
    Map token, {
    required bool local,
  }) {
    final tag = '${token['sheetTag'] ?? token['id'] ?? ''}';
    if (!canRemoveOwnEncounterToken(token)) return;
    if (local) {
      final previous = selectedMasterInitiativeGroupId;
      selectMasterInitiativeGroup(id);
      final index = masterInitiativeTokens.indexWhere(
        (item) => item['id'] == token['id'],
      );
      if (index >= 0) removeMasterInitiativeTokenAt(index);
      if (previous != id) selectMasterInitiativeGroup(previous);
      notifyActiveSheetSummaryChanged();
      programmaSalvataggio();
    } else if (realtimeService?.isConnected == true) {
      unawaited(
        realtimeService!.sendInitiativeTurnAdjusted(
          senderRole: 'player',
          campaignId: permissionCampaignId,
          campaignName: activeCampaignName(),
          sheetTag: tag,
          turn: playerReportedTurn,
          encounterId: id,
          leaveEncounter: true,
        ),
      );
    }
  }

  // Advance only the participant who has completed a turn. Remote players own
  // their live effects; snapshots carry the same monotonic personal counter.
  void advanceEncounterParticipantTurn(int index) {
    // The Master counts each completed initiative turn once and publishes the
    // resulting duration in the authoritative shared snapshot.
    for (final cloneToken in masterInitiativeTokens) {
      if (!readBoolValue(cloneToken['oculumShadowClone']) ||
          readBoolValue(cloneToken['shadowCloneExpired'])) {
        continue;
      }
      final remaining = max(
        0,
        readIntValue(cloneToken['shadowCloneTurnsRemaining']) - 1,
      );
      cloneToken['shadowCloneTurnsRemaining'] = remaining;
      final tag = '${cloneToken['sheetTag'] ?? cloneToken['id'] ?? ''}';
      final cloneSheet = schedePersonaggio
          .where((sheet) => '${sheet['sheetTag'] ?? ''}' == tag)
          .firstOrNull;
      final personal = cloneSheet?['shadowCloneKind'] == _personalCloneTarget;
      if (personal) cloneSheet!['shadowCloneTurnsRemaining'] = remaining;
      if (remaining == 0) {
        cloneToken['shadowCloneExpired'] = true;
        cloneToken['status'] = 'expired';
        cloneToken['currentHp'] = 0;
        if (cloneSheet != null) {
          cloneSheet['shadowCloneExpired'] = true;
          cloneSheet['shadowCloneTurnsRemaining'] = 0;
          cloneSheet['currentHp'] = '0';
          if (personal &&
              schedaCorrente >= 0 &&
              schedaCorrente < schedePersonaggio.length &&
              identical(schedePersonaggio[schedaCorrente], cloneSheet)) {
            currentHpController.text = '0';
          }
        }
        aggiungiLog(
          personal
              ? 'Clone dissolto al termine della sua durata.'
              : 'Clone d’ombra dissolto al termine della sua durata.',
        );
      }
    }
    final token = masterInitiativeTokens[index];
    final scrollEffects = (token['scrollEffects'] as List? ?? [])
        .whereType<Map>()
        .map((effect) => Map<String, dynamic>.from(effect))
        .toList();
    final remainingScrollEffects = <Map<String, dynamic>>[];
    final expiredScrollNotes = <String>{};
    for (final effect in scrollEffects) {
      final turns = max(0, readIntValue(effect['remainingTurns']) - 1);
      if (turns > 0) {
        effect['remainingTurns'] = turns;
        remainingScrollEffects.add(effect);
      } else if ('${effect['note'] ?? ''}'.isNotEmpty) {
        expiredScrollNotes.add('${effect['note']}');
      }
    }
    token['scrollEffects'] = remainingScrollEffects;
    if (expiredScrollNotes.isNotEmpty) {
      token['notes'] = '${token['notes'] ?? ''}'
          .split('\n')
          .where((line) => !expiredScrollNotes.contains(line))
          .join('\n')
          .trim();
    }
    final next = max(0, readIntValue(token['reportedTurn'])) + 1;
    _posteaWolfFinishedTurn(token);
    finishCynervailPersonalTurn(token);
    if (token['pawnId'] != null) {
      advancePawnTurn('${token['pawnId']}', next);
      token['reportedTurn'] = next;
      return;
    }
    final tag = '${token['sheetTag'] ?? token['id'] ?? ''}';
    if (tag == sheetTagAt(schedaCorrente)) {
      setPlayerReportedTurn(next, broadcast: false, advanceArt: false);
    } else {
      token['reportedTurn'] = next;
      final sheet = schedePersonaggio
          .where((s) => s['sheetTag'] == tag)
          .firstOrNull;
      if (sheet != null) {
        sheet['playerReportedTurn'] = next;
        final effects = [
          for (final raw in (sheet['activeStructuredEffects'] as List? ?? []))
            raw is Map ? Map<String, dynamic>.from(raw) : raw,
        ];
        for (final raw in effects.whereType<Map>()) {
          if (oculumTurnUnit('${raw['unit']}') != 'turni') continue;
          final remaining = readIntValue(raw['remaining']);
          if (remaining > 0) raw['remaining'] = remaining - 1;
        }
        effects.removeWhere(
          (raw) =>
              raw is Map &&
              oculumTurnUnit('${raw['unit']}') == 'turni' &&
              readIntValue(raw['remaining']) == 0,
        );
        sheet['activeStructuredEffects'] = effects;
        if (controlsOnlineCombatSheet(tag)) {
          final savedSkills = sheet['skills'];
          if (savedSkills is List) {
            for (final skill in savedSkills.whereType<Map>()) {
              final forms = skill['forme'];
              if (skill['id'] != oculumOculumTheftKind || forms is! List) {
                continue;
              }
              for (final form in forms.whereType<Map>()) {
                final raw = form['cooldownStrutturato'];
                if (raw is! Map) continue;
                final cooldown = OculumAbilityCooldown.fromJson(
                  Map<String, dynamic>.from(raw),
                );
                if (cooldown.tick('turni')) {
                  raw['remaining'] = cooldown.remaining;
                }
              }
            }
          }
        }
        advanceInactiveSheetStatOpens(tag, sheet);
        advanceWingFlightTurnAt(schedePersonaggio.indexOf(sheet));
      }
    }
    token['updatedAt'] = DateTime.now().toIso8601String();
  }
}

String oculumTurnUnit(String unit) => switch (oculumNormalizeText(unit)) {
  'turn' || 'turns' || 'turno' || 'turni' => 'turni',
  _ => oculumNormalizeText(unit),
};

extension _OculumReferenceFlameBar on _OculumHomePageState {
  Widget referenceOculumFlameBar() {
    final current = oculumTotale();
    final maximum = oculumMassimo();
    final active = maximum <= 0
        ? 0
        : (current / maximum * 10).ceil().clamp(0, 10);
    final color = statFormulaColor('oculum');
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text('Oculum'), Text('$current/$maximum')],
          ),
          SizedBox(height: 3),
          Semantics(
            label: 'Oculum $current di $maximum',
            child: SizedBox(
              height: 24,
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      left: constraints.maxWidth / 20,
                      right: constraints.maxWidth / 20,
                      child: Container(
                        height: 2,
                        color: color.withValues(alpha: .35),
                      ),
                    ),
                    Row(
                      children: [
                        for (var index = 0; index < 10; index++)
                          Expanded(
                            child: Icon(
                              Icons.local_fire_department,
                              size: min(24.0, constraints.maxWidth / 10),
                              color: index < active
                                  ? color
                                  : color.withValues(alpha: .20),
                              shadows: index < active
                                  ? [
                                      Shadow(
                                        color: color.withValues(alpha: .55),
                                        blurRadius: 5,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
