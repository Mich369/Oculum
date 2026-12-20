part of '../../main.dart';

const _eivaFields = {'eiva': 'La chiusa di Eiva', ...oculumHomeArtworkChoices};

/// The viewer never owns turn or combat state. Its anchor is invalidated on
/// reconnection, new encounter, role change, sheet switch or end of combat.
typedef _EivaAnchor = ({
  // A full restore can reuse the same local campaign, Fight and sheet IDs.
  Object campaignTransition,
  String campaign,
  String scope,
  String encounter,
  String instance,
  String owner,
  String? account,
  String? connection,
  bool local,
  bool staff,
  bool master,
  OculumRealtimeService? service,
});

// A choice belongs to one command, including its asynchronous form and cost
// dialogs. Never put it on the sheet, in a snapshot or in a shared "last target".
typedef _EivaAim = ({
  _EivaAnchor anchor,
  eiva_settings.FightPanels panels,
  String id,
  Object? instance,
});

final _eivaAimKey = Object();
_EivaAim? get _eivaAim => Zone.current[_eivaAimKey] as _EivaAim?;

// The app settings and the live board share one identity. No campaign,
// sheet tag or account name is written in plain text to preferences.
String _inkDigest(List<String> values) => base64Url.encode(
  SHA256Digest().process(utf8.encode(jsonEncode(values))),
);

String _eivaInkScope(
  String? account,
  String campaign,
  String scope,
  String owner,
) => _inkDigest([oculumSaveProfile, account ?? '', campaign, scope, owner]);

extension _OculumEiva on _OculumHomePageState {
  bool _eivaAimValid(
    _EivaAim? aim, {
    Map<String, Object?>? selection,
    Iterable<Map<String, dynamic>>? candidates,
  }) {
    if (aim == null) return true;
    if (!mounted ||
        aim.panels.closed ||
        _eivaAnchor(aim.anchor.encounter) != aim.anchor ||
        !_eivaSheetEditable(aim.anchor)) {
      return false;
    }
    final targets = selection ?? {aim.id: aim.instance};
    final allowed = candidates ?? onlineAttackTokens();
    if (targets.entries.every(
      (e) => allowed.any(
        (token) =>
            onlineCombatTokenTag(token) == e.key &&
            token['fightInstanceId'] == e.value &&
            token['outsideFight'] != true &&
            (aim.anchor.local ||
                (token['hidden'] != true && token['visible'] != false)),
      ),
    )) {
      return true;
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          t(
            'Bersaglio non disponibile. Scegli un’altra pedina.',
            'Target unavailable. Choose another token.',
          ),
        ),
      ),
    );
    return false;
  }

  String? _settingsInkScope() {
    if (!mounted ||
        schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length ||
        (activeCampaignId.isEmpty && permissionCampaignId.isEmpty)) {
      return null;
    }
    final owner = '${schedePersonaggio[schedaCorrente]['sheetTag'] ?? ''}';
    if (owner.isEmpty || owner == '---') return null;
    return _eivaInkScope(OculumAuthService.instance.state.userId,
        activeCampaignId, permissionScope, owner);
  }

  Map<String, dynamic>? _eivaGroup(String id) {
    if (id.isEmpty) return null;
    if (referenceUsesLocalTurnState) {
      if (!_usesLocalMasterInitiative ||
          selectedMasterInitiativeGroupId != id) {
        return null;
      }
      return masterInitiativeGroups.where((g) => g['id'] == id).firstOrNull;
    }
    final group = realtimeVisibleInitiativeSnapshot;
    return group['encounterId'] == id ? group : null;
  }

  List<Map<String, dynamic>> _eivaTokens(Map group) {
    if (referenceUsesLocalTurnState) return masterInitiativeTokens;
    final raw = group['tokens'];
    if (raw is! List) return const [];
    return [for (final t in raw.whereType<Map>()) Map<String, dynamic>.from(t)];
  }

  bool _eivaSheetEditable(_EivaAnchor anchor) =>
      _stat35CanEdit &&
      controlsOnlineCombatSheet(normalizeOculumFriendTag(anchor.owner)) &&
      _canUseFightCommands(anchor.owner);

  _EivaAnchor? _eivaAnchor(String id) {
    if (!mounted) return null;
    final group = _eivaGroup(id);
    if (group == null ||
        group['fightStarted'] != true ||
        group['combatEnded'] == true) {
      return null;
    }
    final tokens = _eivaTokens(group);
    final owner = sheetTagAt(schedaCorrente);
    if (!tokens.any(
      (t) =>
          t['outsideFight'] != true &&
          !const {'fled', 'expired'}.contains(t['status']) &&
          (haPermessiMaster ||
              (!masterInitiativeTokenIsDead(t) &&
                  oculumSameSheetIdentity(onlineCombatTokenTag(t), owner))),
    )) {
      return null;
    }
    return _eivaIdentity(id, group, tokens, owner);
  }

  _EivaAnchor _eivaIdentity(
    String id,
    Map group,
    List<Map<String, dynamic>> tokens,
    String owner,
  ) {
    return (
      campaignTransition: _campaignTransitionToken,
      campaign: activeCampaignId,
      scope: permissionScope,
      encounter: id,
      instance:
          '${group['fightInstanceId'] ?? tokens.first['fightInstanceId'] ?? group['completedFightCount'] ?? ''}',
      owner: owner,
      account: OculumAuthService.instance.state.userId,
      connection: realtimeService?.roomSessionId,
      local: referenceUsesLocalTurnState,
      staff: haPermessiMaster,
      master: realtimeIsMasterRole,
      service: realtimeService,
    );
  }

  bool _eivaOwnerEscaped(_EivaAnchor anchor) {
    if (anchor.staff || anchor.local) return false;
    final id = anchor.encounter;
    final group = _eivaGroup(id);
    if (group == null) return false;
    final tokens = _eivaTokens(group);
    final owner = sheetTagAt(schedaCorrente);
    return tokens.isNotEmpty &&
        _eivaIdentity(id, group, tokens, owner) == anchor &&
        tokens.any(
          (t) =>
              (t['outsideFight'] == true || t['status'] == 'fled') &&
              oculumSameSheetIdentity(onlineCombatTokenTag(t), owner),
        );
  }

  // A public snapshot carries at most a public token id, never a private
  // portrait, arbitrary file name, URL or the underlying power totals.
  String? _eivaStrongest(
    List<Map<String, dynamic>> tokens, {
    required bool shared,
  }) {
    late final lookup = buildFightRewardSheetIndexLookup();
    String? selected;
    var best = -1;
    for (final t in tokens) {
      if (!rewardPowerTokenParticipates(t) ||
          t['forgottenByBalena'] == true ||
          !masterInitiativeTokenUsesHex(t) ||
          (shared &&
              (t['hidden'] == true ||
                  t['visible'] == false ||
                  oculumPublicEncounterIdentity(t)['name'] == '???'))) {
        continue;
      }
      final tag = publicInitiativeSourceTag(t);
      if (tag.isEmpty || campaignHasForgottenCharacter(tag)) continue;
      final index = lookup(t);
      final book = monsterBookIdForCombatToken(t, sheetIndex: index);
      final type = '${t['type'] ?? ''}'.toLowerCase();
      if (book.isEmpty &&
          !type.contains('mostro') &&
          !type.contains('monster') &&
          !type.contains('boss')) {
        continue;
      }
      final power = fightRewardPowerForToken(t, sheetIndex: index) ?? 0;
      if (power > best) {
        selected = tag;
        best = power;
      }
    }
    return selected;
  }

  Widget eivaLaunchButton(String id) {
    final anchor = _eivaAnchor(id);
    if (anchor == null) return const SizedBox.shrink();
    return FilledButton.icon(
      key: ValueKey('eiva_open_$id'),
      icon: const Icon(Icons.fullscreen),
      label: Text(t('Visuale Fight', 'Fight view')),
      onPressed: () => _openEiva(anchor),
    );
  }

  Future<void> _openEiva(_EivaAnchor anchor, {String? defenseId}) async {
    final id = anchor.encounter;
    if (_eivaRoute != null || _eivaAnchor(id) != anchor) return;
    // The first local autosave lazily assigns a campaign ID. Establish
    // it before binding the route so renaming a team cannot close Fight.
    if (anchor.local &&
        anchor.campaign.isEmpty &&
        realtimeService?.isConnected != true) {
      ensureCampaignsReady();
    }
    final ready = _eivaAnchor(id);
    if (ready == null) return;
    final entryRoll = dadoOverlaySpinSeed;
    final panels = eiva_settings.FightPanels();
    final route = _EivaFightRoute(
      ready,
      panels,
      builder: (_) => _EivaView(
        home: this,
        anchor: ready,
        panels: panels,
        defenseId: defenseId,
      ),
    );
    _eivaRoute = route;
    try {
      await Navigator.of(context).push(route);
    } finally {
      panels.close();
      if (identical(_eivaRoute, route)) {
        _eivaRoute = null;
        // A forced exit (e.g. successful escape) must not turn a Fight
        // roll into a full-screen tap barrier on the character sheet.
        // Preserve a manual exit and any die that predates this route.
        if (mounted && currentScreenDiceOverlay != null) {
          if (entryRoll != dadoOverlaySpinSeed &&
              !slotMachineRollsEnabled &&
              _eivaAnchor(id) != ready) {
            dadoOverlayTimer?.cancel();
            dadoOverlayRevealTimer?.cancel();
            mostraOverlayDado = false;
            dadoOverlayMostraRisultato = false;
            dadoOverlayDismissibile = false;
            notifyDiceOverlayChanged();
          } else {
            currentScreenDiceOverlay?.markNeedsBuild();
          }
        }
        if (mounted &&
            paginaCorrente == _OculumHomePageState.onlinePageIndex &&
            _eivaOwnerEscaped(ready)) {
          await vaiAllaFunzione(page: 0);
        }
      }
    }
  }

  // A side, portrait or monster ID is insufficient: a player can have all
  // three. Accept only the Master's actual, locally owned monster sheet.
  int? _eivaMonsterIndex(_EivaAnchor anchor, String tag) {
    if (!anchor.local ||
        !anchor.master ||
        !anchor.staff ||
        tag.isEmpty ||
        anchor.owner == tag ||
        _eivaAnchor(anchor.encounter) != anchor ||
        (realtimeService?.isConnected == true && !realtimeAuthenticatedMaster) ||
        sheetRollReview != null ||
        onlineCombatResolving.isNotEmpty ||
        _piovraRemoteDamage[this] != null) {
      return null;
    }
    final index = localSheetIndexForOculumTag(tag);
    if (!sheetIsOwnLocalSheetAt(index) ||
        index == schedaCorrente ||
        !controlsOnlineCombatSheet(tag)) {
      return null;
    }
    final sheet = schedePersonaggio[index];
    if (sheet['sheetTag'] != tag ||
        '${sheet['realtimeSourceSheetTag'] ?? ''}'.isNotEmpty) {
      return null;
    }
    bool monster(Object? type) => const {
      'mostro', 'monster', 'boss', 'miniboss',
    }.contains(oculumNormalizeText('$type').replaceAll(' ', ''));
    final matches = masterInitiativeTokens.where(
      (token) => !masterInitiativeTokenIsTemporary(token) &&
          onlineCombatTokenTag(token) == tag,
    );
    if (matches.length != 1) return null;
    final actor = matches.single;
    final wolf = _isPosteaWolf(actor) || _isPosteaWolf(sheet);
    if (!_canIssueFightCommand(actor) ||
        actor['forgottenByBalena'] == true ||
        (wolf
            ? !_posteaWolfControlled(index, actor)
            : !monster(tipoSchedaPersonaggio(index)) ||
                  actor['type'] != null && !monster(actor['type'])) ||
        (actor['sheetTag'] ?? actor['id']) != tag) {
      return null;
    }
    return index;
  }

  bool _pendingMonsterDefense(_EivaAnchor anchor, String tag, Map<String, dynamic> request) =>
      request['id'] is String &&
      identical(onlineCombatRequests[request['id']], request) &&
      request['encounterId'] == anchor.encounter &&
      request['scope'] == anchor.scope &&
      request['targetTag'] == tag &&
      request['status'] == 'pending' &&
      !const {'help', 'escape'}.contains(request['kind']) &&
      !oculumCombatRequestIsObservation(request) &&
      _onlineCombatFightIsCurrent(request);

  Future<void> _controlEivaMonster(
    _EivaAnchor anchor,
    String tag, {
    Map<String, dynamic>? defense,
  }) async {
    bool stillPending() =>
        defense == null || _pendingMonsterDefense(anchor, tag, defense);
    final route = _eivaRoute;
    if (route is! MaterialPageRoute<void> ||
        !route.isCurrent ||
        !stillPending() ||
        _eivaMonsterIndex(anchor, tag) == null) {
      return;
    }
    final navigator = route.navigator!;
    navigator.pop();
    await route.completed;
    if (!mounted || _eivaRoute != null || !navigator.mounted) return;
    final index = _eivaMonsterIndex(anchor, tag);
    if (index == null || !stillPending()) return;
    final group = _eivaGroup(anchor.encounter)!;
    final expected = _eivaIdentity(anchor.encounter, group, masterInitiativeTokens, tag);
    // The local switch commits before the serialized save finishes. Reopen
    // on that commit, even if an earlier disk write is still in progress.
    await cambiaSchedaPersonaggio(index, onActivated: () async {
      if (!mounted || !navigator.mounted || _eivaRoute != null ||
          schedaCorrente != index || !sheetIsOwnLocalSheetAt(index) ||
          _eivaAnchor(anchor.encounter) != expected) {
        return;
      }
      await _openEiva(expected, defenseId: defense?['id'] as String?);
    });
  }

  Future<void> _eivaBackdrop(_EivaAnchor anchor, eiva_settings.FightPanels panels) async {
    final id = anchor.encounter;
    bool valid() => !panels.closed && anchor.local && anchor.master && _eivaAnchor(id) == anchor;
    if (!valid()) return;
    final current = _eivaGroup(id)?['eivaField'];
    final chosen = await showDialog<String>(
      context: context,
      builder: (dialog) => !panels.track(dialog) ? const SizedBox.shrink() : SimpleDialog(
        title: Text(t('Sfondo del Master', 'Master backdrop')),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
            child: Text(
              t(
                'Lo vedrà chi ha scelto lo sfondo del Master.',
                'Shown to players who follow the Master backdrop.',
              ),
              style: Theme.of(dialog).textTheme.bodySmall,
            ),
          ),
          for (final field in {
            '': t('Mostro più forte', 'Strongest monster'),
            ..._eivaFields,
          }.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, field.key),
              child: Text(
                '${field.key == (current ?? '') ? '✓ ' : ''}${field.value}',
              ),
            ),
        ],
      ),
    );
    if (chosen == null || !valid()) return;
    final group = _eivaGroup(id)!;
    if (chosen.isEmpty) {
      group.remove('eivaField');
    } else {
      group['eivaField'] = chosen;
    }
    saveMasterParticipantChange(id);
  }
}

// The shared sheet commands may open a cost dialog after their menu closes.
// Bind that dialog to this route, even when the encounter ID is reused.
final class _EivaFightRoute extends MaterialPageRoute<void> {
  _EivaFightRoute(this.anchor, this.panels, {required super.builder});

  final _EivaAnchor anchor;
  final eiva_settings.FightPanels panels;
}

class _EivaView extends StatefulWidget {
  const _EivaView({
    required this.home,
    required this.anchor,
    required this.panels,
    this.defenseId,
  });
  final eiva_settings.FightPanels panels;
  final String? defenseId;
  final _OculumHomePageState home;
  final _EivaAnchor anchor;
  @override
  State<_EivaView> createState() => _EivaViewState();
}

class _EivaViewState extends State<_EivaView> {
  _OculumHomePageState get h => widget.home;
  _EivaAnchor get a => widget.anchor;
  bool get valid => mounted && h._eivaAnchor(a.encounter) == a;

  @override
  void initState() {
    super.initState();
    final id = widget.defenseId;
    if (id == null) return;
    // Loading a sheet reconstructs the request map. Always bind the new
    // canonical request. Merely opening the choices never rolls or spends.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!valid || !a.local || !a.master || !a.staff ||
          !h.controlsOnlineCombatSheet(a.owner) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      final current = h.onlineCombatRequests[id];
      if (current != null && h._pendingMonsterDefense(a, a.owner, current)) {
        unawaited(commands());
      }
    });
  }

  late final _monsterPilot = _MonsterPilot(this);

  late final updates = Listenable.merge([
    OculumAuthService.instance.stateNotifier,
    h.activeSheetSummaryRevision,
    h.referenceDetailRevision,
    h.combatKnowledgeRevision,
    h._eivaRevision,
    h.conditionsRevision,
    h.diceOverlayRevision,
    h.diceResultRevision,
  ]);
  final portraits = <String, String>{};

  late final _inkScope = _eivaInkScope(a.account,a.campaign,a.scope,a.owner);
  final _teamInks = <String, String>{};
  String _teamInkKey(String team) =>
      _teamInks.putIfAbsent(team, () => _inkDigest([_inkScope, team]));


  ImageProvider _thumbnail(ImageProvider source, {int size = 256}) => ResizeImage(
    source,
    width: size,
    height: size,
    policy: ResizeImagePolicy.fit,
  );

  ImageProvider? portrait(String tag, String raw) {
    if (raw.isEmpty || raw.length > 12 * 1024 * 1024) return null;
    final cache = h.decodedImageBase64Cache;
    if (!cache.containsRaw(raw)) {
      if (portraits[tag] != raw) {
        portraits[tag] = raw;
        unawaited(
          cache.decodeAsync(raw).then((value) {
            if (mounted && portraits[tag] == raw && value != null) {
              setState(() {});
            }
          }),
        );
      }
      return null;
    }
    final bytes = cache.decode(raw);
    return bytes == null ? null : _thumbnail(MemoryImage(bytes));
  }

  String _publicPortrait(Map<String, dynamic> token, Map group) {
    final service = h.realtimeService;
    final session = h.realtimeInitiativeSession;
    final campaign = group['campaignId'];
    final tag = token['id'];
    if (service == null ||
        !service.isConnected ||
        service.roomSessionId != a.connection ||
        session.isEmpty ||
        campaign is! String ||
        campaign.isEmpty ||
        tag is! String ||
        tag.isEmpty ||
        !identical(group, h.realtimeVisibleInitiativeSnapshot) ||
        group['fightStarted'] != true ||
        group['combatEnded'] == true ||
        token['name'] == oculumForgottenCharacterName) {
      return '';
    }
    final master = h.realtimeUsers
        .where(
          (user) =>
              user['role'] == 'master' &&
              user['sessionId'] == session &&
              user['campaignId'] == campaign,
        )
        .singleOrNull;
    final uid = master?['userId'];
    if (uid is! String || uid.isEmpty) return '';
    final key = h.realtimeSharedSheetKey(
      ownerTag: tag,
      campaignId: campaign,
      sheetId: tag,
      senderUserId: uid,
    );
    final index = h.realtimeSharedSheetIndexForKey(key);
    if (index < 0) return '';
    return oculumPublicPawnPortrait(
      h.realtimeSharedSheets[index],
      token,
      viewerSession: service.roomSessionId,
      masterSession: session,
      masterUser: uid,
      campaign: campaign,
    );
  }

  eiva.Fighter project(
    Map<String, dynamic> token,
    Map<String, dynamic> group, {
    String Function(Map)? labelFor,
  }) {
    final tag = h.onlineCombatTokenTag(token);
    final me = oculumSameSheetIdentity(tag, a.owner);
    final team = combatParticipantTeamId(token);
    final local = a.local ? null : h.encounterPlayerIdentities[tag];
    final forgotten =
        token['forgottenByBalena'] == true ||
        h.campaignHasForgottenCharacter(tag);
    final known =
        !forgotten &&
        token['name'] != '???' &&
        '${token['name'] ?? ''}'.trim().isNotEmpty;
    final name = forgotten
        ? oculumForgottenCharacterName
        : '${local?['name'] ?? (known ? token['name'] : '???')}';
    // Never infer another guest's portrait from an unrelated local sheet.
    final ownImage = me && !forgotten ? h.immaginePersonaggio : null;
    var image = forgotten || ownImage != null
        ? ''
        : '${local?['imageBase64'] ?? (known && a.local ? h.realtimeEncounterPortrait(token) : token['imageBase64'] ?? '')}';
    if (!a.local && !me && known && image.isEmpty && local == null) {
      image = _publicPortrait(token, group);
    }
    final book = known && h.masterInitiativeTokenUsesHex(token)
        ? h.monsterBookIdForCombatToken(token, sheetIndex: a.local ? null : -1)
        : '';
    final summon = known && book.isEmpty &&
            token['hidden'] != true && token['visible'] != false
        ? OculumMonsterTheme.summonIllustration(
            kind: a.local ? token['summonKind'] : null,
            published: a.local ? null : token['spriteAssetPath'],
          )
        : null;
    final art = book.isEmpty
        ? summon ?? ''
        : OculumMonsterTheme.desktopIllustrationForId(
                book,
                grade: h.masterInitiativeTokenGrade(token),
              ) ??
              h.masterInitiativeTokenBackgroundAsset(token);
    final icon = ownImage == null
        ? portrait(tag, image)
        : _thumbnail(MemoryImage(ownImage));
    final framing = icon == null && art.isNotEmpty
        ? OculumMonsterTheme.tokenFraming(
            book,
            art,
            devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          )
        : null;
    final status = switch (token['status']) {
      'dead' => 'Morto',
      'downed' => 'A terra',
      _ =>
        h.masterInitiativeTokenIsDowned(token)
            ? 'A terra'
            : me
            ? oculumCombatHealthLabel(h.hpCorrenti(), h.maxHp())
            : oculumCombatTokenHealthLabel(
                a.local ? token : {'healthLabel': token['healthLabel']},
              ),
    };
    int? number(String key) =>
        a.local && token[key] is num ? readIntValue(token[key]) : null;
    final manual = number('hpTemp');
    final temporaryHp = manual == null
        ? null
        : max(0, manual + (number('hpTempBonus') ?? 0));
    final dead = h.masterInitiativeTokenIsDead(token);
    String? confirmedFinalHit() {
      if (!dead ||
          group['trainingMode'] == true ||
          token['friendlyFireDowned'] == true) {
        return null;
      }
      if (!a.local) {
        final id = token['eivaFinalHitId'];
        return id is String && id.isNotEmpty ? id : null;
      }
      final hit = token['eyeMemoryFinalHit'];
      final fight = token['fightInstanceId'] ?? group['rewardFightInstanceId'];
      if (hit is! Map ||
          fight is! String ||
          fight.isEmpty ||
          hit['fightInstanceId'] != fight) {
        return null;
      }
      final id = hit['attackId'];
      final killer = hit['killerTag'];
      if (id is! String || id.isEmpty || killer is! String || killer.isEmpty) {
        return null;
      }
      final attack = h.onlineCombatRequests[id];
      if (attack == null ||
          attack['id'] != id ||
          attack['targetTag'] != tag ||
          !oculumSameSheetIdentity(killer, '${attack['sourceTag'] ?? ''}')) {
        return null;
      }
      return id;
    }

    return eiva.Fighter(
      id: tag,
      name: name,
      team: team,
      neutral: team == 'neutral',
      teamName: (labelFor ?? h._fightTeamLabel(group))(token),
      condition: status,
      dead: dead,
      downed:
          !dead &&
          (token['status'] == 'downed' ||
              h.masterInitiativeTokenIsDowned(token)),
      finalHitId: confirmedFinalHit(),
      canAct: h.masterInitiativeTokenCanAct(token),
      color: combatParticipantSideColor(token),
      hp: me ? h.hpCorrenti() : number('currentHp'),
      maxHp: me ? h.maxHp() : number('maxHp'),
      temporaryHp: me ? h.hpTemp() : temporaryHp,
      shield: me ? h.scudo() : number('shield'),
      criticalShields: me && !forgotten && !dead &&
              token['hidden'] != true && token['visible'] != false &&
              h.sheetIsOwnLocalSheetAt(h.schedaCorrente)
          ? h.scudoCritico()
          : null,
      oculum: me ? h.scudoOculum() : number('oculumShield'),
      portrait: icon ??
          (art.isEmpty ? null : _thumbnail(
            AssetImage(art), size: framing?.cacheSize ?? 256,
          )),
      portraitAlignment: framing?.anchor,
      portraitScale: framing?.zoom ?? 1,
      art: art.isEmpty ? icon : AssetImage(art),
    );
  }

  // Read only applied support, never the advertised formula, log text, or a
  // difference between snapshots (an edit or resync can also raise HP).
  Iterable<Map> _healReceipts() sync* {
    if (a.local && a.master) {
      final rows = h._eivaGroup(a.encounter)?['rewardSupportHistory'];
      if (rows is List) {
        yield* rows.whereType<Map>().where((r) => r['kind'] == 'heal');
      }
    } else if (!a.local &&
        h.schedaCorrente >= 0 &&
        h.schedaCorrente < h.schedePersonaggio.length) {
      final sheet = h.schedePersonaggio[h.schedaCorrente];
      if (sheet['realtimeSharedSheet'] == true) return;
      final runtime = sheet['planarRuntime'];
      final rows = runtime is Map ? runtime['rewardSupportOutbox'] : null;
      if (rows is Map) {
        yield* rows.values.whereType<Map>().where(
          (r) =>
              r['scope'] == a.scope &&
              r['encounterId'] == a.encounter &&
              r['targetTag'] == a.owner &&
              r['helpMode'] == 'reward_receipt' &&
              r['rewardSupportKind'] == 'heal' &&
              r['effectType'] == 'cura',
        );
      }
    }
  }

  List<eiva_event.FightBeat> events(
    Map<String, Map<String, dynamic>> tokens,
    List<eiva.Fighter> actors,
  ) {
    final result = <eiva_event.FightBeat>[];
    final seen = <String>{};
    final restored = <(String, String)>{};
    for (final m in h.onlineCombatRequests.values) {
      if (m['scope'] != a.scope ||
          m['encounterId'] != a.encounter ||
          !tokens.containsKey(m['sourceTag']) ||
          !tokens.containsKey(m['targetTag']) ||
          oculumCombatRequestIsObservation(m) ||
          const {'help', 'escape'}.contains(m['kind'])) {
        continue;
      }
      // Merged rosters can legitimately carry different fight instances.
      bool current(String side) {
        final expected = '${m['${side}FightInstance'] ?? ''}';
        final t = tokens[m['${side}Tag']]!;
        return expected.isEmpty ||
            expected == '${t['fightInstanceId'] ?? a.instance}';
      }

      if (!current('source') || !current('target')) continue;
      // Guardian follow-ups carry the creator's fight in their own field,
      // not the two per-participant fields used by ordinary attacks.
      if (m['kind'] == 'guardian_secondary' &&
          (m['creatorTag'] != m['sourceTag'] ||
              m['guardianSecondaryFightInstanceId'] !=
                  h.guardianSecondaryFightId(a.encounter, m['sourceTag']))) {
        continue;
      }
      // The lunar guardian resolves its dark variant as "buio"; the visual
      // and audio registries both use "oscuro". Keep the gameplay ID intact.
      final canonical = oculumNormalizeElementId('${m['element'] ?? ''}');
      final element = canonical == 'buio' ? 'oscuro' : canonical;
      // Only the Knights carry a hit group. Other Open attacks are tagged
      // with the registered form ID even when cast at several targets.
      final form = m['statOpenId'];
      final open =
          form is String &&
          m['isOpen'] == null &&
          const {
            'will_knights',
            'will_oath',
            'matter_geometry',
            'oculum_meridian',
          }.contains(h.statOpenTrack(form));
      final event = eiva_event.FightBeat.read(
        m['element'] == element && !open
            ? m
            : {...m, 'element': element, if (open) 'isOpen': true},
      );
      if (event == null) continue;
      result.add(event);
      if (event.healed > 0) restored.add((event.id, event.to));
      final drain = m['vampirismHealing'];
      if (!event.pending &&
          event.hp > 0 &&
          event.from == a.owner &&
          m['vampirismClaimed'] == true &&
          drain is int &&
          drain > 0 &&
          drain <= 100000000 &&
          event.from != event.to) {
        // Vampirism restores the attacker, not the hit target.
        result.add(
          eiva_event.FightBeat(
            id: 'drain:${event.id}',
            from: event.to,
            to: event.from,
            kind: eiva_event.Strike.heal,
            contact: eiva_event.Contact.effect,
            element: 'cura',
            skill: h.t('Vampirismo', 'Vampirism'),
            healed: drain,
          ),
        );
      }
    }
    for (final r in _healReceipts()) {
      final id = r['id'],
          from = r[a.local ? 'helperTag' : 'sourceTag'],
          to = r[a.local ? 'beneficiaryTag' : 'targetTag'];
      final request = r[a.local ? 'requestId' : 'receiptFor'];
      final amount = r['amount'], before = r['hpBefore'], maximum = r['hpMax'];
      if (id is! String ||
          id.isEmpty ||
          from is! String ||
          to is! String ||
          !tokens.containsKey(from) ||
          !tokens.containsKey(to) ||
          request is! String ||
          request.isEmpty ||
          restored.contains((request, to)) ||
          before is! int ||
          maximum is! int ||
          amount is! int ||
          amount <= 0 ||
          before < 0 ||
          maximum > 100000000 ||
          amount > maximum - before) {
        continue;
      }
      final owner = tokens[a.local ? from : to]!;
      final expected = owner['fightInstanceId'] ?? a.instance;
      if (r['fightInstanceId'] != expected || expected == '') continue;
      // The receiver and Master share the same receipt id. A multi-target
      // skill can produce a separate, independently verified amount per target.
      final key = 'heal:$id:$to';
      if (!seen.add(key)) continue;
      result.add(
        eiva_event.FightBeat(
          id: key,
          groupId: 'heal:$request',
          from: from,
          to: to,
          kind: eiva_event.Strike.heal,
          contact: eiva_event.Contact.effect,
          element: 'cura',
          healed: amount,
        ),
      );
    }
    result.addAll(h._vitaliumBeats(a, tokens));
    for (final f in actors) {
      final token = tokens[f.id]!;
      final eye = a.local
          ? h.occhiCaduti
                .where(
                  (e) => e['active'] == true && e['summonedSheetTag'] == f.id,
                )
                .firstOrNull
          : null;
      final kind = eye != null
          ? eiva_event.Strike.eye
          : token['senkaClone'] == true || token['oculumShadowClone'] == true
          ? eiva_event.Strike.clone
          : token['isSummon'] == true
          ? eiva_event.Strike.summon
          : null;
      if (kind == null || !f.canAct || token['forgottenByBalena'] == true) {
        continue;
      }
      // The initial roster is consumed silently by FightLedger.
      result.add(
        eiva_event.FightBeat(
          id: 'arrival:${f.id}:${token['summonInstanceId'] ?? kind.name}',
          from: f.id,
          to: f.id,
          kind: kind,
          contact: eiva_event.Contact.effect,
        ),
      );
    }
    return result;
  }

  bool get ownEncounter => h.onlineCombatEncounterId == a.encounter;
  bool get _canAct => ownEncounter && h._eivaSheetEditable(a);
  bool get _canAnswer =>
      _canAct ||
      (ownEncounter && a.local && a.master && a.staff &&
          h.onlineCombatRequests.values.any((request) {
            final tag = '${request['targetTag']}';
            return h._pendingMonsterDefense(a, tag, request) &&
                h._eivaMonsterIndex(a, tag) != null;
          }));
  bool eligible(String? id) =>
      id != null &&
      _canAct &&
      h.onlineAttackTokens().any((t) => h.onlineCombatTokenTag(t) == id);

  eiva_settings.FightPanels get _panels => widget.panels;
  _QuickKey? _passing;
  Timer? _passRetry;

  void _markPendingPass(_QuickKey? key) {
    _passRetry?.cancel();
    if(!mounted)return;
    setState(()=>_passing=key);
    // A disconnected guest can retry the identical turn. The Master
    // verifies its instance, actor, round and revision before spending.
    if(key!=null){
      _passRetry=Timer(const Duration(seconds: 4),(){
        if(mounted && _passing==key)_markPendingPass(null);
      });
    }
  }
  _SheetRollReview? _offered;

  // The sheet owning the roll is offstage underneath this route. Keep one
  // review above both the battlefield and a still-open defense menu.
  void _offerRollReview() {
    final home = h;
    final review = home.sheetRollReview;
    if (review == null) {
      _offered = null;
      return;
    }
    if (identical(_offered, review) || !ownEncounter) return;
    _offered = review;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!home.mounted || !identical(home.sheetRollReview, review)) return;
      if (valid && review.isCurrent()) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          constraints: const BoxConstraints(maxWidth: 560),
          builder: (dialog) => ListenableBuilder(
            listenable: updates,
            builder: (_, _) {
              if (!_panels.track(dialog)) return const SizedBox.shrink();
              if (!valid ||
                  !identical(home.sheetRollReview, review) ||
                  !review.isCurrent()) {
                final route = ModalRoute.of(dialog);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (route != null && route.isActive) {
                    route.navigator?.removeRoute(route);
                  }
                });
                return const SizedBox.shrink();
              }
              return SafeArea(
                top: false,
                child: SingleChildScrollView(
                  key: const ValueKey('eiva_roll_review'),
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  child: home.sheetRollReviewPanel(review, fight: true),
                ),
              );
            },
          ),
        );
      }
      if (!home.mounted || !identical(home.sheetRollReview, review)) return;
      // Dismissing an offer keeps the original die and costs nothing.
      if (valid && review.isCurrent()) {
        home._confirmSheetRoll(review);
      } else {
        home.cancelPendingSheetRollReview();
        home.notifyDiceResultChanged();
      }
    });
  }

  @override
  void dispose() {
    _monsterPilot.dispose();
    _passRetry?.cancel();
    _panels.close();
    super.dispose();
  }

  Future<void> participants() async {
    if (!valid) return;
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (dialog) => ListenableBuilder(
        listenable: updates,
        builder: (_, _) {
          if (!_panels.track(dialog)) return const SizedBox.shrink();
          if (!valid) return const SizedBox.shrink();
          final group = h._eivaGroup(a.encounter)!;
          final labelFor = h._fightTeamLabel(group);
          final visible = _eivaTokensById().values.toList(growable: false);
          final tokens = h._eivaTokens(group);
          final turn = a.local
              ? h.masterInitiativeActiveIndex
              : readIntValue(group['activeIndex']);
          final active = turn >= 0 && turn < tokens.length
              ? h.onlineCombatTokenTag(tokens[turn])
              : '';
          return SafeArea(
            top: false,
            child: SizedBox(
              height: MediaQuery.sizeOf(dialog).height * .72,
              child: Column(
                children: [
                  ListTile(
                    title: Text(
                      '${h.t('Partecipanti', 'Participants')} · ${visible.length}',
                      style: Theme.of(dialog).textTheme.titleLarge,
                    ),
                    trailing: const CloseButton(),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.builder(
                      key: const ValueKey('eiva_roster'),
                      itemCount: visible.length,
                      itemBuilder: (_, index) {
                        // Use the same role-filtered projection as the field.
                        final actor = project(
                          visible[index],
                          group,
                          labelFor: labelFor,
                        );
                        final details = [
                          if (actor.id == active)
                            h.t('Turno attuale', 'Current turn'),
                          if (actor.hp != null)
                            '${actor.hp} ${h.t('PV', 'HP')}',
                          if ((actor.temporaryHp ?? 0) > 0)
                            '${actor.temporaryHp} ${h.t('PV temporanei', 'temporary HP')}',
                          if ((actor.shield ?? 0) > 0)
                            '${h.t('Scudo', 'Shield')} ${actor.shield}',
                          if (actor.criticalShields != null)
                            '${h.t('Scudi critici', 'Critical Shields')} ${actor.criticalShields}/$oculumMaxCriticalShields',
                          if ((actor.oculum ?? 0) > 0)
                            '${h.t('Scudo Oculum', 'Oculum shield')} ${actor.oculum}',
                          if (actor.condition.isNotEmpty) actor.condition,
                        ];
                        return ListTile(
                          key: ValueKey('eiva_participant_${actor.id}'),
                          leading: Icon(
                            actor.id == active
                                ? Icons.play_arrow
                                : Icons.circle,
                            color: actor.color,
                            size: actor.id == active ? 24 : 14,
                          ),
                          title: Text(actor.name),
                          subtitle: Text(
                            [
                              actor.teamName,
                              if (details.isNotEmpty) details.join(' · '),
                            ].join('\n'),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            if (valid &&
                                _eivaTokensById().containsKey(actor.id)) {
                              Navigator.pop(dialog, actor.id);
                            }
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!valid || selected == null) return;
    final token = _eivaTokensById()[selected];
    if (token != null) {
      await commands(project(token, h._eivaGroup(a.encounter)!));
    }
  }

  // A local nickname can replace "???" in the roster. It cannot grant access
  // to a species, nor can a shared token ID or the view of a different Fight.
  MonsterBookEntry? _knownSpecies(Map<String, dynamic> token) {
    final tag = h.onlineCombatTokenTag(token);
    if (h.masterInitiativeTokenIsTemporary(token) ||
        token['forgottenByBalena'] == true ||
        h.campaignHasForgottenCharacter(tag)) {
      return null;
    }
    final id = h.monsterBookIdForCombatToken(
      token,
      sheetIndex: a.local && a.staff ? null : -1,
    );
    if (id.isEmpty) return null;
    if (a.staff) return oculumSavedMonsterBookEntryById(id);
    final public = a.local ? oculumPublicEncounterIdentity(token) : token;
    final name = '${public['name'] ?? ''}'.trim();
    if (token['hidden'] == true ||
        token['visible'] == false ||
        name.isEmpty ||
        name == '???' ||
        name == oculumForgottenCharacterName ||
        !h.monsterBookPartyKnowsName(id)) {
      return null;
    }
    final entry = monsterBookEntryById(id);
    return entry?.visibleInMonsterBook == true ? entry : null;
  }

  bool get _hasLiveRoll =>
      h.mostraOverlayDado &&
      !h.slotMachineRollsEnabled &&
      h.currentScreenDiceOverlay != null;

  // Keep the command viewport scrollable and the die outside it. A floating
  // die anchored to the battlefield would otherwise cover Flee and Advantage.
  Widget _commandPanel(BuildContext dialog, {required Widget child}) {
    final live = _hasLiveRoll;
    final height = MediaQuery.sizeOf(dialog).height;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height * (live ? .82 : .71)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: child),
            if (live)
              Container(
                height: min(112.0, height * .19),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: const BoxDecoration(
                  color: Color(0xff081d26),
                  border: Border(top: BorderSide(color: Color(0xff345560))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        h.dadoOverlayDismissibile
                            ? h.t('Tocca il dado per chiuderlo', 'Tap the die to dismiss')
                            : h.t('Tiro in corso', 'Rolling'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xffc7e8e4),
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox.square(
                        key: const ValueKey('eiva_panel_die'),
                        dimension: 166,
                        child: h.dadoOverlayCentrale(fight: true),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  bool _canUseCommands(Map<String, Map<String, dynamic>> tokens) =>
      _canAct &&
      tokens.entries.any((e) =>
          oculumSameSheetIdentity(e.key, a.owner) &&
          !h.masterInitiativeTokenIsTemporary(e.value) &&
          !h.masterInitiativeTokenIsDead(e.value));

  Widget _abilityRoles(BuildContext dialog) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 4),
    child: LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 3 * MediaQuery.textScalerOf(context).scale(89) + 12;
        final width = wide ? (box.maxWidth - 12) / 3 : box.maxWidth;
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (role, icon, caption) in [
              (OculumCombatAbilityRole.attack, Icons.gps_fixed, h.t('Attacco', 'Attack')),
              (OculumCombatAbilityRole.defense, Icons.shield_outlined, h.t('Difesa', 'Defense')),
              (OculumCombatAbilityRole.support, Icons.auto_awesome, h.t('Utilità', 'Utility')),
            ])
              SizedBox(
                width: width,
                child: FilledButton(
                  key: ValueKey('eiva_role_${role.name}'),
                  style: oculumFightActionStyle().copyWith(
                    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6, vertical: 9)),
                    minimumSize: const WidgetStatePropertyAll(Size(44, 48)),
                    backgroundColor: const WidgetStatePropertyAll(Color(0xff13323d)),
                    foregroundColor: const WidgetStatePropertyAll(Color(0xfffff1d7)),
                    iconColor: const WidgetStatePropertyAll(Color(0xff91e6d3)),
                    side: const WidgetStatePropertyAll(BorderSide(color: Color(0xff5d8489))),
                  ),
                  onPressed: () => Navigator.pop(dialog, 'abilities:${role.name}'),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      if (width > 123) Icon(icon, size: 19),
                      Text(caption, textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );

  Future<void> commands([eiva.Fighter? actor]) async {
    if (!valid) return;
    final id = actor?.id;
    final clicked = id == null ? null : _eivaTokensById()[id];
    if (id != null && clicked == null) return;
    final aim =
        id == null ||
            clicked == null ||
            h.combatTokenMatchesSheet(clicked, a.owner)
        ? null
        : (
            anchor: a,
            panels: _panels,
            id: id,
            instance: clicked['fightInstanceId'] as Object?,
          );
    (String, Map<String, dynamic>)? defense;
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (dialog) => ListenableBuilder(
        listenable: updates,
        builder: (_, _) {
          if (!_panels.track(dialog)) return const SizedBox.shrink();
          final tokens = valid ? _eivaTokensById() : null;
          final token = tokens?[id];
          if (tokens == null || (id != null && token == null)) {
            return const ListTile(title: Text('Partecipante non disponibile'));
          }
          Widget option(String value, IconData icon, String name) => ListTile(
            leading: Icon(icon),
            title: Text(name),
            onTap: () => Navigator.pop(dialog, value),
          );
          final leaving = ownEncounter && h.onlineCombatRequests.values.any((r) =>
              h._pendingEscape(r) && (r['sourceTag'] == a.owner ||
                  r['passengerTag'] == a.owner && r['flightPassengerAuthorized'] == true));
          return _commandPanel(
            dialog,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (token != null)
                    Text(
                      project(token, h._eivaGroup(a.encounter)!).name,
                      style: Theme.of(dialog).textTheme.titleLarge,
                    ),
                  if (token != null)
                    if (_knownSpecies(token) case final species?)
                      h._speciesFold(species),
                  if (_canAnswer) ...[
                    if (_canAct) h.currentSheetInitiativeRemaining(),
                    h.onlineCombatRequestsPanel(
                      fight: true,
                      panels: _panels,
                      otherDefenseButton: !a.local || !a.master || !a.staff
                          ? null
                          : (request) {
                              final tag = '${request['targetTag']}';
                              bool available() => valid && !_panels.closed &&
                                  h._pendingMonsterDefense(a, tag, request) &&
                                  h._eivaMonsterIndex(a, tag) != null;
                              if (!available()) return null;
                              return OutlinedButton.icon(
                                key: ValueKey('eiva_defend_$tag'),
                                icon: const Icon(Icons.shield_outlined),
                                label: Text('${h.t('Difendi', 'Defend')} · ${request['targetName'] ?? tag}'),
                                onPressed: () {
                                  if (!dialog.mounted ||
                                      ModalRoute.of(dialog)?.isCurrent != true ||
                                      !available()) {
                                    return;
                                  }
                                  defense = (tag, request);
                                  Navigator.pop(dialog, 'defendMonster');
                                },
                              );
                            },
                    ),
                    if (_canAct) h.escapeRequestsPanel(fight: true),
                    if (_canUseCommands(tokens)) _abilityRoles(dialog),
                    if (eligible(id))
                      option(
                        'attack',
                        Icons.gps_fixed,
                        h.t('Attacca', 'Attack'),
                      )
                    else if (_canAct && h.onlineAttackTokens().isNotEmpty)
                      option(
                        'plan',
                        Icons.gps_fixed,
                        h.t('Attacca un bersaglio', 'Attack a target'),
                      ),
                  ],
                  if (token != null) ...[
                    if (id != null && h._eivaMonsterIndex(a, id) != null)
                      ListTile(
                        key: ValueKey('eiva_control_$id'),
                        leading: const Icon(Icons.sports_esports_outlined),
                        title: Text(h.t('Controlla', 'Control')),
                        onTap: () => Navigator.pop(dialog, 'control'),
                      ),
                    if (a.staff)
                      option(
                        'manage',
                        Icons.tune,
                        h.t('Gestisci partecipante', 'Manage participant'),
                      ),
                    if (h.realtimeCanBrowseOtherSheets)
                      option(
                        'sheet',
                        Icons.person_outline,
                        h.t('Apri scheda', 'Open sheet'),
                      ),
                    if (a.master)
                      option(
                        'reveal',
                        Icons.visibility,
                        h.t('Informazioni scoperte', 'Discovered details'),
                      ),
                    if (!a.local && token['forgottenByBalena'] != true)
                      option(
                        'identify',
                        Icons.edit_note,
                        h.t('Identifica partecipante', 'Identify participant'),
                      ),
                  ],
                  if (_canAct &&
                      tokens.keys.any(
                        (k) => oculumSameSheetIdentity(k, a.owner),
                      )) ...[
                    if (!leaving) h.escapeUtilityControls(),
                    h.advantageModifierDropdown(),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || !valid || choice == null) return;
    if (choice == 'defendMonster') {
      final current = defense;
      if (current != null) {
        await h._controlEivaMonster(a, current.$1, defense: current.$2);
      }
      return;
    }
    if (choice.startsWith('abilities:')) {
      final role = OculumCombatAbilityRole.values
          .where((r) => choice == 'abilities:${r.name}')
          .firstOrNull;
      if (role != null && _canUseCommands(_eivaTokensById())) {
        final attack = role == OculumCombatAbilityRole.attack ? aim : null;
        if (!h._eivaAimValid(attack)) return;
        await h.showCombatActionPanel(
          role,
          encounterId: a.encounter,
          panels: _panels,
          attackAim: attack,
        );
      }
      return;
    }
    if (choice == 'plan' && _canAct) {
      await h.planOnlineAttack();
      return;
    }
    final token = _eivaTokensById()[id];
    if (token == null) return;
    switch (choice) {
      case 'attack':
        if (eligible(id) && h._eivaAimValid(aim)) {
          await h.planOnlineAttack(targetId: id, attackAim: aim);
        }
      case 'control':
        if (id != null) await h._controlEivaMonster(a, id);
      case 'manage':
        await h.showMasterParticipantMenu(
          a.encounter,
          token,
          position: MediaQuery.sizeOf(context).center(Offset.zero),
          includeFightTeam: true,
        );
      case 'sheet':
        if (!h.realtimeCanBrowseOtherSheets) return;
        Navigator.of(context).pop();
        await h.apriSchedaPartecipanteTurnistica(token);
      case 'reveal':
        if (a.master) await h.revealEncounterParticipant(token);
      case 'identify':
        if (!a.local && token['forgottenByBalena'] != true) {
          await h.identifyEncounterParticipant(token);
        }
    }
  }

  Map<String, Map<String, dynamic>> _eivaTokensById() {
    final tokens = h._eivaTokens(h._eivaGroup(a.encounter)!);
    final byId = <String, Map<String, dynamic>>{};
    for (final t in tokens) {
      if (t['outsideFight'] == true ||
          (!a.local && (t['hidden'] == true || t['visible'] == false)) ||
          const {'fled', 'expired'}.contains(t['status'])) {
        continue;
      }
      final key = h.onlineCombatTokenTag(t);
      if (key.isEmpty) continue;
      if (!byId.containsKey(key) ||
          h.masterInitiativeTokenIsTemporary(byId[key]!)) {
        byId[key] = t;
      }
    }
    // A duplicated turn never stands in for a hidden or departed actor.
    // The active index still points at the original sheet's public tag.
    byId.removeWhere((_, t) => h.masterInitiativeTokenIsTemporary(t));
    return byId;
  }

  // The viewpoint belongs to a visible, owned sheet. Following
  // initiative here would rotate the field on every turn or counterattack.
  // An enemy-side player can still own the visible sheet whose public
  // name is masked. Orientation uses its identity, never the display name.
  String? _viewerTeam(Map<String, Map<String, dynamic>> visible) {
    if (!h.sheetIsOwnLocalSheetAt(h.schedaCorrente)) return null;
    for (final entry in visible.entries) {
      if (!oculumSameSheetIdentity(entry.key, a.owner)) continue;
      final token = entry.value;
      if (token['hidden'] == true ||
          token['visible'] == false ||
          token['forgottenByBalena'] == true ||
          h.campaignHasForgottenCharacter(entry.key) ||
          h.masterInitiativeTokenIsTemporary(token)) {
        continue;
      }
      return combatParticipantTeamId(token);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: updates,
    builder: (context, _) {
      final held = _monsterPilot.held;
      if (held != null) return held;
      if (!valid) {
        final route = ModalRoute.of(context);
        _panels.close();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && route != null && route.isActive) {
            Navigator.of(context).removeRoute(route);
          }
        });
        return const SizedBox.shrink();
      }
      _offerRollReview();
      final group = h._eivaGroup(a.encounter)!;
      final tokens = h._eivaTokens(group);
      final active = a.local
          ? h.masterInitiativeActiveIndex
          : readIntValue(group['activeIndex']);
      final visible = _eivaTokensById();
      final activeId = active >= 0 && active < tokens.length
          ? h.onlineCombatTokenTag(tokens[active])
          : '';
      portraits.removeWhere((key, _) => !visible.containsKey(key));
      final labelFor = h._fightTeamLabel(group);
      final actors = [
        for (final t in visible.values) project(t, group, labelFor: labelFor),
      ];
      final editTeams =
          a.master && a.local && h.canManageFightTeams(a.encounter);
      final strongest = a.local
          ? h._eivaStrongest(tokens, shared: false)
          : group['eivaMonster'];
      final field = group['eivaField'];
      final escapeDue = ownEncounter &&
          h.onlineCombatRequests.values.any((r) => h._owesEscapeAnswer(r, a.owner));
      final incoming = escapeDue ||
          ownEncounter &&
          h.onlineCombatRequests.values.any(
            (r) =>
                r['scope'] == a.scope &&
                r['encounterId'] == a.encounter &&
                r['kind'] != 'escape' &&
                r['escapeEvent'] != true &&
                r['status'] == 'pending' &&
                (r['targetTag'] == a.owner ||
                    a.local && a.master &&
                        h._pendingMonsterDefense(a, '${r['targetTag']}', r) &&
                        h._eivaMonsterIndex(a, '${r['targetTag']}') != null) &&
                r['closedForFightRestart'] != true &&
                !oculumCombatRequestIsObservation(r) &&
                h._onlineCombatFightIsCurrent(r),
          );
      return _monsterPilot.display(Scaffold(
        backgroundColor: const Color(0xff04151d),
        body: eiva_probe.fightMotion(context, Column(
          children: [
            if (a.local && a.staff && h._playerFightReviewDue(group, tokens))
              SafeArea(
                bottom: false,
                child: FilledButton.icon(
                  key: const ValueKey('pvp-end-review'),
                  style: oculumFightActionStyle(),
                  icon: const Icon(Icons.flag_outlined),
                  label: Text(h.t('Valuta esito e premi', 'Review outcome and rewards')),
                  onPressed: () {
                    if (valid && h._playerFightReviewDue(group, tokens)) {
                      h.finishEncounter(a.encounter);
                    }
                  },
                ),
              ),
            if (_pace(group, visible) case final pace?)
              SafeArea(bottom: false, child: pace),
            Expanded(child: eiva.EivaStage(
          graphics: oculumFightGraphicsEnabled,
          actors: actors,
          viewerTeam: _viewerTeam(visible),
          formationOrder: {
            for (final entry in visible.entries)
              if (entry.value['eivaPosition'] case final int rank when rank >= 0)
                entry.key: rank,
          },
          inkScope: _inkScope,
          teamInkKey: _teamInkKey,
          viewIsCurrent: () => valid,
          reactionDue: incoming,
          rollLink: _hasLiveRoll && ModalRoute.isCurrentOf(context) == true
              ? h._eivaRollLayer
              : null,
          title: '${group['name'] ?? 'Fight'}',
          active: visible.containsKey(activeId) ? activeId : '',
          round: a.local
              ? h.masterInitiativeRound
              : readIntValue(group['round']),
          events: events(visible, actors),
          onTap: commands,
          monster: actors.where((f) => f.id == strongest).firstOrNull?.art,
          backdrop: _eivaFields.containsKey(field)
              ? AssetImage(
                  field == 'eiva'
                      ? 'assets/fight/eiva.webp'
                      : oculumHomeArtworkPath(field),
                )
              : null,
          setBackdrop: a.master && a.local ? () => h._eivaBackdrop(a, _panels) : null,
          actions: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              BackButton(
                color: Colors.white,
                onPressed: () => Navigator.maybePop(context),
              ),
              if (_canAnswer)
                Flexible(
                  child: FilledButton.icon(
                    key: const ValueKey('eiva_actions'),
                    style: oculumFightActionStyle(defend: incoming),
                    onPressed: () => commands(),
                    icon: Icon(incoming ? Icons.shield : Icons.bolt),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        escapeDue
                            ? h.t('Valuta fuga', 'Review escape')
                            : incoming
                            ? h.t('Rispondi', 'Respond')
                            : h.t('Azioni', 'Actions'),
                      ),
                    ),
                  ),
                ),
              IconButton(
                key: const ValueKey('eiva_participants'),
                tooltip: h.t('Partecipanti', 'Participants'),
                icon: const Icon(
                  Icons.format_list_bulleted,
                  color: Colors.white,
                ),
                onPressed: participants,
              ),
              if (editTeams)
                IconButton(
                  key: const ValueKey('eiva_teams'),
                  tooltip: h.t(
                    'Squadre · nomi e colori per tutti',
                    'Teams · shared names and colours',
                  ),
                  icon: const Icon(Icons.groups_outlined, color: Colors.white),
                  onPressed: () {
                    if (valid) {
                      h.showReferenceFightTeams(
                        a.encounter,
                        panels: _panels,
                        stillValid: () => valid,
                      );
                    }
                  },
                ),
              if (a.staff)
                IconButton(
                  key: const ValueKey('eiva_next'),
                  tooltip: h.t('Turno successivo', 'Next turn'),
                  icon: const Icon(Icons.skip_next, color: Colors.white),
                  onPressed: () {
                    if (valid) h.stepReferenceTurn(1, a.encounter);
                  },
                ),
            ],
          ),
        )),
        ],
      )),
      ));
    },
  );
}
