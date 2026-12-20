part of '../../main.dart';

// Session-only buffers. Selecting another campaign must neither discard an
// outstanding receipt nor let a same-tag character in that campaign use it.
class _CampaignBuffers {
  final _restore = <VoidCallback>[];

  void takeMap<K, V>(Map<K, V> source) {
    if (source.isEmpty) return;
    final copy = Map<K, V>.of(source);
    source.clear();
    _restore.add(() => source.addAll(copy));
  }

  void takeList<E>(List<E> source) {
    if (source.isEmpty) return;
    final copy = List<E>.of(source);
    source.clear();
    _restore.add(() => source.addAll(copy));
  }

  void takeSet<E>(Set<E> source) {
    if (source.isEmpty) return;
    final copy = Set<E>.of(source);
    source.clear();
    _restore.add(() => source.addAll(copy));
  }

  void restore() {
    for (final putBack in _restore) {
      putBack();
    }
  }
}

class _CampaignSessions {
  Object token = Object();
  Object store = Object();
  int pendingPeerStarts = 0;
  final inactive = <String, _CampaignBuffers>{};
}

final _campaignSessions = Expando<_CampaignSessions>();

extension _CampaignRuntime on _OculumHomePageState {
  _CampaignSessions get _sessions =>
      _campaignSessions[this] ??= _CampaignSessions();

  // An ID alone doesn't distinguish A -> B -> A, or restoring an older A.
  Object get _campaignTransitionToken => _sessions.token;

  void _prepareCampaignTransition(
    String destinationId, {
    bool replaceStore = false,
  }) {
    if (!replaceStore && activeCampaignId == destinationId) return;
    final sessions = _sessions;
    sessions.token = Object();
    final previous = realtimeService;
    realtimeService = null;
    _detachCampaignPeerSession();
    resetVttCampaignContext();
    _detachQuickClock();
    realtimeReconnectTimer?.cancel();
    realtimeReconnectTimer = null;
    realtimeReconnectAttempt = 0;
    realtimeAutoReconnectEnabled = false;
    realtimeEncounterJoinRetryTimer?.cancel();
    realtimeEncounterJoinRetryTimer = null;
    realtimeEncounterJoinSending = false;
    realtimeSheetShareDebounceTimer?.cancel();
    realtimeSheetShareDebounceTimer = null;
    realtimeOculumDebounceTimer?.cancel();
    realtimeOculumDebounceTimer = null;
    onlinePermissionRetryTimer?.cancel();
    onlinePermissionRetryTimer = null;
    clearRealtimeMasterAckTracking();

    // Only the outgoing campaign can receive the eventual replies. Complete
    // old UI waiters locally, without sending denials to another room.
    cancelPendingSheetRollReview();
    for (final review in _activeOpposedAttackReviews.values) {
      if (!review.ready.isCompleted) review.ready.complete(false);
    }
    _activeOpposedAttackReviews.clear();
    _opposedAttackReviews[this] = null;
    for (final waiter in onlineUtilitySpendWaiters.values) {
      if (!waiter.isCompleted) waiter.complete(false);
    }
    onlineUtilitySpendWaiters.clear();
    for (final choice in corruptionTargetChoices.values) {
      if (!choice.isCompleted) choice.complete(const <String>[]);
    }
    corruptionTargetChoices.clear();
    onlineCombatResolving.clear();
    combatSupportTargeting = false;
    dadoOverlayTimer?.cancel();
    dadoOverlayRevealTimer?.cancel();
    oculusDiceRevealTimer?.cancel();
    mostraOverlayDado = false;
    dadoOverlay = '';
    realtimeDamageReportPopup = null;

    final parked = _CampaignBuffers()
      ..takeList(undoHistory)
      ..takeList(redoHistory)
      ..takeList(realtimeEvents)
      ..takeMap(onlineCombatRequests)
      ..takeMap(onlinePermissionRequests)
      ..takeMap(combatDiscoveries)
      ..takeMap(_spentGuards)
      ..takeMap(_pendingDirectHelps)
      ..takeList(pendingOnlineCombatTurnResourceSpends)
      ..takeSet(appliedOnlineCombatTurnResourceSpendIds)
      ..takeSet(trustedCoMasterTags);
    if (!replaceStore && parked._restore.isNotEmpty && activeCampaignId.isNotEmpty) {
      sessions.inactive[activeCampaignId] = parked;
    }
    if (replaceStore) {
      sessions.store = Object();
      _campaignScanState[this]?.expire();
      // A full replacement may reuse every ID. No callback may restore Undo,
      // room messages or a payment from an unreachable store.
      sessions.inactive.clear();
      for (final timer in _campaignDirectoryRenameTimers[this]?.values ?? const <Timer>[]) {
        timer.cancel();
      }
      _campaignDirectoryRenameTimers[this] = null;
    } else {
      sessions.inactive.remove(destinationId)?.restore();
    }

    isMasterHost = false;
    isConnectedToMaster = false;
    sonoCoMaster = false;
    realtimeConnecting = false;
    realtimeConnected = false;
    realtimeFirstPresenceHandled = false;
    realtimeMasterBlockedByPresence = false;
    realtimeSameAccountMasterSession = null;
    realtimeMasterClaimId = '';
    realtimeUsers = [];
    realtimeSharedSheets.clear();
    realtimeVisibleInitiativeSnapshot = {};
    realtimeEncounterSnapshots = [];
    realtimeSelectedEncounterId = '';
    realtimeInitiativeSession = '';
    realtimeInitiativeRevision = 0;
    realtimeInitiativeServerSequence = 0;
    realtimeLoggedInitiativeTurnKey = '';
    realtimeHiddenEncounterIds.clear();
    realtimeShownSheetConflicts.clear();
    realtimePendingEncounterJoins.clear();
    realtimeOutgoingEncounterJoins.clear();
    realtimeStaffTransfersInFlight.clear();
    realtimeCoMasterTags.clear();
    realtimeSeenEventKeys.clear();
    realtimeRoleUpdateTimestamps.clear();
    realtimeLastSentSheetHashes.clear();
    realtimeLastSentMerchantRosterSignature = '';
    realtimeFriendPresenceSignature = '';
    realtimeOwnedSheetSync = null;
    realtimeOwnedSheetResyncRequested = false;
    realtimeOwnedSheetForceRequested = false;
    sheetAssignmentsSyncRequested = false;
    realtimeDungeonHosts.clear();
    realtimeDungeonMessage.value = null;
    if (previous != null || activeCampaignId.isNotEmpty) {
      realtimeStatus = t('Realtime disconnesso.', 'Realtime disconnected.');
      realtimeRoomController.clear();
      realtimeRoomPasswordController.clear();
      realtimeChatController.clear();
    }
    // dispose marks the service closed synchronously, before its first await.
    unawaited(previous?.dispose());
  }
}
