part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member, unused_element

bool oculumActionNeedsApproval({required bool online, required bool staff}) =>
    online && !staff;

const _turnSpendRetryScopeField = '_turnSpendRetryScope';
const _turnSpendRetryTurnField = 'retryTurnKey';
typedef _TurnSpendRetryScope = ({String context, String turnKey});

// A newer board revision can have been published before the Master saw our
// spend. Bind the paid minimum to the *private* token copy, never the wire.
final _unconfirmedPaidUses = Expando<({Object turn, Map<String, int> used})>();

extension _OculumOnlinePermissions on _OculumHomePageState {
  bool get onlineMasterApprovalRequired =>
      realtimeService?.isConnected == true ||
      isConnectedToMaster ||
      relayConnected;

  String get permissionScope =>
      '${realtimeService?.normalizedRoomId ?? realtimeRoomController.text.trim()}:$permissionCampaignId';

  String get permissionCampaignId {
    if (realtimeService?.isConnected == true && !realtimeIsMasterRole) {
      // Follow the session that actually published this fight, not the first
      // Presence row of an account that has several Master devices open.
      final sharedCampaign =
          '${realtimeVisibleInitiativeSnapshot['campaignId'] ?? ''}';
      if (realtimeVisibleInitiativeSnapshot.containsKey('campaignId')) {
        return sharedCampaign;
      }
      final master =
          realtimeSameAccountMasterHost ??
          realtimeUsers.where((user) => user['role'] == 'master').firstOrNull;
      final campaign = '${master?['campaignId'] ?? ''}';
      if (campaign.isNotEmpty) return campaign;
      // A restored, database-verified Master snapshot remains authoritative
      // while the Master is temporarily absent from Presence.
    }
    return activeCampaignId;
  }

  Set<String> get ownPermissionTags => schedePersonaggio
      .where((sheet) => !readBoolValue(sheet['realtimeSharedSheet']))
      .map(
        (sheet) => normalizeOculumFriendTag(
          '${sheet['sheetTag'] ?? sheet['id'] ?? ''}',
        ),
      )
      .where((tag) => tag.isNotEmpty)
      .toSet();

  Iterable<Map<String, dynamic>> get currentPermissionRequests =>
      onlinePermissionRequests.values.where(
        (request) =>
            request['scope'] == permissionScope ||
            (const {
                  'room_join',
                  'sheet_identity_conflict',
                }.contains(request['action']) &&
                request['roomCode'] == realtimeService?.normalizedRoomId),
      );

  bool validPermissionSender(
    Map<String, dynamic> payload, {
    bool staff = false,
  }) {
    if (payload['scope'] != permissionScope ||
        payload['campaignId'] != permissionCampaignId) {
      return false;
    }
    final role = '${payload['senderRole'] ?? ''}';
    if (staff && role != 'master' && role != 'coMaster') return false;
    final senderTag = normalizeOculumFriendTag(
      '${payload['senderTag'] ?? ''}',
    ).toUpperCase();
    if (senderTag.isEmpty) return false;
    return realtimeUsers.any((user) {
      if ('${user['sessionId'] ?? ''}' != '${payload['sessionId'] ?? ''}' ||
          '${user['role'] ?? ''}' != role) {
        return false;
      }
      final listedTags = <String>{};
      final rawTags = user['localSheetTags'];
      if (rawTags is List) {
        for (final raw in rawTags) {
          final tag = normalizeOculumFriendTag('$raw').toUpperCase();
          if (tag.isNotEmpty) listedTags.add(tag);
        }
      }
      // Presence from older clients may not yet expose the owned tag list.
      // Keep their active-tag behaviour as a compatibility fallback.  Newer
      // clients are accepted for every locally owned sheet, so a quick sheet
      // switch cannot make an attack disappear before Presence refreshes.
      if (listedTags.isNotEmpty) return listedTags.contains(senderTag);
      return normalizeOculumFriendTag(
            '${user['activeSheetTag'] ?? ''}',
          ).toUpperCase() ==
          senderTag;
    });
  }

  Map<String, dynamic> permissionEnvelope(Map<String, dynamic> request) => {
    ...request,
    'scope': permissionScope,
    'campaignId': permissionCampaignId,
    'senderTag':
        parasiteSheetControlledByStaff(sheetTagAt(schedaCorrente)) &&
            ownPermissionTags.isNotEmpty
        ? ownPermissionTags.first
        : sheetTagAt(schedaCorrente),
    'senderRole': realtimeLocalRole(),
  };

  void refreshPermissionUi() {
    onlinePermissionRevision.value++;
    if (mounted) setState(() {});
    unawaited(salvaDatiSoloLocale());
  }

  void requestMasterAction(
    String action,
    String description, {
    String? sheetTag,
    String? encounterId,
  }) {
    ensureCampaignsReady();
    final tag = sheetTag ?? sheetTagAt(schedaCorrente);
    final resetEncounterId = action == 'encounter_reset'
        ? encounterId ??
              '${referenceTurnEncounter()['encounterId'] ?? selectedMasterInitiativeGroupId}'
        : '';
    if (canActWithoutMasterApproval) {
      applyApprovedMasterAction(action, tag, encounterId: resetEncounterId);
      return;
    }
    final id =
        '$permissionScope:$tag:$action${resetEncounterId.isEmpty ? '' : ':$resetEncounterId'}';
    final existing = onlinePermissionRequests[id];
    if (existing != null && existing['status'] == 'pending') {
      unawaited(replayPermissionRequests());
      return;
    }
    final request = <String, dynamic>{
      'id': id,
      'scope': permissionScope,
      'action': action,
      if (resetEncounterId.isNotEmpty) 'encounterId': resetEncounterId,
      'sheetTag': tag,
      'requesterTag': sheetTagAt(schedaCorrente),
      'requesterName': realtimeDisplayName(),
      'description': description,
      'status': 'pending',
      'unread': true,
      'createdAt': DateTime.now().toIso8601String(),
    };
    onlinePermissionRequests[id] = request;
    aggiungiLog('Richiesta al Master: $description · in attesa.');
    refreshPermissionUi();
    unawaited(replayPermissionRequests());
  }

  void applyApprovedMasterAction(
    String action,
    String tag, {
    String encounterId = '',
  }) {
    if (action == 'monster_entry') {
      final index = localSheetIndexForOculumTag(tag);
      if (index >= 0) {
        schedePersonaggio[index]['monsterBookApproved'] = true;
        schedePersonaggio[index]['monsterBookApprovedScope'] = permissionScope;
      }
    } else if (action == 'encounter_reset') {
      applyApprovedEncounterReset(encounterId, tag: tag);
    }
  }

  String requestedResetEncounter(Map request) {
    final explicit = '${request['encounterId'] ?? ''}';
    final tag = '${request['sheetTag'] ?? request['requesterTag'] ?? ''}';
    final matches = masterInitiativeGroups.where((group) {
      if (explicit.isNotEmpty && '${group['id']}' != explicit) return false;
      if (group['published'] != true) return false;
      final tokens = '${group['id']}' == selectedMasterInitiativeGroupId
          ? masterInitiativeTokens
          : group['tokens'];
      return (tokens is List ? tokens : const []).whereType<Map>().any(
        (token) => oculumSameSheetIdentity(
          publicInitiativeSourceTag(Map<String, dynamic>.from(token)),
          tag,
        ),
      );
    }).toList();
    return matches.length == 1 ? '${matches.single['id']}' : '';
  }

  void applyApprovedEncounterReset(String encounterId, {String tag = ''}) {
    // The connected owner waits for the authoritative Master snapshot.
    if (realtimeService?.isConnected == true && !realtimeIsMasterRole) return;
    final target = encounterId.isNotEmpty
        ? encounterId
        : requestedResetEncounter({'sheetTag': tag});
    if (target.isEmpty ||
        !masterInitiativeGroups.any((g) => '${g['id']}' == target)) {
      return;
    }
    final previous = selectedMasterInitiativeGroupId;
    captureActiveMasterInitiativeGroup();
    selectMasterInitiativeGroup(target);
    try {
      resetMasterInitiativeRound();
      captureActiveMasterInitiativeGroup();
    } finally {
      if (selectedMasterInitiativeGroupId != previous) {
        selectMasterInitiativeGroup(previous);
      }
      sendRealtimeInitiativeSnapshotIfPublished();
    }
  }

  Future<void> replayPermissionRequests() async {
    await replayPartyChestRequests();
    final service = realtimeService;
    if (service?.isConnected != true) return;
    for (final request in currentPermissionRequests.toList()) {
      if (request['status'] == 'pending' &&
          ownPermissionTags.contains('${request['requesterTag']}')) {
        await service!.sendPermissionEvent(
          'permission_request',
          permissionEnvelope(request),
        );
      } else if (request['status'] != 'pending' &&
          haPermessiMaster &&
          request['decidedByTag'] == sheetTagAt(schedaCorrente)) {
        await service!.sendPermissionEvent(
          'permission_decision',
          permissionEnvelope(request),
        );
      }
    }
  }

  void startPermissionRetry() {
    // A room can contain profiles with different local campaign IDs. Requests
    // use the Master campaign identity, while local saves retain their own IDs.
    final roomPrefix =
        '${realtimeService?.normalizedRoomId ?? realtimeRoomController.text.trim()}:';
    for (final request in onlinePermissionRequests.values.toList()) {
      if (request['status'] == 'pending' &&
          ownPermissionTags.contains('${request['requesterTag']}') &&
          '${request['scope']}'.startsWith(roomPrefix) &&
          request['scope'] != permissionScope) {
        onlinePermissionRequests.remove(request['id']);
        request['scope'] = permissionScope;
        request['id'] =
            '$permissionScope:${request['sheetTag']}:${request['action']}${request['action'] == 'encounter_reset' && '${request['encounterId'] ?? ''}'.isNotEmpty ? ':${request['encounterId']}' : ''}';
        onlinePermissionRequests['${request['id']}'] = request;
      }
    }
    onlinePermissionRetryTimer?.cancel();
    var sheetRefreshTicks = 0;
    onlinePermissionRetryTimer = Timer.periodic(const Duration(seconds: 5), (
      _,
    ) {
      if (mounted && realtimeService?.isConnected == true) {
        if (++sheetRefreshTicks >= 12) {
          sheetRefreshTicks = 0;
          // Check hashes locally once per minute; unchanged sheets send nothing.
          if (!realtimeIsMasterRole && realtimeHasMasterOnline) {
            unawaited(sendRealtimeActiveSheetToStaff());
          }
        }
        unawaited(replayPermissionRequests());
        unawaited(replayOnlineCombatRequests(retryOnly: true));
      }
    });
    unawaited(replayPermissionRequests());
  }

  void setTrustedCoMaster(Map<String, dynamic> record) {
    if (!realtimeIsMasterRole || realtimeService?.isConnected != true) return;
    final tag = normalizeOculumFriendTag('${record['sheetId'] ?? ''}');
    if (tag.isEmpty) return;
    final key = '$permissionScope:$tag';
    if (!trustedCoMasterTags.remove(key)) trustedCoMasterTags.add(key);
    aggiungiLog(
      '${record['sheetName'] ?? tag}: Co-Master ${trustedCoMasterTags.contains(key) ? 'fidato' : 'non fidato'}.',
    );
    setRealtimeCoMasterForRecord(record, true);
    refreshPermissionUi();
  }

  void receivePermissionEvent(String event, Map<String, dynamic> payload) {
    if (payload['action'] == 'personal_market') {
      unawaited(receivePersonalMarketEvent(event, payload));
      return;
    }
    if (payload['action'] == 'world_clock') {
      if (event == 'permission_request' &&
          !payload.containsKey('worldClockSnapshot') &&
          !payload.containsKey('worldMerchantRestGrant') &&
          const {
            'rest_request',
            'travel_request',
            'merchant_visit',
          }.contains(payload['worldClockCommand'])) {
        receiveWorldClockControl(payload);
      }
      return;
    }
    if (payload['action'] == 'party_chest') {
      unawaited(receivePartyChestEvent(event, payload));
      return;
    }
    if (payload['action'] == 'utility_spend') {
      receiveUtilitySpend(event, payload);
      return;
    }
    if (payload['action'] == 'defense_retry') {
      receiveDefenseRetryPermission(event, payload);
      return;
    }
    if (payload['action'] == 'stat_open_materia_move') {
      unawaited(receiveStatOpenMateriaPermission(event, payload));
      return;
    }
    if (event == 'permission_request' &&
        payload['action'] == 'sheet_identity_conflict') {
      // This is a diagnostic request from a database-verified room member,
      // not a claim of ownership or permission to act on the named sheet.
      final userId = '${payload['authenticatedUserId'] ?? ''}';
      if (!haPermessiMaster ||
          userId.isEmpty ||
          payload['authenticatedRole'] != 'player') {
        return;
      }
      final id = '${payload['id'] ?? ''}';
      final tag = '${payload['requestedSheetTag'] ?? ''}';
      if (id != 'sheet_identity:$userId:$tag' || tag.isEmpty) return;
      if (onlinePermissionRequests.containsKey(id)) return;
      onlinePermissionRequests[id] = {
        'id': id,
        'action': 'sheet_identity_conflict',
        'scope': permissionScope,
        'roomCode': realtimeService?.normalizedRoomId,
        'requesterName':
            '${payload['requesterName'] ?? payload['playerName'] ?? 'Player'}',
        'description':
            'Scheda $tag da collegare: il tag risulta di un altro account. Il giocatore deve usare l’account originale o una copia con nuovo tag.',
        'status': 'pending',
        'unread': true,
        'createdAt': payload['createdAt'],
      };
      refreshPermissionUi();
      notifyMasterOfPendingRequest();
      return;
    }
    if (!validPermissionSender(
      payload,
      staff: event == 'permission_decision',
    )) {
      return;
    }
    final id = '${payload['id'] ?? ''}';
    final action = '${payload['action'] ?? ''}';
    if (id.isEmpty ||
        !const {'monster_entry', 'encounter_reset'}.contains(action)) {
      return;
    }
    if (event == 'permission_request') {
      if (!haPermessiMaster ||
          payload['requesterTag'] != payload['senderTag']) {
        return;
      }
      if (action == 'encounter_reset' &&
          !const {'master', 'coMaster'}.contains(payload['senderRole']) &&
          !validPermissionSender({
            ...payload,
            'senderTag': payload['sheetTag'] ?? payload['requesterTag'],
          })) {
        // Presence already authenticates this session's owned sheet tags.
        // A player may request for another owned sheet, never an arbitrary
        // participant used to gain access to that participant's encounter.
        return;
      }
      final resetTarget = action == 'encounter_reset'
          ? requestedResetEncounter(payload)
          : '';
      if (action == 'encounter_reset' && resetTarget.isEmpty) return;
      final existing = onlinePermissionRequests[id];
      if (existing != null && existing['createdAt'] == payload['createdAt']) {
        if (existing['status'] != 'pending') {
          unawaited(replayPermissionRequests());
        }
        return;
      }
      onlinePermissionRequests[id] = {
        ...payload,
        if (resetTarget.isNotEmpty) 'encounterId': resetTarget,
        'status': 'pending',
        'unread': true,
      };
      aggiungiLog(
        '${payload['requesterName']}: richiesta ${payload['description']} · in attesa.',
      );
      notifyMasterOfPendingRequest();
    } else {
      final existing = onlinePermissionRequests[id];
      if (existing == null ||
          existing['createdAt'] != payload['createdAt'] ||
          existing['status'] != 'pending') {
        return;
      }
      final allowed = payload['status'] == 'approved';
      if (!allowed && payload['status'] != 'rejected') return;
      onlinePermissionRequests[id] = {...existing, ...payload, 'unread': false};
      if (allowed &&
          ownPermissionTags.contains('${existing['requesterTag']}')) {
        applyApprovedMasterAction(
          action,
          '${existing['sheetTag']}',
          encounterId: '${existing['encounterId'] ?? ''}',
        );
      }
      if (allowed &&
          haPermessiMaster &&
          !ownPermissionTags.contains('${existing['requesterTag']}')) {
        if (action == 'encounter_reset') {
          applyApprovedEncounterReset(
            '${existing['encounterId'] ?? ''}',
            tag: '${existing['sheetTag']}',
          );
        }
        if (action == 'monster_entry') {
          final index = schedePersonaggio.indexWhere(
            (sheet) =>
                sheet['realtimeSourceSheetTag'] == existing['sheetTag'] ||
                sheet['sheetTag'] == existing['sheetTag'],
          );
          if (index >= 0) {
            schedePersonaggio[index]['monsterBookApproved'] = true;
          }
        }
      }
      aggiungiLog(
        '${existing['requesterName']}: ${existing['description']} · ${allowed ? 'consentito' : 'rifiutato'} da ${payload['decidedByName']}.',
      );
    }
    refreshPermissionUi();
  }

  bool get _sharedTurnReconnecting {
    final service = realtimeService;
    if (service == null ||
        service.isConnected ||
        !realtimeAutoReconnectEnabled) {
      return false;
    }
    final tag = sheetTagAt(schedaCorrente);
    final tokens = realtimeVisibleInitiativeSnapshot['tokens'];
    if (tokens is List &&
        tokens.whereType<Map<String, dynamic>>().any(
          (token) => combatTokenMatchesSheet(token, tag),
        )) {
      return true;
    }
    return service.authenticatedRole == 'master' &&
        masterInitiativeGroups.any(
          (group) =>
              group['id'] == selectedMasterInitiativeGroupId &&
              group['published'] == true,
        );
  }

  bool _blockTurnSpendWhileReconnecting() {
    if (!_sharedTurnReconnecting) return false;
    aggiungiLog(
      t(
        '[TURNISTICA] Riconnessione in corso. Riprova quando il turno online torna disponibile.',
        '[TURN ORDER] Reconnecting. Try again when the online turn is available.',
      ),
    );
    return true;
  }

  // Check live state again at execution: a hit can land while a picker or
  // a confirmation is open. Missing HP on older/redacted tokens is not zero.
  bool _canIssueFightCommand(Map<String, dynamic> token, {bool allowOutside = false}) =>
      !masterInitiativeTokenIsTemporary(token) &&
      !masterInitiativeTokenIsDowned(token) &&
      !masterInitiativeTokenIsDead(token) &&
      token['status'] != 'expired' &&
      readIntValue(token['currentHp'], fallback: 1) > 0 &&
      (token['outsideFight'] == true ? allowOutside : token['status'] != 'fled');

  bool _canUseFightCommands(String tag, {bool allowOutside = false}) {
    if (!currentCombatIsActive()) return true;
    final token = _writableOnlineCombatTokens().where((t) =>
        !masterInitiativeTokenIsTemporary(t) && combatTokenMatchesSheet(t, tag)).firstOrNull;
    if (token == null) return true;
    return _canIssueFightCommand(token, allowOutside: allowOutside) &&
        !(schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length &&
            oculumSameSheetIdentity(sheetTagAt(schedaCorrente), tag) &&
            schedaAttivaCaduta);
  }

  bool _availableFreeReaction(Map<String, dynamic> request, String tag) {
    // Older local reactions have no envelope. A connected client must always
    // match the current room, encounter and (when known) fight instances.
    final offline = realtimeService?.isConnected != true;
    return request['targetTag'] == tag &&
        request['freeReaction'] == true &&
        request['reactionUsed'] != true &&
        (const {'resolved', 'counter_available'}.contains(request['status']) ||
            (offline && request['status'] == null)) &&
        (request['scope'] == permissionScope ||
            (offline && request['scope'] == null)) &&
        (request['encounterId'] == onlineCombatEncounterId ||
            (offline && request['encounterId'] == null)) &&
        _onlineCombatFightIsCurrent(request) &&
        _canUseFightCommands(tag);
  }

  Object _paidTurnIdentity(_TurnSpendRetryScope scope) => (
    scope,
    _campaignTransitionToken,
    realtimeService?.authenticatedUserId,
    realtimeService?.authenticatedRole,
  );

  void _rememberPaidUse(
    Map<String, dynamic> token,
    _TurnSpendRetryScope scope,
    String resource, {
    required bool extraAction,
  }) {
    final field = switch (resource) {
      'azione' => 'actionUsed',
      'reazione' => 'reactionUsed',
      'reazione_veloce' => 'reactionFastUsed',
      _ => null,
    };
    if (field == null) return;
    final turn = _paidTurnIdentity(scope);
    final old = _unconfirmedPaidUses[token];
    _unconfirmedPaidUses[token] = (
      turn: turn,
      used: {
        if (old != null && old.turn == turn) ...old.used,
        field: field == 'actionUsed' ? 1 : readIntValue(token[field]),
        if (extraAction) 'kiExtraActions': readIntValue(token['kiExtraActions']),
      },
    );
  }

  void _preservePaidUses(Object? previous) {
    if (previous is! List || _usesLocalMasterInitiative) return;
    final tag = sheetTagAt(schedaCorrente);
    final old = previous
        .whereType<Map<String, dynamic>>()
        .where(
          (t) =>
              _unconfirmedPaidUses[t] != null && combatTokenMatchesSheet(t, tag),
        )
        .singleOrNull;
    if (old == null) return;
    final paid = _unconfirmedPaidUses[old]!;
    final scope = _turnSpendRetryScope(onlineCombatEncounterId);
    if (scope == null || _paidTurnIdentity(scope) != paid.turn) return;
    final next = _writableOnlineCombatTokens()
        .where((t) => combatTokenMatchesSheet(t, tag))
        .singleOrNull;
    if (next == null ||
        next['id'] != old['id'] ||
        next['fightInstanceId'] != old['fightInstanceId'] ||
        next['reactionPoolRound'] != old['reactionPoolRound']) {
      return;
    }
    // Forget each floor once observed. Later Master grants remain authoritative.
    final waiting = <String, int>{};
    for (final entry in paid.used.entries) {
      final key = entry.key;
      if (key == 'actionUsed') {
        if (readBoolValue(next[key])) continue;
        next[key] = true;
      } else if (key == 'kiExtraActions') {
        // Unlike the usage counters, this one counts actions remaining.
        if (readIntValue(next[key]) <= entry.value) continue;
        next[key] = entry.value;
      } else {
        if (readIntValue(next[key]) >= entry.value) continue;
        next[key] = entry.value;
        if (key == 'reactionUsed') {
          next['reactionUsedRound'] = old['reactionUsedRound'];
        }
      }
      waiting[key] = entry.value;
    }
    if (waiting.isNotEmpty) {
      _unconfirmedPaidUses[next] = (turn: paid.turn, used: waiting);
    }
  }

  Future<bool> requestUtilitySpend(
    String resource, {
    bool preferFreeReaction = true,
    bool grantFastRollBonus = true,
    OculumConditionInstance? elementalSphereIceRelease,
    bool deferMasterTurn = false,
    // Commit local item effects in the same turn as a successful spend.
    VoidCallback? onPaid,
  }) async {
    if (_blockTurnSpendWhileReconnecting()) return false;
    if (mutantRatPupActiveSheet) return false;
    // A withdrawn fighter keeps personal utilities and the option to rejoin.
    if (!_canUseFightCommands(sheetTagAt(schedaCorrente), allowOutside: true)) {
      return false;
    }
    if (stat20OculumChargeActive) {
      aggiungiLog(
        '[RICARICA DELL’OCULUM] Devi restare fermo fino al prossimo turno personale.',
      );
      return false;
    }
    if (hasCondition('paralisi_fato')) {
      aggiungiLog('Paralisi dal Fato: Azioni e Reazioni bloccate.');
      return false;
    }
    if (elementalSphereSoulSeparated) {
      aggiungiLog('Spirito separato: Azioni e Reazioni bloccate.');
      return false;
    }
    if (elementalSphereFrozen &&
        (resource != 'azione' ||
            elementalSphereIceRelease == null ||
            !identical(elementalSphereIceRelease, elementalSphereIce))) {
      aggiungiLog('Congelato dalla Sfera: Azioni e Reazioni bloccate.');
      return false;
    }
    if (resource == 'azione_gratuita') return true;
    final commanded = executingCombatCommand;
    if (commanded != null) {
      if (commanded['executionResourceClaimed'] == true) return false;
      commanded['executionResourceClaimed'] = true;
      consumeSwordBreakerDisarmAction();
      return true;
    }
    if (!currentTurnTrackerIsActive()) return true;
    final tag = sheetTagAt(schedaCorrente);
    final encounterId = onlineCombatEncounterId;
    final retryScope = realtimeService?.isConnected == true
        ? _turnSpendRetryScope(encounterId)
        : null;
    final freeReaction =
        !totalPowerExhausted &&
            preferFreeReaction &&
            const {'azione', 'reazione'}.contains(resource)
        ? onlineCombatRequests.entries
              .where(
                (entry) => _availableFreeReaction(entry.value, tag),
              )
              .firstOrNull
        : null;
    final selectedResource = freeReaction?.key ?? resource;
    final extraAction =
        onPaid != null &&
        selectedResource == 'azione' &&
        !_usesLocalMasterInitiative &&
        _writableOnlineCombatTokens().any(
          (t) => combatTokenMatchesSheet(t, tag) && readBoolValue(t['actionUsed']),
        );
    if (!_consumeLocalCombatTurnResource(
      tag,
      selectedResource,
      advanceMasterTurn: elementalSphereIceRelease == null && !deferMasterTurn,
      grantFastRollBonus: grantFastRollBonus,
    )) {
      return false;
    }
    final spentToken = _writableOnlineCombatTokens()
        .where((token) => combatTokenMatchesSheet(token, tag))
        .firstOrNull;
    final actualResource =
        freeReaction != null ||
            onlineCombatRequests[selectedResource]?['freeReaction'] == true ||
            const {
              'azione',
              'azione_anticipata',
              'reazione',
              'reazione_veloce',
            }.contains(selectedResource)
        ? '${spentToken?['lastTurnResource'] ?? selectedResource}'
        : selectedResource;
    if (freeReaction != null ||
        const {
          'azione',
          'azione_anticipata',
          'reazione',
          'reazione_veloce',
        }.contains(actualResource)) {
      consumeSwordBreakerDisarmAction();
    }
    final spendId =
        '$tag:${DateTime.now().microsecondsSinceEpoch}:${pendingOnlineCombatTurnResourceSpends.length}';
    appliedOnlineCombatTurnResourceSpendIds.add(spendId);
    {
      for (final old in pendingOnlineCombatTurnResourceSpends.where(
        (spend) => spend['sheetTag'] == tag,
      )) {
        old['activityComplete'] = true;
      }
      pendingOnlineCombatTurnResourceSpends.add({
        'id': spendId,
        'sheetTag': tag,
        'resource': selectedResource,
        'activityResource': actualResource,
        'encounterId': encounterId,
        _turnSpendRetryScopeField: retryScope,
        if (!grantFastRollBonus) 'grantFastRollBonus': false,
      });
      if (pendingOnlineCombatTurnResourceSpends.length > 16) {
        pendingOnlineCombatTurnResourceSpends.removeAt(0);
      }
    }
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    if (consumeOblivionForget(
      actualResource,
      freeReaction: freeReaction != null,
    )) {
      // The turn resource was consumed, but the attempted ability must not
      // roll, pay its stat/item cost or start its cooldown. Publish the lost
      // activity even though there will be no attack packet to carry it.
      await flushPendingCombatTurnResources();
      if (deferMasterTurn) advanceMasterInitiativeAfterAction(tag);
      return false;
    }
    if (onPaid != null &&
        !_usesLocalMasterInitiative &&
        spentToken != null &&
        retryScope != null &&
        freeReaction == null &&
        onlineCombatRequests[selectedResource]?['freeReaction'] != true) {
      _rememberPaidUse(
        spentToken,
        retryScope,
        actualResource,
        extraAction: extraAction,
      );
    }
    onPaid?.call();
    return true;
  }

  bool get _usesLocalMasterInitiative => realtimeService?.isConnected == true
      ? realtimeIsMasterRole
      : modalitaMaster || isMasterHost || sonoCoMaster;

  List<Map<String, dynamic>> _writableOnlineCombatTokens() {
    final raw = _usesLocalMasterInitiative
        ? masterInitiativeTokens
        : realtimeVisibleInitiativeSnapshot['tokens'];
    if (raw is! List) return [];
    final result = <Map<String, dynamic>>[];
    for (var i = 0; i < raw.length; i++) {
      final value = raw[i];
      if (value is Map<String, dynamic>) {
        result.add(value);
      } else if (value is Map) {
        final mutable = Map<String, dynamic>.from(value);
        raw[i] = mutable;
        result.add(mutable);
      }
    }
    return result;
  }

  int _onlineCombatRound() => _usesLocalMasterInitiative
      ? masterInitiativeRound
      : readIntValue(realtimeVisibleInitiativeSnapshot['round']);

  String _onlineCombatTurnKey(
    List<Map<String, dynamic>> tokens,
    int activeIndex,
    int round,
  ) => '$round';

  bool _consumeLocalCombatTurnResource(
    String tag,
    String resource, {
    bool advanceMasterTurn = true,
    String? requestId,
    int amount = 0,
    bool grantFastRollBonus = true,
    bool necthrallAuthorized = false,
    bool Function()? payForAction,
  }) {
    assert(payForAction == null || resource == 'azione');
    if (!necthrallAuthorized && _necthrallControlsResources(tag, resource)) {
      return false;
    }
    final controlledIndex = localSheetIndexForOculumTag(tag);
    if ((controlledIndex >= 0 &&
            _isGoblinRoyalGuard(schedePersonaggio[controlledIndex])) ||
        _writableOnlineCombatTokens().any(
          (token) =>
              _isGoblinRoyalGuard(token) && combatTokenMatchesSheet(token, tag),
        )) {
      return false;
    }
    if (totalPowerExhaustedForTag(tag) &&
        (const {
              'reazione',
              'reazione_veloce',
              'speed_grant_fast',
              'speed_queue_normal',
            }.contains(resource) ||
            onlineCombatRequests[resource]?['freeReaction'] == true)) {
      return false;
    }
    final freeReaction = onlineCombatRequests[resource];
    if (freeReaction != null && _availableFreeReaction(freeReaction, tag)) {
      freeReaction['reactionUsed'] = true;
      final tokens = _writableOnlineCombatTokens();
      final index = tokens.indexWhere(
        (token) => combatTokenMatchesSheet(token, tag),
      );
      if (index >= 0) {
        tokens[index]['lastTurnResource'] = 'reazione';
        tokens[index]['freeReactionUsed'] = true;
        tokens[index]['freeReactionUsedRound'] = _onlineCombatRound();
        tokens[index]['updatedAt'] = DateTime.now().toIso8601String();
      }
      final activeIndex = _usesLocalMasterInitiative
          ? masterInitiativeActiveIndex
          : readIntValue(realtimeVisibleInitiativeSnapshot['activeIndex']);
      final activeName = activeIndex >= 0 && activeIndex < tokens.length
          ? oculumReferenceEncounterTokenName(tokens[activeIndex])
          : 'turno attivo';
      aggiungiLog(
        '[TURNISTICA] Reazione gratuita usata da ${index >= 0 ? oculumReferenceEncounterTokenName(tokens[index]) : tag}; resta il turno di $activeName.',
      );
      if (_usesLocalMasterInitiative) {
        captureActiveMasterInitiativeGroup();
        if (!advanceMasterTurn && requestId != null) {
          final request = onlineCombatRequests[requestId];
          if (request != null) request['masterTurnResourcesApplied'] = true;
        }
      }
      if (mounted) setState(() {});
      return true;
    }
    final tokens = _writableOnlineCombatTokens();
    final index = tokens.indexWhere(
      (token) => combatTokenMatchesSheet(token, tag),
    );
    if (index < 0) return false;
    final token = tokens[index];
    if (!_canIssueFightCommand(token, allowOutside: true)) {
      return false;
    }
    final activeIndex = _usesLocalMasterInitiative
        ? masterInitiativeActiveIndex
        : readIntValue(realtimeVisibleInitiativeSnapshot['activeIndex']);
    final round = _onlineCombatRound();
    final turnKey = _onlineCombatTurnKey(tokens, activeIndex, round);
    var usedFastReaction = false;
    if (resource == 'ki_grant_action') {
      token['kiExtraActions'] = readIntValue(token['kiExtraActions']) + 1;
      if (index == activeIndex) oculumConsumeBottledCloudPendingActions(token);
    } else if (resource == 'speed_grant_fast') {
      token['extraFastReactionCurrent'] =
          readIntValue(token['extraFastReactionCurrent']) + 1;
    } else if (resource == 'speed_queue_normal') {
      token['extraNormalReactionQueued'] =
          readIntValue(token['extraNormalReactionQueued']) + 1;
    } else if (resource == 'azione_anticipata') {
      final next = nextCounterAttackActionIndex(tokens, activeIndex);
      final expectedRound = round + (index <= activeIndex ? 1 : 0);
      if (index != next ||
          token['meccanioReactionsOnly'] == true ||
          (readIntValue(token['actionAnticipatedRound'], fallback: -1) ==
              expectedRound) ||
          (readIntValue(token['actionTurnRound'], fallback: -1) ==
                  expectedRound &&
              readBoolValue(token['actionUsed'])) ||
          artDebtForToken(token, 'action') > 0) {
        return false;
      }
      token['actionAnticipatedRound'] = expectedRound;
      if (readIntValue(token['bottledCloudPendingActions']) > 0) {
        token['bottledCloudPendingActions'] =
            readIntValue(token['bottledCloudPendingActions']) - 1;
        aggiungiLog(
          '[FULMINE] La prossima Azione era interrotta: anticipo consumato, senza spendere risorse della Skill.',
        );
        programmaSalvataggio();
        return false;
      }
    } else if (resource == 'azione') {
      if (index != activeIndex ||
          (readBoolValue(token['actionUsed']) &&
              readIntValue(token['kiExtraActions']) <= 0) ||
          artDebtForToken(token, 'action') > 0) {
        return false;
      }
      if (readIntValue(token['bottledCloudPendingActions']) > 0 &&
          oculumConsumeBottledCloudPendingActions(token) > 0) {
        aggiungiLog('[FULMINE] Azione interrotta; Reazioni conservate.');
        programmaSalvataggio();
        return false;
      }
      if (payForAction?.call() == false) return false;
      if (readBoolValue(token['actionUsed'])) {
        token['kiExtraActions'] = max(
          0,
          readIntValue(token['kiExtraActions']) - 1,
        );
      }
      token['actionUsed'] = true;
    } else if (resource == 'reazione' || resource == 'reazione_veloce') {
      if (artDebtForToken(token, 'reaction') > 0) return false;
      final normalUsed = masterInitiativeReactionUsed(token, round: round);
      final fastMax = masterInitiativeFastReactionMax(token);
      final fastUsed = masterInitiativeFastReactionUsedThisTurn(
        token,
        turnKey: turnKey,
      );
      final normalAvailable = masterInitiativeNormalReactionRemaining(
        token,
        round: round,
      );
      final canUseNormal = normalAvailable > 0;
      final canUseFast = fastUsed < fastMax;
      if ((resource == 'reazione' && canUseNormal) ||
          (resource == 'reazione' && !canUseNormal && canUseFast)) {
        if (canUseNormal) {
          token['reactionUsed'] = normalUsed + 1;
          token['reactionUsedRound'] = readIntValue(
            token['reactionPoolRound'],
            fallback: round,
          );
        } else {
          token['reactionFastUsed'] = fastUsed + 1;
          token['reactionFastTurnKey'] = turnKey;
          usedFastReaction = true;
        }
      } else if (resource == 'reazione_veloce' && canUseFast) {
        token['reactionFastUsed'] = fastUsed + 1;
        token['reactionFastTurnKey'] = turnKey;
        usedFastReaction = true;
      } else {
        return false;
      }
    } else if (resource == 'fast_reaction_consequence_bonus') {
      final currentBonus = readIntValue(
        token['pendingFastReactionConsequenceBonus'],
      );
      final consumed = min(max(0, amount), currentBonus);
      if (consumed <= 0) return false;
      token['pendingFastReactionConsequenceBonus'] = currentBonus - consumed;
    } else if (resource == 'fast_reaction_roll_bonus') {
      final currentBonus = readIntValue(
        token['pendingFastReactionRollBonus'],
      ).clamp(0, 6);
      final consumed = min(max(0, amount), currentBonus);
      if (consumed <= 0) return false;
      token['pendingFastReactionRollBonus'] = currentBonus - consumed;
    } else if (resource == 'reaction_roll_bonus') {
      final currentBonus = readIntValue(
        token['pendingReactionRollBonus'],
      ).clamp(0, 12);
      final consumed = min(max(0, amount), currentBonus);
      if (consumed <= 0) return false;
      token['pendingReactionRollBonus'] = currentBonus - consumed;
      token['reactionRollBonusUpdatedAt'] = DateTime.now().toIso8601String();
    } else {
      return false;
    }
    if (usedFastReaction && grantFastRollBonus) {
      final fastBonus = oculumFastReactionRollBonus(
        initiativeIndex: index,
        round: round,
      );
      token['pendingFastReactionRollBonus'] = max(
        readIntValue(token['pendingFastReactionRollBonus']),
        fastBonus,
      );
      aggiungiLog(
        '[REAZIONE VELOCE] +$fastBonus al tiro di attacco, difesa, utilità o percezione per cui viene spesa.',
      );
    }
    if (const {
      'azione',
      'azione_anticipata',
      'reazione',
      'reazione_veloce',
    }.contains(resource)) {
      token['lastTurnResource'] = usedFastReaction
          ? 'reazione_veloce'
          : resource;
    }
    token['updatedAt'] = DateTime.now().toIso8601String();
    final tokenName = oculumReferenceEncounterTokenName(token);
    if (resource == 'azione_anticipata') {
      aggiungiLog(
        '[CONTROATTACCO] $tokenName anticipa la propria prossima Azione; al suo turno risulterà già consumata.',
      );
      faunaForOwnedSheet(tag, () {
        tickActiveStructuredEffects(
          'azioni',
          include: (effect) => oculumIsPredoneOrbitTarget(effect['target']),
        );
      });
    } else if (resource == 'azione') {
      aggiungiLog('[TURNISTICA] Azione usata da $tokenName.');
      faunaForOwnedSheet(tag, () {
        markArtWeakPointAction();
        tickStructuredAbilityCooldowns('azioni');
        planarState.remove('fuocherelliWaterSuppressedActions');
      });
    } else if (resource == 'reaction_roll_bonus' ||
        resource == 'fast_reaction_roll_bonus') {
      aggiungiLog(
        '[TURNISTICA] Bonus di reazioni inutilizzate consumato da $tokenName.',
      );
    } else {
      final activeName = activeIndex >= 0 && activeIndex < tokens.length
          ? oculumReferenceEncounterTokenName(tokens[activeIndex])
          : 'turno attivo';
      aggiungiLog(
        '[TURNISTICA] Reazione ${usedFastReaction ? 'veloce ' : 'normale '}usata da $tokenName; resta il turno di $activeName.',
      );
    }
    if (_usesLocalMasterInitiative) captureActiveMasterInitiativeGroup();
    if (mounted) setState(() {});
    if (resource == 'azione' && _usesLocalMasterInitiative) {
      if (advanceMasterTurn) {
        advanceMasterInitiativeAfterAction(tag);
      } else {
        final request = requestId == null
            ? null
            : onlineCombatRequests[requestId];
        if (request != null) {
          request['masterActionResourceApplied'] = true;
          request['masterActionResourceTag'] = tag;
          request['masterTurnResourcesApplied'] = true;
        }
      }
    } else if (_usesLocalMasterInitiative &&
        !advanceMasterTurn &&
        requestId != null) {
      final request = onlineCombatRequests[requestId];
      if (request != null) request['masterTurnResourcesApplied'] = true;
    }
    return true;
  }

  void _pairFastDefenseReceipts(_TurnSpendRetryScope scope) {
    // The bonus can arrive before the fast reaction on a reconnect. Always
    // deliver the two original receipts in order on the roll and final reply.
    for (final id in onlineCombatResolving) {
      final defense = onlineCombatRequests[id];
      if (defense == null ||
          defense['defenseRetryApproved'] != true ||
          !_pendingDefenseHere(defense)) {
        continue;
      }
      final costs = defense['turnResourceSpends'];
      if (costs is! List || costs.isEmpty) continue;
      final cost = costs.first;
      if (cost is! Map<String, dynamic> ||
          cost['activityResource'] != 'reazione_veloce' ||
          cost['sheetTag'] != defense['targetTag'] ||
          cost[_turnSpendRetryTurnField] != scope.turnKey ||
          !appliedOnlineCombatTurnResourceSpendIds.contains(cost['id'])) {
        continue;
      }
      final bonus = pendingOnlineCombatTurnResourceSpends.removeLast();
      bonus[_turnSpendRetryTurnField] = scope.turnKey;
      defense['turnResourceSpends'] = [
        ...costs,
        {...bonus}..remove(_turnSpendRetryScopeField),
      ];
      // Existing dispatch de-duplicates the same spend if already queued.
      pendingOnlineCombatTurnResourceSpends.insertAll(0, [
        {...cost, _turnSpendRetryScopeField: scope},
        bonus,
      ]);
      return;
    }
  }

  int consumePendingReactionRollBonus({bool opposedAttack = false}) {
    final tag = sheetTagAt(schedaCorrente);
    if (tag.isEmpty) return 0;
    final tokens = _writableOnlineCombatTokens();
    final index = tokens.indexWhere(
      (token) => combatTokenMatchesSheet(token, tag),
    );
    if (index < 0) return 0;
    final token = tokens[index];
    final unusedBonus = readIntValue(
      token['pendingReactionRollBonus'],
    ).clamp(0, 12);
    final fastBonus = readIntValue(
      token['pendingFastReactionRollBonus'],
    ).clamp(0, 6);
    final bonus = unusedBonus + fastBonus;
    if (bonus <= 0) return 0;
    token['pendingReactionRollBonus'] = 0;
    token['pendingFastReactionRollBonus'] = 0;
    token['reactionRollBonusUpdatedAt'] = DateTime.now().toIso8601String();
    token['updatedAt'] = DateTime.now().toIso8601String();
    if (_usesLocalMasterInitiative) {
      captureActiveMasterInitiativeGroup();
      sendRealtimeInitiativeSnapshotIfPublished();
    } else if (realtimeService?.isConnected == true) {
      final spendId =
          '$tag:reaction-roll-bonus:${DateTime.now().microsecondsSinceEpoch}';
      final retryScope = _turnSpendRetryScope(onlineCombatEncounterId);
      appliedOnlineCombatTurnResourceSpendIds.add(spendId);
      if (unusedBonus > 0) {
        pendingOnlineCombatTurnResourceSpends.add({
          'id': spendId,
          'sheetTag': tag,
          'resource': 'reaction_roll_bonus',
          'amount': unusedBonus,
          _turnSpendRetryScopeField: retryScope,
        });
      }
      if (fastBonus > 0) {
        pendingOnlineCombatTurnResourceSpends.add({
          'id': '$spendId:fast',
          'sheetTag': tag,
          'resource': 'fast_reaction_roll_bonus',
          'amount': fastBonus,
          _turnSpendRetryScopeField: retryScope,
        });
        appliedOnlineCombatTurnResourceSpendIds.add('$spendId:fast');
      }
      if (pendingOnlineCombatTurnResourceSpends.length > 16) {
        pendingOnlineCombatTurnResourceSpends.removeAt(0);
      }
      // A proposed attack must not send its Action before the defense.
      // Its final packet will carry both the Action and the roll bonus.
      if (!opposedAttack) {
        if (fastBonus > 0 && retryScope != null) {
          _pairFastDefenseReceipts(retryScope);
        }
        unawaited(flushPendingCombatTurnResources().catchError((Object _) {}));
      }
    }
    aggiungiLog(
      '[TURNISTICA] Bonus al tiro +$bonus${fastBonus > 0 ? ' · Reazione veloce +$fastBonus' : ''}${unusedBonus > 0 ? ' · reazioni inutilizzate +$unusedBonus' : ''}; consumato una volta.',
    );
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    return bonus;
  }

  int consumePendingFastReactionConsequenceBonus() {
    final tag = sheetTagAt(schedaCorrente);
    final token = _writableOnlineCombatTokens()
        .where((token) => combatTokenMatchesSheet(token, tag))
        .firstOrNull;
    if (token == null) return 0;
    final bonus = max(
      0,
      readIntValue(token['pendingFastReactionConsequenceBonus']),
    );
    if (bonus == 0) return 0;
    token['pendingFastReactionConsequenceBonus'] = 0;
    if (_usesLocalMasterInitiative) {
      captureActiveMasterInitiativeGroup();
      sendRealtimeInitiativeSnapshotIfPublished();
    } else if (realtimeService?.isConnected == true) {
      final id =
          '$tag:fast-consequence:${DateTime.now().microsecondsSinceEpoch}';
      appliedOnlineCombatTurnResourceSpendIds.add(id);
      pendingOnlineCombatTurnResourceSpends.add({
        'id': id,
        'sheetTag': tag,
        'resource': 'fast_reaction_consequence_bonus',
        'amount': bonus,
        _turnSpendRetryScopeField: _turnSpendRetryScope(
          onlineCombatEncounterId,
        ),
      });
    }
    aggiungiLog(
      '[REAZIONE CONSERVATA] +$bonus Danni o Difesa applicati a questo confronto e consumati una sola volta.',
    );
    programmaSalvataggio();
    return bonus;
  }

  List<Map<String, dynamic>> attachPendingCombatTurnResources(
    Map<String, dynamic> payload, {
    _TurnSpendRetryScope? standaloneRetryScope,
    bool retryOnly = false,
  }) {
    if (payload['turnResourceSpends'] is List ||
        pendingOnlineCombatTurnResourceSpends.isEmpty) {
      return const [];
    }
    final senderTag = sheetTagAt(schedaCorrente);
    final encounterId = '${payload['encounterId'] ?? onlineCombatEncounterId}';
    final currentScope =
        standaloneRetryScope ?? _turnSpendRetryScope(encounterId);
    final matched = pendingOnlineCombatTurnResourceSpends.where((spend) {
      final origin = spend[_turnSpendRetryScopeField];
      final retry = spend.containsKey(_turnSpendRetryTurnField);
      return spend['sheetTag'] == senderTag &&
          (spend['encounterId'] == null ||
              spend['encounterId'] == encounterId) &&
          (origin is! _TurnSpendRetryScope ||
              origin.context == currentScope?.context) &&
          (retry ? origin == standaloneRetryScope : !retryOnly);
    }).toList();
    final byId = <String, Map<String, dynamic>>{};
    for (final spend in matched) {
      final id = '${spend['id'] ?? ''}';
      if (id.isEmpty) continue;
      byId.putIfAbsent(id, () => spend);
    }
    final sendingIds = byId.keys.take(16).toSet();
    if (sendingIds.isEmpty) return const [];
    final spends = [for (final id in sendingIds) byId[id]!];
    payload['turnResourceSpends'] = [
      // The original standalone packet can arrive just as late as a retry.
      // Keep the paid turn even if the board advanced before the first flush.
      for (final spend in spends)
        {
          ...spend,
          if (standaloneRetryScope != null)
            if (spend[_turnSpendRetryScopeField]
                case final _TurnSpendRetryScope origin)
              _turnSpendRetryTurnField: origin.turnKey,
        }..remove(_turnSpendRetryScopeField),
    ];
    pendingOnlineCombatTurnResourceSpends.removeWhere(
      (spend) =>
          matched.contains(spend) && sendingIds.contains('${spend['id']}'),
    );
    return spends;
  }

  ({String encounterId, String key})? _turnSpendRetryTurn() {
    final tokens = _writableOnlineCombatTokens();
    final tracker = _usesLocalMasterInitiative
        ? masterInitiativeGroups
              .where((group) => group['id'] == selectedMasterInitiativeGroupId)
              .firstOrNull
        : realtimeVisibleInitiativeSnapshot;
    final activeIndex = _usesLocalMasterInitiative
        ? masterInitiativeActiveIndex
        : readIntValue(tracker?['activeIndex']);
    if (activeIndex < 0 || activeIndex >= tokens.length) return null;
    final encounterId = _usesLocalMasterInitiative
        ? selectedMasterInitiativeGroupId
        : '${tracker?['encounterId'] ?? ''}';
    final activeTag = normalizeOculumFriendTag(
      publicInitiativeSourceTag(tokens[activeIndex]),
    );
    if (encounterId.isEmpty || activeTag.isEmpty) return null;
    // Use the same fight instance fallback as the public initiative snapshot.
    final instanceId =
        tracker?['fightInstanceId'] ??
        tokens
            .map((token) => token['fightInstanceId'])
            .firstWhere(
              (value) => value != null && '$value'.isNotEmpty,
              orElse: () => null,
            );
    return (
      encounterId: encounterId,
      key: jsonEncode([
        encounterId,
        _onlineCombatRound(),
        activeTag,
        '${instanceId ?? ''}',
        tracker?['fightStarted'] == true,
      ]),
    );
  }

  _TurnSpendRetryScope? _turnSpendRetryScope(String encounterId) {
    final turn = _turnSpendRetryTurn();
    if (turn == null || turn.encounterId != encounterId) return null;
    final service = realtimeService;
    final sharedCampaign = realtimeVisibleInitiativeSnapshot['campaignId'];
    final scope =
        service != null &&
            !service.isConnected &&
            !_usesLocalMasterInitiative &&
            sharedCampaign != null
        ? '${service.normalizedRoomId}:$sharedCampaign'
        : permissionScope;
    return (
      context: jsonEncode([
        sheetTagAt(schedaCorrente),
        activeCampaignId,
        scope,
        encounterId,
      ]),
      turnKey: turn.key,
    );
  }

  Future<void> flushPendingCombatTurnResources({bool retryOnly = false}) async {
    final service = realtimeService;
    if (service == null || pendingOnlineCombatTurnResourceSpends.isEmpty) {
      return;
    }
    if (!service.isConnected) {
      if (!retryOnly && _sharedTurnReconnecting) {
        // The activity completed after the transport dropped. Only its
        // original shared turn may replay the already-recorded spend.
        final origin = _turnSpendRetryScope(
          _turnSpendRetryTurn()?.encounterId ?? '',
        );
        if (origin != null) {
          for (final spend in pendingOnlineCombatTurnResourceSpends.where(
            (spend) => spend[_turnSpendRetryScopeField] == origin,
          )) {
            spend['activityComplete'] = true;
            spend[_turnSpendRetryTurnField] = origin.turnKey;
          }
        }
      }
      return;
    }
    final tag = sheetTagAt(schedaCorrente);
    final encounterId = onlineCombatEncounterId;
    final retryScope = _turnSpendRetryScope(encounterId);
    if (retryScope != null) {
      pendingOnlineCombatTurnResourceSpends.removeWhere((spend) {
        final origin = spend[_turnSpendRetryScopeField];
        return spend.containsKey(_turnSpendRetryTurnField) &&
            origin is _TurnSpendRetryScope &&
            origin.context == retryScope.context &&
            origin.turnKey != retryScope.turnKey;
      });
    }
    final request = <String, dynamic>{
      'id': 'turn-resource:$tag:${DateTime.now().microsecondsSinceEpoch}',
      'kind': 'help',
      'helpMode': 'turn_resource',
      'scope': permissionScope,
      'encounterId': encounterId,
      'sourceTag': tag,
      'targetTag': tag,
      'sourceName': realtimeDisplayName(),
      'helpBonus': 0,
    };
    // Keep recovered spends out of senders that cannot requeue on failure.
    final spends = attachPendingCombatTurnResources(
      request,
      standaloneRetryScope: retryScope,
      retryOnly: retryOnly,
    );
    if (spends.isEmpty) return;
    try {
      if (await service.sendCombatEvent(
        'combat_help',
        permissionEnvelope(request),
      )) {
        return;
      }
    } catch (_) {
      // A disconnected transport can throw instead of returning false.
    }
    if (!mounted ||
        retryScope == null ||
        _turnSpendRetryScope(encounterId) != retryScope) {
      return;
    }
    final queuedIds = pendingOnlineCombatTurnResourceSpends
        .map((spend) => spend['id'])
        .toSet();
    pendingOnlineCombatTurnResourceSpends.insertAll(0, [
      for (final spend in spends)
        if (spend[_turnSpendRetryScopeField] == retryScope &&
            queuedIds.add(spend['id']))
          {
            ...spend,
            'activityComplete': true,
            _turnSpendRetryTurnField: retryScope.turnKey,
          },
    ]);
  }

  bool _applyIncomingCombatTurnResources(
    String event,
    Map<String, dynamic> payload,
  ) {
    if (payload['turnResourceSpends'] is! List) return true;
    final senderTag = normalizeOculumFriendTag('${payload['senderTag'] ?? ''}');
    final requestId = '${payload['id'] ?? ''}';
    if (senderTag.isEmpty || requestId.isEmpty) return false;
    final master = realtimeIsMasterRole;
    final eventMarker = '${event}TurnResourceSpendIds';
    final request = onlineCombatRequests.putIfAbsent(
      requestId,
      () => {
        ...payload,
        'id': requestId,
        // A reply or re-entry is a receipt, not another pending contest.
        // Keeping it open would pause the next turn indefinitely.
        'status':
            event == 'combat_help' ||
                event == 'combat_scout' &&
                    payload['escapeEvent'] == true &&
                    const {'answer', 'return'}.contains(payload['stage'])
            ? 'resolved'
            : 'pending',
      },
    );
    final seen = request[eventMarker] is List
        ? List<String>.from(
            (request[eventMarker] as List).map((value) => '$value'),
          )
        : <String>[];
    for (final raw in (payload['turnResourceSpends'] as List).take(16)) {
      if (raw is! Map) continue;
      final spend = Map<String, dynamic>.from(raw);
      final spendId = '${spend['id'] ?? ''}';
      final spendTag = normalizeOculumFriendTag('${spend['sheetTag'] ?? ''}');
      final resource = '${spend['resource'] ?? ''}';
      final amount = readIntValue(spend['amount']);
      if (spendId.isEmpty || spendTag != senderTag || resource.isEmpty) {
        continue;
      }
      final retryTurn = spend[_turnSpendRetryTurnField];
      if (retryTurn != null && retryTurn != _turnSpendRetryTurn()?.key) {
        continue;
      }
      if (seen.contains(spendId) ||
          appliedOnlineCombatTurnResourceSpendIds.contains(spendId)) {
        seen.add(spendId);
        continue;
      }
      if (master) {
        final applied = _consumeLocalCombatTurnResource(
          spendTag,
          resource,
          advanceMasterTurn: false,
          requestId: requestId,
          amount: amount,
          grantFastRollBonus: spend['grantFastRollBonus'] != false,
        );
        if (applied) request['masterTurnResourcesApplied'] = true;
      } else {
        // Other profiles mirror the already-authorized combat event into
        // their local initiative view without another backend write.
        _consumeLocalCombatTurnResource(
          spendTag,
          resource,
          amount: amount,
          grantFastRollBonus: spend['grantFastRollBonus'] != false,
        );
      }
      appliedOnlineCombatTurnResourceSpendIds.add(spendId);
      seen.add(spendId);
    }
    request[eventMarker] = seen.take(32).toList();
    if (master) programmaSalvataggio();
    return true;
  }

  void _publishDefenseRetrySpend(Map<String, dynamic> request) {
    // Called synchronously by requestUtilitySpend after recording this cost.
    // Send it now and keep the same ID for the final reply and its retries.
    final spend = pendingOnlineCombatTurnResourceSpends.lastOrNull;
    final origin = spend?[_turnSpendRetryScopeField];
    if (spend == null ||
        origin is! _TurnSpendRetryScope ||
        spend['sheetTag'] != request['targetTag'] ||
        spend['encounterId'] != request['encounterId']) {
      return;
    }
    spend[_turnSpendRetryTurnField] = origin.turnKey;
    // Retain the source's interrupt while the contest is pending so that
    // a third participant's timer stays paused. Only the target pays on reply.
    final prior = request['turnResourceSpends'];
    request['turnResourceSpends'] = [
      {...spend}..remove(_turnSpendRetryScopeField),
      if (prior is List)
        for (final cost in prior.whereType<Map>().take(16))
          if (cost['sheetTag'] == request['sourceTag']) cost,
    ];
    unawaited(flushPendingCombatTurnResources(retryOnly: true));
  }

  Future<bool> spendCombatRollResource({
    Map<String, dynamic>? defenseRetry,
    bool forceReaction = false,
    bool grantFastRollBonus = true,
  }) async {
    if (_blockTurnSpendWhileReconnecting()) return false;
    if (elementalSphereFrozen || elementalSphereSoulSeparated) return false;
    if (!currentTurnTrackerIsActive()) return true;
    if (realtimeService?.isConnected != true && !_usesLocalMasterInitiative) {
      return true;
    }
    final tokens = _writableOnlineCombatTokens();
    final index = tokens.indexWhere(
      (token) => combatTokenMatchesSheet(token, sheetTagAt(schedaCorrente)),
    );
    final active = _usesLocalMasterInitiative
        ? masterInitiativeActiveIndex
        : readIntValue(realtimeVisibleInitiativeSnapshot['activeIndex']);
    final useAction =
        !forceReaction &&
        (!isMeccanio || meccanioSphereReady) &&
        index >= 0 &&
        index == active &&
        (!readBoolValue(tokens[index]['actionUsed']) ||
            readIntValue(tokens[index]['kiExtraActions']) > 0);
    final freeReaction = onlineCombatRequests.entries
        .where(
          (entry) =>
              !totalPowerExhausted &&
              _availableFreeReaction(entry.value, sheetTagAt(schedaCorrente)),
        )
        .firstOrNull;
    final resource = freeReaction != null
        ? freeReaction.key
        : useAction
        ? 'azione'
        : 'reazione';
    final allowed = await requestUtilitySpend(
      resource,
      onPaid: defenseRetry == null
          ? null
          : () => _publishDefenseRetrySpend(defenseRetry),
      grantFastRollBonus: grantFastRollBonus,
    );
    if (!allowed) {
      const message =
          'Tiro non eseguito: controlla la partecipazione alla turnistica e le Azioni/Reazioni disponibili.';
      aggiungiLog(message);
      if (mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(const SnackBar(content: Text(message)));
      }
    }
    return allowed;
  }

  int nextCounterAttackActionIndex(
    List<Map<String, dynamic>> tokens,
    int active,
  ) {
    if (active < 0 || active >= tokens.length) return -1;
    for (var step = 1; step < tokens.length; step++) {
      final next = (active + step) % tokens.length;
      if (masterInitiativeTokenCanAct(tokens[next]) &&
          !masterInitiativeTokenIsTemporary(tokens[next])) {
        return next;
      }
    }
    return -1;
  }

  Future<bool> spendCounterAttackResource() async {
    if (!currentTurnTrackerIsActive()) return true;
    final tokens = _writableOnlineCombatTokens();
    final index = tokens.indexWhere(
      (token) => combatTokenMatchesSheet(token, sheetTagAt(schedaCorrente)),
    );
    if (index < 0) return false;
    final active = _usesLocalMasterInitiative
        ? masterInitiativeActiveIndex
        : readIntValue(realtimeVisibleInitiativeSnapshot['activeIndex']);
    final token = tokens[index];
    if (token['meccanioReactionsOnly'] != true) {
      if (index == active && !readBoolValue(token['actionUsed'])) {
        return requestUtilitySpend('azione', preferFreeReaction: false);
      }
      if (index == nextCounterAttackActionIndex(tokens, active) &&
          await requestUtilitySpend('azione_anticipata')) {
        return true;
      }
    }
    if (!mounted) return false;
    final resource = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Controattacco · una sola risorsa'),
        content: const Text(
          'Scegli la Reazione da spendere. La veloce aggiunge +3 al tiro (+6 per il primo in turnistica, soltanto nel primo giro).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Annulla'),
          ),
          if (masterInitiativeNormalReactionRemaining(
                token,
                round: _onlineCombatRound(),
              ) >
              0)
            TextButton(
              onPressed: () => Navigator.pop(dialog, 'reazione'),
              child: const Text('Reazione normale'),
            ),
          if (masterInitiativeFastReactionUsedThisTurn(
                token,
                turnKey: _onlineCombatTurnKey(
                  tokens,
                  active,
                  _onlineCombatRound(),
                ),
              ) <
              masterInitiativeFastReactionMax(token))
            FilledButton(
              onPressed: () => Navigator.pop(dialog, 'reazione_veloce'),
              child: const Text('Reazione veloce'),
            ),
        ],
      ),
    );
    return resource != null &&
        mounted &&
        await requestUtilitySpend(resource, preferFreeReaction: false);
  }

  void receiveUtilitySpend(
    String event,
    Map<String, dynamic> payload, {
    bool local = false,
  }) {
    if (!local &&
        !validPermissionSender(
          payload,
          staff: event == 'permission_decision',
        )) {
      return;
    }
    if (payload['scope'] != permissionScope ||
        payload['encounterId'] != onlineCombatEncounterId) {
      return;
    }
    final id = '${payload['id']}';
    final tag = '${payload['sheetTag']}';
    if (event == 'permission_request') {
      if ((!realtimeIsMasterRole && !local) || payload['senderTag'] != tag) {
        return;
      }
      final old = onlinePermissionRequests[id];
      final cached = old?['utilityDecision'];
      Map<String, dynamic> decision;
      if (cached is Map) {
        decision = Map<String, dynamic>.from(cached);
      } else {
        final index = masterInitiativeTokens.indexWhere(
          (t) => publicInitiativeSourceTag(t) == tag,
        );
        var allowed = false;
        if (index >= 0 &&
            _canIssueFightCommand(masterInitiativeTokens[index], allowOutside: true)) {
          final token = masterInitiativeTokens[index];
          switch (payload['resource']) {
            case 'azione':
              if (index == masterInitiativeActiveIndex &&
                  masterInitiativeCanToggleAction(index) &&
                  !masterInitiativeActionUsed(token)) {
                token['actionUsed'] = true;
                allowed = true;
              }
              break;
            case 'reazione':
              allowed = consumeMasterReactionForSheetTag(tag);
              break;
            case 'reazione_veloce':
              if (masterInitiativeTokenCanAct(token) &&
                  masterInitiativeFastReactionMax(token) >
                      masterInitiativeFastReactionUsedThisTurn(token)) {
                token['reactionFastUsed'] =
                    masterInitiativeFastReactionUsedThisTurn(token) + 1;
                token['reactionFastTurnKey'] = masterInitiativeTurnKey();
                allowed = true;
              }
              break;
            default:
              final reaction = onlineCombatRequests['${payload['resource']}'];
              if (reaction != null && _availableFreeReaction(reaction, tag)) {
                reaction['reactionUsed'] = true;
                allowed = true;
              }
          }
        }
        decision = {
          ...payload,
          'status': allowed ? 'approved' : 'rejected',
          if (index >= 0)
            'turnState': {
              for (final key in [
                'actionUsed',
                'reactionUsed',
                'reactionUsedRound',
                'reactionFastUsed',
                'reactionFastTurnKey',
                'reactionPoolInitialized',
                'reactionPoolRound',
                'reactionNormalFirstRoundLocked',
                'actionTurnRound',
                'pendingReactionRollBonus',
                'pendingFastReactionRollBonus',
                'pendingFastReactionConsequenceBonus',
                'fastReactionPersonalTurnRound',
                'initialFastReactionExpired',
                'actionAnticipatedRound',
              ])
                key: masterInitiativeTokens[index][key],
            },
        };
        onlinePermissionRequests[id] = {
          ...payload,
          'status': decision['status'],
          'utilityDecision': decision,
        };
        programmaSalvataggio();
        sendRealtimeInitiativeSnapshotIfPublished();
      }
      final envelope = permissionEnvelope(decision);
      if (controlsOnlineCombatSheet(tag)) {
        receiveUtilitySpend('permission_decision', envelope, local: true);
      }
      unawaited(
        realtimeService?.sendPermissionEvent('permission_decision', envelope),
      );
    } else if (event == 'permission_decision' &&
        controlsOnlineCombatSheet(tag)) {
      final request = onlinePermissionRequests[id];
      if (request == null ||
          request['redeemed'] == true ||
          request['utilityDecisionApplied'] == true) {
        return;
      }
      request['utilityDecisionApplied'] = true;
      request['status'] = payload['status'];
      final turnState = payload['turnState'];
      if (!realtimeIsMasterRole &&
          payload['status'] == 'approved' &&
          turnState is Map) {
        final ownToken = onlineCombatTokens()
            .where((t) => onlineCombatTokenTag(t) == tag)
            .firstOrNull;
        final rawTokens = realtimeVisibleInitiativeSnapshot['tokens'];
        if (ownToken != null && rawTokens is List) {
          for (final token in rawTokens.whereType<Map>().where(
            (t) => '${t['sheetTag'] ?? t['id']}' == tag,
          )) {
            for (final key in [
              'actionUsed',
              'reactionUsed',
              'reactionUsedRound',
              'reactionFastUsed',
              'reactionFastTurnKey',
              'reactionPoolInitialized',
              'reactionPoolRound',
              'reactionNormalFirstRoundLocked',
              'actionTurnRound',
              'pendingReactionRollBonus',
              'pendingFastReactionRollBonus',
              'pendingFastReactionConsequenceBonus',
              'fastReactionPersonalTurnRound',
              'initialFastReactionExpired',
              'actionAnticipatedRound',
            ]) {
              if (turnState.containsKey(key)) token[key] = turnState[key];
            }
          }
        }
      }
      final waiter = onlineUtilitySpendWaiters[id];
      if (waiter != null && !waiter.isCompleted) {
        waiter.complete(payload['status'] == 'approved');
      }
      notifyActiveSheetSummaryChanged();
    }
  }

  Future<void> decideMasterRequest(
    Map<String, dynamic> request,
    bool allowed,
  ) async {
    if (!haPermessiMaster ||
        request['status'] != 'pending' ||
        (request['scope'] != permissionScope &&
            !(request['action'] == 'room_join' &&
                request['roomCode'] == realtimeService?.normalizedRoomId))) {
      return;
    }
    final service = realtimeService;
    if (service?.isConnected != true) return;
    if (request['action'] == 'room_join') {
      final succeeded = await service!.decideRoomAccess(
        '${request['userId']}',
        allowed,
      );
      if (succeeded && mounted) {
        onlinePermissionRequests['${request['id']}'] = {
          ...request,
          'status': allowed ? 'approved' : 'rejected',
          'unread': false,
        };
        refreshPermissionUi();
      }
      return;
    }
    final decision = {
      ...request,
      'status': allowed ? 'approved' : 'rejected',
      'unread': false,
      'decidedByTag': sheetTagAt(schedaCorrente),
      'decidedByName': realtimeDisplayName(),
    };
    if (!await service!.sendPermissionEvent(
      'permission_decision',
      permissionEnvelope(decision),
    )) {
      aggiungiLog('Risposta non inviata: richiesta ancora in attesa.');
      return;
    }
    if (!mounted) return;
    // The self broadcast may already have applied this decision.
    if (request['status'] == 'pending' &&
        onlinePermissionRequests[request['id']]?['status'] == 'pending') {
      onlinePermissionRequests['${request['id']}'] = decision;
      if (allowed && request['action'] == 'monster_entry') {
        final index = schedePersonaggio.indexWhere(
          (sheet) =>
              sheet['realtimeSourceSheetTag'] == request['sheetTag'] ||
              sheet['sheetTag'] == request['sheetTag'],
        );
        if (index >= 0) schedePersonaggio[index]['monsterBookApproved'] = true;
      }
      if (allowed && request['action'] == 'encounter_reset') {
        applyApprovedEncounterReset(
          '${request['encounterId'] ?? ''}',
          tag: '${request['sheetTag']}',
        );
      }
      aggiungiLog(
        '${request['requesterName']}: ${request['description']} · ${allowed ? 'consentito' : 'rifiutato'} da ${realtimeDisplayName()}.',
      );
      refreshPermissionUi();
    }
  }

  Widget onlinePermissionButton() => IconButton(
    key: const ValueKey('online_permission_button'),
    tooltip: t('Richieste al Master', 'Master requests'),
    onPressed: showMasterRequests,
    icon: Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(Icons.mark_email_unread_outlined, color: tertiaryColor),
        if (currentPermissionRequests.any(
          (request) =>
              request['status'] == 'pending' && request['unread'] == true,
        ))
          const Positioned(
            right: -2,
            top: -2,
            child: Icon(Icons.circle, size: 8, color: Colors.greenAccent),
          ),
      ],
    ),
  );

  Future<void> showMasterRequests() async {
    if (!haPermessiMaster || masterRequestsDialogOpen) return;
    masterRequestsDialogOpen = true;
    for (final request in currentPermissionRequests) {
      request['unread'] = false;
    }
    refreshPermissionUi();
    try {
      await showDialog<void>(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => Dialog(
          alignment: Alignment.topRight,
          backgroundColor: backgroundBottomColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: tertiaryColor),
          ),
          child: SizedBox(
            width: 440,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * .75,
              ),
              child: ValueListenableBuilder<int>(
                valueListenable: onlinePermissionRevision,
                builder: (_, revision, child) => ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            t('Richieste al Master', 'Master requests'),
                            style: TextStyle(
                              color: tertiaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Icons.close, color: primaryColor),
                        ),
                      ],
                    ),
                    if (currentPermissionRequests.isEmpty)
                      Text(
                        t('Nessuna richiesta.', 'No requests.'),
                        style: TextStyle(color: primaryColor),
                      ),
                    for (final request
                        in currentPermissionRequests.toList().reversed)
                      gothicPanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${request['requesterName']}',
                              style: TextStyle(
                                color: tertiaryColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${request['description']}',
                              style: TextStyle(color: primaryColor),
                            ),
                            if (request['status'] == 'pending' &&
                                request['action'] == 'sheet_identity_conflict')
                              TextButton(
                                onPressed: () {
                                  request['status'] = 'reviewed';
                                  refreshPermissionUi();
                                },
                                child: Text(t('Ricevuto', 'Acknowledge')),
                              )
                            else if (request['status'] == 'pending')
                              Wrap(
                                spacing: 8,
                                children: [
                                  TextButton(
                                    onPressed: () =>
                                        decideMasterRequest(request, true),
                                    child: Text(
                                      request['action'] == 'room_join'
                                          ? t('Ammetti', 'Admit')
                                          : t('Consenti', 'Allow'),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        decideMasterRequest(request, false),
                                    child: Text(t('Rifiuta', 'Reject')),
                                  ),
                                ],
                              )
                            else
                              Text(
                                request['status'] == 'reviewed'
                                    ? t('Segnalazione letta', 'Report read')
                                    : request['status'] == 'approved'
                                    ? t('Consentito', 'Allowed')
                                    : t('Rifiutato', 'Rejected'),
                                style: TextStyle(color: tertiaryColor),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } finally {
      masterRequestsDialogOpen = false;
    }
  }

  void notifyMasterOfPendingRequest() {
    if (!mounted ||
        !haPermessiMaster ||
        masterRequestsDialogOpen ||
        masterRequestPopupScheduled ||
        !currentPermissionRequests.any(
          (request) =>
              request['status'] == 'pending' && request['unread'] == true,
        )) {
      return;
    }
    masterRequestPopupScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      masterRequestPopupScheduled = false;
      if (!mounted ||
          !haPermessiMaster ||
          masterRequestsDialogOpen ||
          !currentPermissionRequests.any(
            (request) =>
                request['status'] == 'pending' && request['unread'] == true,
          )) {
        return;
      }
      unawaited(showMasterRequests());
    });
  }
}
