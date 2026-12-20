part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member, unused_element

const _campaignMonsterBookFields = [
  'monsterBookCustomEntries',
  'monsterBookRemovedIds',
];
const _campaignDirectoryOwnerKey = 'campaignDirectoryOwnerId';
final _campaignDirectoryOwner = Expando<String>();
final _campaignDirectoryServices = Expando<OculumCampaignDirectoryService>();
final _campaignDirectoryRoomCleanup = Expando<VoidCallback>();
final _campaignDirectoryRenameTimers = Expando<Map<String, Timer>>();
final _campaignDirectoryPendingLinks = Expando<Set<String>>();

Map<String, dynamic> _recoveredCampaignCopy(
  Map<String, dynamic> source, {
  required String id,
  required String name,
}) {
  final recovered = Map<String, dynamic>.from(
    oculumCopyJsonTree(source) as Map,
  );
  final sourceId = '${source['id'] ?? ''}';
  if (sourceId.isNotEmpty && sourceId != id) {
    final discoveries = recovered['monsterBookPartyDiscoveries'];
    if (discoveries is Map) {
      final prefix = '$sourceId:';
      recovered['monsterBookPartyDiscoveries'] = {
        for (final entry in discoveries.entries)
          if (entry.key is String && (entry.key as String).startsWith(prefix))
            '$id:${(entry.key as String).substring(prefix.length)}': entry.value
          else
            entry.key: entry.value,
      };
    }
    final chests = recovered['partyChestCampaigns'];
    if (chests is Map && chests.containsKey(sourceId)) {
      recovered['partyChestCampaigns'] = {
        for (final entry in chests.entries)
          (entry.key == sourceId ? id : entry.key): entry.value,
      };
    }
  }
  return recovered
    ..remove(_campaignDirectoryOwnerKey)
    ..['id'] = id
    ..['name'] = name;
}

Map<String, dynamic> _campaignMonsterBookJson(
  Map<String, dynamic> campaign,
  List<Map<String, dynamic>> sheets,
) {
  bool hasBook(Map<String, dynamic> value) =>
      _campaignMonsterBookFields.any((key) => value[key] is List);

  bool isLocalLegacySheet(Map<String, dynamic> sheet) =>
      !readBoolValue(sheet['realtimeSharedSheet']) &&
      '${sheet['realtimeSourceSheetTag'] ?? ''}'.trim().isEmpty &&
      '${sheet['sheetAssignmentReceipt'] ?? ''}'.trim().isEmpty &&
      hasBook(sheet);

  final index = readIntValue(campaign['schedaCorrente']);
  final selected = index >= 0 && index < sheets.length ? sheets[index] : null;
  final origin = hasBook(campaign)
      ? campaign
      : selected != null && isLocalLegacySheet(selected)
      ? selected
      : sheets.where(isLocalLegacySheet).firstOrNull;
  return <String, dynamic>{
    for (final key in _campaignMonsterBookFields)
      key: origin?[key] is List ? oculumCopyJsonTree(origin![key]) : [],
  };
}

final _creatingCampaign = Expando<bool>();
final _campaignChoiceRevision = Expando<int>();

extension _OculumCampaigns on _OculumHomePageState {
  String? get campaignDirectoryAccountId {
    if (oculumSmokeStorageActive) return null;
    final auth = OculumAuthService.instance;
    final state = auth.state;
    return state.canSyncToCloud && !state.isOffline && auth.hasVerifiedEmail
        ? state.userId
        : null;
  }

  OculumCampaignDirectoryService get _campaignDirectoryService =>
      _campaignDirectoryServices[this] ??= OculumCampaignDirectoryService(
        Supabase.instance.client,
      );

  bool _campaignDirectoryAuthorized(String accountId) =>
      mounted && campaignDirectoryAccountId == accountId;

  void disposeCampaignDirectory() {
    _campaignDirectoryRoomCleanup[this]?.call();
    _campaignDirectoryRoomCleanup[this] = null;
    _campaignDirectoryServices[this]?.dispose();
    _campaignDirectoryServices[this] = null;
    for (final timer
        in _campaignDirectoryRenameTimers[this]?.values ?? const <Timer>[]) {
      timer.cancel();
    }
    _campaignDirectoryRenameTimers[this] = null;
  }

  Future<bool> _publishMasterCampaigns(
    String accountId, {
    bool allowEmpty = false,
  }) async {
    if (!_campaignDirectoryAuthorized(accountId)) return false;
    if (!datiCaricati) return true;
    final pendingLinks = _campaignDirectoryPendingLinks[this];
    try {
      await _campaignDirectoryService.replaceDeviceCampaigns(
        accountId: accountId,
        platform: oculumClientPlatformLabel(),
        allowEmpty: allowEmpty,
        campaigns: [
          for (final campaign in campagneOculum)
            if (campaign[_campaignDirectoryOwnerKey] == accountId &&
                campaign['id'] is String &&
                '${campaign['id']}'.isNotEmpty &&
                pendingLinks?.contains(campaign['id']) != true)
              OculumOwnCampaignLabel(
                ownerId: accountId,
                campaignId: campaign['id'] as String,
                campaignName: '${campaign['name'] ?? ''}',
              ),
        ],
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  bool get _isMasterForPrivateCampaignDirectory =>
      modalitaMaster || isMasterHost || realtimeAuthenticatedMaster;

  Map<String, String> _localMasterCampaignsToLink() {
    if (!datiCaricati) return {};
    return {
      for (final campaign in campagneOculum)
        if (campaign['id'] case final String id when id.isNotEmpty)
          if (id == activeCampaignId
              ? _isMasterForPrivateCampaignDirectory &&
                    _campaignDirectoryOwner[this] == null
              : campaign[_campaignDirectoryOwnerKey] == null &&
                    readBoolValue(campaign['modalitaMaster']))
            id: id == activeCampaignId
                ? activeCampaignName()
                : '${campaign['name'] ?? t('Campagna', 'Campaign')}',
    };
  }

  String? _activeCampaignShareRoom(String? accountId) {
    final service = realtimeService;
    if (accountId == null ||
        _campaignDirectoryOwner[this] != accountId ||
        _campaignDirectoryPendingLinks[this]?.contains(activeCampaignId) ==
            true ||
        !realtimeAuthenticatedMaster ||
        service == null ||
        service.authenticatedUserId != accountId) {
      return null;
    }
    return RegExp(
      r'^oculum_secure_([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})$',
    ).firstMatch(service.channelName)?.group(1);
  }

  Future<void> _attachLocalMasterCampaigns(String accountId) async {
    if (!_campaignDirectoryAuthorized(accountId) ||
        salvataggioBloccatoPerErrore ||
        _campaignDirectoryPendingLinks[this] != null) {
      return;
    }
    final candidates = _localMasterCampaignsToLink();
    if (candidates.isEmpty) return;
    final selected = await showOculumLocalCampaignLinkDialog(
      context: context,
      english: linguaInglese,
      campaigns: candidates,
    );
    if (selected == null ||
        !_campaignDirectoryAuthorized(accountId) ||
        salvataggioBloccatoPerErrore ||
        _campaignDirectoryPendingLinks[this] != null) {
      return;
    }
    final current = _localMasterCampaignsToLink();
    if (!selected.every(
      (id) => current.containsKey(id) && current[id] == candidates[id],
    )) {
      _campaignDirectoryNotice(
        t(
          'Le campagne locali sono cambiate. Riapri la selezione.',
          'The local campaigns changed. Open the selection again.',
        ),
      );
      return;
    }
    _campaignDirectoryPendingLinks[this] = selected;
    setState(() {
      for (final campaign in campagneOculum) {
        if (selected.contains(campaign['id'])) {
          campaign[_campaignDirectoryOwnerKey] = accountId;
        }
      }
      if (selected.contains(activeCampaignId)) {
        _campaignDirectoryOwner[this] = accountId;
      }
    });
    var saved = false;
    try {
      await salvaDatiSoloLocale();
      final raw = ultimoRawSalvataggioConfermato;
      if (!salvataggioBloccatoPerErrore && raw != null) {
        final snapshot = await _decodeOculumJsonMap(raw);
        final campaigns = snapshot['campaigns'];
        if (campaigns is List) {
          final savedIds = {
            for (final campaign in campaigns.whereType<Map>())
              if (campaign[_campaignDirectoryOwnerKey] == accountId)
                campaign['id'],
          };
          saved = savedIds.containsAll(selected);
        }
      }
    } catch (_) {
      // Keep the local campaign and let the user retry the unconfirmed link.
    } finally {
      if (!saved) {
        for (final campaign in campagneOculum) {
          if (selected.contains(campaign['id']) &&
              campaign[_campaignDirectoryOwnerKey] == accountId) {
            campaign.remove(_campaignDirectoryOwnerKey);
          }
        }
        if (selected.contains(activeCampaignId) &&
            _campaignDirectoryOwner[this] == accountId) {
          _campaignDirectoryOwner[this] = null;
        }
      }
      _campaignDirectoryPendingLinks[this] = null;
      if (mounted) setState(() {});
    }
    if (!saved && _campaignDirectoryAuthorized(accountId)) {
      _campaignDirectoryNotice(
        t(
          'Collegamento non salvato. Riprova dopo aver verificato il salvataggio locale.',
          'The link was not saved. Check the local save and then try again.',
        ),
      );
    }
  }

  void _campaignDirectoryNotice(String text) {
    if (mounted) {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _openSharedCampaignRoom(
    String accountId,
    OculumSharedCampaign row,
  ) async {
    if (!_campaignDirectoryAuthorized(accountId)) return;
    if (realtimeConnected || realtimeConnecting) {
      _campaignDirectoryNotice(
        t(
          'Scollega la stanza attuale prima di aprirne un’altra.',
          'Disconnect the current room before opening another one.',
        ),
      );
      return;
    }
    final code = row.roomCode;
    if (code.isEmpty) return;
    _campaignDirectoryRoomCleanup[this]?.call();
    final auth = OculumAuthService.instance;
    final previousRoom = realtimeRoomController.text;
    late final VoidCallback accountChanged;
    void stopPrefill() => auth.removeListener(accountChanged);
    accountChanged = () {
      final state = auth.state;
      if (state.userId == accountId &&
          state.isAuthenticated &&
          !state.isGuest) {
        return;
      }
      stopPrefill();
      _campaignDirectoryRoomCleanup[this] = null;
      if (mounted && realtimeRoomController.text == code) {
        realtimeRoomController.clear();
        realtimeRoomPasswordController.clear();
      }
    };
    if (previousRoom != code) {
      realtimeRoomPasswordController.clear();
    }
    realtimeRoomController.text = code;
    _campaignDirectoryRoomCleanup[this] = () {
      stopPrefill();
      if (mounted &&
          realtimeRoomController.text == code &&
          !realtimeConnected &&
          !realtimeConnecting) {
        realtimeRoomController.text = previousRoom;
      }
    };
    auth.addListener(accountChanged);
    await vaiAllaFunzione(
      page: _OculumHomePageState.onlinePageIndex,
      anchorId: 'online_root',
    );
  }

  Future<void> _setListedCampaignShare(String accountId, bool share) async {
    final room = _activeCampaignShareRoom(accountId);
    final campaignId = activeCampaignId;
    final campaignName = activeCampaignName();
    if (!_campaignDirectoryAuthorized(accountId) || room == null) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          share
              ? t('Condividere la campagna?', 'Share the campaign?')
              : t('Revocare la condivisione?', 'Revoke sharing?'),
        ),
        content: Text(
          share
              ? t(
                  'Chi è autorizzato a entrare nella stanza vedrà «$campaignName» nelle proprie campagne condivise.',
                  'Players authorized to enter this room will see “$campaignName” among their shared campaigns.',
                )
              : t(
                  'La campagna sparirà dalle cartelle condivise. Gestisci gli accessi alla stanza da Online.',
                  'The campaign will disappear from shared folders. Manage room access in Online.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(t('Annulla', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(
              share ? t('Condividi', 'Share') : t('Revoca', 'Revoke'),
            ),
          ),
        ],
      ),
    );
    if (approved != true ||
        !_campaignDirectoryAuthorized(accountId) ||
        _activeCampaignShareRoom(accountId) != room ||
        activeCampaignId != campaignId) {
      return;
    }
    await _campaignDirectoryService.shareCampaign(
      accountId: accountId,
      roomId: room,
      campaignId: campaignId,
      campaignName: campaignName,
      shared: share,
    );
  }

  Future<void> _editCampaignMasterDisplayName(String accountId) async {
    if (!_campaignDirectoryAuthorized(accountId)) return;
    var value = realtimeNameController.text.trim();
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('Nome Master visibile', 'Visible Master name')),
        content: TextFormField(
          initialValue: value,
          maxLength: 60,
          decoration: InputDecoration(
            labelText: t(
              'Nome nelle cartelle condivise',
              'Name in shared folders',
            ),
          ),
          onChanged: (text) => value = text.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(t('Annulla', 'Cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (value.isNotEmpty) Navigator.pop(dialog, value);
            },
            child: Text(t('Salva', 'Save')),
          ),
        ],
      ),
    );
    if (name != null && _campaignDirectoryAuthorized(accountId)) {
      await _campaignDirectoryService.setMasterDisplayName(
        accountId: accountId,
        displayName: name,
      );
    }
  }

  Future<void> _recoverOwnedCampaign(
    String accountId,
    OculumOtherDeviceCampaign row,
  ) async {
    if (!_campaignDirectoryAuthorized(accountId) || !datiCaricati) return;
    final auth = OculumAuthService.instance;
    final cloud = OculumCloudSaveService.instance;
    final folder = OculumCloudSaveFolder.forOrigin(row.platform);
    var accountChanged = false;
    bool stillAuthorized() =>
        !accountChanged && _campaignDirectoryAuthorized(accountId);
    void watchAccount() {
      if (!_campaignDirectoryAuthorized(accountId)) accountChanged = true;
    }

    auth.addListener(watchAccount);
    try {
      final copyId = await showOculumCampaignRecoveryCopyDialog(
        context: context,
        accountChanges: auth,
        stillAuthorized: stillAuthorized,
        load: (offset) => cloud.listFolder(accountId, folder, offset: offset),
        campaignName: row.campaignName,
        english: linguaInglese,
      );
      if (copyId == null ||
          !stillAuthorized() ||
          salvataggioBloccatoPerErrore ||
          !datiCaricati) {
        return;
      }
      final payload = await cloud.fetchSnapshotForRestore(accountId, copyId);
      if (stillAuthorized() && !salvataggioBloccatoPerErrore && datiCaricati) {
        await _addRecoveredCampaignCopy(
          accountId,
          row,
          payload,
          stillAuthorized,
        );
      }
    } finally {
      auth.removeListener(watchAccount);
    }
  }

  Future<void> _addRecoveredCampaignCopy(
    String accountId,
    OculumOtherDeviceCampaign row,
    Map<String, dynamic>? payload,
    bool Function() stillAuthorized,
  ) async {
    final rawCampaigns = payload?['campaigns'];
    final matches = rawCampaigns is List
        ? rawCampaigns
              .whereType<Map>()
              .where(
                (campaign) =>
                    campaign['id'] == row.campaignId &&
                    campaign[_campaignDirectoryOwnerKey] == accountId &&
                    campaign['schedePersonaggio'] is List,
              )
              .toList(growable: false)
        : const <Map>[];
    if (matches.length != 1) {
      _campaignDirectoryNotice(
        t(
          'Questa copia non contiene la campagna collegata al tuo account.',
          'This backup does not contain the campaign linked to your account.',
        ),
      );
      return;
    }
    final recoveryId = generateCampaignId();
    final recovered = _recoveredCampaignCopy(
      Map<String, dynamic>.from(matches.single),
      id: recoveryId,
      name: t('${row.campaignName} (Copia)', '${row.campaignName} (Copy)'),
    );
    _markRecoveredInitiativePrivate(recovered);
    setState(() => campagneOculum.add(recovered));
    await salvaDatiSoloLocale();
    if (!mounted) return;
    if (salvataggioBloccatoPerErrore) {
      setState(
        () => campagneOculum.removeWhere(
          (campaign) => campaign['id'] == recoveryId,
        ),
      );
      _campaignDirectoryNotice(
        t(
          'Salvataggio della copia non confermato.',
          'The copy was not confirmed saved.',
        ),
      );
      return;
    }
    if (stillAuthorized()) {
      _campaignDirectoryNotice(
        t(
          'Copia aggiunta alle campagne locali.',
          'Copy added to local campaigns.',
        ),
      );
    }
  }

  void _scheduleCampaignDirectoryRename() {
    final account = campaignDirectoryAccountId;
    if (account == null || _campaignDirectoryOwner[this] != account) return;
    final campaignId = activeCampaignId;
    final store = _sessions.store;
    final timers = _campaignDirectoryRenameTimers[this] ??= {};
    final lookup = _localCampaigns;
    bool current() => lookup.current && _campaignDirectoryAuthorized(account) &&
        identical(store, _sessions.store) &&
        identical(_campaignDirectoryRenameTimers[this], timers);
    timers.remove(campaignId)?.cancel();
    timers[campaignId] = Timer(const Duration(milliseconds: 2100), () async {
      timers.remove(campaignId);
      if (!current()) return;
      final snapshot = campagneOculum
          .where(
            (campaign) =>
                campaign['id'] == campaignId &&
                campaign[_campaignDirectoryOwnerKey] == account,
          )
          .firstOrNull;
      if (snapshot == null) return;
      await salvaDatiSoloLocale();
      if (!current() ||
          salvataggioBloccatoPerErrore ||
          !campagneOculum.any(
            (campaign) =>
                campaign['id'] == campaignId &&
                campaign[_campaignDirectoryOwnerKey] == account &&
                campaign['name'] == snapshot['name'],
          )) {
        return;
      }
      unawaited(_publishMasterCampaigns(account));
      try {
        await _campaignDirectoryService.renameOwnedCampaignShare(
          accountId: account,
          campaignId: campaignId,
          campaignName: '${snapshot['name'] ?? ''}',
        );
      } catch (_) {
        // The local rename remains usable while the directory is unavailable.
      }
    });
  }

  Widget _campaignDirectoryPanel() => ListenableBuilder(
    listenable: OculumAuthService.instance,
    builder: (context, _) {
      final account = campaignDirectoryAccountId;
      final ownsActive =
          account != null && _campaignDirectoryOwner[this] == account;
      final activeRoom = _activeCampaignShareRoom(account);
      return OculumCampaignDirectoryPanel(
        accountChanges: OculumAuthService.instance,
        currentAccountId: () => campaignDirectoryAccountId,
        publishOwn: _publishMasterCampaigns,
        load: (owner) => _campaignDirectoryService.list(accountId: owner),
        linkLocal: account != null && _localMasterCampaignsToLink().isNotEmpty
            ? _attachLocalMasterCampaigns
            : null,
        openOwn: _recoverOwnedCampaign,
        openShared: _openSharedCampaignRoom,
        english: linguaInglese,
        accent: tertiaryColor,
        activeCampaignId: activeCampaignId,
        activeShareRoomId: activeRoom,
        setSharing: activeRoom == null ? null : _setListedCampaignShare,
        renameMaster:
            ownsActive &&
                (realtimeService?.isConnected == true
                    ? realtimeAuthenticatedMaster
                    : realtimeWantsMasterRole)
            ? _editCampaignMasterDisplayName
            : null,
      );
    },
  );

  String generateCampaignId() {
    return 'camp_${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(999999)}';
  }

  String activeCampaignName() {
    final name = campaignNameController.text.trim();
    return name.isEmpty ? t('Campagna principale', 'Main campaign') : name;
  }

  // A legacy ID can contain a colon. A key for "a:b" must never be copied,
  // exposed to players or removed as if it belonged to "a".
  bool _isCampaignDiscovery(String key, String id) {
    final prefix = '$id:';
    if (!key.startsWith(prefix)) return false;
    if (!key.contains(':', prefix.length)) return true;
    return !campagneOculum.any((row) {
      final other = row['id'];
      return other is String && other.length > id.length &&
          other.startsWith(prefix) && key.startsWith('$other:');
    });
  }

  Map<String, dynamic> currentCampaignSnapshot() {
    captureActiveMasterInitiativeGroup();
    final snapshot = <String, dynamic>{
      'id': activeCampaignId.isEmpty ? generateCampaignId() : activeCampaignId,
      'name': activeCampaignName(),
      _campaignDirectoryOwnerKey: ?_campaignDirectoryOwner[this],
      'monsterBookCustomEntries': monsterBookCustomEntries
          .map((entry) => entry.toJson())
          .toList(growable: false),
      'monsterBookRemovedIds': monsterBookRemovedIds.toList()..sort(),
      'monsterBookPartyDiscoveries': {
        for (final entry in monsterBookPartyDiscoveries.entries)
          if (_isCampaignDiscovery(entry.key, activeCampaignId))
            entry.key: oculumCopyJsonTree(entry.value),
      },
      'partyChestCampaigns': {
        if (partyChestCampaigns.containsKey(activeCampaignId))
          activeCampaignId: oculumCopyJsonTree(
            partyChestCampaigns[activeCampaignId],
          ),
      },
      'worldClock': worldClockCampaignJson(),
      'pawnGuardians': pawnGuardians.map((pawn) => pawn.toJson()).toList(),
      // A room change clears the live receipt map. Keep independent copies
      // or loading B would erase A's proof of already-applied damage.
      'pawnDamageReceipts': oculumCopyJsonTree(pawnDamageReceipts),
      'pawnPendingDamage': oculumCopyJsonTree(pawnPendingDamage),
      'pendingWingEscapeFalls': capturePendingWingEscapeFalls(),
      'sheetSidebarFolders': sheetSidebarFolders
          .map((f) => Map<String, dynamic>.from(f))
          .toList(),
      'sheetSidebarPlacements': {
        for (final entry in sheetSidebarPlacements.entries)
          entry.key: Map<String, dynamic>.from(entry.value),
      },
      'schedaCorrente': _monsterSelectedSheet,
      'schedePersonaggio': schedePersonaggio.map(_copySheetWithShieldLimit).toList(),
      'occhiCaduti': occhiCaduti
          .map((x) => Map<String, dynamic>.from(x))
          .toList(growable: false),
      'modalitaMaster': modalitaMaster,
      'masterEnemyFullSheetVisibility': masterEnemyFullSheetVisibility,
      'masterPublicDiceVisible': masterPublicDiceVisible,
      'masterAskPublicDiceConfirmation': masterAskPublicDiceConfirmation,
      'masterInitiativeTokens': masterInitiativeTokens
          .map((x) => Map<String, dynamic>.from(x))
          .toList(),
      'masterInitiativeGroups': masterInitiativeGroups
          .map((group) => Map<String, dynamic>.from(group))
          .toList(growable: false),
      'selectedMasterInitiativeGroupId': selectedMasterInitiativeGroupId,
      'masterInitiativeManualOrder': masterInitiativeManualOrder,
      'masterInitiativePublished': masterInitiativePublished,
      'masterInitiativeRound': masterInitiativeRound,
      'masterInitiativeActiveIndex': masterInitiativeActiveIndex,
      'masterInitiativeManualCounter': masterInitiativeManualCounter,
      'temporaryCombatResistanceEffects': currentCombatIsActive()
          ? temporaryCombatResistanceEffects
                .map((effect) => effect.toJson())
                .toList(growable: false)
          : <Map<String, dynamic>>[],
      'masterSessionNotes': masterSessionController.text,
      if (sessionMaterialsByMaster.isNotEmpty)
        'sessionMaterialByMaster': {
          for (final entry in sessionMaterialsByMaster.entries)
            entry.key: entry.value.toJson(),
        },
      'storySessionNotes': storySessionNotes
          .map((note) => note.toJson())
          .toList(growable: false),
      'recipes': recipes
          .map((recipe) => recipe.toJson())
          .toList(growable: false),
      'mapMode': mapMode,
      'mapImagePath': mapImagePath,
      'mapImageName': mapImageName,
      'mapUrl': mapUrlController.text,
      'mapSplitPanelCount': mapSplitPanelCount,
      'mapSplitPanels': mapSplitPanels
          .map((panel) => Map<String, dynamic>.from(panel))
          .toList(growable: false),
      'mapNotes': mapNotesController.text,
      'mapSaveSession': mapSaveSession,
      'mapSessionChoiceAsked': mapSessionChoiceAsked,
      'mapPlayersCanManageOwnToken': mapPlayersCanManageOwnToken,
      'mapTokenSize': mapTokenSizeController.text,
      'mapWidthMeters': mapWidthMetersController.text,
      'mapHeightMeters': mapHeightMetersController.text,
      'mapFreeTokenMovement': mapFreeTokenMovementController.text,
      'mapTokenSheetIndex': mapTokenSheetIndex,
      'localMapTokens': localMapTokens
          .map((token) => Map<String, dynamic>.from(token))
          .toList(growable: false),
      'vttState': captureVttStateJson(),
      'updatedAt': DateTime.now().toIso8601String(),
    };
    // Preserve local extension data (including archivedAt) when moving through
    // different app versions. Never copy from another campaign or revive
    // deliberately absent optional fields such as a removed account binding.
    final previous = campagneOculum.where((row) => row['id'] == activeCampaignId).firstOrNull;
    if (previous != null && activeCampaignId.isNotEmpty) {
      for (final entry in previous.entries) {
        if (entry.key != _campaignDirectoryOwnerKey &&
            entry.key != 'sessionMaterialByMaster' &&
            !snapshot.containsKey(entry.key)) {
          snapshot[entry.key] = oculumCopyJsonTree(entry.value);
        }
      }
    }
    return snapshot;
  }

  void saveActiveCampaignInMemory() {
    if (activeCampaignId.isEmpty) {
      activeCampaignId = generateCampaignId();
    }

    final snapshot = currentCampaignSnapshot();
    final index = campagneOculum.indexWhere(
      (x) => '${x['id'] ?? ''}' == activeCampaignId,
    );

    if (index >= 0) {
      campagneOculum[index] = snapshot;
    } else {
      campagneOculum.add(snapshot);
    }
  }

  Map<String, dynamic> campaignFromLegacyData(Map<String, dynamic> data) {
    // Match old multi-sheet exports without importing the entire wrapper
    // (account, contacts and device preferences) as a character sheet.
    final multi = data['multiScheda'] == true || data['oculumBackup'] == true;
    final rawSheets = data['schedePersonaggio'];
    final sheets = multi && rawSheets is List
        ? rawSheets.whereType<Map>().map(_copySheetWithShieldLimit).toList()
        : [_copySheetWithShieldLimit(data)];
    if (sheets.isEmpty) sheets.add(statoVuotoPersonaggio());

    final original = data['activeCampaignId'];
    final id = original is String && original.trim().isNotEmpty
        ? original
        : generateCampaignId();
    final chests = data['partyChestCampaigns'];
    final discoveries = data['monsterBookPartyDiscoveries'];
    final recipes = data['recipes'] ?? data['ricette'];
    final campaign = <String, dynamic>{
      'id': id,
      'name': '${data['campaignName'] ?? 'Campagna principale'}',
      'schedaCorrente': readIntValue(data['schedaCorrente']),
      'schedePersonaggio': sheets,
      ..._campaignMonsterBookJson(data, sheets),
      // A root save may also contain private knowledge from other rooms.
      if (chests is Map && chests[id] is Map)
        'partyChestCampaigns': {id: oculumCopyJsonTree(chests[id])},
      if (discoveries is Map)
        'monsterBookPartyDiscoveries': {
          for (final entry in discoveries.entries)
            if ('${entry.key}'.startsWith('$id:') && entry.value is Map)
              '${entry.key}': oculumCopyJsonTree(entry.value),
        },
      for (final key in const [
        'worldClock',
        'pawnDamageReceipts',
        'pawnPendingDamage',
        'pendingWingEscapeFalls',
        'sessionMaterialByMaster',
        'sheetSidebarPlacements',
      ])
        if (data[key] is Map) key: oculumCopyJsonTree(data[key]),
      for (final key in const [
        'occhiCaduti',
        'pawnGuardians',
        'sheetSidebarFolders',
        'masterInitiativeTokens',
        'masterInitiativeGroups',
        'temporaryCombatResistanceEffects',
        'storySessionNotes',
        'mapSplitPanels',
      ])
        key: data[key] is List ? oculumCopyJsonTree(data[key]) : <dynamic>[],
      'modalitaMaster': readBoolValue(data['modalitaMaster']),
      'masterEnemyFullSheetVisibility': readBoolValue(
        data['masterEnemyFullSheetVisibility'],
      ),
      'masterPublicDiceVisible': readBoolValue(data['masterPublicDiceVisible']),
      'masterAskPublicDiceConfirmation': readBoolValue(
        data['masterAskPublicDiceConfirmation'],
        fallback: true,
      ),
      'masterInitiativeManualOrder': readBoolValue(
        data['masterInitiativeManualOrder'],
      ),
      'masterInitiativeRound': readIntValue(
        data['masterInitiativeRound'],
        fallback: 1,
      ),
      'masterInitiativeActiveIndex': readIntValue(
        data['masterInitiativeActiveIndex'],
      ),
      'masterInitiativeManualCounter': readIntValue(
        data['masterInitiativeManualCounter'],
      ),
      'masterSessionNotes': '${data['masterSessionNotes'] ?? ''}',
      'recipes': recipes is List ? oculumCopyJsonTree(recipes) : <dynamic>[],
      'mapSplitPanelCount': readIntValue(
        data['mapSplitPanelCount'],
        fallback: 1,
      ),
      'mapMode': '${data['mapMode'] ?? 'image'}',
      'mapImagePath': '${data['mapImagePath'] ?? ''}',
      'mapImageName': '${data['mapImageName'] ?? ''}',
      'mapUrl': '${data['mapUrl'] ?? ''}',
      'mapNotes': '${data['mapNotes'] ?? ''}',
      'mapSaveSession': readBoolValue(data['mapSaveSession']),
      'mapSessionChoiceAsked': readBoolValue(data['mapSessionChoiceAsked']),
      'mapPlayersCanManageOwnToken': readBoolValue(
        data['mapPlayersCanManageOwnToken'],
        fallback: true,
      ),
      'mapTokenSize': '${data['mapTokenSize'] ?? '64'}',
      'mapWidthMeters': '${data['mapWidthMeters'] ?? '30'}',
      'mapHeightMeters': '${data['mapHeightMeters'] ?? '20'}',
      'mapFreeTokenMovement': '${data['mapFreeTokenMovement'] ?? '6'}',
      'mapTokenSheetIndex': readIntValue(data['mapTokenSheetIndex']),
      'localMapTokens': _oculumVttMapList(
        data['localMapTokens'],
        maxItems: 1000,
      ),
      'vttState': OculumVttState.fromJson(
        data['vttState'],
        legacy: data,
      ).toJson(),
      'updatedAt': DateTime.now().toIso8601String(),
    };

    // Transitional saves may have named fights but still hold some of the
    // active turn order at the root. A present empty list or zero is final.
    final groups = campaign['masterInitiativeGroups'] as List;
    final tokens = campaign['masterInitiativeTokens'] as List;
    final selection = '${data['selectedMasterInitiativeGroupId'] ?? ''}';
    final selected = selection.isEmpty
        ? '${groups.whereType<Map>().firstOrNull?['id'] ?? 'encounter_1'}'
        : selection;
    campaign['selectedMasterInitiativeGroupId'] = selected;
    var group = groups
        .whereType<Map>()
        .where((g) => g['id'] == selected)
        .firstOrNull;
    if (group == null && selection.isNotEmpty && tokens.isNotEmpty) {
      // Preserve the original slot, even if the group itself wasn't saved.
      group = <String, dynamic>{'id': selected, 'fightStarted': false};
      groups.add(group);
    }
    if (group != null) {
      group['tokens'] ??= oculumCopyJsonTree(tokens);
      group['round'] ??= campaign['masterInitiativeRound'];
      group['activeIndex'] ??= campaign['masterInitiativeActiveIndex'];
      group['manualOrder'] ??= campaign['masterInitiativeManualOrder'];
      group['manualCounter'] ??= campaign['masterInitiativeManualCounter'];
    }
    _markRecoveredInitiativePrivate(campaign);
    return campaign;
  }

  // A local copy cannot opt the Master into sharing a pre-existing encounter
  // with a new room. Keep its actual fight, timers and rewards playable offline.
  void _markRecoveredInitiativePrivate(Map<String, dynamic> campaign) {
    campaign['masterInitiativePublished'] = false;
    final groups = campaign['masterInitiativeGroups'];
    bool populated(Object? items) => items is List && items.isNotEmpty;
    final selected = campaign['selectedMasterInitiativeGroupId'];
    if (groups is List && groups.whereType<Map>().isNotEmpty) {
      for (final group in groups.whereType<Map>()) {
        group['published'] = false;
        if (populated(group['tokens']) ||
            populated(group['rewards']) ||
            group['fightStarted'] == true ||
            (group['id'] == selected && populated(campaign['masterInitiativeTokens']))) {
          group[_recoveredPrivate] = true;
        }
      }
    } else if (populated(campaign['masterInitiativeTokens'])) {
      // The first generated group of a legacy, single-encounter campaign
      // must receive the same guard as modern groups.
      campaign[_recoveredPrivate] = true;
    }
  }

  void loadCampaignSnapshot(Map<String, dynamic> campaign) {
    final destinationId = '${campaign['id'] ?? ''}'.trim().isEmpty
        ? generateCampaignId()
        : '${campaign['id']}';
    _prepareCampaignTransition(destinationId);
    campaignQuickStatsCache = null;
    final sheetsRaw = campaign['schedePersonaggio'];
    final sheets = sheetsRaw is List
        ? sheetsRaw.whereType<Map>().map(_copySheetWithShieldLimit).toList()
        : <Map<String, dynamic>>[];

    if (sheets.isEmpty) {
      sheets.add(statoVuotoPersonaggio());
    }

    restoreMonsterBookCustomization(_campaignMonsterBookJson(campaign, sheets));

    sheetSidebarFolders
      ..clear()
      ..addAll(
        (campaign['sheetSidebarFolders'] as List? ?? []).whereType<Map>().map(
          (folder) => Map<String, dynamic>.from(folder),
        ),
      );
    sheetSidebarPlacements.clear();
    final placements = campaign['sheetSidebarPlacements'];
    if (placements is Map) {
      for (final entry in placements.entries) {
        if (entry.value is Map) {
          sheetSidebarPlacements['${entry.key}'] = Map<String, dynamic>.from(
            entry.value as Map,
          );
        }
      }
    }
    sheetSidebarRevision.value++;
    activeCampaignId = destinationId;
    _restoreCampaignPartyKnowledge(campaign);
    final boundOwner = campaign[_campaignDirectoryOwnerKey];
    _campaignDirectoryOwner[this] =
        boundOwner is String && boundOwner.isNotEmpty ? boundOwner : null;
    sessionMaterialsByMaster.clear();
    final sessionMaterials = campaign['sessionMaterialByMaster'];
    if (sessionMaterials is Map) {
      for (final entry in sessionMaterials.entries) {
        final owner = entry.key;
        final plan = entry.value;
        if (owner is String && owner.isNotEmpty && plan is Map) {
          sessionMaterialsByMaster[owner] = _SessionMaterialPlan.fromJson(plan);
        }
      }
    }
    loadWorldClockCampaign(campaign);
    loadPawnCampaignState(campaign);
    restorePendingWingEscapeFalls(campaign['pendingWingEscapeFalls']);
    campaignNameController.text =
        '${campaign['name'] ?? 'Campagna principale'}';
    schedePersonaggio
      ..clear()
      ..addAll(sheets);
    occhiCaduti
      ..clear()
      ..addAll(
        (campaign['occhiCaduti'] is List
                ? campaign['occhiCaduti'] as List
                : const [])
            .whereType<Map>()
            .map((x) => Map<String, dynamic>.from(x)),
      );
    schedaCorrente = readIntValue(campaign['schedaCorrente']);
    modalitaMaster = readBoolValue(campaign['modalitaMaster']);
    masterEnemyFullSheetVisibility = readBoolValue(
      campaign['masterEnemyFullSheetVisibility'],
    );
    masterPublicDiceVisible = readBoolValue(
      campaign['masterPublicDiceVisible'],
    );
    masterAskPublicDiceConfirmation = readBoolValue(
      campaign['masterAskPublicDiceConfirmation'],
      fallback: true,
    );
    final initiativeRaw = campaign['masterInitiativeTokens'];
    masterInitiativeTokens
      ..clear()
      ..addAll(
        (initiativeRaw is List ? initiativeRaw : const []).whereType<Map>().map(
          (x) => Map<String, dynamic>.from(x),
        ),
      );
    masterInitiativeManualOrder = readBoolValue(
      campaign['masterInitiativeManualOrder'],
    );
    masterInitiativePublished = readBoolValue(
      campaign['masterInitiativePublished'],
    );
    masterInitiativeRound = max(
      0,
      readIntValue(campaign['masterInitiativeRound'], fallback: 1),
    );
    masterInitiativeActiveIndex = max(
      0,
      readIntValue(campaign['masterInitiativeActiveIndex']),
    );
    masterInitiativeManualCounter = max(
      0,
      readIntValue(campaign['masterInitiativeManualCounter']),
    );
    final groupsRaw = campaign['masterInitiativeGroups'];
    masterInitiativeGroups
      ..clear()
      ..addAll(
        (groupsRaw is List ? groupsRaw : const <dynamic>[])
            .whereType<Map>()
            .map((group) => Map<String, dynamic>.from(group)),
      );
    selectedMasterInitiativeGroupId =
        '${campaign['selectedMasterInitiativeGroupId'] ?? 'encounter_1'}';
    ensureMasterInitiativeGroups();
    if (campaign[_recoveredPrivate] == true) {
      masterInitiativeGroups.first[_recoveredPrivate] = true;
    }
    loadSelectedMasterInitiativeGroup();
    final temporaryEffectsRaw = campaign['temporaryCombatResistanceEffects'];
    temporaryCombatResistanceEffects
      ..clear()
      ..addAll(
        (temporaryEffectsRaw is List ? temporaryEffectsRaw : const [])
            .whereType<Map>()
            .map(
              (effect) => OculumTemporaryResistanceEffect.fromJson(
                Map<String, dynamic>.from(effect),
              ),
            )
            .where(
              (effect) =>
                  effect.ownerSheetId.trim().isNotEmpty &&
                  effect.isAdaptationAllDamageCurrentCombat,
            ),
      );
    if (masterInitiativeTokens.isEmpty && !masterInitiativePublished) {
      temporaryCombatResistanceEffects.clear();
    }
    masterSessionController.text = '${campaign['masterSessionNotes'] ?? ''}';
    storySessionNotes
      ..clear()
      ..addAll(oculumSessionNotesFromJson(campaign['storySessionNotes']));
    final recipesRaw = campaign['recipes'] ?? campaign['ricette'];
    recipes
      ..clear()
      ..addAll(
        (recipesRaw is List ? recipesRaw : const <dynamic>[])
            .whereType<Map>()
            .map(
              (recipe) =>
                  OculumRecipe.fromJson(Map<String, dynamic>.from(recipe)),
            ),
      );
    recipesRevision.value++;
    mapMode = '${campaign['mapMode'] ?? 'image'}' == 'online'
        ? 'online'
        : 'image';
    mapImagePath = '${campaign['mapImagePath'] ?? ''}';
    mapImageName = '${campaign['mapImageName'] ?? ''}';
    mapUrlController.text = '${campaign['mapUrl'] ?? ''}';
    mapSplitPanelCount = readIntValue(
      campaign['mapSplitPanelCount'],
      fallback: 1,
    ).clamp(1, 4).toInt();
    final splitRaw = campaign['mapSplitPanels'];
    mapSplitPanels = splitRaw is List
        ? splitRaw
              .whereType<Map>()
              .take(4)
              .map((panel) => Map<String, dynamic>.from(panel))
              .toList(growable: true)
        : <Map<String, dynamic>>[];
    while (mapSplitPanels.length < mapSplitPanelCount) {
      mapSplitPanels.add(<String, dynamic>{
        'kind': 'sheet',
        'sheetTag': '',
        'url': '',
      });
    }
    mapNotesController.text = '${campaign['mapNotes'] ?? ''}';
    mapSaveSession = readBoolValue(campaign['mapSaveSession']);
    mapSessionChoiceAsked = readBoolValue(campaign['mapSessionChoiceAsked']);
    mapPlayersCanManageOwnToken = readBoolValue(
      campaign['mapPlayersCanManageOwnToken'],
      fallback: true,
    );
    mapTokenSizeController.text = '${campaign['mapTokenSize'] ?? '64'}';
    mapWidthMetersController.text = '${campaign['mapWidthMeters'] ?? '30'}';
    mapHeightMetersController.text = '${campaign['mapHeightMeters'] ?? '20'}';
    mapFreeTokenMovementController.text =
        '${campaign['mapFreeTokenMovement'] ?? '6'}';
    mapTokenSheetIndex = readIntValue(campaign['mapTokenSheetIndex']);
    final campaignMapTokens = _oculumVttMapList(
      campaign['localMapTokens'],
      maxItems: 1000,
    );
    localMapTokens
      ..clear()
      ..addAll(campaignMapTokens);
    restoreVttStateFromJson(
      campaign['vttState'],
      legacy: <String, dynamic>{
        ...campaign,
        'localMapTokens': campaignMapTokens,
      },
    );

    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      schedaCorrente = 0;
    }

    repairMissingFallenEyeSheets();
    caricaStatoDaJson(schedePersonaggio[schedaCorrente]);
    assicuraTagSchede();
  }

  void _restoreCampaignPartyKnowledge(Map<String, dynamic> campaign) {
    final discoveries = campaign['monsterBookPartyDiscoveries'];
    if (discoveries is Map) {
      for (final entry in discoveries.entries) {
        final key = '${entry.key}';
        if (_isCampaignDiscovery(key, activeCampaignId) && entry.value is Map) {
          // Root state may have been updated after this campaign snapshot.
          monsterBookPartyDiscoveries.putIfAbsent(
            key,
            () => oculumCopyJsonTree(entry.value) as Map<String, dynamic>,
          );
        }
      }
    }
    final chests = campaign['partyChestCampaigns'];
    if (chests is Map && chests[activeCampaignId] is Map) {
      partyChestCampaigns.putIfAbsent(
        activeCampaignId,
        () =>
            oculumCopyJsonTree(chests[activeCampaignId])
                as Map<String, dynamic>,
      );
    }
  }

  void ensureCampaignsReady() {
    if (activeCampaignId.isEmpty) {
      activeCampaignId = generateCampaignId();
      _campaignDirectoryOwner[this] = null;
    }
    if (campaignNameController.text.trim().isEmpty) {
      campaignNameController.text = 'Campagna principale';
    }
    if (campagneOculum.isEmpty) {
      saveActiveCampaignInMemory();
    }
  }

  // Every entry point for a blank campaign takes the same route as opening
  // a saved one. Reset campaign state, never global account preferences.
  void _startEmptyCampaign({
    required String name,
    String? directoryOwner,
    bool master = false,
  }) {
    final fresh = <String, dynamic>{
      'id': generateCampaignId(),
      'name': name,
      _campaignDirectoryOwnerKey: ?directoryOwner,
      'schedePersonaggio': [
        {
          ...statoVuotoPersonaggio(),
          if (!oculusModActive) 'planarRuntime': <String, dynamic>{_ritePending: true},
        },
      ],
      'schedaCorrente': 0,
      'modalitaMaster': master,
      'masterInitiativeRound': 0,
      'vttState': OculumVttState.empty().toJson(),
      for (final field in _campaignMonsterBookFields) field: <dynamic>[],
    };
    loadCampaignSnapshot(fresh);
    _registerOculusOrigin(master: master);
    newCampaignNameController.clear();
    saveActiveCampaignInMemory();
  }

  bool get _hasCampaignRoom =>
      _hasCampaignPeerSession ||
      realtimeConnected ||
      realtimeConnecting ||
      realtimeService != null ||
      realtimeAutoReconnectEnabled ||
      realtimeReconnectTimer?.isActive == true;

  Future<bool> _confirmCampaignExit() async {
    final campaign = activeCampaignId;
    final generation = _campaignTransitionToken;
    final service = realtimeService;
    final account = OculumAuthService.instance.state.userId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('Uscire dalla stanza?', 'Leave the room?')),
        content: Text(t(
          'Il cambio di campagna chiude il collegamento attuale. Potrai rientrare nella stanza dalla campagna di partenza.',
          'Changing campaigns closes the current connection. You can rejoin the room from the original campaign.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(t('Resta qui', 'Stay here')),
          ),
          FilledButton(
            key: const ValueKey('campaign-leave-room'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(t('Esci e continua', 'Leave and continue')),
          ),
        ],
      ),
    );
    return confirmed == true &&
        mounted &&
        campaign == activeCampaignId &&
        identical(generation, _campaignTransitionToken) &&
        identical(service, realtimeService) &&
        account == OculumAuthService.instance.state.userId;
  }

  Future<void> createCampaign() async {
    if (_creatingCampaign[this] == true) return;
    _creatingCampaign[this] = true;
    try {
      if (_hasCampaignRoom && !await _confirmCampaignExit()) return;
      final name = newCampaignNameController.text.trim().isEmpty
          ? t('Nuova campagna', 'New campaign')
          : newCampaignNameController.text.trim();
      salvaSchedaCorrenteInMemoria();
      saveActiveCampaignInMemory();
      final directoryOwner = _isMasterForPrivateCampaignDirectory
          ? campaignDirectoryAccountId
          : null;
      setState(() {
        _startEmptyCampaign(
          name: name,
          directoryOwner: directoryOwner,
          master: modalitaMaster,
        );
        risultato = t('Campagna creata. $name', 'Created campaign. $name');
        aggiungiLog(risultato);
      });
      await salvaDatiSoloLocale();
      if (mounted && directoryOwner != null && !salvataggioBloccatoPerErrore) {
        unawaited(_publishMasterCampaigns(directoryOwner));
      }
    } finally {
      _creatingCampaign[this] = null;
    }
  }

  Future<void> deleteActiveCampaignPermanently() async {
    ensureCampaignsReady();
    final deletedCampaignId = activeCampaignId;
    final deletionContext = _campaignTransitionToken;
    final account = OculumAuthService.instance.state.userId;
    final name = activeCampaignName();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF10121A),
        title: Text(
          t('Eliminare campagna per sempre?', 'Permanently delete campaign?'),
          style: const TextStyle(color: Colors.redAccent),
        ),
        content: Text(
          t(
            '“$name”, tutte le sue schede, diari, ricette, gruppi e token saranno rimossi definitivamente dal salvataggio locale. Questa azione non modifica altre campagne.',
            '“$name”, all its sheets, diaries, recipes, groups and tokens will be permanently removed from the local save. Other campaigns are untouched.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(t('Annulla', 'Cancel')),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.delete_forever),
            label: Text(t('Elimina per sempre', 'Delete forever')),
          ),
        ],
      ),
    );
    if (confirmed != true ||
        !mounted ||
        !identical(deletionContext, _campaignTransitionToken) ||
        account != OculumAuthService.instance.state.userId ||
        activeCampaignId != deletedCampaignId) {
      return;
    }
    if (_hasCampaignRoom && !await _confirmCampaignExit()) return;
    final directoryOwner = _campaignDirectoryOwner[this];

    salvaSchedaCorrenteInMemoria();
    saveActiveCampaignInMemory();
    setState(() {
      _localCampaigns.removing.add(deletedCampaignId);
      campagneOculum.removeWhere(
        (campaign) => '${campaign['id'] ?? ''}' == deletedCampaignId,
      );
      monsterBookPartyDiscoveries.removeWhere(
        (key, _) => _isCampaignDiscovery(key, deletedCampaignId),
      );
      partyChestCampaigns.remove(deletedCampaignId);
      if (campagneOculum.isEmpty) {
        _startEmptyCampaign(
          name: t('Campagna principale', 'Main campaign'),
          master: modalitaMaster,
        );
      } else {
        loadCampaignSnapshot(campagneOculum.first);
      }
      _sessions.inactive.remove(deletedCampaignId);
      _campaignDirectoryRenameTimers[this]?.remove(deletedCampaignId)?.cancel();
      risultato = t(
        'Campagna eliminata definitivamente: $name.',
        'Campaign permanently deleted: $name.',
      );
      aggiungiLog(risultato);
    });
    await salvaDatiSoloLocale();
    if (directoryOwner != null && !salvataggioBloccatoPerErrore) {
      unawaited(_publishMasterCampaigns(directoryOwner, allowEmpty: true));
    }
  }

  Future<void> switchCampaign(String campaignId) async {
    if (campaignId == activeCampaignId ||
        !campagneOculum.any((c) => c['id'] == campaignId)) {
      return;
    }
    if (_hasCampaignRoom && !await _confirmCampaignExit()) return;

    salvaSchedaCorrenteInMemoria();
    saveActiveCampaignInMemory();

    final campaign = campagneOculum.firstWhere(
      (x) => '${x['id'] ?? ''}' == campaignId,
      orElse: () => <String, dynamic>{},
    );
    if (campaign.isEmpty) return;

    setState(() {
      loadCampaignSnapshot(campaign);
      risultato = t(
        'Campagna aperta: ${activeCampaignName()}.',
        'Campaign opened: ${activeCampaignName()}.',
      );
      aggiungiLog(risultato);
    });

    await salvaDatiSoloLocale();
  }

  Future<void> moveCampaignSheets() async {
    ensureCampaignsReady();
    if (_hasCampaignRoom) {
      setState(() {
        risultato = t(
          'Scollega Realtime prima di spostare le schede: così la campagna online resta coerente.',
          'Disconnect Realtime before moving sheets so the online campaign stays consistent.',
        );
        aggiungiLog(risultato);
      });
      return;
    }

    salvaSchedaCorrenteInMemoria();
    assicuraTagSchede();
    saveActiveCampaignInMemory();
    final sourceId = activeCampaignId;
    final sourceContext = _campaignTransitionToken;
    final account = OculumAuthService.instance.state.userId;
    const createDestination = '__create_campaign__';
    final destinations = campagneOculum
        .where((campaign) => '${campaign['id'] ?? ''}' != sourceId)
        .toList(growable: false);
    final selectedTags = <String>{};
    var newName = t('Nuova campagna', 'New campaign');
    var destinationId = destinations.isEmpty
        ? createDestination
        : '${destinations.first['id'] ?? ''}';

    final choice = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          backgroundColor: const Color(0xFF10121A),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: tertiaryColor.withValues(alpha: 0.8)),
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.swap_horiz_rounded, color: tertiaryColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t('Sposta schede', 'Move sheets'),
                  style: TextStyle(color: tertiaryColor),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: MediaQuery.sizeOf(context).width > 588
                ? 540
                : MediaQuery.sizeOf(context).width - 48,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                smallInfoText(
                  t(
                    'Seleziona una o più schede e scegli la campagna di destinazione. Statistiche, immagini, inventario, diari e dati collegati vengono conservati.',
                    'Select one or more sheets and choose a destination campaign. Stats, images, inventory, diaries and linked data are preserved.',
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: destinationId,
                  dropdownColor: const Color(0xFF11131A),
                  decoration: fieldDecoration(
                    t('Campagna di destinazione', 'Destination campaign'),
                  ),
                  items: [
                    for (final campaign in destinations)
                      DropdownMenuItem<String>(
                        value: '${campaign['id'] ?? ''}',
                        child: Text('${campaign['name'] ?? 'Campagna'}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    DropdownMenuItem<String>(
                      value: createDestination,
                      child: Text(
                        t('Crea una nuova campagna…', 'Create a new campaign…'),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setDialogState(() => destinationId = value);
                  },
                ),
                if (destinationId == createDestination) ...[
                  const SizedBox(height: 10),
                  TextFormField(
                    initialValue: newName,
                    onChanged: (value) => newName = value,
                    maxLength: 64,
                    style: const TextStyle(color: Colors.white),
                    decoration: fieldDecoration(
                      t('Nome della nuova campagna', 'New campaign name'),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  t(
                    'Schede in ${activeCampaignName()}',
                    'Sheets in ${activeCampaignName()}',
                  ),
                  style: TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF090A10),
                    border: Border.all(
                      color: primaryColor.withValues(alpha: 0.35),
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  constraints: BoxConstraints(
                    maxHeight: (MediaQuery.sizeOf(context).height * 0.34).clamp(
                      100.0,
                      330.0,
                    ),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: schedePersonaggio.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                    itemBuilder: (context, index) {
                      final tag = sheetTagAt(index).toUpperCase();
                      final sheet = schedaJsonAt(index);
                      final type = '${sheet['tipoScheda'] ?? 'Personaggio'}';
                      return CheckboxListTile(
                        dense: true,
                        value: selectedTags.contains(tag),
                        activeColor: tertiaryColor,
                        checkColor: Colors.black,
                        title: Text(
                          nomeSchedaPersonaggio(index),
                          style: const TextStyle(color: Colors.white),
                        ),
                        subtitle: Text(
                          '$type · $tag',
                          style: const TextStyle(color: Colors.white54),
                        ),
                        onChanged: (value) => setDialogState(() {
                          if (value == true) {
                            selectedTags.add(tag);
                          } else {
                            selectedTags.remove(tag);
                          }
                        }),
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
              child: Text(t('Annulla', 'Cancel')),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: tertiaryColor,
                foregroundColor: Colors.black,
              ),
              onPressed: selectedTags.isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, {
                      'sheetTags': selectedTags.toList(growable: false),
                      'destinationId': destinationId,
                      'newCampaignName': newName.trim(),
                    }),
              icon: const Icon(Icons.drive_file_move_outline),
              label: Text(t('Sposta', 'Move')),
            ),
          ],
        ),
      ),
    );
    if (choice == null ||
        !mounted ||
        _hasCampaignRoom ||
        account != OculumAuthService.instance.state.userId ||
        !identical(sourceContext, _campaignTransitionToken) ||
        activeCampaignId != sourceId) {
      return;
    }

    // A dialog can remain open while the active sheet is edited.
    salvaSchedaCorrenteInMemoria();
    assicuraTagSchede();
    saveActiveCampaignInMemory();
    final source = currentCampaignSnapshot();
    final tags = (choice['sheetTags'] as List? ?? const <dynamic>[])
        .map((tag) => '$tag'.trim().toUpperCase())
        .where((tag) => tag.isNotEmpty)
        .toSet();
    if (tags.isEmpty) return;
    final destinationChoice = '${choice['destinationId'] ?? ''}';
    final creating = destinationChoice == createDestination;
    Map<String, dynamic> target;
    if (creating) {
      final name = '${choice['newCampaignName'] ?? ''}'.trim().isEmpty
          ? t('Nuova campagna', 'New campaign')
          : '${choice['newCampaignName']}'.trim();
      final id = generateCampaignId();
      target =
          campaignFromLegacyData({
              'activeCampaignId': id,
              'campaignName': name,
              'multiScheda': true,
              'schedePersonaggio': <Map<String, dynamic>>[],
            })
            ..['id'] = id
            ..['name'] = name
            ..['schedePersonaggio'] = <Map<String, dynamic>>[];
    } else {
      final index = campagneOculum.indexWhere(
        (campaign) => '${campaign['id'] ?? ''}' == destinationChoice,
      );
      if (index < 0) return;
      final savedTarget = campagneOculum[index];
      final targetSheets = savedTarget['schedePersonaggio'];
      target = <String, dynamic>{
        ...savedTarget,
        ..._campaignMonsterBookJson(savedTarget, [
          if (targetSheets is List)
            for (final sheet in targetSheets.whereType<Map>())
              Map<String, dynamic>.from(sheet),
        ]),
      };
    }

    try {
      final transferred = moveOculumCampaignSheets(
        source: source,
        destination: target,
        sheetTags: tags,
      );
      final updatedSource = transferred['source']!;
      final updatedDestination = transferred['destination']!;
      updatedSource['updatedAt'] = DateTime.now().toIso8601String();
      updatedDestination['updatedAt'] = DateTime.now().toIso8601String();
      setState(() {
        final sourceIndex = campagneOculum.indexWhere(
          (campaign) => '${campaign['id'] ?? ''}' == sourceId,
        );
        if (sourceIndex >= 0) campagneOculum[sourceIndex] = updatedSource;
        final targetIndex = campagneOculum.indexWhere(
          (campaign) =>
              '${campaign['id'] ?? ''}' == '${updatedDestination['id'] ?? ''}',
        );
        if (targetIndex >= 0) {
          campagneOculum[targetIndex] = updatedDestination;
        } else {
          campagneOculum.add(updatedDestination);
        }
        loadCampaignSnapshot(updatedDestination);
        risultato = t(
          'Spostate ${tags.length} schede in ${activeCampaignName()}.',
          'Moved ${tags.length} sheets to ${activeCampaignName()}.',
        );
        aggiungiLog(risultato);
        saveActiveCampaignInMemory();
      });
      await salvaDatiSoloLocale();
    } on StateError catch (error) {
      setState(() {
        risultato = t(
          'Spostamento non completato: ${error.message}',
          'Move not completed: ${error.message}',
        );
        aggiungiLog(risultato);
      });
    }
  }

  Future<void> renameActiveCampaign(String value) async {
    campaignNameController.text = value.trim().isEmpty
        ? activeCampaignName()
        : value.trim();
    salvaSchedaCorrenteInMemoria();
    saveActiveCampaignInMemory();
    await salvaDatiSoloLocale();
    _scheduleCampaignDirectoryRename();
  }

  Future<void> requestKickSheet({
    required String targetId,
    required String targetName,
    int? sheetIndex,
    bool ban = false,
  }) async {
    if (!(modalitaMaster || isMasterHost || sonoCoMaster)) return;
    if (targetId.trim().isEmpty) return;
    if (ban && realtimeService?.isConnected != true) return;
    if (ban && !realtimeIsMasterRole) return;

    if (!masterKickRequiresConfirmation) {
      await kickSheetFromCampaign(
        targetId: targetId,
        targetName: targetName,
        sheetIndex: sheetIndex,
        ban: ban,
      );
      return;
    }

    var disableFutureConfirm = false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF10121A),
              title: Text(
                t('Kickare davvero?', 'Really kick?'),
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t(
                      ban
                          ? 'Vuoi bannare $targetName dalla stanza? Potrà rientrare solo dopo aver tolto il ban.'
                          : 'Vuoi togliere $targetName dal party/sessione?',
                      ban
                          ? 'Do you want to ban $targetName from this room? They can return only after the ban is lifted.'
                          : 'Do you want to remove $targetName from the party/session?',
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: disableFutureConfirm,
                    activeColor: tertiaryColor,
                    title: Text(
                      t(
                        'l\'occhio non ti chiederà più la conferma fino a modifica nelle impostazioni master',
                        'the eye will not ask for confirmation again until changed in Master settings',
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                    onChanged: (value) {
                      setDialogState(
                        () => disableFutureConfirm = value ?? false,
                      );
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    t('Non kickare', 'Do not kick'),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: const Icon(Icons.person_remove),
                  label: Text(
                    ban
                        ? t('Banna dalla stanza', 'Ban from room')
                        : t('Kicka davvero', 'Really kick'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true) return;

    if (disableFutureConfirm) {
      setState(() => masterKickRequiresConfirmation = false);
    }

    await kickSheetFromCampaign(
      targetId: targetId,
      targetName: targetName,
      sheetIndex: sheetIndex,
      ban: ban,
    );
  }

  Future<void> kickSheetFromCampaign({
    required String targetId,
    required String targetName,
    int? sheetIndex,
    bool ban = false,
  }) async {
    if (realtimeService?.isConnected == true) {
      try {
        await realtimeService!.moderateRoomSheet(
          targetId,
          action: ban ? 'ban' : 'kick',
        );
      } catch (error) {
        if (mounted) {
          setState(() {
            risultato = 'Moderazione stanza non riuscita: $error';
            aggiungiLog(risultato);
          });
        }
        return;
      }
    } else if (ban) {
      return;
    }
    setState(() {
      if (sheetIndex != null &&
          sheetIndex >= 0 &&
          sheetIndex < schedePersonaggio.length) {
        schedePersonaggio[sheetIndex]['inMasterParty'] = false;
      }

      partyMembri.removeWhere(
        (member) =>
            '${member['id'] ?? member['sheetTag'] ?? ''}'.trim() == targetId,
      );

      risultato = t(
        ban
            ? '$targetName è stato bannato dalla stanza.'
            : '$targetName è stato kickato dal party.',
        ban
            ? '$targetName has been banned from the room.'
            : '$targetName was kicked from the party.',
      );
      aggiungiLog(risultato);
      saveActiveCampaignInMemory();
    });

    sendKickPlayer(targetId);
    await salvaDati();
  }

  Future<void> manageRoomBans() async {
    final service = realtimeService;
    if (service == null || !service.isConnected || !realtimeIsMasterRole) {
      return;
    }
    List<Map<String, dynamic>> bans;
    try {
      bans = await service.listRoomBans();
    } catch (error) {
      if (mounted) {
        setState(() => risultato = 'Elenco ban non disponibile: $error');
      }
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Utenti bannati dalla stanza'),
          content: SizedBox(
            width: 420,
            child: bans.isEmpty
                ? const Text('Nessun utente bannato.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final ban in bans)
                        ListTile(
                          title: Text('${ban['displayName'] ?? 'Giocatore'}'),
                          subtitle: Text('${ban['sheetTag'] ?? ''}'),
                          trailing: IconButton(
                            tooltip: 'Rimuovi ban',
                            icon: const Icon(Icons.lock_open),
                            onPressed: () async {
                              try {
                                await service.moderateRoomSheet(
                                  '${ban['sheetTag']}',
                                  action: 'unban',
                                );
                                refresh(() => bans.remove(ban));
                              } catch (error) {
                                if (mounted) {
                                  setState(
                                    () => risultato =
                                        'Rimozione ban non riuscita: $error',
                                  );
                                }
                              }
                            },
                          ),
                        ),
                    ],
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
    );
  }

  Map<String, int> campaignQuickStats() {
    if (campaignQuickStatsCacheRevision == salvataggioMutazioneRevisione &&
        campaignQuickStatsCache != null) {
      return campaignQuickStatsCache!;
    }
    var diaryPages = 0;
    var partySheets = 0;
    for (int i = 0; i < schedePersonaggio.length; i++) {
      final sheet = schedaJsonAt(i);
      final diary = sheet['diarioPagine'];
      if (diary is List) diaryPages += diary.length;
      if (readBoolValue(sheet['inMasterParty'])) partySheets++;
    }

    final result = <String, int>{
      'sheets': schedePersonaggio.length,
      'party': partySheets,
      'diary': diaryPages,
    };
    campaignQuickStatsCacheRevision = salvataggioMutazioneRevisione;
    campaignQuickStatsCache = result;
    return result;
  }

  Widget campaignPanel() {
    ensureCampaignsReady();
    final stats = campaignQuickStats();
    const sheetPreviewLimit = 24;
    final previewCount = min(sheetPreviewLimit, schedePersonaggio.length);

    return gothicPanel(
      borderColor: tertiaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Campagne', 'Campaigns'),
            style: TextStyle(
              color: tertiaryColor,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Ogni campagna conserva le sue schede, i diari delle schede, il party e la vista rapida stats. Amici e nome utente restano globali.',
              'Each campaign keeps its sheets, sheet diaries, party and quick stats view. Friends and username stay global.',
            ),
          ),
          const SizedBox(height: 12),
          campoModello(
            label: t('Nome campagna attiva', 'Active campaign name'),
            fieldKey: ValueKey(('campaign-name', activeCampaignId)),
            initialValue: activeCampaignName(),
            onChanged: (value) {
              campaignNameController.text = value;
              saveActiveCampaignInMemory();
              _scheduleCampaignDirectoryRename();
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              campaignStatChip(
                t('Schede', 'Sheets'),
                '${stats['sheets'] ?? 0}',
              ),
              campaignStatChip('Party', '${stats['party'] ?? 0}'),
              campaignStatChip(t('Diari', 'Diaries'), '${stats['diary'] ?? 0}'),
            ],
          ),
          _campaignReferenceNotice(),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            key: ValueKey(('local-campaigns', activeCampaignId, _campaignChoiceRevision[this])),
            isExpanded: true,
            initialValue:
                campagneOculum.any(
                  (x) => '${x['id'] ?? ''}' == activeCampaignId,
                )
                ? activeCampaignId
                : null,
            dropdownColor: const Color(0xFF11131A),
            decoration: fieldDecoration(t('Apri campagna', 'Open campaign')),
            items: campagneOculum
                .map(
                  (campaign) => DropdownMenuItem<String>(
                    value: '${campaign['id'] ?? ''}',
                    child: Text('${campaign['name'] ?? 'Campagna'}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (value) async {
              if (value == null || value == activeCampaignId) return;
              await switchCampaign(value);
              // A cancelled room exit must put the selector back, too.
              if (mounted && activeCampaignId != value) {
                setState(() {
                  _campaignChoiceRevision[this] = (_campaignChoiceRevision[this] ?? 0) + 1;
                });
              }
            },
          ),
          const SizedBox(height: 8),
          _campaignDirectoryPanel(),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: campoTesto(
                  label: t('Nuova campagna', 'New campaign'),
                  controller: newCampaignNameController,
                  numero: false,
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: createCampaign,
                icon: const Icon(Icons.add),
                label: Text(t('Crea', 'Create')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: moveCampaignSheets,
            icon: const Icon(Icons.drive_file_move_outline),
            label: Text(
              t('Sposta schede tra campagne', 'Move sheets between campaigns'),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: tertiaryColor,
              side: BorderSide(color: tertiaryColor.withValues(alpha: 0.65)),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: deleteActiveCampaignPermanently,
            icon: const Icon(Icons.delete_forever_outlined),
            label: Text(
              t(
                'Elimina campagna attiva per sempre',
                'Delete active campaign forever',
              ),
            ),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
          ),
          const SizedBox(height: 14),
          Text(
            t('Vista rapida stats', 'Quick stats view'),
            style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (int i = 0; i < previewCount; i++)
                campaignStatChip(
                  nomeSchedaPersonaggio(i),
                  'HP ${sheetIntValueAt(i, 'currentHp')}/${sheetMaxHpForDeathAt(i)} • OCU ${sheetIntValueAt(i, 'currentOculum')}',
                ),
            ],
          ),
          if (previewCount < schedePersonaggio.length) ...[
            const SizedBox(height: 8),
            smallInfoText(
              t(
                'Mostrate $previewCount di ${schedePersonaggio.length} schede per mantenere fluida la pagina Master. L’elenco completo è disponibile in Gestisci schede salvate.',
                'Showing $previewCount of ${schedePersonaggio.length} sheets to keep the Master page responsive. The full list is available in Manage saved sheets.',
              ),
              color: Colors.white54,
            ),
          ],
        ],
      ),
    );
  }

  Widget campaignStatChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF10121A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
