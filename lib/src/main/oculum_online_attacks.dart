part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member

/// Return the receipt of a real earlier attack, never a draft or a retry
/// from the same character. A bonus is local to one target of the volley.
String? oculumFocusSupport({
  required String scope,
  required String encounter,
  required int round,
  required String source,
  required String target,
  required Map<String, Map<String, dynamic>> roster,
  required Iterable<Map<String, dynamic>> history,
}) {
  final actor = roster[source];
  final victim = roster[target];
  if (actor == null || victim == null || round < 0 ||
      combatParticipantsShareTeam(actor, victim)) {
    return null;
  }
  final fight = '${victim['fightInstanceId'] ?? ''}';
  if (fight.isEmpty || actor['fightInstanceId'] != fight) return null;
  for (final old in history) {
    if (old['scope'] != scope ||
        old['encounterId'] != encounter ||
        old['targetFightInstance'] != fight ||
        old['focusRound'] != round ||
        old['targetTag'] != target ||
        old['opposedRollDraft'] == true ||
        !const {'pending', 'resolved'}.contains(old['status']) ||
        old['attackGroupId'] == null ||
        old['attack'] is! num) {
      continue;
    }
    final other = roster[old['sourceTag']];
    if (other == null ||
        other['fightInstanceId'] != fight ||
        !combatParticipantsShareTeam(other, actor) ||
        oculumSameSheetIdentity(old['sourceTag'], source) ||
        identical(actor, other)) {
      continue;
    }
    final id = '${old['id'] ?? ''}';
    if (id.isNotEmpty) return id;
  }
  return null;
}

int oculumFocusRollAdjustment(int existing, {required bool defense}) {
  final alreadyApplied = defense ? -existing : existing;
  final missing = 3 - alreadyApplied.clamp(0, 3);
  return defense ? -missing : missing;
}

class _PendingDirectHelp {
  _PendingDirectHelp(OculumRealtimeService service, this.packet)
    : session = service.roomSessionId,
      account = service.authenticatedUserId;

  final String session;
  final String? account;
  final Map<String, dynamic> packet;
  final age = Stopwatch()..start();
  int retries = 0;
  bool inFlight = false;

  Future<void> send(OculumRealtimeService service) async {
    inFlight = true;
    try {
      await service.sendCombatEvent('combat_help', packet);
    } finally {
      inFlight = false;
    }
  }
}

final _blackDragonShadowFlameEffect = RegExp(
  r'^realm_black_dragon_shield_0_forma_[123]_0$',
);

bool oculumMonsterAttackCanHitIntangible(
  MonsterBookEntry? monster, {
  Iterable<Map> preparedAttackEffects = const [],
}) {
  if (monster?.id != 'black_dragon_shield' &&
      monster?.encounterRules['canHitIntangible'] == true) {
    return true;
  }
  return preparedAttackEffects.any((entry) {
    final effect = entry['effect'] is Map ? entry['effect'] as Map : entry;
    return entry['mode'] == 'prossima_azione' &&
        effect['type'] == 'danno' &&
        _blackDragonShadowFlameEffect.hasMatch(
          '${effect['id'] ?? effect['effectId'] ?? ''}'.split('/').last,
        );
  });
}

/// Preserve repeated hits when the corruptor replaces the distinct targets.
List<String> oculumRedirectAttackHits(
  List<String> original,
  List<String> selected,
) {
  final distinct = original.toSet().toList();
  if (distinct.length != selected.length ||
      selected.toSet().length != selected.length) {
    return const [];
  }
  final replacements = Map<String, String>.fromIterables(distinct, selected);
  return original.map((target) => replacements[target]!).toList();
}

({int minimum, int maximum}) oculumAttackTargetLimits(String text, int oculum) {
  var normalized = oculumNormalizeText(text);
  const words = {
    'uno': '1',
    'un': '1',
    'una': '1',
    'due': '2',
    'tre': '3',
    'quattro': '4',
    'cinque': '5',
    'sei': '6',
  };
  for (final entry in words.entries) {
    normalized = normalized.replaceAll(
      RegExp('\\b${entry.key}\\b'),
      entry.value,
    );
  }
  final range = RegExp(
    r'(?:da\s+)?(\d+)\s*(?:a|o|[-–])\s*(\d+)\s+(?:bersagli|avversari|nemici|creature|alleati|compagni)',
  ).firstMatch(normalized);
  if (range != null) {
    final minimum = (int.tryParse(range.group(1)!) ?? 1).clamp(1, 100);
    return (
      minimum: minimum,
      maximum: max(
        minimum,
        int.tryParse(range.group(2)!) ?? minimum,
      ).clamp(1, 100),
    );
  }
  if (RegExp(
    r'fino\s+ad?\s+oculum\s+(?:bersagli|avversari|nemici|creature|alleati|compagni)',
  ).hasMatch(normalized)) {
    return (minimum: 1, maximum: oculum.clamp(1, 100));
  }
  final count = RegExp(
    r'(?:fino\s+a|massimo|max)\s+(\d+)\s+(?:bersagli|avversari|nemici|creature|alleati|compagni)',
  ).firstMatch(normalized);
  if (count != null) {
    return (
      minimum: 1,
      maximum: (int.tryParse(count.group(1)!) ?? 1).clamp(1, 100),
    );
  }
  final exact = RegExp(
    r'(\d+)\s+(?:bersagli|avversari|nemici|creature|alleati|compagni)',
  ).firstMatch(normalized);
  if (exact != null) {
    final count = (int.tryParse(exact.group(1)!) ?? 1).clamp(1, 100);
    return (minimum: count, maximum: count);
  }
  return (minimum: 1, maximum: 1);
}

class _OpposedAttackReview {
  _OpposedAttackReview(this.requests);

  final Map<String, Map<String, dynamic>> requests;
  final replies = <String, Map<String, dynamic>>{};
  final ready = Completer<bool>();
}

final _opposedAttackReviews = Expando<Map<String, _OpposedAttackReview>>();

// Transport state only. Acknowledgements already granted by the game stay
// intact; reconnect waits for a new transport ACK without logging them again.
final _deferredCombatResync = Expando<OculumRealtimeService>();
final _combatResyncPhase = Expando<String>();

extension _OculumOnlineAttacks on _OculumHomePageState {
  Map<String, double> _mapAttackDistances(String actor, Set<String> tags) {
    if (!mounted || tags.isEmpty || !currentCombatIsActive()) return const {};
    final remote = vttShowingRemoteScene;
    final scene = vttSceneForDisplay();
    final pieces = remote ? scene.tokens : localMapTokens;
    if (pieces.length < 2) return const {};
    final roster = onlineCombatTokens();
    Map<String, dynamic>? piece(String tag) {
      final row = roster
          .where((t) => combatTokenMatchesSheet(t, tag))
          .singleOrNull;
      if (row == null) return null;
      final id = '${row['mapTokenId'] ?? ''}';
      // An owner may have multiple summoned creatures. Never use ownerTag
      // or a display name to resolve the actor or a target.
      final found = pieces
          .where(
            (p) => id.isNotEmpty
                ? p['id'] == id
                : oculumSameSheetIdentity(p['sheetTag'], tag),
          )
          .singleOrNull;
      if (found == null || !_fxVisible(found)) return null;
      final linked = '${found['sheetTag'] ?? ''}';
      if (linked.isNotEmpty && !combatTokenMatchesSheet(row, linked)) {
        return null;
      }
      return found;
    }

    final source = piece(actor);
    if (source == null) return const {};
    final width = remote ? scene.widthMeters : mapWidthMetersValue();
    final height = remote ? scene.heightMeters : mapHeightMetersValue();
    final distances = <String, double>{};
    for (final tag in tags) {
      final target = piece(tag);
      if (target == null || identical(source, target)) continue;
      final dx =
          (localMapTokenAxis(source, 'x') - localMapTokenAxis(target, 'x')) *
          width;
      final dy =
          (localMapTokenAxis(source, 'y') - localMapTokenAxis(target, 'y')) *
          height;
      final dz =
          readDoubleValue(source['elevationMeters']) -
          readDoubleValue(target['elevationMeters']);
      final metres = sqrt(dx * dx + dy * dy + dz * dz);
      if (metres.isFinite) distances[tag] = metres;
    }
    return distances;
  }

  bool _mapRangeStillValid(
    String actor,
    Iterable<String> targets,
    OculumMapRange? band,
  ) {
    final distances = _mapAttackDistances(actor, targets.toSet());
    if (distances.isEmpty) return band == null;
    if (band != null && distances.values.every(band.reaches)) return true;
    final difference = distances.values.reduce(max) - (band?.metres ?? 0);
    aggiungiLog(
      band == null
          ? '[MAPPA] Distanza cambiata. Scegli la gittata.'
          : '[MAPPA] Fuori gittata · mancano ${((difference * 10 - 1e-8).ceil() / 10).toStringAsFixed(1)} m.',
    );
    return false;
  }

  Map<String, _OpposedAttackReview> get _activeOpposedAttackReviews =>
      _opposedAttackReviews[this] ??= {};

  void _closeOpposedReview(
    String group,
    _OpposedAttackReview review, {
    required bool cancel,
  }) {
    final active = _activeOpposedAttackReviews;
    if (!identical(active[group], review)) return;
    active.remove(group);
    if (!cancel) return;
    if (!review.ready.isCompleted) review.ready.complete(false);
    for (final request in review.requests.values) {
      unawaited(_sendOpposedReviewEvent(request, 'cancel'));
    }
  }

  void _revokeOutgoingAttackReviews() {
    // Switching to a sheet outside the encounter removes our route to its
    // defenders. Revoke here while ownership and the room still match.
    final active = _opposedAttackReviews[this];
    if (active == null || active.isEmpty) return;
    final owner = sheetTagAt(schedaCorrente);
    for (final entry in active.entries.toList()) {
      if (entry.value.requests.values.firstOrNull?['sourceTag'] == owner) {
        _closeOpposedReview(entry.key, entry.value, cancel: true);
      }
    }
  }

  bool _canNegotiateOpposedAttack(Iterable<String> targets) {
    if (realtimeService?.isConnected != true) return false;
    return targets.every((tag) {
      if (controlsOnlineCombatSheet(tag)) return false;
      return realtimeUsers.any((user) {
        if (user['opposedRollReview'] != true) return false;
        final tags = user['localSheetTags'];
        return tags is List
            ? tags.any((value) => oculumSameSheetIdentity(value, tag))
            : oculumSameSheetIdentity(user['activeSheetTag'], tag);
      });
    });
  }

  Future<bool> _sendOpposedReviewEvent(
    Map<String, dynamic> request,
    String stage,
  ) async {
    if (realtimeService?.isConnected != true ||
        request['scope'] != permissionScope ||
        request['encounterId'] != onlineCombatEncounterId) {
      return false;
    }
    final owner =
        '${stage == 'defense' ? request['targetTag'] : request['sourceTag']}';
    if (!controlsOnlineCombatSheet(owner)) return false;
    final payload = <String, dynamic>{
      ...permissionEnvelope(request),
      'senderTag': owner,
      'opposedRollReviewStage': stage,
    };
    try {
      return await realtimeService!.sendCombatEvent('combat_scout', payload);
    } catch (_) {
      return false;
    }
  }

  void _receiveOpposedReviewEvent(Map<String, dynamic> payload) {
    if (!validPermissionSender(payload) ||
        payload['scope'] != permissionScope ||
        payload['encounterId'] != onlineCombatEncounterId) {
      return;
    }
    final id = '${payload['id'] ?? ''}';
    final group = '${payload['attackGroupId'] ?? ''}';
    final source = '${payload['sourceTag'] ?? ''}';
    final target = '${payload['targetTag'] ?? ''}';
    final stage = payload['opposedRollReviewStage'];
    if (id.isEmpty ||
        id.length > 160 ||
        group.isEmpty ||
        group.length > 128 ||
        source.isEmpty ||
        target.isEmpty ||
        source == target) {
      return;
    }
    if (stage == 'defense') {
      if (payload['senderTag'] != target ||
          !controlsOnlineCombatSheet(source)) {
        return;
      }
      final review = _activeOpposedAttackReviews[group];
      final draft = review?.requests[id];
      if (review == null ||
          draft == null ||
          draft['sourceTag'] != source ||
          draft['targetTag'] != target ||
          draft['scope'] != payload['scope'] ||
          draft['encounterId'] != payload['encounterId'] ||
          payload['defense'] is! int ||
          payload['attackAdjustment'] is! int ||
          readIntValue(payload['defense']).abs() > 100000000 ||
          readIntValue(payload['attackAdjustment']).abs() > 100000000 ||
          !const {'roll', 'avoid', 'hit'}.contains(payload['comparison'])) {
        return;
      }
      review.replies.putIfAbsent(id, () => payload);
      if (review.replies.length == review.requests.length &&
          !review.ready.isCompleted) {
        review.ready.complete(true);
      }
      return;
    }
    if (payload['senderTag'] != source || !controlsOnlineCombatSheet(target)) {
      return;
    }
    final previous = onlineCombatRequests[id];
    if (previous != null &&
        (previous['attackGroupId'] != group ||
            previous['sourceTag'] != source ||
            previous['targetTag'] != target ||
            previous['scope'] != permissionScope ||
            previous['encounterId'] != onlineCombatEncounterId ||
            previous['opposedRollDraft'] != true)) {
      return;
    }
    if (stage == 'cancel') {
      if (previous != null && previous['status'] == 'pending') {
        previous['status'] = 'cancelled';
        notifyActiveSheetSummaryChanged();
        programmaSalvataggio();
      } else if (previous == null && onlineCombatRequests.length < 200) {
        // Hold a tombstone in case a retried proposal arrives after cancel.
        onlineCombatRequests[id] = {
          ...payload,
          'opposedRollDraft': true,
          'status': 'cancelled',
        };
      }
      return;
    }
    if (stage != 'proposal') return;
    if (previous != null) {
      if (previous['status'] != 'pending') return;
      if (previous['opposedRollDefenseReply']
          case final Map<String, dynamic> reply) {
        unawaited(_sendOpposedReviewEvent(reply, 'defense'));
      }
      return;
    }
    if (payload['comparison'] != 'roll') return;
    final tags = onlineCombatTokens();
    if (!tags.any(
          (token) =>
              onlineCombatTokenTag(token) == source &&
              '${token['fightInstanceId'] ?? ''}' ==
                  '${payload['sourceFightInstance'] ?? ''}',
        ) ||
        !tags.any(
          (token) =>
              onlineCombatTokenTag(token) == target &&
              '${token['fightInstanceId'] ?? ''}' ==
                  '${payload['targetFightInstance'] ?? ''}',
        ) ||
        escapeTokenIsOut(target) ||
        payload['attack'] is! int ||
        readIntValue(payload['attack']).abs() > 100000000 ||
        onlineCombatRequests.length >= 200 &&
            onlineCombatRequests.values.every(
              (request) => request['status'] == 'pending',
            )) {
      return;
    }
    if (onlineCombatRequests.length >= 200) {
      onlineCombatRequests.remove(
        onlineCombatRequests.entries
            .firstWhere((entry) => entry.value['status'] != 'pending')
            .key,
      );
    }
    final draft = Map<String, dynamic>.from(payload)
      ..removeWhere((key, _) => _privateDefenseFields.contains(key))
      ..remove('opposedRollReviewStage')
      ..['opposedRollDraft'] = true
      ..['opposedDraftAttack'] = payload['attack']
      ..['status'] = 'pending';
    // The proposal deliberately carries no damage packet or turn receipts.
    onlineCombatRequests[id] = draft;
    if (mounted) setState(() {});
    programmaSalvataggio();
  }

  // These values come from the defender's local roll, never the attacker.
  static const _privateDefenseFields = {
    _draftQuickGuard,
    'firstDefense',
    'firstDefenseNatural',
    'firstDefenseChoice',
    'defenseRetryApproved',
    'defenseRetryUsed',
    'defenseRetryDecision',
    'defenseRetryDecisionApplied',
    'opposedRollDefenseReply',
    'opposedRollDraft',
    'freeReaction',
  };

  bool _acceptOpposedFinalAttack(Map<String, dynamic> packet) {
    final id = '${packet['id']}';
    final draft = onlineCombatRequests[id];
    final reply = draft?['opposedRollDefenseReply'];
    if (draft?['opposedRollDraft'] != true ||
        draft?['status'] != 'pending' ||
        reply is! Map ||
        draft?['sourceTag'] != packet['sourceTag'] ||
        draft?['targetTag'] != packet['targetTag'] ||
        draft?['scope'] != packet['scope'] ||
        draft?['encounterId'] != packet['encounterId'] ||
        draft?['attackGroupId'] != packet['attackGroupId']) {
      return false;
    }
    final request = <String, dynamic>{
      for (final field in packet.entries)
        if (!_privateDefenseFields.contains(field.key)) field.key: field.value,
      'status': 'pending',
      'opposedRollFinalAttack': packet['attack'],
      'opposedRollDefenseReply': reply,
      'opposedRollDefenseBase': draft!['opposedRollDefenseBase'],
      'opposedRollDefenseNatural': draft['opposedRollDefenseNatural'],
      'opposedRollDefenseChoice': draft['opposedRollDefenseChoice'],
      if (draft['defenseElement'] != null)
        'defenseElement': draft['defenseElement'],
      if (draft['defenseReason'] != null)
        'defenseReason': draft['defenseReason'],
      if (draft['defenseHelp'] != null) 'defenseHelp': draft['defenseHelp'],
      if (draft['opposedDefenseSenkaBonus'] != null)
        'opposedDefenseSenkaBonus': draft['opposedDefenseSenkaBonus'],
      if (draft['opposedDefenseSenkaReward'] == true)
        'opposedDefenseSenkaReward': true,
      if (draft['concentrationDefenseBonus'] != null)
        'concentrationDefenseBonus': draft['concentrationDefenseBonus'],
      if (draft['unusedFastDefenseBonus'] != null)
        'unusedFastDefenseBonus': draft['unusedFastDefenseBonus'],
      if (draft['combat_attackTurnResourceSpendIds'] != null)
        'combat_attackTurnResourceSpendIds':
            draft['combat_attackTurnResourceSpendIds'],
      if (draft['masterTurnResourcesApplied'] == true)
        'masterTurnResourcesApplied': true,
      if (draft['masterActionResourceApplied'] == true) ...{
        'masterActionResourceApplied': true,
        'masterActionResourceTag': draft['masterActionResourceTag'],
      },
    }..remove('damageDisplayImpact');
    request.remove('ventusBodyProtected');
    final reserved = draft[_draftQuickGuard];
    onlineCombatRequests[id] = request;
    if (reserved is String && request['opposedRollDefenseChoice'] == 'cm') {
      _useGuard('${request['targetTag']}', '${request['encounterId']}', reserved);
    }
    receiveLocalCombatAttack(request);
    unawaited(_finishOpposedDefense(request));
    if (mounted) setState(() {});
    programmaSalvataggio();
    return true;
  }

  Future<void> _finishOpposedDefense(Map<String, dynamic> request) async {
    final id = '${request['id']}';
    if (request['opposedRollFinal'] != true ||
        request['opposedRollDefenseReply'] is! Map ||
        request['firstDefense'] != null ||
        !_pendingDefenseHere(request) ||
        !onlineCombatResolving.add(id)) {
      return;
    }
    try {
      // Only the final attack has the actual damage and the attacker's
      // confirmed roll. A draft can be cancelled or rerolled in the meantime.
      final reply = request['opposedRollDefenseReply'] as Map;
      if (reply['comparison'] == 'roll' &&
          readIntValue(request['opposedRollDefenseNatural']) > 0 &&
          readIntValue(request['damage']) > 0 &&
          _canPayDefenseRetry(request) &&
          oculumAttackOutcome(
                readIntValue(request['opposedRollFinalAttack']) +
                    readIntValue(reply['attackAdjustment']),
                readIntValue(reply['defense']),
                difficulty: '${request['difficulty'] ?? 'normale'}',
              ) != OculumAttackOutcome.avoided) {
        request['firstDefense'] = request['opposedRollDefenseBase'];
        request['firstDefenseChoice'] = request['opposedRollDefenseChoice'];
        request['firstDefenseNatural'] = request['opposedRollDefenseNatural'];
        notifyActiveSheetSummaryChanged();
        programmaSalvataggio();
        return;
      }
      await applyResolvedOnlineDefense(
        request,
        '${request['opposedRollDefenseChoice']}',
        readIntValue(request['opposedRollDefenseBase']),
        defenseNatural: readIntValue(request['opposedRollDefenseNatural']),
      );
    } finally {
      onlineCombatResolving.remove(id);
    }
  }

  Future<void> _submitOpposedDefense(
    Map<String, dynamic> draft,
    String choice,
    int defense,
    int natural,
  ) async {
    if (draft['opposedRollDefenseReply'] != null) return;
    final reply = _opposedDefenseComparison(draft, choice, defense);
    draft['opposedRollDefenseBase'] = defense;
    draft['opposedRollDefenseNatural'] = natural;
    draft['opposedRollDefenseChoice'] = choice;
    draft['opposedRollDefenseReply'] = reply;
    await _sendOpposedReviewEvent(reply, 'defense');
    if (mounted) setState(() {});
    programmaSalvataggio();
  }

  bool _cynervailPhasesThroughAttack(
    Map<String, dynamic> attack, {
    bool? magicalAttack,
  }) =>
      cynervailIncomingDamagePercent(
        element: '${attack['element'] ?? 'fisico'}',
        magicalAttack:
            magicalAttack ?? (attack['effects'] as List? ?? []).isNotEmpty,
        attackKind: '${attack['choice'] ?? ''}',
        hitBodyPart: '${attack['targetBodyPart'] ?? ''}',
        canHitIntangible: attack['canHitIntangible'] == true,
      ) ==
      0;

  Map<String, dynamic> _opposedDefenseComparison(
    Map<String, dynamic> draft,
    String choice,
    int defense,
  ) {
    final preview = Map<String, dynamic>.from(draft);
    prepareGuardianGoldIncomingAttack(preview);
    if (combatScoutSide('${draft['sourceTag']}') !=
        combatScoutSide('${draft['targetTag']}')) {
      preview['attack'] =
          readIntValue(preview['attack']) +
          readIntValue(planarState['totalPowerExposureAccuracy']);
    }
    if (oculumLusierDisdainsTarget(
      sourceHp: readIntValue(preview['lusierDisdainSourceHp']),
      sourceMaximumHp: readIntValue(preview['lusierDisdainSourceMaxHp']),
      targetHp: hpCorrenti(),
      targetMaximumHp: maxHp(),
    )) {
      preview['attack'] = readIntValue(preview['attack']) - 5;
    }
    preview['attack'] =
        readIntValue(preview['attack']) -
        will35PressurePenalty +
        stat20WillPressureAttackModifiers(preview).bonus;
    var comparison = 'roll';
    if (const {'mantello', 'coda_sabbia'}.contains(choice)) comparison = 'hit';
    if (choice == _materia20FreeDodge ||
        !referenceAnatomicalTargetAvailable(
          '${draft['targetBodyPart'] ?? ''}',
        ) ||
        isLunarGuardianCoreCreature &&
            draft['targetBodyPart'] == 'core' &&
            !lunarGuardianCoreExposed ||
        senkaEvadesAsShadow(draft) ||
        _cynervailPhasesThroughAttack(
          draft,
          magicalAttack: draft['attackHasEffects'] == true,
        ) ||
        faunaCurrentMonsterId == 'smiling_storm' &&
            draft['baseAttack'] == true &&
            readIntValue(draft['sourcePlanarStats']) <=
                resilienzaTotale() +
                    volontaTotale() +
                    materiaTotale() +
                    oculumTotale()) {
      comparison = 'avoid';
    }
    final prepared = planarState['preparedSkill'];
    var comparedDefense = defense;
    if (!const {
      'mantello',
      'coda_sabbia',
      _materia20FreeDodge,
    }.contains(choice)) {
      comparedDefense +=
          -preparedArtWeakPointPenalty +
          (choice == 'riflessi'
              ? max(
                  0,
                  readIntValue(planarState['evergreenDodge']) -
                      max(0, vantaggioTiroBonus()),
                ).toInt()
              : 0) +
          (prepared is Map && prepared['kind'] == 'difesa'
              ? readIntValue(prepared['rollBonus'])
              : 0) +
          readIntValue(planarState['defenseRollBonus']) +
          readIntValue(planarState['defenseRollPenalty']) +
          (maskedShadowActive ? 5 : 0) +
          (planarState['maskedTeleport'] == true ? 10 : 0) +
          (choice == 'cm'
              ? 0
              : lunarDefenseRollBonus + referenceDefenseRollBonus);
      if (planarState['doppioneCopy'] == true) {
        comparedDefense = (comparedDefense / 4).floor();
      }
    }
    return <String, dynamic>{
      for (final field in [
        'id',
        'scope',
        'encounterId',
        'attackGroupId',
        'sourceTag',
        'targetTag',
      ])
        field: draft[field],
      'defense': comparedDefense,
      'attackAdjustment':
          readIntValue(preview['attack']) -
          readIntValue(draft['opposedDraftAttack']),
      'comparison': comparison,
    };
  }

  Future<({int natural, int total, int fortune, String note})?>
  _reviewOpposedAttack({
    required String label,
    required bool chaosAtRoll,
    required String group,
    required Map<String, Map<String, dynamic>> requests,
    required int natural,
    required int faces,
    required int total,
    required int Function(int) totalForNatural,
    required int Function(int, String) targetAttack,
    required bool Function() isCurrent,
  }) async {
    final reviews = _activeOpposedAttackReviews;
    final review = _OpposedAttackReview(requests);
    reviews[group] = review;
    bool valid() => identical(reviews[group], review) && isCurrent();
    var completed = false;
    try {
      for (var attempt = 0; attempt < 15 && valid(); attempt++) {
        for (final request in requests.values) {
          if (!identical(reviews[group], review)) return null;
          if (!review.replies.containsKey('${request['id']}')) {
            await _sendOpposedReviewEvent(request, 'proposal');
          }
        }
        if (await review.ready.future.timeout(
          const Duration(seconds: 4),
          onTimeout: () => false,
        )) {
          break;
        }
      }
      if (!identical(reviews[group], review)) return null;
      if (!valid() || review.replies.length != requests.length) {
        if (mounted) {
          aggiungiLog(
            '[ATTACCO] Difese non ricevute per tutti i bersagli. Nessun colpo applicato.',
          );
        }
        return null;
      }
      bool succeeds(int die, int rolledTotal) =>
          review.replies.values.every((reply) {
            if (reply['comparison'] == 'avoid') return false;
            if (reply['comparison'] == 'hit') return true;
            final draft = requests[reply['id']]!;
            final finalAttack =
                targetAttack(rolledTotal, '${draft['targetTag']}') +
                readIntValue(reply['attackAdjustment']);
            return oculumAttackOutcome(
                  finalAttack,
                  readIntValue(reply['defense']),
                  difficulty: '${draft['difficulty']}',
                ) !=
                OculumAttackOutcome.avoided;
          });
      final result = await reviewFailedSheetRoll(
        label: label,
        chaosAtRoll: chaosAtRoll,
        natural: natural,
        faces: faces,
        total: total,
        totalForNatural: totalForNatural,
        succeeds: succeeds,
        canCommit: valid,
      );
      completed = result != null && valid();
      return completed ? result : null;
    } finally {
      _closeOpposedReview(group, review, cancel: !completed);
    }
  }

  void prepareGuardianGoldIncomingAttack(Map<String, dynamic> request) {
    if (!guardianGoldWallActive ||
        request.containsKey('guardianGoldAppliedPenalty')) {
      return;
    }
    request['guardianGoldOriginalAttack'] = readIntValue(request['attack']);
    final perception = guardianGoldState['perceptionTotal'];
    request['guardianGoldPerceived'] =
        perception is num &&
        readIntValue(perception) >= max(0, readIntValue(request['sourceVelo']));
    final penalty = guardianGoldIncomingRollPenalty(request);
    request['guardianGoldAppliedPenalty'] = penalty;
    request['attack'] = readIntValue(request['attack']) + penalty;
  }

  Map<String, dynamic> corruptionMetadataForToken(Map<String, dynamic> token) {
    final tag = onlineCombatTokenTag(token);
    final index = localSheetIndexForOculumTag(tag);
    // Received sheets may lag behind the authoritative encounter snapshot.
    if (index < 0 ||
        readBoolValue(schedePersonaggio[index]['realtimeSharedSheet'])) {
      return token;
    }
    if (index == schedaCorrente && index >= 0) {
      return activeConditions
              .where((condition) => condition.conditionType == 'corruzione')
              .firstOrNull
              ?.metadata ??
          <String, dynamic>{};
    }
    if (index >= 0) {
      final conditions = schedePersonaggio[index]['conditions'];
      if (conditions is List) {
        final metadata = conditions
            .whereType<Map>()
            .where((condition) => condition['conditionType'] == 'corruzione')
            .firstOrNull?['metadata'];
        return metadata is Map
            ? Map<String, dynamic>.from(metadata)
            : <String, dynamic>{};
      }
    }
    return <String, dynamic>{};
  }

  String corruptionOwnerForToken(Map<String, dynamic> token) =>
      '${corruptionMetadataForToken(token)['corruptedByTag'] ?? ''}';

  int corruptionControlChanceForToken(Map<String, dynamic> token) =>
      readIntValue(
        corruptionMetadataForToken(token)['targetControlChancePercent'],
        fallback: oculumCorruptionMasteryTargetControlPercent,
      ).clamp(0, 100);

  bool recordCorruptionMasteryHit(Map<String, dynamic> request) {
    if (request['outcome'] != OculumAttackOutcome.full.name ||
        schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length) {
      return false;
    }
    final required = oculumCorruptionRequiredFullHits(
      sourceLevel: readIntValue(request['level']),
      targetLevel: leggiNumero(livelloController),
    );
    if (required == 0) return false;
    final source = '${request['sourceTag'] ?? ''}';
    final id = '${request['id'] ?? ''}';
    if (source.isEmpty || id.isEmpty) return false;
    final sheet = schedePersonaggio[schedaCorrente];
    final raw = sheet['corruptionMasteryProgress'];
    final encounter = '${request['encounterId']}';
    final progress = raw is Map && raw['encounterId'] == encounter
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{'encounterId': encounter};
    final previous = progress[source];
    final row = previous is Map
        ? Map<String, dynamic>.from(previous)
        : <String, dynamic>{};
    final seen = (row['requests'] is List ? row['requests'] as List : const [])
        .map((id) => '$id')
        .toSet();
    if (!seen.add(id)) return false;
    final hits = min(required, readIntValue(row['hits']) + 1);
    // A completed attempt spends the accumulated hits, even if resisted.
    progress[source] = {
      'hits': hits >= required ? 0 : hits,
      'required': required,
      'requests': seen.toList(),
      'lastHitTurn': playerReportedTurn,
      'lastDecayTurn': playerReportedTurn,
      'decayIntervalTurns': readIntValue(
        row['decayIntervalTurns'],
        fallback: 2,
      ),
    };
    sheet['corruptionMasteryProgress'] = progress;
    request['corruptionFullHits'] = hits;
    request['corruptionRequiredHits'] = required;
    aggiungiLog(
      '[CORRUZIONE] ${request['sourceName'] ?? source}: $hits/$required colpi pieni. I mezzi successi non contano.',
    );
    programmaSalvataggio(invalidateCaches: false);
    return hits >= required;
  }

  void claimCorruptionMasteryCooldown(Map<String, dynamic> request) {
    if (request['corruptionApplicationId'] == null ||
        request['corruptionCooldownClaimed'] == true ||
        !controlsOnlineCombatSheet('${request['sourceTag']}')) {
      return;
    }
    final index = localSheetIndexForOculumTag('${request['sourceTag']}');
    if (index < 0) return;
    final original = schedaCorrente;
    salvaSchedaCorrenteInMemoria();
    final global = catturaImpostazioniGlobali();
    try {
      if (index != original) {
        schedaCorrente = index;
        caricaStatoDaJson(schedePersonaggio[index]);
        ripristinaImpostazioniGlobali(global);
      }
      final skill = skills.where(oculumIsCorruptionMastery).firstOrNull;
      if (skill != null) {
        corruptionSkillCooldown(skill).activate();
        aggiungiLog(
          '[CORRUZIONE] Tentativo effettuato: ricarica ${corruptionSkillCooldown(skill).amount} turni. In ricarica i colpi non contano.',
        );
      }
      request['corruptionCooldownClaimed'] = true;
      salvaSchedaCorrenteInMemoria();
    } finally {
      if (index != original) {
        schedaCorrente = original;
        caricaStatoDaJson(schedePersonaggio[original]);
        ripristinaImpostazioniGlobali(global);
      }
    }
    programmaSalvataggio(invalidateCaches: false);
  }

  Future<List<String>?> chooseCorruptedTargets(
    Map<String, dynamic> request,
  ) async {
    final source = '${request['sourceTag']}';
    final candidates = onlineCombatTokens()
        .where(
          (token) =>
              onlineCombatTokenTag(token) != source &&
              !const {'dead', 'fled', 'expired'}.contains(token['status']),
        )
        .toList();
    final count = readIntValue(
      request['targetCount'],
      fallback: 1,
    ).clamp(1, candidates.length.clamp(1, 1000));
    if (candidates.length < count) return null;
    final selected = <String>[];
    return showDialog<List<String>>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text('Corruzione · guida ${request['sourceName']}'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Scegli $count bersagli reali dell’attacco.'),
                  for (final token in candidates)
                    CheckboxListTile(
                      title: Text('${token['name'] ?? 'Partecipante'}'),
                      value: selected.contains(onlineCombatTokenTag(token)),
                      onChanged: (checked) => update(() {
                        final tag = onlineCombatTokenTag(token);
                        if (checked == true && selected.length < count) {
                          selected.add(tag);
                        }
                        if (checked != true) selected.remove(tag);
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: selected.length == count
                  ? () => Navigator.pop(dialog, selected.toList())
                  : null,
              child: const Text('Conferma bersagli'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> answerCorruptionTargetRequest(
    Map<String, dynamic> request,
  ) async {
    if (request['status'] != 'pending' ||
        request['targetTag'] != sheetTagAt(schedaCorrente) ||
        request['scope'] != permissionScope ||
        request['encounterId'] != onlineCombatEncounterId) {
      return;
    }
    final origin = currentSheetScrollId();
    final selected = await chooseCorruptedTargets(request);
    if (!mounted ||
        selected == null ||
        currentSheetScrollId() != origin ||
        request['status'] != 'pending') {
      return;
    }
    final reply = {...request, 'phase': 'choice', 'selectedTargets': selected};
    final sent = await realtimeService?.sendCombatEvent(
      'corruption_target',
      permissionEnvelope(reply),
    );
    if (sent == true) {
      request['status'] = 'resolved';
      request['selectedTargets'] = selected;
      aggiungiLog(
        '[CORRUZIONE] Hai scelto i bersagli dell’attacco di ${request['sourceName']}.',
      );
      notifyActiveSheetSummaryChanged();
      programmaSalvataggio();
    }
  }

  void receiveCorruptionTarget(Map<String, dynamic> payload) {
    if (!validPermissionSender(payload) ||
        payload['encounterId'] != onlineCombatEncounterId) {
      return;
    }
    final id = '${payload['id'] ?? ''}';
    final source = '${payload['sourceTag'] ?? ''}';
    final controller = '${payload['targetTag'] ?? ''}';
    if (id.isEmpty || id.length > 160) return;
    if (payload['phase'] == 'choice') {
      final request = onlineCombatRequests[id];
      if (request == null ||
          request['kind'] != 'corruption_target' ||
          request['status'] != 'pending' ||
          request['sourceTag'] != source ||
          request['targetTag'] != controller ||
          payload['senderTag'] != controller) {
        return;
      }
      final raw = payload['selectedTargets'];
      if (raw is! List || raw.length != readIntValue(request['targetCount'])) {
        return;
      }
      final choices = raw.map((tag) => '$tag').toList();
      final alive =
          onlineCombatTokens()
              .where(
                (token) => !const {
                  'dead',
                  'fled',
                  'expired',
                }.contains(token['status']),
              )
              .map(onlineCombatTokenTag)
              .toSet()
            ..remove(source);
      if (choices.toSet().length != choices.length ||
          !choices.every(alive.contains)) {
        return;
      }
      request['status'] = 'resolved';
      request['selectedTargets'] = choices;
      final completer = corruptionTargetChoices[id];
      if (completer != null && !completer.isCompleted) {
        completer.complete(choices);
      }
      return;
    }
    final token = onlineCombatTokens()
        .where((token) => onlineCombatTokenTag(token) == source)
        .firstOrNull;
    if (payload['senderTag'] != source ||
        token == null ||
        corruptionOwnerForToken(token) != controller ||
        !controlsOnlineCombatSheet(controller)) {
      return;
    }
    final previous = onlineCombatRequests[id];
    if (previous != null) {
      if (previous['status'] == 'resolved' &&
          previous['selectedTargets'] is List) {
        unawaited(
          realtimeService?.sendCombatEvent(
            'corruption_target',
            permissionEnvelope({...previous, 'phase': 'choice'}),
          ),
        );
      }
      return;
    }
    onlineCombatRequests[id] = {
      ...payload,
      'kind': 'corruption_target',
      'status': 'pending',
    };
    combatLogFor(
      controller,
      '[CORRUZIONE] ${payload['sourceName']} vuole attaccare: scegli i suoi ${payload['targetCount']} bersagli reali.',
    );
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
  }

  Future<OculumAttackPlan?> redirectCorruptedAttack(
    OculumAttackPlan plan,
  ) async {
    final source = sheetTagAt(schedaCorrente);
    final token = onlineCombatTokens()
        .where((token) => onlineCombatTokenTag(token) == source)
        .firstOrNull;
    if (token == null) return plan;
    if (hasChronicleCorruption) {
      final chance = oculumCorruptionRandomAttackChance(
        currentCorruptionMetadata,
      );
      if (Random.secure().nextInt(100) >= chance) return plan;
      final candidates = onlineCombatTokens()
          .where(
            (t) =>
                onlineCombatTokenTag(t) != source &&
                !const {'dead', 'expired', 'fled'}.contains(t['status']),
          )
          .toList();
      final last =
          '${schedePersonaggio[schedaCorrente]['lastDamageSourceTag'] ?? ''}';
      final chosen = <String>[];
      while (candidates.isNotEmpty &&
          chosen.length < plan.targetIds.toSet().length) {
        final tickets = <Map<String, dynamic>>[
          for (final t in candidates)
            for (var n = 0; n < (onlineCombatTokenTag(t) == last ? 5 : 4); n++)
              t,
        ];
        final picked = tickets[Random.secure().nextInt(tickets.length)];
        chosen.add(onlineCombatTokenTag(picked));
        candidates.remove(picked);
      }
      if (chosen.isEmpty) return plan;
      final targets = oculumRedirectAttackHits(plan.targetIds, chosen);
      aggiungiLog(
        '[CORRUZIONE] Impulso aggressivo ($chance%): bersagli casuali. L’ultimo aggressore ha peso maggiore.',
      );
      return OculumAttackPlan(
        targets.first,
        plan.choiceId,
        plan.reason,
        additionalTargetIds: targets.skip(1).toList(),
        element: plan.element,
      );
    }
    final controller = corruptionOwnerForToken(token);
    if (controller.isEmpty) return plan;
    final roll = Random.secure().nextInt(100) + 1;
    final chance = corruptionControlChanceForToken(token);
    if (roll > chance) {
      aggiungiLog(
        '[CORRUZIONE] d100 $roll > $chance: scegli liberamente il bersaglio di questo attacco.',
      );
      return plan;
    }
    final id =
        'corruption-target:$source:${DateTime.now().microsecondsSinceEpoch}';
    final request = <String, dynamic>{
      'id': id,
      'kind': 'corruption_target',
      'status': 'pending',
      'scope': permissionScope,
      'encounterId': onlineCombatEncounterId,
      'sourceTag': source,
      'sourceName': realtimeDisplayName(),
      'targetTag': controller,
      'targetCount': plan.targetIds.toSet().length,
    };
    List<String>? targets;
    if (controlsOnlineCombatSheet(controller)) {
      targets = await chooseCorruptedTargets(request);
    } else {
      onlineCombatRequests[id] = request;
      final completer = Completer<List<String>>();
      corruptionTargetChoices[id] = completer;
      try {
        final sent = await realtimeService?.sendCombatEvent(
          'corruption_target',
          permissionEnvelope(request),
        );
        if (sent != true) return null;
        aggiungiLog(
          '[CORRUZIONE] d100 $roll ≤ $chance: attendo i bersagli dal proprietario della Corruzione.',
        );
        targets = await completer.future.timeout(
          const Duration(seconds: 45),
          onTimeout: () => <String>[],
        );
      } finally {
        corruptionTargetChoices.remove(id);
        request['status'] = 'resolved';
      }
    }
    if (!mounted ||
        targets == null ||
        targets.isEmpty ||
        source != sheetTagAt(schedaCorrente)) {
      return null;
    }
    aggiungiLog(
      '[CORRUZIONE] Il proprietario sceglie i bersagli reali: ${targets.join(', ')}.',
    );
    final redirected = oculumRedirectAttackHits(plan.targetIds, targets);
    return OculumAttackPlan(
      redirected.first,
      plan.choiceId,
      plan.reason,
      additionalTargetIds: redirected.skip(1).toList(),
      element: plan.element,
    );
  }

  void queueCorruptionApplication({
    required String targetTag,
    required int scrollGrade,
    required String sourceTag,
    required String sourceName,
    required int sourceTotal,
    required int sourceLevel,
    String? requestId,
    bool fromMastery = false,
    String? attackRequestId,
    String corruptionKind = 'viola',
    int controlChancePercent = oculumCorruptionMasteryTargetControlPercent,
  }) {
    final index = localSheetIndexForOculumTag(targetTag);
    if (index < 0) return;
    final id =
        requestId ??
        'corruption:$sourceTag:${DateTime.now().microsecondsSinceEpoch}';
    if (onlineCombatRequests.containsKey(id)) return;
    final request = <String, dynamic>{
      'id': id,
      'kind': 'corruption',
      'corruptionKind': corruptionKind,
      'status': 'pending',
      'scope': permissionScope,
      'encounterId': onlineCombatEncounterId,
      'sourceTag': sourceTag,
      'sourceName': sourceName,
      'targetTag': targetTag,
      'targetName': nomeSchedaPersonaggio(index),
      'scrollGrade': scrollGrade,
      'level': sourceLevel,
      'attack': sourceTotal,
      'damage': 0,
      'received': true,
      'fromMastery': fromMastery,
      'attackRequestId': ?attackRequestId,
      'targetControlChancePercent': controlChancePercent.clamp(0, 100),
    };
    onlineCombatRequests[id] = request;
    if (isVentusBodyProtected(schedePersonaggio[index]) ||
        memoryOfSelfBlocksCorruption(request, sheetIndex: index)) {
      completeCorruptionApplication(request);
      return;
    }
    combatLogFor(
      targetTag,
      '[CORRUZIONE] $sourceName tenta il contagio. Puoi scegliere Crepa o Fermezza se il tuo livello è pari o superiore.',
    );
    final targetLevel = index == schedaCorrente
        ? leggiNumero(livelloController)
        : sheetIntValueAt(index, 'livello');
    if (!oculumCanResistCorruption(
      targetLevel: targetLevel,
      sourceLevel: sourceLevel,
    )) {
      completeCorruptionApplication(request);
    }
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
  }

  Future<int?> rollCorruptionResistance(
    Map<String, dynamic> request,
    String choice,
  ) async {
    if (!_onlineCombatFightIsCurrent(request)) return null;
    if (!const {'crepa', 'fermezza'}.contains(choice)) return null;
    final targetLevel = leggiNumero(livelloController);
    final sourceLevel = readIntValue(request['level']);
    if (!oculumCanResistCorruption(
      targetLevel: targetLevel,
      sourceLevel: sourceLevel,
    )) {
      return null;
    }
    final stat = hiddenEyeStats.where((stat) => stat.id == choice).firstOrNull;
    if (stat == null) return null;
    final origin = currentSheetScrollId();
    int? result;
    int? natural;
    request['corruptionImpossibleAttempt'] =
        request['isCorruptionEscape'] == true &&
        oculumCorruptionNeedsCritical(
          difficulty: readIntValue(request['attack']),
          rollBonus: corruptionBestResistanceBonus(request),
        );
    await tiraSottotrattoOcchio(
      stat,
      actionLabel: 'Resistenza alla Corruzione',
      defenseRoll: true,
      opposingTotal: readIntValue(request['attack']),
      logPenalty: oculumCorruptionDefensePenalty(
        targetLevel: targetLevel,
        sourceLevel: sourceLevel,
      ),
      onResolved: (roll, total) {
        natural = roll;
        result = total;
      },
    );
    if (!mounted ||
        currentSheetScrollId() != origin ||
        result == null ||
        !_onlineCombatFightIsCurrent(request)) {
      return null;
    }
    final penalty = oculumCorruptionDefensePenalty(
      targetLevel: targetLevel,
      sourceLevel: sourceLevel,
    );
    final adjusted = result! - penalty;
    request['corruptionDefense'] = adjusted;
    request['corruptionDefenseNatural'] = natural;
    request['corruptionDefenseChoice'] = choice;
    request['corruptionDefensePenalty'] = penalty;
    request['corruptionResisted'] = adjusted >= readIntValue(request['attack']);
    aggiungiLog(
      '[RESISTENZA CORRUZIONE] ${request['corruptionResisted'] == true ? 'Riuscito' : 'Fallito'}: $adjusted contro ${request['attack']}.',
    );
    return adjusted;
  }

  Future<void> defendCorruptionApplication(
    Map<String, dynamic> request,
    String choice,
  ) async {
    final id = '${request['id']}';
    if (request['status'] != 'pending' ||
        request['targetTag'] != sheetTagAt(schedaCorrente) ||
        request['scope'] != permissionScope ||
        request['encounterId'] != onlineCombatEncounterId ||
        !onlineCombatResolving.add(id)) {
      return;
    }
    try {
      if (request['isCorruptionEscape'] != true && _ventusBodyProtectedNow) {
        completeCorruptionApplication(request);
        return;
      }
      if (choice != 'accept' &&
          await rollCorruptionResistance(request, choice) == null) {
        return;
      }
      if (!mounted ||
          request['targetTag'] != sheetTagAt(schedaCorrente) ||
          request['encounterId'] != onlineCombatEncounterId) {
        return;
      }
      if (request['isCorruptionEscape'] == true) {
        completeCorruptionEscape(request);
      } else {
        completeCorruptionApplication(request);
      }
    } finally {
      onlineCombatResolving.remove(id);
    }
  }

  void completeCorruptionApplication(Map<String, dynamic> request) {
    if (request['status'] != 'pending') return;
    final targetTag = '${request['targetTag']}';
    final index = localSheetIndexForOculumTag(targetTag);
    if (index < 0) return;
    final sheet = schedePersonaggio[index];
    final blockedByMemory = memoryOfSelfBlocksCorruption(
      request,
      sheetIndex: index,
    );
    final tokens = realtimeService?.isConnected == true
        ? onlineCombatTokens()
        : masterInitiativeTokens;
    final token = tokens
        .where(
          (token) =>
              onlineCombatTokenTag(token) == targetTag ||
              '${token['sheetTag'] ?? token['id']}' == targetTag,
        )
        .firstOrNull;
    final blockedByCores = isVentusBodyProtected(sheet);
    final blocked = blockedByMemory || blockedByCores;
    final chance = blocked
        ? 0
        : oculumCorruptionChanceAfterResistance(
            chancePercent: request['fromMastery'] == true
                ? 100
                : oculumCorruptionScrollChance(
                    scrollGrade: readIntValue(request['scrollGrade']),
                    targetGrade: readIntValue(
                      token?['grade'],
                      fallback: sheetIntValueAt(index, 'grado'),
                    ),
                  ),
            resistancePercent: index == schedaCorrente
                ? currentCorruptionResistancePercent()
                : oculumCorruptionResistanceInSheet(sheet),
          );
    final roll = blocked ? 0 : Random.secure().nextInt(100) + 1;
    var infected =
        !blocked && request['corruptionResisted'] != true && roll <= chance;
    request.addAll({
      'phase': 'result',
      'status': 'resolved',
      'infected': infected,
      'roll': roll,
      'chancePercent': chance,
      'corruptorTag': request['sourceTag'],
      if (blockedByMemory) 'blockedByMemoryOfSelf': true,
    });
    if (infected) {
      if (index == schedaCorrente) {
        infected = applyCondition(
          'corruzione',
          source: '${request['sourceName']}',
          metadata: corruptionInfectionMetadata(request, index),
        );
        if (infected) salvaSchedaCorrenteInMemoria();
      } else {
        _writeCorruptionConditionToSheet(
          sheet,
          corruptorTag: '${request['sourceTag']}',
          chancePercent: chance,
          sourceName: '${request['sourceName']}',
          controlChancePercent: readIntValue(
            request['targetControlChancePercent'],
            fallback: oculumCorruptionMasteryTargetControlPercent,
          ),
          metadata: corruptionInfectionMetadata(request, index),
        );
      }
      request['infected'] = infected;
    }
    if (infected) {
      final masterToken = masterInitiativeTokens
          .where((token) => publicInitiativeSourceTag(token) == targetTag)
          .firstOrNull;
      if (masterToken != null) {
        masterToken['corruptedByTag'] = request['sourceTag'];
        masterToken['targetControlChancePercent'] = readIntValue(
          request['targetControlChancePercent'],
          fallback: oculumCorruptionMasteryTargetControlPercent,
        ).clamp(0, 100);
      }
      sendRealtimeMasterVisibleTokenAt(index);
      sendRealtimeInitiativeSnapshotIfPublished();
    }
    final message = blockedByCores
        ? '[VENTUS] La Corruzione non raggiunge il corpo intangibile.'
        : blockedByMemory
        ? '[CORRUZIONE] ${request['targetName']}: $memoryOfSelfRedCorruptionMessage'
        : request['corruptionResisted'] == true
        ? '[CORRUZIONE] ${request['targetName']} resiste con ${request['corruptionDefenseChoice']} ${request['corruptionDefense']} contro ${request['attack']}.'
        : '[CORRUZIONE] ${request['targetName']}: d100 $roll / $chance% · ${infected ? 'infettato' : 'resiste'}.';
    combatLogFor(targetTag, message);
    if ('${request['sourceTag']}' != targetTag) {
      combatLogFor('${request['sourceTag']}', message);
    }
    if (realtimeService?.isConnected == true) {
      unawaited(
        realtimeService!.sendCombatEvent(
          'corruption_apply',
          permissionEnvelope(request),
        ),
      );
    }
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
  }

  Future<bool> offerCorruptionResistance(Map<String, dynamic> request) async {
    if (!_onlineCombatFightIsCurrent(request)) return true;
    if (request.containsKey('corruptionResisted')) {
      return request['corruptionResisted'] == true;
    }
    if (!oculumCanResistCorruption(
      targetLevel: leggiNumero(livelloController),
      sourceLevel: readIntValue(request['level']),
    )) {
      return false;
    }
    final tag = sheetTagAt(schedaCorrente);
    final penalty = oculumCorruptionDefensePenalty(
      targetLevel: leggiNumero(livelloController),
      sourceLevel: readIntValue(request['level']),
    );
    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => PopScope(
        canPop: false,
        child: SimpleDialog(
          title: Text('Resisti alla Corruzione · DT ${request['attack']}'),
          children: [
            for (final id in ['crepa', 'fermezza'])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, id),
                child: Text(
                  '${id == 'crepa' ? 'Crepa' : 'Fermezza'}${penalty > 0 ? ' −3 · livello pari' : ''}',
                ),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, 'accept'),
              child: const Text('Non tentare · applica la resistenza passiva'),
            ),
          ],
        ),
      ),
    );
    if (!mounted ||
        tag != sheetTagAt(schedaCorrente) ||
        !_onlineCombatFightIsCurrent(request)) {
      return true;
    }
    if (choice == null) return true;
    if (choice == 'accept') {
      request['corruptionResisted'] = false;
      return false;
    }
    if (await rollCorruptionResistance(request, choice) == null) return true;
    return request['corruptionResisted'] == true;
  }

  Widget corruptionApplicationPanel(Map<String, dynamic> request) {
    final canRoll = oculumCanResistCorruption(
      targetLevel: leggiNumero(livelloController),
      sourceLevel: readIntValue(request['level']),
    );
    final penalty = oculumCorruptionDefensePenalty(
      targetLevel: leggiNumero(livelloController),
      sourceLevel: readIntValue(request['level']),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${request['sourceName']} → ${request['targetName']} · Corruzione · DT ${request['attack']}',
          ),
          Text(
            canRoll
                ? 'Resisti con Crepa o Fermezza${penalty > 0 ? ' (−3 a livello pari)' : ''}. Il primo tiro è gratuito.'
                : 'Livello inferiore alla fonte: si applica la resistenza percentuale.',
          ),
          Wrap(
            spacing: 8,
            children: [
              if (canRoll)
                for (final entry in {
                  'crepa': 'Crepa',
                  'fermezza': 'Fermezza',
                }.entries)
                  OutlinedButton(
                    onPressed:
                        onlineCombatResolving.contains('${request['id']}')
                        ? null
                        : () => defendCorruptionApplication(request, entry.key),
                    child: Text('${entry.value}${penalty > 0 ? ' −3' : ''}'),
                  ),
              TextButton(
                onPressed: onlineCombatResolving.contains('${request['id']}')
                    ? null
                    : () => defendCorruptionApplication(request, 'accept'),
                child: const Text('Applica solo resistenza passiva'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> manualPartyHealing({
    String? targetTag,
    String? targetName,
    bool Function()? stillValid,
  }) async {
    final origin = currentSheetScrollId();
    var enteredAmount = '';
    final amount = await showDialog<int>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(
          targetTag == null
              ? 'Cura · valore concordato con il Master'
              : 'Cura · $targetName',
        ),
        content: TextField(
          onChanged: (value) => enteredAmount = value,
          autofocus: targetTag != null,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Vita da recuperare',
            helperText: targetTag == null
                ? null
                : 'Valore concordato con il Master',
            helperMaxLines: 2,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(enteredAmount);
              if (value != null && value > 0 && value <= 1000000) {
                Navigator.pop(dialog, value);
              }
            },
            child: Text(
              targetTag == null ? 'Scegli destinatario' : 'Conferma cura',
            ),
          ),
        ],
      ),
    );
    if (!mounted || amount == null || currentSheetScrollId() != origin) return;
    if (stillValid?.call() == false) return;
    final heal = <String, dynamic>{
      'type': 'pending_target',
      'source': 'Cura concordata',
      'effect': OculumStructuredEffect(
        type: 'cura',
        resource: 'vita',
        recipient: 'alleato',
        valueExpression: '$amount',
        duration: '0',
      ).toJson(),
    };
    if (targetTag == null) {
      activeStructuredEffects.add(heal);
      await deliverPendingSupport();
    } else {
      // The map action must never redirect other pending skills.
      await deliverPendingSupport(selectedTags: [targetTag], directHeal: heal);
    }
  }

  Future<Map<String, dynamic>?> chooseHelpTarget({String? sourceTag}) async {
    final own = sourceTag ?? sheetTagAt(schedaCorrente);
    final online = realtimeService?.isConnected == true;
    final candidates = online
        ? onlineCombatTokens()
              .where(
                (t) =>
                    onlineCombatTokenTag(t) != own &&
                    !const {'dead', 'fled', 'expired'}.contains(t['status']),
              )
              .toList()
        : [
            for (var i = 0; i < schedePersonaggio.length; i++)
              if (sheetTagAt(i) != own &&
                  schedePersonaggio[i]['realtimeSharedSheet'] != true)
                {'sheetTag': sheetTagAt(i), 'name': nomeSchedaPersonaggio(i)},
          ];
    if (candidates.isEmpty) return null;
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Chi vuoi aiutare?'),
        children: [
          for (final token in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, token),
              child: Text('${token['name'] ?? '???'}'),
            ),
        ],
      ),
    );
  }

  Color combatTargetColor(Map<String, dynamic> token) =>
      combatParticipantSideColor(token);

  Future<void> deliverPendingSupport({
    Map<String, dynamic>? directHeal,
    int minimum = 1,
    int maximum = 1,
    List<String>? selectedTags,
    bool excludeSelf = false,
    String? sourcePrefix,
  }) async {
    final origin = currentSheetScrollId();
    final pending = (directHeal == null ? activeStructuredEffects : [directHeal])
        .where(
          (e) =>
              e['type'] == 'pending_target' &&
              e['effect'] is Map &&
              (e['effect'] as Map)['recipient'] == 'alleato' &&
              (sourcePrefix == null ||
                  '${e['source'] ?? ''}'.startsWith(sourcePrefix)),
        )
        .toList();
    if (pending.isEmpty) {
      return;
    }
    final online = realtimeService?.isConnected == true;
    final encounter = onlineCombatEncounterId;
    final own = sheetTagAt(schedaCorrente);
    final candidates = online
        ? onlineCombatTokens()
              .where(
                (t) => outsideFight
                    ? onlineCombatTokenTag(t) == own
                    : !const {'dead', 'fled', 'expired'}.contains(t['status']),
              )
              .toList()
        : <Map<String, dynamic>>[
            for (var i = 0; i < schedePersonaggio.length; i++)
              if (schedePersonaggio[i]['realtimeSharedSheet'] != true)
                {
                  'sheetTag': sheetTagAt(i),
                  'name': nomeSchedaPersonaggio(i),
                  'side': 'ally',
                },
          ];
    if (!candidates.any((t) => onlineCombatTokenTag(t) == own)) {
      return;
    }
    final medicine = pending.any(
      (effect) => '${effect['source'] ?? ''}'.startsWith('Medicina'),
    );
    final selectable = candidates.where((token) {
      final tag = onlineCombatTokenTag(token);
      if (outsideFight && tag != own) return false;
      if (excludeSelf && tag == own) return false;
      final index = localSheetIndexForOculumTag(tag);
      final robot =
          isMeccanioBookId('${token['monsterBookId'] ?? ''}') ||
          index >= 0 &&
              isMeccanioBookId(
                '${schedePersonaggio[index]['monsterBookSourceId'] ?? ''}',
              );
      return !medicine || !robot;
    }).toList();
    if (selectable.isEmpty) return;
    final counts = <String, int>{};
    final selected =
        selectedTags ??
        await showDialog<List<String>>(
          context: context,
          builder: (dialog) => StatefulBuilder(
            builder: (context, update) {
              final count = counts.values.fold<int>(0, (a, b) => a + b);
              return AlertDialog(
                title: const Text('Supporto · scegli i destinatari'),
                content: SizedBox(
                  width: 480,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * .6,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Selezionati $count · da $minimum a $maximum. I destinatari mancanti saranno scelti tra quelli segnati.',
                          ),
                          for (final token in selectable)
                            Builder(
                              builder: (_) {
                                final tag = onlineCombatTokenTag(token);
                                final n = counts[tag] ?? 0;
                                return ListTile(
                                  leading: Icon(
                                    Icons.person_outline,
                                    color: combatTargetColor(token),
                                  ),
                                  title: Text(
                                    tag == own
                                        ? 'Se stessi'
                                        : faunaTargetName(token),
                                  ),
                                  subtitle: n > 0
                                      ? Text('Applicazioni: $n')
                                      : null,
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Rimuovi destinatario',
                                        onPressed: n == 0
                                            ? null
                                            : () => update(() {
                                                if (n == 1) {
                                                  counts.remove(tag);
                                                } else {
                                                  counts[tag] = n - 1;
                                                }
                                              }),
                                        icon: const Icon(Icons.remove),
                                      ),
                                      IconButton(
                                        tooltip: 'Aggiungi destinatario',
                                        onPressed: count >= maximum
                                            ? null
                                            : () => update(
                                                () => counts[tag] = n + 1,
                                              ),
                                        icon: const Icon(Icons.add),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('Annulla'),
                  ),
                  FilledButton(
                    onPressed: count == 0
                        ? null
                        : () {
                            final result = [
                              for (final e in counts.entries)
                                for (var i = 0; i < e.value; i++) e.key,
                            ];
                            final keys = counts.keys.toList();
                            final random = Random();
                            while (result.length < minimum) {
                              result.add(keys[random.nextInt(keys.length)]);
                            }
                            Navigator.pop(dialog, result);
                          },
                    child: const Text('Applica supporto'),
                  ),
                ],
              );
            },
          ),
        );
    if (!mounted ||
        selected == null ||
        selected.length < minimum ||
        selected.length > maximum ||
        currentSheetScrollId() != origin ||
        online && encounter != onlineCombatEncounterId) {
      return;
    }
    final valid = selectable.map(onlineCombatTokenTag).toSet();
    if (selected.any(
      (tag) => !valid.contains(tag) || (excludeSelf && tag == own),
    )) {
      return;
    }
    final effects = [
      for (final e in pending) Map<String, dynamic>.from(e['effect'] as Map),
    ];
    final group = 'support:$own:${DateTime.now().microsecondsSinceEpoch}';
    activeStructuredEffects.removeWhere((e) => pending.contains(e));
    for (var hit = 0; hit < selected.length; hit++) {
      final tag = selected[hit];
      final target = candidates.firstWhere(
        (t) => onlineCombatTokenTag(t) == tag,
      );
      if (online) {
        final request = <String, dynamic>{
          'id': '$group:$hit',
          'kind': 'help',
          'helpMode': 'effects',
          'helpBonus': 0,
          'effects': effects,
          'status': 'pending',
          'scope': permissionScope,
          'encounterId': encounter,
          'sourceTag': own,
          'sourceName': realtimeDisplayName(),
          'targetTag': tag,
          'targetName': '${target['name'] ?? '???'}',
        };
        _rememberGenericHelpFightInstances(request);
        attachPendingCombatTurnResources(request);
        onlineCombatRequests['${request['id']}'] = request;
        receiveCombatHelp(permissionEnvelope(request));
        await realtimeService?.sendCombatEvent(
          'combat_help',
          permissionEnvelope(request),
        );
      } else {
        final index = localSheetIndexForOculumTag(tag);
        if (index < 0) {
          continue;
        }
        for (final effect in effects) {
          final temporary = <String, dynamic>{
            'effect': effect,
            'source': 'Supporto',
            'type': 'pending_target',
          };
          activeStructuredEffects.add(temporary);
          await applyPendingTargetEffectLocally(
            temporary,
            selectedIndex: index,
          );
          if (!mounted || currentSheetScrollId() != origin) return;
        }
      }
      aggiungiLog('[SUPPORTO] ${target['name'] ?? tag}: effetti inviati.');
    }
    programmaSalvataggio();
    if (mounted) setState(() {});
  }

  int consumeCombatHelp({int? sheetIndex}) {
    final index = sheetIndex ?? schedaCorrente;
    if (index < 0 || index >= schedePersonaggio.length) {
      return 0;
    }
    final sheet = schedePersonaggio[index];
    final passiveBonus = _marionettistaPendingHelp(index);
    final contributions =
        (sheet['combatHelpPendingContributions'] as List? ?? const [])
            .whereType<Map>();
    final sources = (sheet['combatHelpPendingSources'] as List? ?? const []);
    var bonus =
        readIntValue(sheet['combatHelpPending']).clamp(-1000000, 1000000) +
        passiveBonus;
    sheet['combatHelpPending'] = 0;
    sheet['combatHelpLastContributions'] = [
      for (final raw in contributions) Map<String, dynamic>.from(raw),
    ];
    sheet['combatHelpPendingContributions'] = <Map<String, dynamic>>[];
    sheet['combatHelpLastSources'] = sources.map((v) => '$v').toList();
    sheet['combatHelpPendingSources'] = <String>[];
    final gratitudeEffects =
        (sheetIndex == null
                ? activeStructuredEffects
                : const <Map<String, dynamic>>[])
            .where(
              (effect) =>
                  effect['mode'] == 'prossima_azione' &&
                  normalizedStructuredTarget('${effect['target'] ?? ''}') ==
                      'tiro_globale' &&
                  ('${effect['source'] ?? ''}'.startsWith(
                        'Reazione Fulminea',
                      ) ||
                      '${effect['effectId'] ?? ''}'.startsWith(
                        'gratitudine_next_action_',
                      )),
            )
            .toList();
    for (final effect in gratitudeEffects) {
      bonus += readIntValue(effect['value']);
    }
    if (gratitudeEffects.isNotEmpty) {
      activeStructuredEffects.removeWhere(gratitudeEffects.contains);
      invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
    }
    if (bonus != 0 || passiveBonus > 0) {
      combatLogFor(
        sheetTagAt(index),
        '[AIUTO CONSUMATO] ${bonus >= 0 ? '+' : ''}$bonus al tiro.'
        '${passiveBonus > 0 ? ' Legame di Necthrall +$passiveBonus.' : ''}',
      );
    }
    if (bonus != 0 ||
        contributions.isNotEmpty ||
        sources.isNotEmpty ||
        gratitudeEffects.isNotEmpty) {
      programmaSalvataggio();
    }
    return bonus;
  }

  void applySupportToOwnedSheet(
    int index,
    List<OculumStructuredEffect> effects,
    String source, {
    Map<String, dynamic>? rewardRequest,
  }) {
    final original = schedaCorrente;
    final switching = index != original;
    salvaSchedaCorrenteInMemoria();
    final global = catturaImpostazioniGlobali();
    try {
      if (switching) {
        schedaCorrente = index;
        caricaStatoDaJson(schedePersonaggio[index]);
        ripristinaImpostazioniGlobali(global);
        selectSharedEncounterForCurrentSheet();
      }
      for (final message in applyStructuredEffectsOnActivation(
        effects,
        source: source,
        applyFusionBonus: false,
        rewardRequest: rewardRequest,
      )) {
        aggiungiLog('[SUPPORTO RICEVUTO] $message');
      }
      salvaSchedaCorrenteInMemoria();
    } finally {
      if (switching) {
        schedaCorrente = original;
        caricaStatoDaJson(schedePersonaggio[original]);
        ripristinaImpostazioniGlobali(global);
      }
    }
    sendRealtimeSheetToStaffAt(index, force: true, ensureMasterReceipt: true);
    syncSharedSheetToMasterEncounters(index);
  }

  // Every mode that falls through to ordinary Help must pass the same
  // restart guard, including older bonus packets with a non-empty mode.
  bool _isGenericCombatHelp(Map<String, dynamic> payload) => !const {
    _elementalSphereIceHelpMode,
    _bunnysHelpMode,
    _stat35ResGroupHealMode,
    'reward_receipt',
    'turn_resource',
  }.contains(payload['helpMode']);

  void _rememberGenericHelpFightInstances(Map<String, dynamic> request) {
    // Tokens can stay on the board after combat. Do not bind new support
    // to their finished Fight, or erase stamps from delayed packets.
    if (referenceTurnEncounter()['combatEnded'] == true) return;
    _rememberOnlineCombatFightInstances(request);
  }

  bool _genericCombatHelpFightIsCurrent(Map<String, dynamic> payload) {
    bool closed(Map<String, dynamic> request) =>
        request['closedForFightRestart'] == true ||
        const {'closed', 'cancelled'}.contains(request['status']);
    if (closed(payload) || !_onlineCombatFightIsCurrent(payload)) return false;
    // A stamped support must never land on pre-Fight tokens or on a board
    // whose Fight has ended. Unstamped legacy support still works outside it.
    final targetFight = '${payload['targetFightInstance'] ?? ''}';
    if ((targetFight.isNotEmpty ||
            '${payload['sourceFightInstance'] ?? ''}'.isNotEmpty) &&
        referenceTurnEncounter()['combatEnded'] == true) {
      return false;
    }
    if (targetFight.isNotEmpty &&
        !(_onlineCombatFightTokens(payload) ?? const []).any(
          (token) =>
              onlineCombatTokenTag(token) == payload['targetTag'] &&
              '${token['fightInstanceId'] ?? ''}' == targetFight,
        )) {
      return false;
    }
    final existing = onlineCombatRequests['${payload['id'] ?? ''}'];
    return existing == null ||
        !closed(existing) && _onlineCombatFightIsCurrent(existing);
  }

  // A direct heal can reach the player before the Master's initiative update.
  // Retry only the original outbound packet: the receiving client must never
  // guess the order of opaque Fight IDs or queue untrusted inbound effects.
  Future<void> _sendDirectHelp(Map<String, dynamic> packet) async {
    final service = realtimeService;
    if (service == null) return;
    final id = packet['id'] as String;
    if (service.isConnected &&
        '${packet['targetFightInstance'] ?? ''}'.isNotEmpty) {
      if (_pendingDirectHelps.containsKey(id)) return;
      if (_pendingDirectHelps.length >= 32) {
        _pendingDirectHelps.remove(_pendingDirectHelps.keys.first);
      }
      final pending = _PendingDirectHelp(service, packet);
      _pendingDirectHelps[id] = pending;
      return pending.send(service);
    }
    await service.sendCombatEvent('combat_help', packet);
  }

  void _retryDirectHelps() {
    for (final id in _pendingDirectHelps.keys.toList()) {
      final pending = _pendingDirectHelps[id];
      if (pending == null) continue;
      final service = realtimeService;
      final packet = pending.packet;
      if (!mounted ||
          service == null ||
          !service.isConnected ||
          pending.session != service.roomSessionId ||
          pending.account != service.authenticatedUserId ||
          pending.age.elapsed >= const Duration(seconds: 45) ||
          pending.retries >= 6 ||
          packet['scope'] != permissionScope ||
          packet['senderRole'] != realtimeLocalRole()) {
        _pendingDirectHelps.remove(id);
        continue;
      }
      if (pending.inFlight ||
          packet['encounterId'] != onlineCombatEncounterId ||
          packet['sourceTag'] != sheetTagAt(schedaCorrente)) {
        continue;
      }
      if (!_genericCombatHelpFightIsCurrent(packet)) {
        _pendingDirectHelps.remove(id);
        continue;
      }
      pending.retries++;
      // Slow acknowledgements must not block attack or defense dispatch.
      unawaited(pending.send(service));
    }
  }

  void receiveCombatHelp(Map<String, dynamic> payload) {
    if (payload['helpMode'] == _elementalSphereIceHelpMode) {
      receiveElementalSphereIceAlly(payload);
      return;
    }
    if (payload['helpMode'] == _bunnysHelpMode) {
      receiveBunnysHeal(payload);
      return;
    }
    if (payload['helpMode'] == _stat35ResGroupHealMode) {
      receiveStat35ResGroupHeal(payload);
      return;
    }
    if (payload['helpMode'] == 'reward_receipt') {
      receiveRewardSupportReceipt(payload);
      return;
    }
    if (payload['helpMode'] == 'turn_resource' ||
        !validPermissionSender(payload) ||
        !_genericCombatHelpFightIsCurrent(payload) ||
        payload['encounterId'] != onlineCombatEncounterId) {
      return;
    }
    final tags = onlineCombatTokens().map(onlineCombatTokenTag).toSet();
    final id = '${payload['id'] ?? ''}';
    final source = '${payload['sourceTag'] ?? ''}',
        target = '${payload['targetTag'] ?? ''}';
    if (id.isEmpty ||
        id.length > 160 ||
        (payload['senderTag'] != source &&
            !const {'master', 'coMaster'}.contains(payload['senderRole'])) ||
        (source == target && payload['helpMode'] != 'effects') ||
        !tags.contains(source) ||
        !tags.contains(target)) {
      return;
    }
    final bonus = readIntValue(payload['helpBonus']).clamp(-1000000, 1000000);
    if (payload['helpMode'] != 'effects') {
      recordEscapeHelp(target, source, bonus);
    }
    if (!controlsOnlineCombatSheet(target)) {
      // The Master retains the original frozen support packet to validate the
      // recipient's later receipt. This never applies effects to a remote copy.
      if (realtimeIsMasterRole &&
          payload['helpMode'] == 'effects' &&
          payload['effects'] is List &&
          (payload['effects'] as List).length <= 30) {
        onlineCombatRequests.putIfAbsent(
          id,
          () => {
            ...payload,
            'kind': 'help',
            'status': 'resolved',
            'received': false,
          },
        );
      }
      return;
    }
    final existing = onlineCombatRequests[id];
    if (existing?['received'] == true) {
      unawaited(sendCombatAcknowledgement(existing!, 'help'));
      return;
    }
    if (payload['helpMode'] == 'effects') {
      if (payload['effects'] is! List) {
        return;
      }
      final effects = (payload['effects'] as List)
          .whereType<Map>()
          .take(30)
          .map(
            (raw) =>
                OculumStructuredEffect.fromJson(Map<String, dynamic>.from(raw))
                  ..recipient = 'se_stesso',
          )
          .toList();
      // Only frozen numeric formulas are accepted; do not roll or reevaluate caster stats.
      if (effects.any(
        (e) =>
            num.tryParse(e.valueExpression) == null ||
            e.diceExpression.isNotEmpty ||
            int.tryParse(e.duration) == null,
      )) {
        return;
      }
      onlineCombatRequests[id] = {
        ...payload,
        'kind': 'help',
        'received': true,
        'status': 'resolved',
      };
      applySupportToOwnedSheet(
        localSheetIndexForOculumTag(target),
        effects,
        '${payload['sourceName']} · supporto $id',
        rewardRequest: onlineCombatRequests[id],
      );
      unawaited(sendCombatAcknowledgement(onlineCombatRequests[id]!, 'help'));
      programmaSalvataggio();
      if (mounted) setState(() {});
      return;
    }
    final index = localSheetIndexForOculumTag(target);
    if (index < 0) return;
    recordMeccanioHelp(
      target,
      '${payload['sourceTag']}',
      readIntValue(payload['helperHp']),
      readIntValue(payload['helperMaxHp'], fallback: 1),
    );
    onlineCombatRequests[id] = {
      ...payload,
      'kind': 'help',
      'status': 'resolved',
      'received': true,
    };
    schedePersonaggio[index]['combatHelpPendingSources'] = {
      ...(schedePersonaggio[index]['combatHelpPendingSources'] as List? ?? []),
      '${payload['sourceTag']}',
    }.toList();
    schedePersonaggio[index]['combatHelpPendingContributions'] = [
      ...(schedePersonaggio[index]['combatHelpPendingContributions'] as List? ??
          const []),
      {'id': id, 'sourceTag': source, 'bonus': bonus},
    ];
    schedePersonaggio[index]['combatHelpPending'] =
        readIntValue(
          schedePersonaggio[index]['combatHelpPending'],
        ).clamp(-1000000, 1000000) +
        bonus;
    combatLogFor(
      target,
      '[AIUTA COMPAGNO] ${payload['sourceName']} aiuta ${payload['targetName']}: ${bonus >= 0 ? '+' : ''}$bonus al prossimo tiro.',
    );
    unawaited(sendCombatAcknowledgement(onlineCombatRequests[id]!, 'help'));
    programmaSalvataggio();
    if (mounted) setState(() {});
  }

  void receiveCorruptionApplication(Map<String, dynamic> payload) {
    if (!validPermissionSender(payload) ||
        payload['encounterId'] != onlineCombatEncounterId) {
      return;
    }
    final phase = '${payload['phase'] ?? 'request'}';
    if (phase == 'result') {
      if (!validPermissionSender(payload, staff: true)) return;
      var ownRequest = onlineCombatRequests['${payload['id']}'];
      if (ownRequest == null && payload['fromMastery'] == true) {
        final parent = onlineCombatRequests['${payload['attackRequestId']}'];
        if (parent != null &&
            parent['sourceTag'] == payload['sourceTag'] &&
            parent['targetTag'] == payload['targetTag'] &&
            payload['id'] == 'mastery:${parent['id']}' &&
            (parent['effects'] as List? ?? const []).whereType<Map>().any(
              (effect) =>
                  effect['appliedState'] == 'corruzione' &&
                  '${effect['resource']}'.startsWith('corruption_mastery:'),
            )) {
          ownRequest = <String, dynamic>{
            ...parent,
            'id': payload['id'],
            'kind': 'corruption',
            'status': 'pending',
          };
          onlineCombatRequests['${payload['id']}'] = ownRequest;
        }
      }
      if (ownRequest == null ||
          ownRequest['sourceTag'] != payload['corruptorTag'] ||
          ownRequest['targetTag'] != payload['targetTag'] ||
          ownRequest['status'] == 'resolved') {
        return;
      }
      ownRequest.addAll({...payload, 'status': 'resolved'});
      if (realtimeIsMasterRole ||
          '${payload['corruptorTag'] ?? ''}' != sheetTagAt(schedaCorrente)) {
        return;
      }
      final targetName = '${payload['targetName'] ?? payload['targetTag']}';
      final roll = readIntValue(payload['roll']);
      final chance = readIntValue(payload['chancePercent']);
      combatLogFor(
        '${payload['corruptorTag']}',
        payload['blockedByMemoryOfSelf'] == true
            ? '[CORRUZIONE] $targetName: $memoryOfSelfRedCorruptionMessage'
            : payload['corruptionResisted'] == true
            ? '[CORRUZIONE] $targetName resiste con ${payload['corruptionDefenseChoice']} ${payload['corruptionDefense']} contro ${payload['attack']}.'
            : payload['infected'] == true
            ? '[CORRUZIONE] $targetName infettato: d100 $roll ≤ $chance%.'
            : '[CORRUZIONE] $targetName resiste: d100 $roll > $chance%.',
      );
      return;
    }
    if (!realtimeIsMasterRole || phase != 'request') return;
    final senderTag = '${payload['senderTag'] ?? ''}';
    final corruptorTag = '${payload['sourceTag'] ?? ''}';
    final targetTag = '${payload['targetTag'] ?? ''}';
    final requestId = '${payload['id'] ?? ''}';
    if (senderTag != corruptorTag ||
        requestId.isEmpty ||
        requestId.length > 160 ||
        targetTag.isEmpty) {
      return;
    }
    final existing = onlineCombatRequests[requestId];
    if (existing != null) {
      if (existing['sourceTag'] == corruptorTag &&
          existing['targetTag'] == targetTag &&
          existing['status'] == 'resolved') {
        unawaited(
          realtimeService?.sendCombatEvent(
            'corruption_apply',
            permissionEnvelope(existing),
          ),
        );
      }
      return;
    }
    final tokens = onlineCombatTokens();
    final sourceToken = tokens
        .where((token) => onlineCombatTokenTag(token) == corruptorTag)
        .firstOrNull;
    final targetToken = tokens
        .where((token) => onlineCombatTokenTag(token) == targetTag)
        .firstOrNull;
    if (sourceToken == null ||
        targetToken == null ||
        targetToken['side'] == sourceToken['side'] ||
        const {'dead', 'fled', 'expired'}.contains(targetToken['status'])) {
      return;
    }
    // Mastery is generated by the defender from a resolved attack, never by
    // sending a scroll request with a client-supplied hit counter.
    if (payload['fromMastery'] == true) return;
    final targetIndex = localSheetIndexForOculumTag(targetTag);
    if (targetIndex < 0) return;
    if (!_applyIncomingCombatTurnResources('corruption_apply', payload)) return;
    queueCorruptionApplication(
      targetTag: targetTag,
      scrollGrade: readIntValue(payload['scrollGrade']).clamp(0, 12),
      sourceTag: corruptorTag,
      sourceName: '${payload['sourceName'] ?? 'Pergamena Nera'}',
      sourceTotal: readIntValue(payload['attack']),
      sourceLevel: readIntValue(sourceToken['level']),
      requestId: requestId,
    );
    if (mounted) setState(() {});
  }

  Future<void> deliverCombatHelp(
    Map<String, dynamic> target,
    int bonus, {
    String? sourceTag,
    String? sourceName,
  }) async {
    final helperTag = sourceTag ?? sheetTagAt(schedaCorrente);
    final helperName = sourceName ?? realtimeDisplayName();
    final tag = onlineCombatTokenTag(target);
    final name = '${target['name'] ?? '???'}';
    if (outsideFight && tag != helperTag || !escapeMayHelp(helperTag, tag)) {
      aggiungiLog(
        '[AIUTO] Fuori fight puoi agire su di te; per aiutare contro un rientro furtivo devi percepire chi rientra. I membri Fato del party si percepiscono sempre.',
      );
      return;
    }
    recordEscapeHelp(tag, helperTag, bonus);
    recordMeccanioHelp(tag, helperTag, hpCorrenti(), maxHp());
    aggiungiLog(
      '[AIUTA COMPAGNO] $helperName → $name: ${bonus >= 0 ? '+' : ''}$bonus al prossimo tiro.',
    );
    if (realtimeService?.isConnected == true) {
      final request = <String, dynamic>{
        'id': 'help:$helperTag:${DateTime.now().microsecondsSinceEpoch}',
        'kind': 'help',
        'status': 'pending',
        'scope': permissionScope,
        'encounterId': onlineCombatEncounterId,
        'sourceTag': helperTag,
        'sourceName': helperName,
        'targetTag': tag,
        'targetName': name,
        'helpBonus': bonus.clamp(-1000000, 1000000),
        'helperHp': hpCorrenti(),
        'helperMaxHp': maxHp(),
      };
      _rememberGenericHelpFightInstances(request);
      attachPendingCombatTurnResources(request);
      onlineCombatRequests['${request['id']}'] = request;
      receiveCombatHelp(permissionEnvelope(request));
      await realtimeService?.sendCombatEvent(
        'combat_help',
        permissionEnvelope(request),
      );
    } else {
      final index = localSheetIndexForOculumTag(tag);
      if (index >= 0) {
        schedePersonaggio[index]['combatHelpPendingContributions'] = [
          ...(schedePersonaggio[index]['combatHelpPendingContributions']
                  as List? ??
              const []),
          {
            'id': 'help:$helperTag:${DateTime.now().microsecondsSinceEpoch}',
            'sourceTag': helperTag,
            'bonus': bonus.clamp(-1000000, 1000000),
          },
        ];
        schedePersonaggio[index]['combatHelpPendingSources'] = {
          ...(schedePersonaggio[index]['combatHelpPendingSources'] as List? ??
              []),
          helperTag,
        }.toList();
        schedePersonaggio[index]['combatHelpPending'] =
            readIntValue(
              schedePersonaggio[index]['combatHelpPending'],
            ).clamp(-1000000, 1000000) +
            bonus.clamp(-1000000, 1000000);
        combatLogFor(
          tag,
          '[AIUTA COMPAGNO] $helperName: ${bonus >= 0 ? '+' : ''}$bonus al prossimo tiro.',
        );
      }
    }
    programmaSalvataggio();
  }

  String combatDamageReceiptLog(
    Map<String, dynamic> request,
    OculumAttackOutcome outcome,
  ) {
    if (request['goblinGuardianIntercepted'] != null) {
      return '[GUARDIA REALE] Il colpo destinato a ${request['targetName'] ?? 'Re Goblin'} è stato intercettato.';
    }
    final receipt = request['damageReceipt'];
    final display = request['damageDisplayImpact'];
    final source = request['sourceName'] ?? t('Attaccante', 'Attacker');
    final target = request['targetName'] ?? t('Bersaglio', 'Target');
    return combatImpactLog(
      '[DANNO RISOLTO] $source → $target'
      '${request['focusSupportId'] != null ? t(' · Superiorità numerica', ' · Numerical advantage') : ''}',
      receipt is Map
          ? _CombatLogImpact.fromReceipt(
              receipt,
              display: display is Map ? display : null,
            )
          : const _CombatLogImpact(),
      empty:
          outcome == OculumAttackOutcome.avoided &&
              readIntValue(request['minimumDamageBeforeProtections']) <= 0
          ? t('Colpo evitato', 'Hit avoided')
          : null,
    );
  }

  String get onlineCombatEncounterId =>
      realtimeService?.isConnected != true || realtimeIsMasterRole
      ? '${referenceTurnEncounter()['encounterId'] ?? selectedMasterInitiativeGroupId}'
      : '${referenceTurnEncounter()['encounterId'] ?? ''}';

  bool get localTurnCombat =>
      (realtimeService?.isConnected != true &&
          _usesLocalMasterInitiative &&
          masterInitiativeTokens.isNotEmpty) ||
      localMeccanioCombat;

  List<Map<String, dynamic>> onlineCombatTokens() {
    if (realtimeService?.isConnected != true) {
      if (!localTurnCombat) return [];
      return ((referenceTurnEncounter()['tokens'] as List?) ?? const [])
          .whereType<Map>()
          .map((t) => Map<String, dynamic>.from(t))
          .toList();
    }
    final raw = referenceTurnEncounter()['tokens'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((t) => Map<String, dynamic>.from(t))
        .toList();
  }

  String onlineCombatTokenTag(Map<String, dynamic> token) =>
      realtimeIsMasterRole || localTurnCombat
      ? publicInitiativeSourceTag(token)
      : '${token['sheetTag'] ?? token['id'] ?? ''}';

  bool combatTokenMatchesSheet(Map<String, dynamic> token, String tag) =>
      oculumSameSheetIdentity(publicInitiativeSourceTag(token), tag) ||
      oculumSameSheetIdentity(token['sheetTag'] ?? token['id'], tag);

  ({bool friendly, bool resisted}) _friendlyFireFor(
    Map<String, dynamic> request,
  ) {
    final sourceTag = '${request['sourceTag'] ?? ''}';
    final targetTag = '${request['targetTag'] ?? ''}';
    if (sourceTag.isEmpty || targetTag.isEmpty || sourceTag == targetTag) {
      return (friendly: false, resisted: false);
    }
    final tokens = onlineCombatTokens();
    final source = tokens
        .where((token) => combatTokenMatchesSheet(token, sourceTag))
        .firstOrNull;
    final target = tokens
        .where((token) => combatTokenMatchesSheet(token, targetTag))
        .firstOrNull;
    if (source == null ||
        target == null ||
        !combatParticipantsShareTeam(source, target)) {
      return (friendly: false, resisted: false);
    }
    ({bool? chaos, String? celestial}) alignment(
      Map<String, dynamic> token,
      String tag, {
      Object? chaosFallback,
      Object? celestialFallback,
    }) {
      final index = localSheetIndexForOculumTag(tag);
      if (index >= 0 && controlsOnlineCombatSheet(tag)) {
        final sheet = schedePersonaggio[index];
        return (
          chaos:
              (sheet['planarRuntime'] as Map?)?['identityFateChaos'] == 'Chaos',
          celestial: oculumCelestialAllegiance(sheet),
        );
      }
      final chaos = token['fightChaos'] ?? chaosFallback;
      final celestial = token['fightCelestial'] ?? celestialFallback;
      return (
        chaos: chaos is bool ? chaos : null,
        celestial: const {'solare', 'lunare', 'nessuna'}.contains(celestial)
            ? celestial as String
            : null,
      );
    }

    final attacker = alignment(
      source,
      sourceTag,
      chaosFallback: request['sourceChaos'],
      celestialFallback: request['sourceCelestial'],
    );
    final defender = alignment(target, targetTag);
    return (
      friendly: true,
      resisted:
          attacker.chaos != null &&
          attacker.celestial != null &&
          attacker == defender,
    );
  }

  bool _attackTokenIsOpponent(Map<String, dynamic> token, String sourceTeam) {
    final targetTeam = combatParticipantTeamId(token);
    return sourceTeam != 'neutral' &&
        targetTeam != 'neutral' &&
        targetTeam != sourceTeam;
  }

  List<Map<String, dynamic>> onlineAttackTokens() {
    final tokens = onlineCombatTokens();
    final own = sheetTagAt(schedaCorrente);
    bool isOwn(Map<String, dynamic> t) => combatTokenMatchesSheet(t, own);
    final actingToken = tokens
        .where(
          (t) => isOwn(t) && _canIssueFightCommand(t),
        )
        .firstOrNull;
    if (actingToken == null) {
      return [];
    }
    final ownTeam = combatParticipantTeamId(actingToken);
    final eligible = tokens
        .where(
          (t) =>
              onlineCombatTokenTag(t).isNotEmpty &&
              !isOwn(t) &&
              !const {'dead', 'fled', 'expired'}.contains(t['status']) &&
              !isVentusBodyProtected(t) &&
              referenceTargetAllowed(t) &&
              evergreenTargetAllowed(t, actingToken: actingToken),
        )
        .toList();
    if (isBanditFamily) {
      eligible.sort(
        (a, b) => (banditTargetMarked(b) ? 1 : 0).compareTo(
          banditTargetMarked(a) ? 1 : 0,
        ),
      );
    }
    return [
      ...eligible.where((token) => _attackTokenIsOpponent(token, ownTeam)),
      ...eligible.where((token) => !_attackTokenIsOpponent(token, ownTeam)),
    ];
  }

  Map<String, dynamic>? counterAttackResponse(Map<String, dynamic> original) {
    final raw = original['counterAttackResponse'];
    if (raw is! Map) return null;
    final response = Map<String, dynamic>.from(raw);
    if (response['id'] != 'counter:${original['id']}' ||
        response['sourceTag'] != original['targetTag'] ||
        response['targetTag'] != original['sourceTag'] ||
        response['scope'] != original['scope'] ||
        response['encounterId'] != original['encounterId'] ||
        readIntValue(response['damage']) < 0 ||
        readIntValue(response['damage']) > 100000000) {
      return null;
    }
    return response;
  }

  int? counterAttackDamagePercent(Map<String, dynamic> request, int defense) {
    if (request['counterReflectionOf'] != null) {
      final original =
          onlineCombatRequests['${request['counterReflectionOf']}'];
      final response = original == null
          ? null
          : counterAttackResponse(original);
      final expected = original == null || response == null
          ? null
          : oculumCounterReflectionPacket(original, response);
      if (expected == null ||
          !expected.entries.every(
            (entry) => entry.key == 'effects'
                ? request['effects'] is List &&
                      (request['effects'] as List).isEmpty
                : request[entry.key] == entry.value,
          )) {
        return null;
      }
      return 100;
    }
    final reversedId = request['counterAttackDamageOf'];
    if (reversedId != null) {
      final original = onlineCombatRequests['$reversedId'];
      if (original == null || counterAttackResponse(original) == null) {
        return null;
      }
      return oculumCounterAttackPercentages(
        readIntValue(original['attack']),
        readIntValue(request['attack']),
      ).outgoingPercent;
    }
    if (counterAttackResponse(request) == null) return null;
    return oculumCounterAttackPercentages(
      readIntValue(request['attack']),
      defense,
    ).incomingPercent;
  }

  Future<void> counterOnlineAttack(Map<String, dynamic> request) async {
    if (request['kind'] == oculumOculumTheftKind) return;
    final id = '${request['id']}';
    if (!onlineCombatResolving.add(id)) return;
    try {
      await planOnlineAttack(counterAttackId: id);
    } finally {
      onlineCombatResolving.remove(id);
    }
  }

  Future<void> applyCounterAttackReplyDamage(
    Map<String, dynamic> original,
  ) async {
    final response = counterAttackResponse(original);
    final resolvingKey = 'counter-reply:${original['id']}';
    if (response == null ||
        original['status'] != 'resolved' ||
        !_onlineCombatFightIsCurrent(original) ||
        !controlsOnlineCombatSheet('${original['sourceTag']}')) {
      return;
    }
    final index = localSheetIndexForOculumTag('${original['sourceTag']}');
    if (index < 0 || !onlineCombatResolving.add(resolvingKey)) return;
    original['counterDamageClaimed'] = true;
    final request = onlineCombatRequests.putIfAbsent(
      '${response['id']}',
      () => {
        ...response,
        'status': 'pending',
        'counterAttackDamageOf': original['id'],
      },
    );
    final selected = schedaCorrente;
    final requests = Map<String, Map<String, dynamic>>.from(
      onlineCombatRequests,
    );
    salvaSchedaCorrenteInMemoria();
    final global = catturaImpostazioniGlobali();
    try {
      if (index != selected) {
        schedaCorrente = index;
        caricaStatoDaJson(schedePersonaggio[index]);
        ripristinaImpostazioniGlobali(global);
        onlineCombatRequests
          ..clear()
          ..addAll(requests);
      }
      if (request['status'] == 'pending') {
        await applyResolvedOnlineDefense(
          request,
          'controattacco_ricevuto',
          readIntValue(original['attack']),
          defenseNatural: readIntValue(original['natural']),
        );
      }
      if (!mounted || !_onlineCombatFightIsCurrent(original)) return;
      original['counterDamageReceipt'] = request['damageReceipt'];
      final reflection = oculumCounterReflectionPacket(original, response);
      if (mounted &&
          sheetTagAt(schedaCorrente) == original['sourceTag'] &&
          request['status'] == 'resolved' &&
          reflection != null) {
        final returned = onlineCombatRequests.putIfAbsent(
          '${reflection['id']}',
          () => {...reflection, 'status': 'pending'},
        );
        // Keep the same receipt when restoring the originally selected sheet.
        requests['${returned['id']}'] = returned;
        if (returned['status'] == 'pending') {
          await applyResolvedOnlineDefense(
            returned,
            'rimando_controattacco',
            readIntValue(reflection['attack']),
          );
        }
        if (!mounted || !_onlineCombatFightIsCurrent(original)) return;
        original['counterReflectionReceipt'] = returned['damageReceipt'];
        original['counterReflectionSkipped'] =
            returned['counterReflectionSkipped'];
      }
      salvaSchedaCorrenteInMemoria();
    } finally {
      if (index != selected && mounted) {
        schedaCorrente = selected;
        caricaStatoDaJson(schedePersonaggio[selected]);
        ripristinaImpostazioniGlobali(global);
        onlineCombatRequests
          ..clear()
          ..addAll(requests);
      }
      onlineCombatResolving.remove(resolvingKey);
    }
    programmaSalvataggio();
  }

  Future<List<int>?> chooseAberionOculumForHits(
    List<String> targetNames,
    int available,
  ) {
    final investment = List<int>.filled(targetNames.length, 0);
    return showDialog<List<int>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) {
          final remaining =
              available - investment.fold<int>(0, (a, b) => a + b);
          return AlertDialog(
            scrollable: true,
            title: const Text('Aberion · Potenzia i colpi'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Oculum disponibile: $remaining di $available'),
                for (final (hit, name) in targetNames.indexed) ...[
                  const SizedBox(height: 12),
                  Text('Colpo ${hit + 1} · $name'),
                  Text(
                    '${investment[hit]} Oculum · +${oculumAberionDamageBonus(investment[hit])} Danni',
                  ),
                  Slider(
                    key: ValueKey('aberion-hit-$hit'),
                    value: investment[hit].toDouble(),
                    max: oculumAberionMaxOculum.toDouble(),
                    divisions: oculumAberionMaxOculum,
                    label: '${investment[hit]} Oculum',
                    semanticFormatterCallback: (value) =>
                        '${value.round()} Oculum',
                    onChanged: (value) => update(() {
                      investment[hit] = min(
                        value.round(),
                        remaining + investment[hit],
                      );
                    }),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Senza potenziamento'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, investment),
                child: const Text('Conferma potenziamento'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> planOnlineAttack({
    _EivaAim? attackAim,
    String? escapeReactionOf,
    String? targetId,
    String? freeReactionId,
    String? schiantoReactionId,
    String initialChoice = 'vc',
    int minimumTargets = 1,
    int maximumTargets = 1,
    int? preparedAttackTotal,
    int? preparedAttackNatural,
    bool oculumPowered = false,
    String? counterAttackId,
    bool resourceAlreadySpent = false,
    _ThresholdAttack? thresholdAttack,
    _RiteAttack? riteAttack,
    bool rabbitHat = false,
    OculumMateria35Attack? materia35Attack,
    bool stat35Decisive = false,
    bool stat35OculumBlast = false,
    bool stat20OculumSphere = false,
    bool stat20WillSlam = false,
    bool stat20WillPressure = false,
    bool statOpenKnights = false,
    String? statOpenId,
    String? sphereSoulOpportunityId,
    int? imbrytoadSpitId,
    int? imbrytoadReactionOf,
    List<OculumStructuredEffect>? elementalSphereScrollEffects,
    bool Function()? elementalSphereScrollAvailable,
    void Function(int natural, int total)? onElementalSphereScrollCommitted,
  }) async {
    if (!requireConfirmedSheetRoll()) return;
    if (elementalSphereScrollAvailable?.call() == false) return;
    if (thresholdAttack?.available() == false ||
        riteAttack?.available() == false) {
      return;
    }
    final abilityTurn = thresholdAttack == null && riteAttack == null
        ? null
        : _turnSpendRetryScope(onlineCombatEncounterId);
    final scrollSphere = elementalSphereScrollEffects
        ?.where(
          (effect) =>
              effect.enabled && effect.target == oculumElementalSphereEffect,
        )
        .firstOrNull;
    if (goblinRoyalGuardActiveSheet || mutantRatPupActiveSheet) return;
    alignCombatEncounterForRoll();
    final imbrytoadReactionTarget = targetId;
    bool imbrytoadPlanValid() =>
        (imbrytoadSpitId == null || imbrytoadMaySpit(imbrytoadSpitId)) &&
        (imbrytoadReactionOf == null ||
            imbrytoadReactionTarget != null &&
                imbrytoadMayReact(
                  imbrytoadReactionTarget,
                  imbrytoadReactionOf,
                ));
    if (imbrytoadSpitId == null && imbrytoadSpitWindow != null) {
      aggiungiLog('[IMBRYTOAD] Usa «Sputa» dopo le Reazioni avversarie.');
      return;
    }
    if (!imbrytoadPlanValid()) return;
    final anymareap = activeStructuredEffects.where((entry) {
      final effect = entry['effect'];
      return entry['type'] == 'pending_target' &&
          effect is Map &&
          effect['id'] == oculumAnymareapEffect &&
          effect['type'] == 'danno' &&
          effect['recipient'] == 'nemico';
    }).lastOrNull;
    if (anymareap != null &&
        (escapeReactionOf != null ||
            freeReactionId != null ||
            schiantoReactionId != null ||
            counterAttackId != null ||
            sphereSoulOpportunityId != null ||
            resourceAlreadySpent ||
            rabbitHat)) {
      return;
    }
    final sphereSoulTarget = targetId;
    final sphereSoulSource = sheetTagAt(schedaCorrente);
    bool sphereSoulOpportunityStillAvailable() =>
        sphereSoulOpportunityId == null ||
        (sphereSoulTarget != null &&
            localTurnCombat &&
            realtimeService?.isConnected != true &&
            !elementalSphereFrozen &&
            !elementalSphereSoulSeparated &&
            !hasCondition('paralisi_fato') &&
            elementalSphereOpportunityFor(
                  sphereSoulTarget,
                  sphereSoulSource,
                )?.conditionId ==
                sphereSoulOpportunityId);
    if (!sphereSoulOpportunityStillAvailable()) return;
    final goblinVanish = max(0, pendingGoblinVanish);
    final goblinRegalStrike = max(0, pendingGoblinRegalStrike);
    if (goblinVanish > 0 || goblinRegalStrike > 0) {
      minimumTargets = 1;
      maximumTargets = 1;
    }
    final openId = statOpenId ?? (statOpenKnights ? _statOpenKnights : '');
    final openTrack = statOpenTrack(openId);
    final openAttack = openId.isNotEmpty;
    final openKnights = openTrack == 'will_knights';
    final openMateria = openTrack == 'matter_geometry';
    final openOculum = openTrack == 'oculum_meridian';
    if (stat20OculumChargeActive ||
        (stat20OculumSphere && !stat20OculumSphereReady) ||
        (stat20WillSlam && !stat20WillSlamReady) ||
        (stat20WillPressure && !stat20WillPressureReady) ||
        (openAttack &&
            (!statOpenSkillReady(openId) || !canPayStatOpenAttack(openId)))) {
      return;
    }
    final willRoll =
        stat20WillPressure || openKnights || openTrack == 'will_oath';
    final stat20Attack =
        stat20OculumSphere || stat20WillSlam || stat20WillPressure;
    final milestoneAttack = stat20Attack || openAttack;
    final windStep = materia35Attack == OculumMateria35Attack.windStep;
    final aimed = materia35Attack == OculumMateria35Attack.aimed;
    final stat35Attack =
        materia35Attack != null || stat35Decisive || stat35OculumBlast;
    if ((materia35Attack != null && !materia35AttackReady(materia35Attack)) ||
        (stat35Decisive && !will35DecisiveReady) ||
        (stat35OculumBlast && !canUseStat35OculumBlast)) {
      return;
    }
    final sandTailPrepared =
        freeReactionId == null &&
            schiantoReactionId == null &&
            counterAttackId == null &&
            !rabbitHat
        ? pendingSandTailAttack
        : const <String, dynamic>{};
    final escapeInterception = escapeReactionOf == null
        ? null
        : onlineCombatRequests[escapeReactionOf];
    final attackRollFaces = escapeReactionOf == null ? 20 : 16;
    if (escapeReactionOf != null) {
      final actor = sheetTagAt(schedaCorrente);
      if (escapeInterception == null ||
          escapeInterception['kind'] != 'escape' ||
          escapeInterception['status'] != 'pending' ||
          escapeInterception['scope'] != permissionScope ||
          escapeInterception['encounterId'] != onlineCombatEncounterId ||
          !escapeRequestIsCurrent(escapeInterception) ||
          escapeInterception['lastAggressor'] != actor ||
          (escapeInterception['noticed'] as Map? ?? {})[actor] != true ||
          (escapeInterception['answers'] as Map? ?? {}).containsKey(actor)) {
        return;
      }
      targetId = '${escapeInterception['sourceTag']}';
    }
    if (totalPowerExhausted &&
        (freeReactionId != null ||
            schiantoReactionId != null ||
            escapeReactionOf != null)) {
      aggiungiLog(
        '[SFINIMENTO] Tutte le Reazioni, anche gratuite, sono bloccate.',
      );
      return;
    }
    final masked = pendingMaskedAttack;
    if (outsideFight) {
      aggiungiLog('[FUORI FIGHT] Rientra prima di attaccare.');
      return;
    }
    if (!_canUseFightCommands(sheetTagAt(schedaCorrente))) return;
    final cycleSpines = max(0, readIntValue(planarState['cycleSpines']));
    final cycleStomp = max(0, readIntValue(planarState['cycleLunarStomp']));
    final cycleBite = planarState['cycleLunarBite'] == true;
    final cycleThrow = planarState['cycleSkeletonThrow'] == true;
    final oculiathRay = pendingOculiathRay;
    final rayEyes = oculiathRay?.greater == true
        ? oculiathWorkingEyes
        : const [1];
    final hasPrimaryRay = rayEyes.contains(1);
    if (rayEyes.isEmpty) {
      aggiungiLog('[OCULIATH] Nessun occhio integro per lanciare un raggio.');
      return;
    }
    final aculotideCorona = oculiathRay?.aculotide == true;
    final frutibushLeaves = oculiathRay?.frutibush == true;
    if (oculumOculiathHasOnlyRay(faunaCurrentMonsterId) &&
        (oculiathRay == null || stat35Attack || milestoneAttack || rabbitHat)) {
      aggiungiLog('[OCULIATH] Prepara il raggio oculare per attaccare.');
      return;
    }
    if (oculiathRay != null &&
        (stat35Attack ||
            milestoneAttack ||
            rabbitHat ||
            cycleSpines > 0 ||
            cycleStomp > 0 ||
            cycleBite ||
            cycleThrow ||
            sandTailPrepared.isNotEmpty ||
            masked.isNotEmpty ||
            pendingMeccanioAttack().isNotEmpty ||
            readIntValue(planarState['boneFourSlash']) > 0 ||
            senkaMoonVolleyPending != null ||
            lunarGuardianVolleyPending != null)) {
      aggiungiLog('Risolvi separatamente gli attacchi preparati.');
      return;
    }
    if (frutibushLeaves && (goblinVanish > 0 || goblinRegalStrike > 0)) {
      aggiungiLog('Risolvi separatamente gli attacchi preparati.');
      return;
    }
    if (oculiathRay != null &&
        onlineCombatRequests.values.any(
          (request) =>
              request['kind'] == 'masked_volley' &&
              request['sourceTag'] == sheetTagAt(schedaCorrente) &&
              request['encounterId'] == onlineCombatEncounterId &&
              request['status'] == 'running' &&
              (request['packets'] as List? ?? const []).whereType<Map>().any(
                (packet) => packet['oculiathRayVolley'] == true,
              ),
        )) {
      aggiungiLog('Completa prima la raffica in corso.');
      return;
    }
    if (oculumIsCommonGiantFamily(faunaCurrentMonsterId)) {
      maximumTargets = max(maximumTargets, 3);
    }
    if (cycleThrow) {
      minimumTargets = maximumTargets = 1;
      initialChoice = 'manifestazione_potere';
    }
    if (cycleSpines > 0) maximumTargets = cycleSpines;
    if (cycleStomp > 0) {
      initialChoice = 'manifestazione_potere';
      maximumTargets = max(1, onlineCombatTokens().length);
    }
    final scostuPunch = planarState['scostuPunch'] == true;
    final scostuCriticalRoll = scostuPunch ? Random.secure().nextInt(100) : 100;
    final scostuRifle =
        readIntValue(planarState['scostuRifleAmmo']) > 0 &&
        planarState['scostuRifleHolstered'] != true &&
        !hasCondition('disarmato');
    final scostuRifleForm = readIntValue(planarState['scostuRifleForm']);
    final shadowRollForAction = maskedShadowActive ? 5 : 0;
    final shadowDamageForAction = maskedShadowDamage;
    final maskedVolley = masked['kind'] == 'mask_blue_volley';
    final maskedPunch = masked['kind'] == 'mask_serious_punch';
    final maskedArrows = const {
      'mask_angelic_arrows',
      'mask_solar_arrows',
    }.contains(masked['kind']);
    final maskedArrowCount = masked['kind'] == 'mask_angelic_arrows' ? 3 : 2;
    if (maskedArrows) maximumTargets = maskedArrowCount;
    if (maskedPunch) {
      initialChoice = 'schianto';
      maximumTargets = 1;
    }
    if (maskedVolley) {
      initialChoice = 'riflessi';
      maximumTargets = max(
        readIntValue(masked['reflexHits']),
        readIntValue(masked['precisionHits']),
      );
    }
    final hatStage = rabbitHat
        ? readIntValue(planarState['rabbitHatStage']).clamp(1, 3)
        : 0;
    final hatForm = readIntValue(
      planarState['rabbitHatForm'],
      fallback: 1,
    ).clamp(1, 3);
    final incomingAttack = onlineCombatRequests[counterAttackId];
    final oculiathRayCount = oculiathRay == null
        ? 0
        : incomingAttack == null &&
              freeReactionId == null &&
              schiantoReactionId == null &&
              escapeInterception == null
        ? (oculiathRay.greater ? rayEyes.length : oculiathRay.count)
        : 1;
    if (counterAttackId != null &&
        (incomingAttack == null ||
            incomingAttack['status'] != 'pending' ||
            incomingAttack['firstDefense'] != null ||
            incomingAttack['targetTag'] != sheetTagAt(schedaCorrente))) {
      return;
    }
    if (incomingAttack != null) {
      targetId = '${incomingAttack['sourceTag']}';
      minimumTargets = maximumTargets = 1;
    }
    if (mechaOccupied) {
      aggiungiLog('[MECHA] Il pilota comanda il telaio dalla propria scheda.');
      return;
    }
    final robotAttack = pendingMeccanioAttack();
    if (!meccanioMayRelease()) return;
    if ((thresholdAttack != null || riteAttack != null) &&
        (isThunderBot ||
            isLarvalParasite ||
            masked.isNotEmpty ||
            robotAttack.isNotEmpty ||
            sandTailPrepared.isNotEmpty ||
            cycleSpines > 0 ||
            cycleStomp > 0 ||
            cycleBite ||
            cycleThrow ||
            goblinVanish > 0 ||
            goblinRegalStrike > 0 ||
            readIntValue(planarState['boneFourSlash']) > 0 ||
            senkaMoonVolleyPending != null ||
            lunarGuardianVolleyPending != null ||
            activeStructuredEffects.any(
              (entry) => entry['type'] == 'pending_target',
            ))) {
      aggiungiLog('Risolvi separatamente gli attacchi preparati.');
      return;
    }
    if (isThunderBot) {
      if (hpCorrenti() <= 0) return;
      final prepared = activeStructuredEffects.any(
        (e) =>
            e['type'] == 'pending_target' &&
            e['effect'] is Map &&
            '${(e['effect'] as Map)['id']}'.startsWith(
              'thunder_bot_explosion_',
            ),
      );
      if (!prepared) {
        applyStructuredEffectsOnActivation(
          _monsterBookBaseEffects('thunder_bot_explosion')!.first,
          source: 'Thunder Bot · Autodistruzione a corona',
          applyFusionBonus: false,
        );
      }
    }
    if (robotAttack.isNotEmpty) {
      initialChoice = '${robotAttack['choice'] ?? 'precisione'}';
      maximumTargets = max(
        1,
        readIntValue(robotAttack['maximumTargets'], fallback: 1),
      );
    }
    if (parasiteOwnerLocked || parasiteHiddenInHost) {
      aggiungiLog(
        '[PARASSITA] Attacco non disponibile: usa i comandi di liberazione.',
      );
      return;
    }
    synchronizeFightStartCooldowns();
    if (planarCharging || planarCloudForm) {
      aggiungiLog(
        planarCloudForm
            ? 'La nube non può attaccare.'
            : 'Carica in corso: completa o interrompi la Scarica prima di agire.',
      );
      return;
    }
    if (faunaCurrentMonsterId == oculumSonoreyeId &&
        oculumSonoreyeBellIsBroken(anatomicalPartState) &&
        activeStructuredEffects.any(
          (entry) =>
              entry['type'] == 'pending_target' &&
              entry['effect'] is Map &&
              oculumIsSonoreyeBellEffect(
                '${(entry['effect'] as Map)['id'] ?? ''}',
              ),
        )) {
      activeStructuredEffects.removeWhere(
        (entry) =>
            entry['type'] == 'pending_target' &&
            entry['effect'] is Map &&
            oculumIsSonoreyeBellEffect(
              '${(entry['effect'] as Map)['id'] ?? ''}',
            ),
      );
      aggiungiLog(
        '[SONOREYE] La campana è rotta: il Rintocco preparato si spegne.',
      );
      programmaSalvataggio();
      return;
    }
    if (goblinVanish <= 0 &&
        goblinRegalStrike <= 0 &&
        freeReactionId == null &&
        counterAttackId == null &&
        maximumTargets == 1) {
      for (final effect in activeStructuredEffects.where(
        (e) => e['type'] == 'pending_target',
      )) {
        minimumTargets = max(
          minimumTargets,
          readIntValue(effect['minimumTargets'], fallback: 1),
        );
        maximumTargets = max(
          maximumTargets,
          readIntValue(effect['maximumTargets'], fallback: 1),
        );
      }
    }
    final tokens = onlineAttackTokens();
    final candyWillSlam = activeStructuredEffects.any(
      (effect) =>
          effect['type'] == 'pending_target' &&
          effect['target'] == 'candy_will_slam',
    );
    if (candyWillSlam || anymareap != null || riteAttack != null) {
      final side = combatScoutSide(sheetTagAt(schedaCorrente));
      tokens.removeWhere((token) => !_attackTokenIsOpponent(token, side));
    }
    final moonVolley = senkaMoonVolleyPending ?? lunarGuardianVolleyPending;
    if (stat35Attack || milestoneAttack) {
      if (sandTailPrepared.isNotEmpty ||
          moonVolley != null ||
          cycleSpines > 0 ||
          cycleStomp > 0 ||
          cycleBite ||
          cycleThrow ||
          maskedVolley ||
          maskedArrows ||
          maskedPunch ||
          robotAttack.isNotEmpty ||
          scostuRifle ||
          scostuPunch ||
          senkaThousandCutsPending ||
          senkaStepPending ||
          lusierThinRayPending ||
          planarState['granLeave'] == true ||
          readIntValue(planarState['boneFourSlash']) > 0 ||
          activeStructuredEffects.any(
            (effect) => effect['type'] == 'pending_target',
          )) {
        aggiungiLog('[ABILITÀ 35] Risolvi prima l’attacco già preparato.');
        return;
      }
      minimumTargets = 1;
      maximumTargets = openKnights
          ? 4
          : openAttack
          ? max(1, statOpenValue(openId, 'maxTargets'))
          : stat20WillPressure
          ? stat20WillPressureMaxTargets
          : 1;
      final roster = onlineCombatTokens();
      final actor = roster
          .where(
            (token) =>
                combatTokenMatchesSheet(token, sheetTagAt(schedaCorrente)),
          )
          .firstOrNull;
      if (actor == null) return;
      tokens.removeWhere(
        (token) =>
            !oculumShieldBreakCanTarget(actor, token) ||
            (stat20WillPressure && !stat20WillPressureCanTarget(token)) ||
            (windStep &&
                !materia35WindStepInRange(onlineCombatTokenTag(token))),
      );
    }
    if (moonVolley != null) {
      maximumTargets = max(1, readIntValue(moonVolley['cuts']));
      final side = combatScoutSide(sheetTagAt(schedaCorrente));
      tokens.removeWhere((token) => !_attackTokenIsOpponent(token, side));
    }
    if (activeStructuredEffects.any(
      (e) =>
          e['type'] == 'pending_target' &&
          e['effect'] is Map &&
          (e['effect'] as Map)['target'] == 'lusier_open_ray',
    )) {
      final ownSide = combatScoutSide(sheetTagAt(schedaCorrente));
      tokens.removeWhere((token) => !_attackTokenIsOpponent(token, ownSide));
    }
    if (incomingAttack != null) {
      tokens.removeWhere(
        (token) => onlineCombatTokenTag(token) != incomingAttack['sourceTag'],
      );
    }
    if (escapeInterception != null) {
      // The free interception belongs to this fleeing opponent only. Do not
      // offer unrelated targets that the escape ledger would reject on send.
      minimumTargets = maximumTargets = 1;
      tokens.removeWhere(
        (token) =>
            onlineCombatTokenTag(token) != escapeInterception['sourceTag'],
      );
    }
    final freeReaction = onlineCombatRequests[freeReactionId];
    if (robotAttack.isNotEmpty) {
      final ownSide = combatScoutSide(sheetTagAt(schedaCorrente));
      tokens.removeWhere((token) => !_attackTokenIsOpponent(token, ownSide));
      if (robotAttack['allOpponents'] == true) {
        minimumTargets = tokens.length;
        maximumTargets = tokens.length;
      }
    }
    // A counterattack is authorized by the resolved attack request itself. The
    // attacker's token can arrive in the initiative snapshot later, so retain
    // the authenticated source tag/name as a temporary target for this reply.
    if (freeReactionId != null && freeReaction != null) {
      final ownTag = sheetTagAt(schedaCorrente);
      final ownIsActive = onlineCombatTokens().any(
        (token) => onlineCombatTokenTag(token) == ownTag && _canIssueFightCommand(token),
      );
      final reactionTargetTag = '${freeReaction['sourceTag'] ?? ''}';
      if (ownIsActive &&
          reactionTargetTag.isNotEmpty &&
          !tokens.any(
            (token) => onlineCombatTokenTag(token) == reactionTargetTag,
          )) {
        tokens.add({
          'sheetTag': reactionTargetTag,
          'id': reactionTargetTag,
          'name': freeReaction['sourceName'] ?? 'Attaccante',
          'status': 'active',
        });
      }
    }
    if (oculiathRay != null) {
      final actor = sheetTagAt(schedaCorrente);
      if (!aculotideCorona && !frutibushLeaves && oculiathRay.range <= 0) {
        aggiungiLog('[RAGGIO OCULARE] Gittata non valida.');
        return;
      }
      minimumTargets = 1;
      maximumTargets = oculiathRayCount;
      tokens.removeWhere(
        (token) => oculiathMapTargetInRange(oculiathRay, actor, token) == false,
      );
      if (frutibushLeaves) {
        final team = combatScoutSide(actor);
        tokens.removeWhere((token) => !_attackTokenIsOpponent(token, team));
      }
    }
    if (sphereSoulOpportunityId != null) {
      minimumTargets = maximumTargets = 1;
      tokens.removeWhere(
        (token) => onlineCombatTokenTag(token) != sphereSoulTarget,
      );
    }
    if (tokens.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Nessun bersaglio disponibile'),
          content: const Text(
            'La scheda deve partecipare al fight e avere almeno un bersaglio valido nella sua turnistica. Controlla i partecipanti e lo stato del fight. Nessuna Azione o Reazione è stata consumata.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Chiudi'),
            ),
          ],
        ),
      );
      return;
    }
    final origin = currentSheetScrollId();
    final encounter = onlineCombatEncounterId;
    final counterBonus = freeReaction?['doubleDefense'] == true ? 9 : 0;
    if (freeReactionId != null &&
        (freeReaction == null ||
            !_availableFreeReaction(freeReaction, sheetTagAt(schedaCorrente)))) {
      return;
    }
    final schiantoReaction = onlineCombatRequests[schiantoReactionId];
    final schiantoBonus =
        schiantoReactionId != null &&
            schiantoReaction?['schiantoActionSkipped'] == true &&
            schiantoReaction?['schiantoReactionUsed'] != true &&
            schiantoReaction?['targetTag'] == sheetTagAt(schedaCorrente) &&
            readIntValue(
                  schedePersonaggio[schedaCorrente]['combatSchiantoReactionBonusPending'],
                ) >=
                10
        ? 10
        : 0;
    if (schiantoReactionId != null && schiantoBonus == 0) return;
    final byId = {
      for (final token in tokens) onlineCombatTokenTag(token): token,
    };
    // A witness copy never targets allies or bystanders, even if the
    // Master changes their team while the player confirms the attack.
    final riteInstances = riteAttack == null
        ? null
        : {for (final e in byId.entries) e.key: e.value['fightInstanceId']};
    bool riteTargetsCurrent(List<String> selected) {
      if (riteInstances == null) return true;
      final side = combatScoutSide(sheetTagAt(schedaCorrente));
      final live = onlineAttackTokens();
      return selected.every(
        (tag) =>
            riteInstances.containsKey(tag) &&
            live.any(
              (token) =>
                  onlineCombatTokenTag(token) == tag &&
                  _attackTokenIsOpponent(token, side) &&
                  _riteVisible(token) &&
                  token['fightInstanceId'] == riteInstances[tag],
            ),
      );
    }

    final subs = hiddenEyeStats
        .where(
          (stat) =>
              oculumCombatSubtraitSelectable(stat) ||
              ((aimed || openMateria) && stat.id == 'precisione'),
        )
        .toList();
    final precisionStatForTargeting = subs
        .where((stat) => stat.id == 'precisione')
        .firstOrNull;
    final precisionMayTargetBody = oculumPrecisionMayChooseBodyPart(
      precisionStatForTargeting == null
          ? 0
          : hiddenEyeTotal(precisionStatForTargeting),
    );
    const first = ['schianto', 'forza', 'riflessi'];
    subs.sort((a, b) {
      final ai = first.indexOf(a.id), bi = first.indexOf(b.id);
      return (ai < 0 ? 99 : ai).compareTo(bi < 0 ? 99 : bi);
    });
    final choices = [
      if (guardianGoldOwnOpen)
        OculumAttackChoice(
          'guardian_gold_sword',
          'Spadone d’oro · VC',
          vc() + counterBonus,
          color: Colors.amber,
          featured: true,
        ),
      OculumAttackChoice(
        'vc',
        'VC · attacco',
        vc() + counterBonus,
        color: Colors.redAccent,
      ),
      for (final stat in subs)
        OculumAttackChoice(
          stat.id,
          stat.nome,
          hiddenEyeTotal(stat) +
              hiddenEyeStatRollQuickBonus(stat) +
              tiroGlobaleBonus() +
              counterBonus +
              (stat.id == 'schianto' ? schiantoBonus : 0),
          color: hiddenEyeStatIdentityColor(stat),
        ),
      for (final stat in subs.where(
        (candidate) => candidate.id == 'precisione' && precisionMayTargetBody,
      ))
        OculumAttackChoice(
          'precisione_punto_debole',
          'Precisione · punto debole',
          hiddenEyeTotal(stat) +
              hiddenEyeStatRollQuickBonus(stat) +
              tiroGlobaleBonus() +
              counterBonus,
          color: hiddenEyeStatIdentityColor(stat),
          featured: true,
        ),
    ];
    if (maskedPunch) choices.removeWhere((c) => c.id != 'schianto');
    if (cycleStomp > 0) {
      choices.removeWhere((c) => c.id != 'manifestazione_potere');
    }
    if (planarState['granLeave'] == true) {
      choices.removeWhere((c) => c.id != 'schianto');
    }
    if (scostuRifle && !scostuPunch) {
      choices.removeWhere(
        (c) => !const {'precisione', 'fermezza'}.contains(c.id),
      );
    }
    if (scostuPunch) {
      choices.removeWhere(
        (c) => !const {'vc', 'schianto', 'forza'}.contains(c.id),
      );
    }
    if (maskedVolley) {
      choices.removeWhere(
        (c) => !const {'riflessi', 'precisione_punto_debole'}.contains(c.id),
      );
      if (!tokens.any(combatTokenWeakPointKnown)) {
        choices.removeWhere((c) => c.id == 'precisione_punto_debole');
      }
    }
    if (activeStructuredEffects.any(
      (e) => '${e['effectId']}'.startsWith('famelico_assault_'),
    )) {
      choices.removeWhere(
        (choice) => !const {'forza', 'riflessi'}.contains(choice.id),
      );
    }
    if (isLarvalParasite) {
      choices
        ..clear()
        ..add(
          OculumAttackChoice(
            'parasite_infiltration',
            'Infiltrazione · Riflessi',
            parasiteReflexes,
            color: Colors.purpleAccent,
          ),
        );
      initialChoice = 'parasite_infiltration';
    }
    if (willRoll) {
      choices
        ..clear()
        ..add(
          OculumAttackChoice(
            'will_milestone',
            'Volontà',
            volontaTotale(),
            color: Colors.redAccent,
          ),
        );
      initialChoice = 'will_milestone';
    }
    if (openMateria) {
      choices.removeWhere(
        (choice) => !const {
          'precisione',
          'precisione_punto_debole',
        }.contains(choice.id),
      );
      if (choices.isEmpty) return;
      initialChoice = 'precisione';
    }
    if (stat20OculumSphere || openOculum) {
      choices.removeWhere((choice) => choice.id != 'vc');
      if (choices.isEmpty) return;
      initialChoice = 'vc';
    }
    if (stat35Attack) {
      choices.removeWhere(
        (choice) => aimed
            ? !const {
                'precisione',
                'precisione_punto_debole',
              }.contains(choice.id)
            : choice.id != 'vc',
      );
      if (choices.isEmpty) return;
      initialChoice = choices.first.id;
    }
    final sourceSheet = schedePersonaggio[schedaCorrente];
    final sourceMonsterId = '${sourceSheet['monsterBookSourceId'] ?? ''}';
    final boneGoatAphoniaTurns = monsterById(
      sourceMonsterId,
    )?.encounterRules[oculumBoneGoatAphoniaRule];
    final thunderBot = sourceMonsterId == 'thunder_bot';
    final preparedIds = activeStructuredEffects
        .where((e) => e['type'] == 'pending_target' && e['effect'] is Map)
        .map((e) => '${(e['effect'] as Map)['id']}')
        .toList();
    final preparedEffects = activeStructuredEffects
        .where((e) => e['type'] == 'pending_target' && e['effect'] is Map)
        .map((e) => e['effect'] as Map)
        .toList();
    if (riteAttack != null) preparedEffects.addAll(riteAttack.effects);
    if (preparedEffects.any(
      (e) => const {
        'bottled_cloud_open',
        'bottled_cloud_stop',
      }.contains(e['target']),
    )) {
      final cloud = preparedEffects.firstWhere(
        (e) => const {
          'bottled_cloud_open',
          'bottled_cloud_stop',
        }.contains(e['target']),
      );
      maximumTargets = max(
        1,
        readIntValue(cloud['maximumTargets'], fallback: 1),
      );
      minimumTargets = readIntValue(
        cloud['minimumTargets'],
        fallback: 1,
      ).clamp(1, maximumTargets);
      final side = combatScoutSide(sheetTagAt(schedaCorrente));
      tokens.removeWhere((token) => !_attackTokenIsOpponent(token, side));
      byId.removeWhere((key, value) => !tokens.contains(value));
      if (tokens.isEmpty) return;
    }
    if (senkaThousandCutsPending) {
      initialChoice = 'riflessi';
      choices.removeWhere((choice) => choice.id != 'riflessi');
      if (choices.isEmpty) return;
      minimumTargets = maximumTargets = 1;
    }
    if (senkaStepPending) {
      initialChoice = 'velo';
      choices.removeWhere((choice) => choice.id != 'velo');
      if (choices.isEmpty) return;
      minimumTargets = maximumTargets = 1;
    }
    if (preparedEffects.any((e) => e['target'] == 'lusier_derision')) {
      choices.removeWhere(
        (choice) => !const {
          'inganno',
          'volonta',
          'carisma',
          'manifestazione_potere',
        }.contains(choice.id),
      );
      if (choices.isEmpty) return;
      initialChoice = choices.any((choice) => choice.id == 'inganno')
          ? 'inganno'
          : choices.first.id;
    }
    final suicideExplosion =
        preparedEffects.any((e) => readBoolValue(e['killSource'])) ||
        preparedIds.any((id) => id.startsWith('goblin_kamikaze_explosion_'));
    final independentTargetDamage =
        preparedEffects.any((e) => readBoolValue(e['damagePerTarget'])) ||
        suicideExplosion ||
        preparedIds.contains('runic_open_current_hp');
    final allOpponents =
        preparedEffects.any((e) => readBoolValue(e['allOpponents'])) ||
        suicideExplosion;
    if (oculiathRay != null && allOpponents) {
      aggiungiLog('Risolvi prima l’attacco ad area preparato.');
      return;
    }
    final isElementCollector = oculumIsElementCollector(sourceMonsterId);
    final adaptationState = sourceSheet['combatElementalAdaptation'] is Map
        ? Map<String, dynamic>.from(
            sourceSheet['combatElementalAdaptation'] as Map,
          )
        : const <String, dynamic>{};
    final collectedElements = oculumMonsterCollectedElements(adaptationState);
    final anymareapEffect = anymareap?['effect'] as Map?;
    final anymareapElement = anymareapEffect == null
        ? ''
        : oculumNormalizeElementId(
            '${anymareapEffect['elementType'] ?? 'spirituale'}',
          );
    final specificAttackElement =
        thresholdAttack?.element ??
        riteAttack?.element ??
        (anymareapElement.isNotEmpty
            ? anymareapElement
            : scrollSphere?.elementType ?? specificStructuredActionElement());
    final attackElements = frutibushLeaves
        ? ['natura']
        : aculotideCorona
        ? ['perforante']
        : specificAttackElement.isNotEmpty
        ? [specificAttackElement]
        : isElementCollector && collectedElements.isNotEmpty
        ? collectedElements
        : allDamageElementIds();
    final replayElement = isElementCollector
        ? oculumMonsterCollectedElement(adaptationState)
        : '';
    if (oculiathRay != null) {
      choices.removeWhere((choice) => choice.id != 'vc');
      if (choices.isEmpty) return;
      initialChoice = 'vc';
    }
    final ownSide = combatScoutSide(sheetTagAt(schedaCorrente));
    final explosionTargets = tokens
        .where((token) => _attackTokenIsOpponent(token, ownSide))
        .map(onlineCombatTokenTag)
        .toList();
    if (allOpponents && explosionTargets.isEmpty) return;
    if (allOpponents) {
      minimumTargets = explosionTargets.length;
      maximumTargets = explosionTargets.length;
    }
    if (anymareapEffect != null) {
      if (allOpponents ||
          maskedPunch ||
          sandTailPrepared.isNotEmpty ||
          windStep ||
          robotAttack['free'] == true) {
        return;
      }
      minimumTargets = readIntValue(
        anymareapEffect['minimumTargets'],
        fallback: 1,
      ).clamp(1, 100);
      maximumTargets = readIntValue(
        anymareapEffect['maximumTargets'],
        fallback: 3,
      ).clamp(minimumTargets, 100);
    }
    final balenaRay = balenaRayPreparation;
    final weldSpiderBeam = weldSpiderBeamPreparation;
    final weldBeamElement = weldSpiderBeam == null
        ? ''
        : oculumNormalizeElementId(
            '${weldSpiderBeam['elementType'] ?? 'plasma'}',
          );
    final balenaSourceTag = sheetTagAt(schedaCorrente);
    if (weldSpiderBeam != null) {
      if (!weldSpiderBeamAvailable()) return;
      if (allOpponents || oculiathRay != null || anymareapEffect != null) {
        return;
      }
      minimumTargets = maximumTargets = 1;
    }
    if (balenaRay != null) {
      if (allOpponents || oculiathRay != null || anymareapEffect != null) {
        return;
      }
      minimumTargets = maximumTargets = 1;
      byId.removeWhere(
        (_, token) => !balenaRayTargetInRange(balenaSourceTag, token),
      );
      if (byId.isEmpty) {
        aggiungiLog(
          '[RAGGIO D’ACQUA] Nessun bersaglio nella gittata del raggio.',
        );
        return;
      }
    }
    final forcedCommand = executingCombatCommand;
    final mapActor = sheetTagAt(schedaCorrente);
    // Anymareap selects opponents, and Missile hits every opponent once.
    // Other multi-hit techniques may deliberately repeat a target.
    final robotAllOpponents = robotAttack['allOpponents'] == true;
    final distinctTargets =
        anymareap != null || robotAllOpponents || riteAttack != null;
    final skillRange = balenaRay != null
        ? 'Raggio d’acqua · ${balenaRayFocused ? oculumBalenaRayFocusedRange : oculumBalenaRayBaseRange} m'
        : oculiathRay != null && !aculotideCorona && !frutibushLeaves
        ? 'Raggio oculare · ${oculiathRay.range} m'
        : windStep || openMateria
        ? 'Gittata determinata dal movimento della Skill'
        : null;
    if (thresholdAttack != null) {
      minimumTargets = maximumTargets = 1;
    }
    // Explicit, forced and automatic targets take precedence. An unavailable
    // clicked token must never silently become the first entry in the planner.
    final aim =
        forcedCommand != null ||
            allOpponents ||
            freeReactionId != null ||
            schiantoReactionId != null ||
            sphereSoulOpportunityId != null
        ? null
        : attackAim ?? (targetId == null ? _eivaAim : null);
    if (!_eivaAimValid(aim, candidates: byId.values)) return;
    final plan = forcedCommand != null
        ? OculumAttackPlan(
            '${forcedCommand['attackTarget']}',
            initialChoice,
            forcedCommand['kind'] == _necthrallCommandKind
                ? 'Comando di Necthrall'
                : 'Comando della Corruzione',
            element: replayElement.isEmpty ? 'fisico' : replayElement,
          )
        : allOpponents
        ? OculumAttackPlan(
            explosionTargets.first,
            'vc',
            'Esplosione suicida',
            additionalTargetIds: explosionTargets.skip(1).toList(),
            element: thunderBot ? 'fulmine' : 'fuoco',
          )
        : await showDialog<OculumAttackPlan>(
            context: context,
            builder: (_) => OculumAttackPlanner(
              mapDistances: (tags) => _mapAttackDistances(mapActor, tags),
              mapRevision: vttCanvasRevision,
              skillRange: skillRange,
              initialNonLethal: _savedDamageIntent(),
              damageModeLock: _outgoingHitLock(sourceMonsterId),
              damageModeEnglish: t('it', 'en') == 'en',
              abilitySummary: thresholdAttack?.summary ?? riteAttack?.summary,
              targets: {
                for (final e in byId.entries)
                  e.key: combatParticipantTeamId(e.value) == ownSide
                      ? '${faunaTargetName(e.value)} · ${t('Danni non letali', 'Nonlethal damage')}'
                      : faunaTargetName(e.value),
              },
              targetColors: {
                for (final e in byId.entries)
                  e.key: combatParticipantSideColor(e.value),
              },
              elements: [
                for (final element
                    in weldSpiderBeam != null
                        ? [weldBeamElement]
                        : attackElements)
                  OculumCombatElement(
                    element,
                    elementDisplayName(element),
                    elementColor(element),
                  ),
              ],
              initialElement: weldSpiderBeam != null
                  ? weldBeamElement
                  : specificAttackElement.isNotEmpty
                  ? specificAttackElement
                  : replayElement.isNotEmpty
                  ? replayElement
                  : elementoDannoDominante(),
              initialTarget:
                  targetId ??
                  aim?.id ??
                  (isBanditFamily
                      ? tokens
                            .where(banditTargetMarked)
                            .map(onlineCombatTokenTag)
                            .firstOrNull
                      : null),
              initialChoice: initialChoice,
              availableForTarget: (targetTag, option) =>
                  option.id != 'precisione_punto_debole' ||
                  combatTokenWeakPointKnown(byId[targetTag] ?? const {}),
              minimumTargets: minimumTargets.clamp(1, 100),
              maximumTargets: maximumTargets.clamp(1, 100),
              distinctTargets: distinctTargets,
              choices: choices,
              chance: (tag, option) {
                // Never derive hidden enemy statistics from a replicated private
                // sheet. Even Master views use the Percezione result shown to the
                // acting participant, rather than silently revealing a target.
                final known = discoveredCombatTarget(tag);
                if (slotMachineRollsEnabled) {
                  return const OculumAttackChanceEstimate.hidden(
                    'Probabilità nascoste con i tiri casuali.',
                  );
                }
                if (known == null) {
                  return const OculumAttackChanceEstimate.hidden(
                    'Usa Percezione sul bersaglio per leggere le probabilità.',
                  );
                }
                final reveal = '${known['reveal'] ?? 'insufficient'}';
                if (reveal != OculumCombatScoutReveal.exact.name &&
                    reveal != OculumCombatScoutReveal.approximate.name) {
                  return const OculumAttackChanceEstimate.hidden(
                    'Non senti abbastanza del bersaglio.',
                  );
                }
                final defense = readIntValue(known['cm']);
                final forecast = OculumAttackForecast.fromRolls(
                  [
                    for (var die = 1; die <= attackRollFaces; die++)
                      rollTotalWithCritical(die, attackRollFaces, [
                        option.bonus,
                      ]),
                  ],
                  [
                    for (var die = 1; die <= 20; die++)
                      rollTotalWithCritical(
                        die,
                        20,
                        [defense],
                        level: readIntValue(known['level']),
                        grade: readIntValue(known['grade']),
                        difficulty: readIntValue(known['rollDifficulty']),
                      ),
                  ],
                  difficulty: normalizedCampaignDifficulty(),
                );
                return OculumAttackChanceEstimate(
                  forecast,
                  approximate:
                      reveal == OculumCombatScoutReveal.approximate.name,
                );
              },
            ),
          );
    if (!mounted ||
        plan == null ||
        currentSheetScrollId() != origin ||
        !_canUseFightCommands(sheetTagAt(schedaCorrente)) ||
        (realtimeService?.isConnected != true && !localTurnCombat) ||
        encounter != onlineCombatEncounterId) {
      return;
    }
    final requiredReactionTarget = freeReactionId != null
        ? (freeReaction == null ? null : freeReaction['sourceTag'])
        : (schiantoReaction == null ? null : schiantoReaction['sourceTag']);
    if ((freeReactionId != null || schiantoReactionId != null) &&
        (plan.targetIds.length != 1 ||
            plan.targetId != requiredReactionTarget)) {
      return;
    }
    final provokedPlan =
        freeReactionId == null &&
            schiantoReactionId == null &&
            escapeReactionOf == null &&
            incomingAttack == null
        ? redirectProvokedAttack(plan)
        : plan;
    final redirectedPlan = forcedCommand != null || freeReactionId != null
        ? plan
        : await redirectCorruptedAttack(provokedPlan);
    if (!mounted ||
        redirectedPlan == null ||
        currentSheetScrollId() != origin ||
        encounter != onlineCombatEncounterId) {
      return;
    }
    final declaredSafeHit =
        _posteaWolfActiveSheet || (plan.nonLethal ?? _savedDamageIntent());
    if (plan.nonLethal != null && _outgoingHitLock(sourceMonsterId) == null) {
      _rememberDamageIntent(declaredSafeHit);
    }
    final controlledPlan =
        lusierThinRayPending &&
            lusierOpenActive &&
            redirectedPlan.targetIds.length == 1
        ? OculumAttackPlan(
            redirectedPlan.targetId,
            combatTokenWeakPointKnown(byId[redirectedPlan.targetId] ?? const {})
                ? 'precisione_punto_debole'
                : 'precisione',
            redirectedPlan.reason,
            element: redirectedPlan.element,
          )
        : redirectedPlan;
    final currentTokens = onlineAttackTokens();
    final automaticDistances = (allOpponents || forcedCommand != null) &&
        skillRange == null
        ? _mapAttackDistances(mapActor, controlledPlan.targetIds.toSet())
        : const <String,double>{};
    final rangeBand = automaticDistances.isEmpty
        ? plan.mapRange
        : OculumMapRange.forDistance(automaticDistances.values.reduce(max));
    bool inMapRange() => skillRange != null ||
        _mapRangeStillValid(mapActor, controlledPlan.targetIds, rangeBand);
    if (!inMapRange()) return;
    final currentIds = {
      for (final token in currentTokens) onlineCombatTokenTag(token),
    };
    if (freeReactionId != null && freeReaction != null) {
      currentIds.add('${freeReaction['sourceTag'] ?? ''}');
    }
    if (controlledPlan.targetIds.any(
          (id) => !currentIds.contains(id) || !byId.containsKey(id),
        ) ||
        controlledPlan.targetIds.length < minimumTargets ||
        controlledPlan.targetIds.length > maximumTargets) {
      return;
    }
    if (distinctTargets) {
      final currentSide = combatScoutSide(sheetTagAt(schedaCorrente));
      final opponents = {
        for (final token in currentTokens)
          if (_attackTokenIsOpponent(token, currentSide))
            onlineCombatTokenTag(token),
      };
      final selected = controlledPlan.targetIds;
      if ((anymareap != null && !activeStructuredEffects.contains(anymareap)) ||
          (robotAllOpponents && selected.length != opponents.length) ||
          selected.toSet().length != selected.length ||
          !opponents.containsAll(selected)) {
        return;
      }
    }
    if (sphereSoulOpportunityId != null &&
        (controlledPlan.targetIds.length != 1 ||
            controlledPlan.targetId != sphereSoulTarget ||
            !sphereSoulOpportunityStillAvailable())) {
      return;
    }
    if (incomingAttack != null &&
        (incomingAttack['status'] != 'pending' ||
            controlledPlan.targetIds.length != 1 ||
            controlledPlan.targetId != incomingAttack['sourceTag'])) {
      return;
    }
    if (stat20WillPressure &&
        controlledPlan.targetIds.any(
          (id) => !stat20WillPressureCanTarget(byId[id]!),
        )) {
      return;
    }
    if (controlledPlan.choiceId == 'precisione_punto_debole' &&
        controlledPlan.targetIds.any(
          (id) => !combatTokenWeakPointKnown(byId[id] ?? const {}),
        )) {
      aggiungiLog(
        '[PRECISIONE] Il punto debole di uno dei bersagli non è noto al party; scegli un tiro ordinario o un bersaglio già studiato.',
      );
      return;
    }
    if (maskedVolley &&
        controlledPlan.targetIds.length >
            readIntValue(
              masked[controlledPlan.choiceId == 'riflessi'
                  ? 'reflexHits'
                  : 'precisionHits'],
            )) {
      aggiungiLog(
        '[CONCATENAZIONE] Seleziona al massimo un bersaglio per colpo disponibile.',
      );
      return;
    }
    final chosenBodyParts = <String, Map<String, dynamic>>{};
    if (controlledPlan.choiceId == 'precisione_punto_debole' &&
        !precisionMayTargetBody) {
      aggiungiLog(
        '[PRECISIONE] La scelta della parte richiede Precisione almeno +3.',
      );
      return;
    }
    final moonTargets = moonVolley == null
        ? null
        : await selectSenkaMoonCuts(
            controlledPlan.targetIds,
            byId,
            readIntValue(moonVolley['cuts']),
          );
    if (moonVolley != null && moonTargets == null) return;
    final oculiathTargets = oculiathRay == null
        ? null
        : await planOculiathRayTargets(
            oculiathRay,
            controlledPlan.targetIds,
            byId,
            rayCount: oculiathRayCount,
            hasPrimary: hasPrimaryRay,
          );
    if (oculiathRay != null && oculiathTargets == null) return;
    final knightGroups = openKnights
        ? await planStatOpenKnightGroups(
            controlledPlan.targetIds,
            byId,
            max(4, statOpenKnightHitsFor(openId)),
          )
        : null;
    if (openKnights && knightGroups == null) return;
    if (!mounted ||
        currentSheetScrollId() != origin ||
        encounter != onlineCombatEncounterId) {
      return;
    }
    if (oculiathRay != null &&
        (!identical(pendingOculiathRay?.entry, oculiathRay.entry) ||
            (oculiathRay.greater &&
                !listEquals(rayEyes, oculiathWorkingEyes)) ||
            !oculiathLiveTargetsInRange(
              oculiathRay,
              sheetTagAt(schedaCorrente),
              oculiathTargets!,
            ))) {
      return;
    }
    final materiaMove = openMateria
        ? await planStatOpenMateriaMove(openId, controlledPlan.targetId)
        : null;
    if (openMateria && materiaMove == null) return;
    if (precisionMayTargetBody &&
        const {
          'precisione',
          'precisione_punto_debole',
        }.contains(controlledPlan.choiceId)) {
      for (final target in controlledPlan.targetIds.toSet()) {
        final point = await selectPrecisionBodyPart(
          byId[target]!,
          weakOnly: controlledPlan.choiceId == 'precisione_punto_debole',
        );
        if (point == null || !mounted || currentSheetScrollId() != origin) {
          return;
        }
        chosenBodyParts[target] = point;
      }
    }
    final artWeakPenalty = preparedArtWeakPointPenalty;
    // The nonce is captured before opening the planner. Revalidate the actor,
    // encounter and single target before claiming the one shared tail charge.
    // Another click/dialog cannot turn this into a reusable resource bypass.
    final sandTailAttack = sandTailPrepared.isNotEmpty;
    if (!mounted ||
        currentSheetScrollId() != origin ||
        encounter != onlineCombatEncounterId) {
      return;
    }
    if (!requireConfirmedSheetRoll()) return;
    if (weldSpiderBeam != null &&
        (!identical(weldSpiderBeamPreparation, weldSpiderBeam) ||
            !weldSpiderBeamAvailable() ||
            controlledPlan.targetIds.length != 1)) {
      return;
    }
    if (!imbrytoadPlanValid() ||
        ((imbrytoadSpitId != null || imbrytoadReactionOf != null) &&
            controlledPlan.targetIds.length != 1) ||
        (imbrytoadReactionOf != null &&
            controlledPlan.targetId != imbrytoadReactionTarget)) {
      return;
    }
    if (balenaRay != null &&
        (!identical(balenaRayPreparation, balenaRay) ||
            controlledPlan.targetIds.length != 1 ||
            !balenaRayTargetInRange(
              balenaSourceTag,
              byId[controlledPlan.targetId]!,
            ))) {
      return;
    }
    if (!inMapRange()) return;
    if (sandTailAttack &&
        (controlledPlan.targetIds.length != 1 ||
            masked.isNotEmpty ||
            robotAttack.isNotEmpty ||
            moonVolley != null ||
            readIntValue(planarState['boneFourSlash']) > 0 ||
            cycleSpines > 0 ||
            cycleStomp > 0 ||
            cycleBite ||
            cycleThrow ||
            allOpponents)) {
      aggiungiLog(
        '[CODA DI SABBIA] La sferzata gratuita è un solo colpo di '
        'coda, separato dalle raffiche e dalle altre tecniche preparate.',
      );
      return;
    }
    // Check the final, editable selection again after all nested dialogs.
    if (aim != null &&
        !_eivaAimValid(
          aim,
          selection: {
            for (final id in controlledPlan.targetIds)
              id: byId[id]?['fightInstanceId'],
          },
        )) {
      return;
    }
    if (sandTailAttack &&
        !claimSandTail('attack', nonce: '${sandTailPrepared['nonce']}')) {
      return;
    }
    if (openAttack &&
        (!statOpenSkillReady(openId) || !canPayStatOpenAttack(openId))) {
      return;
    }
    final elementalSphereAttack =
        scrollSphere != null ||
        preparedEffects.any(
          (effect) =>
              effect['target'] == oculumElementalSphereEffect &&
              effect['type'] == 'planar',
        );
    if (elementalSphereScrollAvailable?.call() == false) return;
    if (forcedCommand?['kind'] == _necthrallCommandKind &&
        !_necthrallCommandCanExecute(forcedCommand!)) {
      return;
    }
    if (thresholdAttack != null &&
        (!thresholdAttack.available() ||
            _turnSpendRetryScope(encounter) != abilityTurn ||
            controlledPlan.targetIds.length != 1 ||
            !onlineAttackTokens().any(
              (token) =>
                  onlineCombatTokenTag(token) == controlledPlan.targetId &&
                  token['fightInstanceId'] ==
                      byId[controlledPlan.targetId]?['fightInstanceId'],
            ))) {
      return;
    }
    if (riteAttack != null &&
        (!riteAttack.available() ||
            _turnSpendRetryScope(encounter) != abilityTurn ||
            !riteTargetsCurrent(controlledPlan.targetIds))) {
      return;
    }
    if (!_canUseFightCommands(sheetTagAt(schedaCorrente)) ||
        (freeReactionId != null &&
            (freeReaction == null ||
                !identical(freeReaction, onlineCombatRequests[freeReactionId]) ||
                !_availableFreeReaction(freeReaction, sheetTagAt(schedaCorrente))))) {
      return;
    }
    final dominionReceipt = pendingStatOpenDominionPenaltyReceipt();
    if (!maskedPunch &&
        !sandTailAttack &&
        !windStep &&
        !resourceAlreadySpent &&
        sphereSoulOpportunityId == null &&
        freeReactionId == null &&
        schiantoReactionId == null &&
        robotAttack['free'] != true &&
        !(imbrytoadReactionOf != null
            ? await requestUtilitySpend('reazione', preferFreeReaction: false)
            : willRoll ||
                  openAttack ||
                  stat20OculumSphere ||
                  stat20WillSlam ||
                  elementalSphereAttack ||
                  anymareap != null ||
                  goblinRegalStrike > 0
            ? await requestUtilitySpend('azione', preferFreeReaction: false)
            : incomingAttack != null
            ? await spendCounterAttackResource()
            : isLarvalParasite
            ? await requestUtilitySpend('azione')
            : await spendCombatRollResource())) {
      return;
    }
    if (!mounted ||
        currentSheetScrollId() != origin ||
        encounter != onlineCombatEncounterId) {
      return;
    }
    if (!requireConfirmedSheetRoll()) {
      await flushPendingCombatTurnResources();
      return;
    }
    if (materiaMove != null &&
        !await commitStatOpenMateriaApproach(materiaMove)) {
      await flushPendingCombatTurnResources();
      return;
    }
    if (!mounted ||
        currentSheetScrollId() != origin ||
        encounter != onlineCombatEncounterId) {
      return;
    }
    final target = controlledPlan.targetIds
        .map((tag) => '${byId[tag]!['name'] ?? '???'}')
        .join(', ');
    final label =
        '${sphereSoulOpportunityId != null ? 'Attacco di opportunità' : 'Attacco'} contro $target${escapeInterception == null ? '' : ' · 1d16 contro la Fuga'}${controlledPlan.reason.isEmpty ? '' : ' · ${controlledPlan.reason}'}';
    final participatingWeapons =
        thresholdAttack == null &&
            !stat35OculumBlast &&
            !milestoneAttack &&
            robotAttack.isEmpty &&
            !independentTargetDamage &&
            !isLarvalParasite &&
            !sandTailAttack &&
            weldSpiderBeam == null &&
            oculiathRay == null &&
            moonVolley == null &&
            planarState['doppioneCopy'] != true
        ? armiEquipaggiate()
        : const <InventoryItem>[];
    final attackWeapons = participatingWeapons
        .where(oculumEquipmentCanWear)
        .toList();
    final weaponAttackBoosted =
        attackWeapons.isNotEmpty && weaponWearAttackBoosted;
    final preparedDamage = robotAttack.isEmpty
        ? dannoTotale()
        : readIntValue(robotAttack['damage']);
    final angelicRayPrepared = activeStructuredEffects.any(
      (effect) =>
          effect['mode'] == 'prossima_azione' &&
          effect['type'] == 'danno' &&
          oculumIsAngelRayEffectId('${effect['effectId'] ?? ''}'),
    );
    final soulFighterCut = preparedEffects.any(
      (effect) =>
          effect['id'] == oculumSoulFighterCutEffect &&
          effect['type'] == 'danno_percentuale',
    );
    final element = thresholdAttack != null
        ? thresholdAttack.element
        : weldSpiderBeam != null
        ? weldBeamElement
        : frutibushLeaves
        ? 'natura'
        : balenaRay != null
        ? 'acqua'
        : anymareap != null
        ? (anymareapElement.isEmpty ? 'spirituale' : anymareapElement)
        : stat35OculumBlast || stat20OculumSphere || openOculum
        ? 'oculum'
        : soulFighterCut ||
              (oculumIsSoulFighter(sourceMonsterId) &&
                  oculiathRay == null &&
                  robotAttack.isEmpty)
        ? 'spirituale'
        : aculotideCorona
        ? 'perforante'
        : oculiathRay != null
        ? (specificAttackElement.isEmpty ? 'oculum' : specificAttackElement)
        : stat20WillSlam
        ? 'fisico'
        : sandTailAttack
        ? 'terra'
        : robotAttack.isNotEmpty
        ? '${robotAttack['element']}'
        : angelicRayPrepared
        ? 'angelico'
        : oculumNormalizeElementId(controlledPlan.element);
    final sourceTag = sheetTagAt(schedaCorrente);
    final corruptionMastery = skills
        .where(
          (skill) =>
              skill.scrollData['kind'] == 'corruption' ||
              oculumNormalizeText(skill.nome) == 'padrone della corruzione',
        )
        .firstOrNull;
    final publicTechnique = thresholdAttack == null && riteAttack == null
        ? _ritePublicAttack(sourceTag)
        : null;
    final targetEffects = [
      ...?riteAttack?.effects,
      // The base damage is already included by the ordinary attack. Only
      // the second element of the ray needs its own copy of that base.
      if (thresholdAttack != null)
        OculumStructuredEffect(
          id: 'threshold:${thresholdAttack.kind}',
          type: 'danno',
          valueExpression: '${thresholdAttack.bonus}',
          elementType: thresholdAttack.element,
          bypassResistance: thresholdAttack.kind == 'strike',
          recipient: 'nemico',
        ).toJson(),
      if (thresholdAttack?.kind == 'ray')
        OculumStructuredEffect(
          id: 'threshold:ray:magia',
          type: 'danno',
          valueExpression: '${preparedDamage + 5}',
          elementType: 'magia',
          recipient: 'nemico',
        ).toJson(),
      if (scrollSphere != null)
        for (final effect in elementalSphereScrollEffects!)
          if (effect.enabled) effect.toJson(),
      if (angelicRayPrepared)
        OculumStructuredEffect(
          id: 'raggio_angelico_forma_1_0',
          type: 'danno',
          valueExpression: '0',
          elementType: 'angelico',
          mode: 'prossima_azione',
          recipient: 'nemico',
        ).toJson(),
      if (activeStructuredEffectBonus('runic_wound_penalty') > 0)
        OculumStructuredEffect(
          id: 'runic_wound_on_hp',
          type: 'difesa',
          target: 'difesa',
          valueExpression:
              '${-activeStructuredEffectBonus('runic_wound_penalty')}',
          duration: '1',
          mode: 'temporaneo',
        ).toJson(),
      for (final e in activeStructuredEffects)
        if (e['type'] == 'pending_target' &&
            e['effect'] is Map &&
            (e['effect'] as Map)['target'] != oculumOculiathRayRule &&
            (e['effect'] as Map)['target'] != oculumGreaterOculiathRayRule &&
            (e['effect'] as Map)['target'] != oculumAculotideCoronaEffect &&
            (e['effect'] as Map)['target'] != oculumFrutibushLeafSkill &&
            !oculumWeldSpiderSustainTargets.contains(
              (e['effect'] as Map)['target'],
            ) &&
            ((e['effect'] as Map)['target'] != oculumOculiathRayDamageRule ||
                oculiathRay != null &&
                    e['source'] == oculiathRay.entry['source']) &&
            (e['effect'] as Map)['recipient'] != 'alleato')
          {
            ...Map<String, dynamic>.from(e['effect'] as Map),
            'areaDamageBonusPerTarget': readIntValue(e['damageBonusPerTarget']),
          },
    ];
    final directDamage = targetEffects
        .where((e) => e['type'] == 'danno')
        .toList();
    bool hasCorruptionPassive(Map target) =>
        corruptionMastery != null &&
        corruptionSkillCooldown(corruptionMastery).ready &&
        readIntValue(target['level']) > leggiNumero(livelloController) &&
        !targetEffects.any(
          (effect) =>
              effect['type'] == 'stato' &&
              effect['appliedState'] == 'corruzione',
        );
    bool hasMeccanioCriticalEffect(int natural) =>
        robotAttack['kind'] == 'rays' && natural == 20;

    final canHitIntangible = oculumMonsterAttackCanHitIntangible(
      monsterBookEntryById(sourceMonsterId),
      preparedAttackEffects: activeStructuredEffects,
    );
    final manifestationTotal = hiddenEyeStats
        .where((stat) => stat.id == 'manifestazione_potere')
        .firstOrNull;
    final manifestationDamageBonus =
        controlledPlan.choiceId == 'manifestazione_potere'
        ? oculumManifestationAttackDamageBonus(
            manifestationTotal: manifestationTotal == null
                ? 0
                : hiddenEyeTotal(manifestationTotal),
            level: leggiNumero(livelloController),
          )
        : 0;
    var attackOculumDamageBonus = 0;
    final giantDamageBonus = oculumIsCommonGiantFamily(sourceMonsterId)
        ? 15 + 5 * leggiNumero(livelloController)
        : 0;
    final areaDamageBonus = directDamage.fold<int>(
      0,
      (sum, e) => sum + readIntValue(e['areaDamageBonusPerTarget']),
    );
    final flatDamageBonus =
        giantDamageBonus +
        bonusDannoPiatto() +
        manifestationDamageBonus +
        areaDamageBonus;
    final abilityDamageBonus = directDamage.fold<int>(
      0,
      (sum, e) => sum + max(0, readIntValue(e['valueExpression'])),
    );
    final baseDamage = oculumAttackDamageWithAbilityBonus(
      // The species bonus is not included in dannoTotale(), unlike the other
      // flat modifiers. Include it before the shared area splitter removes it.
      preparedDamage:
          preparedDamage +
          giantDamageBonus +
          max(0, shadowDamageForAction - maskedShadowDamage),
      // The pending effect contributes its flat bonus after splitting. It was
      // never part of preparedDamage and must not be subtracted from it.
      fixedBonuses: flatDamageBonus - areaDamageBonus,
      abilityDamageBonus:
          abilityDamageBonus +
          (balenaRay == null
              ? 0
              : oculumBalenaChargeDamage(0, balenaRayConcentrationTurns)),
    );
    final preparedAttack = planarState['preparedSkill'];
    final preparedSkill =
        preparedAttack is Map && preparedAttack['kind'] == 'attacco'
        ? Map<String, dynamic>.from(preparedAttack)
        : <String, dynamic>{};
    final concentrationSheet = schedePersonaggio[schedaCorrente];
    final concentrationPending =
        concentrationSheet['combatConcentrationPending'] == true;
    final unboostedDamagePerTarget = oculumDamagePerTarget(
      baseDamage,
      controlledPlan.targetIds.length,
      flatBonusPerTarget: flatDamageBonus,
    );
    final normalDamagePerTarget = concentrationPending
        ? (unboostedDamagePerTarget * 1.10).ceil()
        : unboostedDamagePerTarget;
    final damagePerTarget = preparedSkill.isEmpty
        ? normalDamagePerTarget
        : oculumDamageWithPercentage(
            normalDamagePerTarget,
            readIntValue(preparedSkill['power']) +
                (preparedSkill['growing'] == true
                    ? 0
                    : max(0, readIntValue(preparedSkill['roll']))),
          );
    if (controlledPlan.targetIds.length > 1 && oculiathRay == null) {
      aggiungiLog(
        '[DANNI AD AREA] Danno base $baseDamage ÷ ${controlledPlan.targetIds.length} colpi, arrotondato per eccesso, + bonus piatto $flatDamageBonus per ogni bersaglio = $damagePerTarget danni a bersaglio. Ogni bersaglio risolve la propria difesa e le proprie resistenze.',
      );
    }
    if (manifestationDamageBonus > 0) {
      aggiungiLog(
        '[MANIFESTAZIONE DEL POTERE] +$manifestationDamageBonus danni per bersaglio (+3 × livello), applicati una volta a ogni bersaglio colpito.',
      );
    }
    final precisionStat =
        const {
          'precisione',
          'precisione_punto_debole',
        }.contains(controlledPlan.choiceId)
        ? hiddenEyeStats.where((stat) => stat.id == 'precisione').firstOrNull
        : null;
    final precisionTotal = precisionStat == null
        ? 0
        : hiddenEyeTotal(precisionStat);
    final id = '$sourceTag:${DateTime.now().microsecondsSinceEpoch}';
    // These describe the attacker at declaration. Paying the skill later
    // must not lower a second, derivative value in the packet.
    final thresholdStats = thresholdAttack == null && riteAttack == null
        ? null
        : (
            power: scoutTotalPowerAt(schedaCorrente),
            will: volontaTotale(),
            total:
                resilienzaTotale() +
                volontaTotale() +
                materiaTotale() +
                oculumTotale(),
          );
    final sourceRewardPower = currentEncounterRewardTotalPower();
    recordFightRewardPowerSample(
      sourceTag,
      sourceRewardPower,
      encounterId: encounter,
    );
    final guardianSword = controlledPlan.choiceId == 'guardian_gold_sword';
    final guardianSwordMultiplier = guardianGoldBeforeOutgoingAttack(
      actionId: id,
      melee: guardianSword,
    );
    evergreenNoteAggression(controlledPlan.targetIds);
    deadlyRecordAttack(id);
    if (robotAttack.isNotEmpty) {
      robotAttack['percentile'] = Random.secure().nextInt(100);
    }
    if (freeReaction != null) {
      freeReaction['reactionUsed'] = true;
      freeReaction['counterAttackId'] = id;
    }
    aggiungiLog(
      '[ATTACCO] $label · ${choices.firstWhere((c) => c.id == controlledPlan.choiceId).name}.${controlledPlan.choiceId == 'vc' ? '' : ' Descrivi l’attacco al Master, anche a voce.'}',
    );
    final maskedPrecision =
        controlledPlan.choiceId == 'precisione_punto_debole';
    final boneVolley = readIntValue(planarState['boneFourSlash']) > 0;
    final laerSword =
        planarState['laerSword'] == true ||
        sourceMonsterId == 'laer' && controlledPlan.choiceId == 'vc';
    final hatTargets =
        oculiathTargets ??
        knightGroups?.map((group) => group.target).toList() ??
        moonTargets ??
        (windStep
            ? List<String>.filled(
                materia35WindStepHits,
                controlledPlan.targetId,
              )
            : cycleSpines > 0
            ? oculumRabbitHatHits(controlledPlan.targetIds, cycleSpines)
            : boneVolley
            ? List<String>.filled(4, controlledPlan.targetIds.first)
            : maskedArrows
            ? oculumRabbitHatHits(controlledPlan.targetIds, maskedArrowCount)
            : maskedVolley
            ? oculumMaskedVolleyOrder(
                controlledPlan.targetIds,
                readIntValue(
                  masked[maskedPrecision ? 'precisionHits' : 'reflexHits'],
                ),
                '${planarState['lastMaskedAttacker'] ?? ''}',
              )
            : rabbitHat
            ? oculumRabbitHatHits(controlledPlan.targetIds, hatStage)
            : controlledPlan.targetIds);
    if (sphereSoulOpportunityId != null &&
        (hatTargets.length != 1 || hatTargets.single != sphereSoulTarget)) {
      aggiungiLog(
        '[SFERA SPIRITUALE] Risolvi prima l’attacco multiplo preparato.',
      );
      return;
    }
    List<int>? aberionInvestment;
    final aberionPrepared = sourceMonsterId == oculumAberionMonsterId
        ? activeStructuredEffects
              .where((effect) => effect['aberionOculumPrepared'] == true)
              .toList()
        : const <Map<String, dynamic>>[];
    if (sourceMonsterId == oculumAberionMonsterId &&
        materia35Attack == null &&
        !openMateria &&
        !stat20WillPressure &&
        cycleStomp == 0 &&
        !hasCondition('oculum_sigillato') &&
        readIntValue(planarState['mortalKiLock']) <= 0) {
      final baseCost = stat35OculumBlast
          ? stat35OculumBlastCost
          : openOculum
          ? statOpenAttackCost(openId)
          : 0;
      final available = oculumTotale() - baseCost;
      if ((oculumPowered || baseCost > 0 || aberionPrepared.isNotEmpty) &&
          available > 0) {
        aberionInvestment = await chooseAberionOculumForHits([
          for (final tag in hatTargets)
            oculumReferenceEncounterTokenName(byId[tag]!),
        ], available);
        if (!mounted ||
            currentSheetScrollId() != origin ||
            encounter != onlineCombatEncounterId) {
          return;
        }
      }
    }
    final negotiate =
        incomingAttack == null &&
        escapeReactionOf == null &&
        freeReactionId == null &&
        schiantoReactionId == null &&
        preparedAttackTotal == null &&
        forcedCommand == null &&
        !isLarvalParasite &&
        !maskedVolley &&
        moonVolley == null &&
        !boneVolley &&
        cycleSpines == 0 &&
        cycleStomp == 0 &&
        (oculiathRay != null ||
            hatTargets.length == hatTargets.toSet().length) &&
        !hatTargets.any(
          (tag) => oculumFateCoreReflects(
            monsterBookEntryById(monsterBookIdForCombatToken(byId[tag]!)),
            '${chosenBodyParts[tag]?['id']}',
          ),
        ) &&
        onlineCombatRequests['escape-return:$sourceTag']?['status'] !=
            'ready' &&
        !planarState.containsKey('totalPowerBurstDamage') &&
        !targetEffects.any(
          (effect) =>
              effect['type'] == 'planar' ||
              effect['target'] == 'explosive_cards_damage',
        ) &&
        _canNegotiateOpposedAttack(hatTargets);
    if (!negotiate && preparedSkill.isNotEmpty) takePreparedSkill('attacco');
    bool oculiathRayStillAvailable() =>
        oculiathRay == null ||
        (identical(pendingOculiathRay?.entry, oculiathRay.entry) &&
            (!oculiathRay.greater || listEquals(rayEyes, oculiathWorkingEyes)));
    bool preparedAttackStillAvailable() =>
        (preparedSkill.isEmpty ||
            identical(planarState['preparedSkill'], preparedAttack)) &&
        elementalSphereScrollAvailable?.call() != false &&
        thresholdAttack?.available() != false &&
        riteAttack?.available() != false &&
        riteTargetsCurrent(controlledPlan.targetIds) &&
        sphereSoulOpportunityStillAvailable() &&
        (forcedCommand?['kind'] != _necthrallCommandKind ||
            _necthrallCommandCanExecute(forcedCommand!)) &&
        oculiathRayStillAvailable();
    String attackPacketId(int hit, String tag) =>
        hatTargets.length == 1 ? id : '$id:$hit:$tag';
    int? stagedFlatAttackBonus;
    int? stagedAttackPercent;
    int? stagedRawTotal;
    Map<String, int>? stagedTargetOffsets;
    final focusRound = readIntValue(referenceTurnEncounter()['round'], fallback: -1);
    final focusRoster = <String, Map<String, dynamic>>{
      for (final token in onlineCombatTokens()) onlineCombatTokenTag(token): token,
    };
    final focusSupport = {
      for (final tag in hatTargets.toSet())
        tag: oculumFocusSupport(
          scope: permissionScope,
          encounter: encounter,
          round: focusRound,
          source: sourceTag,
          target: tag,
          roster: focusRoster,
          history: onlineCombatRequests.values,
        ),
    };
    final focusAccuracy = oculumFocusRollAdjustment(
      vantaggioTiroBonus(),
      defense: false,
    );
    int focusBonus(String tag) => focusSupport[tag] == null ? 0 : focusAccuracy;
    int attackFlatBonus() =>
        (openKnights ? statOpenKnightRollBonusFor(openId) : 0) +
        (openMateria ? statOpenValue(openId, 'precisionBonus') : 0) -
        (dominionReceipt == null
            ? 0
            : readIntValue(_statOpenFightDominionPenalty()?['amount'])) +
        (aimed ? materia35AimPrecisionBonus : 0) +
        (senkaStepPending ? 0 : readIntValue(senkaRuntime['stepRollBonus'])) +
        (robotAttack['kind'] == 'shoulder' ? -3 : 0) +
        (robotAttack['kind'] == 'automatic' ? 6 : 0) +
        (rabbitHat ? oculumRabbitHatRollBonus(hatStage) : 0) +
        (controlledPlan.choiceId == 'vc'
            ? 0
            : lunarAttackBonus + referenceAttackBonus) +
        (maskedVolley && !maskedPrecision ? 5 : 0) +
        (maskedArrows ? (maskedArrowCount == 3 ? 9 : 3) : 0) +
        readIntValue(preparedSkill['rollBonus']) +
        activeStructuredEffectBonus('tiro_attacco') +
        goblinVanish +
        planarAttackRollBonus() -
        artWeakPenalty +
        (maskedShadowActive ? 0 : shadowRollForAction);
    int targetAttack(int roll, String tag) {
      final adjusted = roll + stagedFlatAttackBonus!;
      return adjusted +
          (adjusted * stagedAttackPercent! / 100).floor() +
          stagedTargetOffsets![tag]!;
    }

    var stagedReviewCompleted = false;
    var weaponWearCommitted = false;
    var oculiathResolved = false;
    var sphereScrollCommitted = false;
    List<int>? aberionPaidByHit;
    void resolved(int natural, int total) {
      if (!mounted ||
          currentSheetScrollId() != origin ||
          encounter != onlineCombatEncounterId ||
          !inMapRange()) {
        return;
      }
      if (oculiathRay != null &&
          (!oculiathRayStillAvailable() ||
              !oculiathLiveTargetsInRange(
                oculiathRay,
                sourceTag,
                hatTargets,
              ))) {
        return;
      }
      if (thresholdAttack != null && !thresholdAttack.commit()) return;
      if (riteAttack != null &&
          (!riteTargetsCurrent(controlledPlan.targetIds) ||
              !riteAttack.commit())) {
        return;
      }
      if (scrollSphere != null) {
        if (sphereScrollCommitted ||
            elementalSphereScrollAvailable?.call() == false) {
          return;
        }
        sphereScrollCommitted = true;
        onElementalSphereScrollCommitted?.call(natural, total);
      }
      if (imbrytoadSpitId != null) finishImbrytoadSpit(imbrytoadSpitId);
      final leafDamage = frutibushLeaves
          ? oculumFrutibushLeafDamage(
              totalDamage: dannoTotale(),
              grade: leggiNumero(gradoController),
              form:
                  oculumFrutibushLeafCaps.lastIndexWhere(
                    (cap) => cap < oculiathRay!.count,
                  ) +
                  2,
              enemyTags: hatTargets,
            )
          : const <int>[];
      if (frutibushLeaves && leafDamage.length != hatTargets.length) return;
      final leafTotalDamage = leafDamage.fold<int>(
        0,
        (sum, value) => sum + value,
      );
      if (oculiathRay != null) oculiathResolved = true;
      if (materia35Attack != null &&
          !commitMateria35Attack(materia35Attack, controlledPlan.targetId)) {
        return;
      }
      if (stat35Decisive) {
        if (!will35DecisiveReady) return;
        commitWill35Decisive();
      }
      if (stat35OculumBlast && !commitStat35OculumBlast()) return;
      if (stat20WillSlam) {
        if (!stat20WillSlamReady) return;
        commitStat20WillSlam();
      }
      if (openAttack) {
        if (!statOpenSkillReady(openId) || !canPayStatOpenAttack(openId)) {
          return;
        }
        if (materiaMove != null && !commitStatOpenMateriaMove(materiaMove)) {
          return;
        }
        if (!payStatOpenAttack(openId)) return;
        if (openKnights) total += statOpenKnightRollBonusFor(openId);
        if (openMateria) total += statOpenValue(openId, 'precisionBonus');
        commitStatOpenSkill(openId);
      }
      if (sphereSoulOpportunityId != null &&
          (!sphereSoulOpportunityStillAvailable() ||
              !claimElementalSphereOpportunity(
                targetTag: sphereSoulTarget!,
                sourceTag: sphereSoulSource,
                conditionId: sphereSoulOpportunityId,
              ))) {
        return;
      }
      if (negotiate && preparedSkill.isNotEmpty) takePreparedSkill('attacco');
      if (dominionReceipt != null) {
        total -= takeStatOpenDominionPenalty(receipt: dominionReceipt);
      }
      if (aimed) total += materia35AimPrecisionBonus;
      if (!senkaStepPending) total += consumeSenkaStepBonus();
      final maskedPackets = <Map<String, dynamic>>[];
      final deferredCounterHits = <Map<String, dynamic>>[];
      final weaponWearTargets = <String>{};
      Future<void>? firstCounterResolution;
      final unusedFastDamageBonus =
          consumePendingFastReactionConsequenceBonus();
      if (robotAttack['kind'] == 'shoulder') total -= 3;
      if (robotAttack['kind'] == 'automatic') total += 6;
      if (rabbitHat) total += oculumRabbitHatRollBonus(hatStage);
      if (controlledPlan.choiceId != 'vc') {
        total += lunarAttackBonus + referenceAttackBonus;
      }
      if (maskedVolley && !maskedPrecision) total += 5;
      if (maskedArrows) total += maskedArrowCount == 3 ? 9 : 3;
      total += readIntValue(preparedSkill['rollBonus']);
      total += activeStructuredEffectBonus('tiro_attacco');
      total += goblinVanish;
      if (goblinVanish > 0) {
        goblinVanishBehind(sourceTag, controlledPlan.targetId);
        final targetName = oculumReferenceEncounterTokenName(
          byId[controlledPlan.targetId]!,
        );
        aggiungiLog(
          '[SPARIZIONE DEL RE] Il Re riappare alle spalle di $targetName. +$goblinVanish al tiro.',
        );
      }
      total += planarAttackRollBonus();
      total -= artWeakPenalty;
      if (!maskedShadowActive) total += shadowRollForAction;
      planarState.remove('maskedTeleport');
      total +=
          (total * activeStructuredEffectBonus('attacco_percentuale') / 100)
              .floor();
      planarState.remove('attackRollBonus');
      planarState['vanishTurns'] = 0;
      total +=
          counterBonus +
          (controlledPlan.choiceId == 'schianto' ? schiantoBonus : 0);
      if (!mounted ||
          currentSheetScrollId() != origin ||
          encounter != onlineCombatEncounterId) {
        return;
      }
      final weaponWearTokens = attackWeapons.isEmpty
          ? const <Map<String, dynamic>>[]
          : onlineCombatTokens();
      for (final prepared in aberionPrepared) {
        prepared.remove('aberionOculumPrepared');
      }
      if (aberionPaidByHit == null && aberionInvestment != null) {
        final investment = aberionInvestment;
        final requested = investment.fold(0, (a, b) => a + b);
        final paid = spendOculum(requested);
        aberionPaidByHit = oculumAberionAllocatePaidOculum(investment, paid);
        if (paid > 0) {
          aggiungiLog('[ABERION] $paid Oculum spesi per potenziare i colpi.');
        }
      }
      final aberionPaid = aberionPaidByHit;
      final aberionTotalBonus =
          aberionPaid?.fold(
            0,
            (sum, paid) => sum + oculumAberionDamageBonus(paid),
          ) ??
          0;
      for (final targetTag in controlledPlan.targetIds) {
        final token = byId[targetTag];
        if (token == null) continue;
        final monsterBookId = monsterBookIdForCombatToken(token);
        if (monsterBookId.isNotEmpty) {
          rememberMonsterBookPartyDiscovery(
            monsterBookId,
            seen: true,
            broadcast: true,
          );
        }
      }
      if (concentrationPending && weldSpiderBeam == null) {
        concentrationSheet['combatConcentrationPending'] = false;
        endWeldSpiderBeamConcentration();
        aggiungiLog(
          '[CONCENTRAZIONE] +10% Danni applicato una sola volta alla quota di questo attacco.',
        );
      }
      if (schiantoReactionId != null && schiantoReaction != null) {
        schiantoReaction['schiantoReactionUsed'] = true;
        concentrationSheet.remove('combatSchiantoReactionBonusPending');
        aggiungiLog(
          '[SCHIANTO] Reazione consumata: +10 a Schianto contro l’attaccante.',
        );
      }
      final attackRollDamageBonus = oculumAttackRollDamageBonus(
        sourceTexts: <String>[
          for (final title in titoliCalcolabili)
            if (title.equipaggiato) ...activeTitleQuickTexts(title),
          for (final art in arti)
            if (art.sbloccata && art.inUso) ...activeArtQuickTexts(art),
          for (final item in inventario)
            if (item.equipaggiata) ...activeItemQuickTexts(item),
          for (final skill in skills)
            if (skill.equipaggiata) ...skillQuickCommandTexts(skill),
          buffMalusRapidiController.text,
        ],
        attackChoiceId: controlledPlan.choiceId,
        rollTotal: total,
      );
      final resolvedFlatDamageBonus =
          flatDamageBonus + attackRollDamageBonus + attackOculumDamageBonus;
      final damageTargets = oculiathRay == null
          ? controlledPlan.targetIds.length
          : 1;
      final ordinaryDamagePerTarget = independentTargetDamage
          ? abilityDamageBonus + attackOculumDamageBonus
          : concentrationPending
          ? (oculumDamagePerTarget(
                      baseDamage,
                      damageTargets,
                      flatBonusPerTarget: resolvedFlatDamageBonus,
                    ) *
                    1.10)
                .ceil()
          : oculumDamagePerTarget(
              baseDamage,
              damageTargets,
              flatBonusPerTarget: resolvedFlatDamageBonus,
            );
      final resolvedDamagePerTarget = candyWillSlam
          ? oculumCandyWillSlamDamage(
              dannoTotale(),
              volontaTotale(),
              controlledPlan.targetIds.length,
            )
          : stat20WillPressure
          ? 0
          : openKnights
          ? statOpenKnightDamageFor(openId)
          : stat20OculumSphere
          ? stat20OculumSphereDamage
          : stat20WillSlam
          ? stat20WillSlamDamage(ordinaryDamagePerTarget)
          : stat35OculumBlast
          ? stat35OculumBlastDamage
          : stat35Decisive
          ? will35DecisiveDamage(ordinaryDamagePerTarget * 6)
          : windStep
          ? materia35WindStepDamage(ordinaryDamagePerTarget)
          : ordinaryDamagePerTarget +
                (goblinRegalStrike > 0
                    ? oculumGoblinRegalStrikeBonus(
                        scoutPowerReserveForActiveSheet().current,
                        percent: goblinRegalStrike,
                      )
                    : 0);
      if (attackRollDamageBonus > 0) {
        aggiungiLog(
          '[FORMULA DEL TIRO] $controlledPlan.choiceId $total: +$attackRollDamageBonus Danni per bersaglio dalla formula del dado, arrotondata per difetto. Attacco multiplo: il bonus si applica a ogni bersaglio.',
        );
      }
      if (attackOculumDamageBonus > 0) {
        aggiungiLog(
          '[POTENZIAMENTO] +$attackOculumDamageBonus Danni per bersaglio dal Potenziamento Oculum speso nel tiro.',
        );
      }
      final volenterosiWillBonus = volenterosiAttackWillBonus();
      for (var hit = 0; hit < hatTargets.length; hit++) {
        final selectedTag = hatTargets[hit];
        final priorTargets = hatTargets.take(hit).toList();
        final hitDamage = rabbitHat
            ? oculumRabbitHatDamage(
                max(0, dannoTotale()) + 12 + hatForm * 6,
                priorTargets.toSet().where((t) => t != selectedTag).length,
                priorTargets.where((t) => t == selectedTag).length,
              )
            : 0;
        final selectedToken = byId[selectedTag]!;
        final eligibleCorruptionPassive = hasCorruptionPassive(selectedToken);
        final effectsForTarget = <Map<String, dynamic>>[
          ...targetEffects,
          if (hasMeccanioCriticalEffect(natural))
            OculumStructuredEffect(
              id: 'meccanio_beyond_defense',
              criticalOnly: true,
              type: 'modifica_statistica',
              target: 'meccanio_oltre_difesa',
              valueExpression: '1',
              duration: '1',
              mode: 'temporaneo',
              recipient: 'nemico',
            ).toJson(),
          if (eligibleCorruptionPassive)
            OculumStructuredEffect(
              id: 'corruption_mastery_on_hit',
              type: 'stato',
              recipient: 'nemico',
              appliedState: 'corruzione',
              valueExpression: '1',
              duration: '0',
              resource: 'corruption_mastery:$sourceTag',
              stackable: false,
            ).toJson(),
        ];
        final requestId = attackPacketId(hit, selectedTag);
        final precisionHit = precisionStat == null
            ? const OculumPrecisionHitResult(
                fragilityStages: 0,
                receivedDamagePercent: 100,
              )
            : oculumPrecisionHitResult(
                precisionTotal: precisionTotal,
                percentileRoll: Random.secure().nextInt(100),
                customDamagePercent: 260 + Random.secure().nextInt(91),
              );
        final request = <String, dynamic>{
          'id': requestId,
          'imbrytoadSpitReaction': ?imbrytoadReactionOf,
          if (sandTailAttack) ...{
            'sandTailAttack': true,
            'sandTailClaim': sandTailPrepared['nonce'],
            'meleeAttack': true,
            'melee': true,
          },
          if (boneVolley) ...{
            'boneVolley': true,
            'boneSlashPercent': readIntValue(planarState['boneFourSlash']),
            'boneSlashBase': dannoTotale(),
            'boneHitIndex': hit,
          },
          if (maskedVolley) ...{
            'maskedVolley': true,
            'maskedHitIndex': hit,
            'maskedHitCount': hatTargets.length,
            'maskedSelectedTargets': controlledPlan.targetIds,
          },
          'scope': permissionScope,
          'encounterId': encounter,
          'sourceTag': sourceTag,
          'targetFightInstance':
              '${byId[selectedTag]?['fightInstanceId'] ?? ''}',
          if (sphereSoulOpportunityId == null)
            'activityResource': _writableOnlineCombatTokens()
                .where((t) => combatTokenMatchesSheet(t, sourceTag))
                .firstOrNull?['lastTurnResource'],
          'titleItemIds': equippedItemTitleIds(),
          if (participatingWeapons.any(
            (item) => item.craftData['posteaReactiveSword'] == true,
          ))
            'posteaSwordAttack': true,
          if (participatingWeapons.any(
            (item) => item.craftData['gunblade'] == true,
          ))
            'gunbladeAttack': true,
          if (participatingWeapons.isNotEmpty &&
              wieldsDreadBow &&
              const {'oscuro', 'gravita'}.contains(element))
            'dreadBowIgnoresPhysicalArmor': true,
          'swordBreakerBlade': ?swordBreakerBladeSnapshot(
            participatingWeapons,
            attackElement: element,
          ),
          'sourceTotalPower':
              thresholdStats?.power ?? scoutTotalPowerAt(schedaCorrente),
          if (eligibleCorruptionPassive)
            'corruptionControlChancePercent': readIntValue(
              corruptionMastery?.scrollData['targetControlPercent'],
              fallback: oculumCorruptionMasteryTargetControlPercent,
            ).clamp(0, 100),
          'sourceMonsterBookId': sourceMonsterId,
          _nonLethalAttackKey: declaredSafeHit,
          if (oculumIsGranScostumato(sourceMonsterId))
            _granLevelKey: leggiNumero(livelloController),
          if (boneGoatAphoniaTurns != null)
            oculumBoneGoatAphoniaRule: readIntValue(boneGoatAphoniaTurns),
          if (canHitIntangible) 'canHitIntangible': true,
          'escapeReactionOf': ?escapeReactionOf,
          if (onlineCombatRequests['escape-return:$sourceTag']?['status'] ==
                  'ready' &&
              onlineCombatRequests['escape-return:$sourceTag']?['mode'] ==
                  'velo')
            'escapeReturn': Map<String, dynamic>.from(
              onlineCombatRequests['escape-return:$sourceTag']!,
            ),
          'sourceCelestial': celestialAllegiance,
          'sourceCorrupted': hasCondition('corruzione'),
          if (forcedCommand != null) 'corruptionCommandId': forcedCommand['id'],
          if (planarState['golemBestElementPending'] == true)
            'golemBestElement': true,
          'cycleSolarPercent': readIntValue(
            cycleRules['cycleLunarDamagePercent'],
          ),
          'cycleCriticalCount': readIntValue(planarState['cycleCriticalCount']),
          if (cycleSpines > 0) 'cycleSpines': true,
          if (cycleStomp > 0) 'cycleLunarStomp': cycleStomp,
          if (cycleBite) 'cycleLunarBite': true,
          if (cycleThrow) ...{
            'cycleSkeletonThrow': true,
            'cycleThrowSchianto':
                natural +
                hiddenEyeTotal(
                  hiddenEyeStats.firstWhere((s) => s.id == 'schianto'),
                ),
          },
          'faunaNonLethal':
              monsterBookEntryById(
                sourceMonsterId,
              )?.encounterRules['nonLethal'] ==
              true,
          'faunaRobberyPercent': readIntValue(
            monsterBookEntryById(
              sourceMonsterId,
            )?.encounterRules['robberyPercent'],
            fallback: 75,
          ),
          'sourceMortalKi': mortalKi,
          'scostuPunch': scostuPunch,
          if (scostuPunch) 'scostuCriticalRoll': scostuCriticalRoll,
          'scostuRifle': scostuRifle && !scostuPunch,
          'scostuRifleForm': scostuRifleForm,
          'granLeave': planarState['granLeave'] == true,
          'granCannon': planarState['granCannon'] == true,
          'sourceFirearm':
              faunaFirearmEquipped ||
              scostuRifle ||
              const {
                'scostubanditi',
                'granscostumato',
              }.contains(sourceMonsterId),
          'thunderTeleportFragility':
              planarState['thunderTeleportTarget'] == selectedTag,
          if (maskedIsAbility('masked_angelic_memory'))
            'angelicChaosPercent': maskedParameter('mask_angelic_memory', 25),
          'sourceName': realtimeDisplayName(),
          if (robotAttack.isNotEmpty) 'meccanioAttack': robotAttack,
          if (effectsForTarget.any(
            (effect) => oculumIsAngelRayEffectId('${effect['id'] ?? ''}'),
          )) ...{
            'sourceKarma': karmaTotale(),
          },
          'sourceHelpers': List<dynamic>.from(
            schedePersonaggio[schedaCorrente]['combatHelpLastSources']
                    as List? ??
                [],
          ),
          'sourceHelpersContributions': List<dynamic>.from(
            schedePersonaggio[schedaCorrente]['combatHelpLastContributions']
                    as List? ??
                const [],
          ),
          ...guardianGoldAttackMetadata(melee: guardianSword),
          if (guardianSword) 'meleeAttack': true,
          if (guardianSword) 'melee': true,
          'sourceVelo':
              hiddenEyeStats
                  .where((stat) => stat.id == 'velo')
                  .map(hiddenEyeTotal)
                  .firstOrNull ??
              0,
          'sourceRewardTotalPower': sourceRewardPower,
          'rewardTotalPowerCurrent': sourceRewardPower,
          if (isLarvalParasite) ...{
            'parasiteReflexes': parasiteReflexes,
            'parasiteDamage': dannoTotale(),
            'parasiteDefense': difesa(),
          },
          'sourceChaos': identityIsChaos,
          'chaosTurn': '${planarState['chaosEncounter']}:$playerReportedTurn',
          'chaosPercentile': Random.secure().nextInt(100),
          'sourceMovement': movimento(),
          'sourceTransparency': activeConditions.any(
            (c) => c.conditionType == 'trasparenza',
          ),
          'sourceInvisibility': activeConditions.any(
            (c) => c.conditionType == 'invisibile',
          ),
          'targetTag': selectedTag,
          if (rangeBand != null) 'mapRangeMeters': rangeBand.metres,
          'targetLevel': readIntValue(byId[selectedTag]?['level']),
          'lusierBeyondDefense': lusierReplyBonus(selectedTag).beyondDefense,
          if (chosenBodyParts.containsKey(selectedTag))
            'targetBodyPart': chosenBodyParts[selectedTag]!['id'],
          if (chosenBodyParts.containsKey(selectedTag))
            'targetBodyPartLabel': chosenBodyParts[selectedTag]!['label'],
          'targetName': '${byId[selectedTag]!['name'] ?? '???'}',
          'attackGroupId': id,
          'focusRound': focusRound,
          'focusSupportId': ?focusSupport[selectedTag],
          if (stagedReviewCompleted) 'opposedRollFinal': true,
          'choice': controlledPlan.choiceId,
          if (controlledPlan.choiceId == 'precisione_punto_debole')
            'targetWeakPointPrecision': true,
          'riteAttackEffect': ?publicTechnique?.id,
          if (riteAttack != null)
            'abilityName': riteAttack.name
          else if (thresholdAttack != null) ...{
            'abilityName': thresholdAttack.name,
            'thresholdAttack': thresholdAttack.kind,
            'ranged': const {'echo', 'ray'}.contains(thresholdAttack.kind),
            'meleeAttack': const {
              'strike',
              'lever',
            }.contains(thresholdAttack.kind),
          } else if (publicTechnique != null)
            'abilityName': publicTechnique.name
          else if (effectsForTarget.isNotEmpty)
            'abilityName': activeStructuredEffects
                .where((effect) => effect['type'] == 'pending_target')
                .map((effect) => '${effect['source'] ?? ''}')
                .where((name) => name.isNotEmpty)
                .toSet()
                .join(' + '),
          'reason': controlledPlan.reason,
          'attack': stagedReviewCompleted
              ? targetAttack(stagedRawTotal!, selectedTag)
              : total -
                    readIntValue(chosenBodyParts[selectedTag]?['penalty']) +
                    lusierReplyBonus(selectedTag).accuracy +
                    scostuVeteranAccuracyAgainst(selectedTag) +
                    focusBonus(selectedTag),
          'natural': natural,
          'dieFaces': attackRollFaces,
          if (rabbitHat) 'rabbitHatAdaptRoll': Random.secure().nextInt(100),
          'damage':
              (rabbitHat
                  ? hitDamage
                  : thunderBot
                  ? oculumThunderBotExplosionDamage(hpCorrenti(), dannoTotale())
                  : robotAttack['kind'] == 'missile'
                  ? readIntValue(robotAttack['damage'])
                  : robotAttack['kind'] == 'shoulder'
                  ? readIntValue(robotAttack['damage']) ~/
                        controlledPlan.targetIds.length
                  : robotAttack['kind'] == 'lightning'
                  ? (readIntValue(robotAttack['damage']) *
                            (1 + .35 * (controlledPlan.targetIds.length - 1)) /
                            controlledPlan.targetIds.length)
                        .floor()
                  : isLarvalParasite
                  ? 0
                  : resolvedDamagePerTarget +
                        corruptionRevengeDamage(selectedTag)) +
              unusedFastDamageBonus,
          'unusedFastDamageBonus': unusedFastDamageBonus,
          'damageTotal':
              (resolvedDamagePerTarget + unusedFastDamageBonus) *
              controlledPlan.targetIds.length,
          'damageBasePacket': baseDamage,
          'damageBonusPerTarget':
              resolvedFlatDamageBonus + corruptionRevengeDamage(selectedTag),
          'damageTargetCount': controlledPlan.targetIds.length,
          if (precisionStat != null) ...{
            'precisionTotal': precisionTotal,
            'precisionFragilityStages': precisionHit.fragilityStages,
            'precisionDamagePercent': precisionHit.receivedDamagePercent,
          },
          'effects': effectsForTarget,
          if (effectsForTarget.any(
            (effect) => effect['target'] == oculumBiterBiteEffect,
          ))
            'sanguifangTotalDamage': dannoTotale(),
          'sourceWill': thresholdStats?.will ?? volontaTotale(),
          'sourcePlanarStats':
              thresholdStats?.total ??
              resilienzaTotale() +
                  volontaTotale() +
                  materiaTotale() +
                  oculumTotale(),
          'baseAttack':
              effectsForTarget.isEmpty &&
              !activeStructuredEffects.any(
                (e) => e['mode'] == 'prossima_azione',
              ),
          'element': rabbitHat
              ? const [
                  'fuoco',
                  'acqua',
                  'gelo',
                  'vento',
                  'fulmine',
                  'luce',
                  'buio',
                ][Random.secure().nextInt(7)]
              : element,
          'level': activeCriticalLevel(),
          'grade': activeCriticalGrade(),
          'difficulty': balenaOutgoingDifficulty(sourceMonsterId),
          'forcedCritical':
              (natural == 19 &&
                  hasPlanarTechnique('blade_skull_critical') &&
                  const {'taglio', 'fisico_taglio'}.contains(element)) ||
              freeReactionId != null &&
                  freeReaction?['criticalReaction'] == true,
          'reactionOf': freeReactionId,
          if (schiantoReactionId != null) ...{
            'schiantoReactionOf': schiantoReactionId,
            'schiantoReactionBonus': schiantoBonus,
          },
          'status': 'pending',
          'createdAt': DateTime.now().toIso8601String(),
        };
        if (maskedArrows) {
          request['damage'] =
              (dannoTotale() / maskedArrowCount).floor() +
              4 +
              readIntValue(masked['form']) * 5;
          request['element'] = maskedArrowCount == 3 ? 'angelico' : 'solare';
          request['abilityName'] =
              '${maskedArrowCount == 3 ? 'Arco angelico' : 'Arco solare'} · freccia ${hit + 1}/$maskedArrowCount';
        } else if (maskedPunch) {
          request['damage'] = oculumMaskedPunchDamage(
            dannoTotale() + unusedFastDamageBonus,
            total,
            readIntValue(masked['form']),
          );
          request['abilityName'] = 'Pugno serio';
        } else if (maskedVolley) {
          request['damage'] = oculumMaskedVolleyDamage(
            dannoTotale() + unusedFastDamageBonus,
            controlledPlan.targetIds.length,
            maskedPrecision,
          );
          request['abilityName'] =
              'Concatenazione · ${maskedPrecision ? 'Precisione' : 'Riflessi'} · ${hit + 1}/${hatTargets.length}';
        }
        if (scostuPunch) request['abilityName'] = 'Prendi questo, stronzo!';
        if (weldSpiderBeam != null) {
          request['abilityName'] = 'Raggio al plasma';
          request['baseAttack'] = false;
          request['ranged'] = true;
        }
        if (boneVolley) {
          request['damage'] = oculumBoneSlashDamage(
            dannoTotale(),
            0,
            readIntValue(planarState['boneFourSlash']),
          );
          request['abilityName'] = 'Quattro Slash · ${hit + 1}/4';
        }
        if (laerSword) {
          request['damage'] = readIntValue(request['damage']) + total;
          request['abilityName'] = 'Spada · Laer';
        }
        if (cycleSpines > 0) {
          request['damage'] =
              baseDamage +
              4 * max(1, readIntValue(planarState['cycleSpineForm']));
          request['abilityName'] =
              'Aculei ghiacciati · ${hit + 1}/${hatTargets.length}';
          request['cycleSpineBaseDamage'] = readIntValue(request['damage']);
          request['damage'] = readIntValue(request['cycleSpineBaseDamage']);
        }
        if (forcedCommand != null) {
          forcedCommand['executionResourceClaimed'] = true;
        }
        if (freeReaction?['corruptionMentalCounter'] == true) {
          request['damage'] = corruptionMentalCounterDamage();
          request['element'] = 'spirituale';
          request['effects'] = [
            ...(request['effects'] as List? ?? []),
            OculumStructuredEffect(
              type: 'stato',
              appliedState: 'confusione',
              target: 'confusione',
              valueExpression: '1',
              duration: '1',
              recipient: 'bersaglio',
            ).toJson(),
          ];
          request['abilityName'] = 'Impulso mentale di risposta';
        }
        final slimeCrash = targetEffects
            .where((e) => e['id'] == 'rock_slime_open_crash')
            .firstOrNull;
        if (slimeCrash != null) {
          request['damage'] = max(
            0,
            readIntValue(slimeCrash['valueExpression']),
          );
          request['abilityName'] = 'Masso Slime · caduta';
        }
        if (cycleStomp > 0) {
          request['damage'] = 0;
          request['abilityName'] = 'Pedata del voto lunare';
        }
        if (request['baseAttack'] == true) {
          faunaRecordBaseAttack(id);
          request['damage'] =
              readIntValue(request['damage']) + deadlyBaseAttackBonus();
        }
        if (isBanditFamily && banditTargetMarked(byId[selectedTag]!)) {
          request['banditVendetta'] = true;
        }
        if (planarState['granLeave'] == true) {
          request['damage'] = readIntValue(request['damage']) + total;
          request['abilityName'] = 'Levati dal cazzo!';
        }
        if (planarState['granCannon'] == true) {
          request['abilityName'] = 'Vaffanculo!';
        }
        if (scostuRifle && !scostuPunch) {
          request['abilityName'] = 'Fucile schivata';
          if (scostuRifleForm == 1 && faunaReceipt('rifle:$id')) {
            planarState['scostuRifleAmmo'] = max(
              0,
              readIntValue(planarState['scostuRifleAmmo']) - 1,
            );
          }
        }
        if (isAutonomousMecha) {
          request['damage'] = oculumMechaSoloDamage(
            readIntValue(request['damage']),
          );
          request['mechaAutonomous'] = true;
        }
        if (request['banditVendetta'] == true) {
          request['damage'] = (readIntValue(request['damage']) * 1.25).floor();
        }
        lusierReplyBonus(selectedTag, consume: true);
        if (isLusierDerision(request)) {
          request['damage'] = 0;
          request['baseAttack'] = false;
        } else if ((request['effects'] as List? ?? []).whereType<Map>().any(
          (e) => '${e['id']}'.startsWith('senka_grapple_'),
        )) {
          request['damage'] = 0;
          request['baseAttack'] = false;
        } else {
          applyTotalPowerBurstAttack(request);
        }
        if (!claimExplosiveCards(request)) return;
        claimLusierTitleAttack(request, controlledPlan.targetIds.length);
        claimBottledCloudAttack(request, controlledPlan.targetIds.length);
        claimSenkaAttack(request);
        if (guardianSword) {
          request['damage'] =
              (readIntValue(request['damage']) * guardianSwordMultiplier)
                  .floor();
          request['element'] = 'solare';
          request['abilityName'] = 'Spadone d’oro';
        }
        if (moonVolley?['lunarGuardian'] == true) {
          lunarGuardianConfigureOutgoingAttack(
            request,
            selectedToken,
            moonVolley!,
            hit,
            hatTargets.length,
          );
        } else if (moonVolley != null) {
          final solar =
              monsterBookIdForCombatToken(selectedToken).contains('solare') ||
              '${selectedToken['race'] ?? ''} ${selectedToken['type'] ?? ''}'
                  .toLowerCase()
                  .contains('solare');
          request['damage'] =
              readIntValue(moonVolley['damagePerCut']) * (solar ? 2 : 1);
          request['element'] = 'lunare';
          request['baseAttack'] = false;
          request['senkaMoonCut'] = true;
          request['abilityName'] =
              'Tagli lunari · ${hit + 1}/${hatTargets.length}';
        }
        if (candyWillSlam) {
          request['abilityName'] = 'Schianto di Volontà';
          request['baseAttack'] = false;
          request['damage'] = resolvedDamagePerTarget;
        }
        if (frutibushLeaves) {
          request['abilityName'] =
              'Foglie Lama · ${hit + 1}/${hatTargets.length}';
          request['baseAttack'] = false;
          request['frutibushLeaf'] = true;
          request['ranged'] = true;
          if (hatTargets.length > 1 && !stagedReviewCompleted) {
            request['oculiathRayVolley'] = true;
          }
          request['damage'] = leafDamage[hit];
          request['damageTotal'] = leafTotalDamage;
          request['damageTargetCount'] = hatTargets.length;
        } else if (aculotideCorona) {
          final total = resolvedDamagePerTarget + unusedFastDamageBonus;
          request['abilityName'] =
              'Corona di aculei · ${hit + 1}/${hatTargets.length}';
          request['baseAttack'] = false;
          request['aculotideSpine'] = true;
          request['ranged'] = true;
          if (hatTargets.length > 1 && !stagedReviewCompleted) {
            request['oculiathRayVolley'] = true;
          }
          request['damage'] = hatTargets.length == 1
              ? total
              : oculumAculotideSpineDamage(total, hit);
          request['damageTotal'] = total;
          request['damageTargetCount'] = hatTargets.length;
        } else if (oculiathRay != null) {
          final primaryDamage = resolvedDamagePerTarget + unusedFastDamageBonus;
          final eye = oculiathRay.greater ? rayEyes[hit] : 1;
          final primaryCount = hasPrimaryRay ? 1 : 0;
          request['abilityName'] = oculiathRay.greater
              ? 'Raggi oculari · ${eye == 1 ? 'raggio principale' : 'raggio secondario ${eye - 1}'}'
              : 'Raggio oculare';
          request['baseAttack'] = false;
          if (oculiathRay.greater) request['oculiathEye'] = eye;
          if (hatTargets.length > 1 && !stagedReviewCompleted) {
            request['oculiathRayVolley'] = true;
            request['oculiathRange'] = oculiathRay.range;
          }
          request['damage'] = oculumOculiathRayDamage(
            primaryDamage + corruptionRevengeDamage(selectedTag),
            reduction: eye == 1 ? 0 : oculiathRay.reduction,
          );
          request['damageTotal'] =
              primaryCount * primaryDamage +
              (hatTargets.length - primaryCount) *
                  oculumOculiathRayDamage(
                    primaryDamage,
                    reduction: oculiathRay.reduction,
                  );
          request['damageTargetCount'] = hatTargets.length;
        }
        if (milestoneAttack) {
          request['baseAttack'] = false;
          if (stat20WillSlam) {
            request['abilityName'] = 'Schianto Pesante';
            request['stat20WillSlam'] = true;
          } else if (stat20WillPressure) {
            request['abilityName'] = 'Pressione Pesante';
            request['damage'] = 0;
            request.addAll(stat20WillPressurePayload());
          } else if (stat20OculumSphere) {
            request['abilityName'] = 'Sfera di Oculum';
            request['damage'] = stat20OculumSphereDamage;
            request['stat20OculumSphere'] = true;
            request['stat20OculumSphereFactor'] = stat20OculumSphereFactor;
          } else if (openAttack) {
            request['statOpenId'] = openId;
            final materiaPermit = materiaMove?.remote?['proof'];
            if (materiaPermit != null) {
              request['statOpenMateriaPermit'] = materiaPermit;
            }
            final group = knightGroups?[hit];
            if (group != null) {
              request['abilityName'] =
                  '${statOpenName(openId)} · gruppo ${hit + 1} · ${group.hits} colpi';
              request['statOpenGroupHits'] = group.hits;
              request['damage'] = resolvedDamagePerTarget;
              request['damageTotal'] =
                  resolvedDamagePerTarget *
                  knightGroups!.fold<int>(0, (sum, item) => sum + item.hits);
            } else {
              request['abilityName'] = statOpenSkillName(openId);
              request['damage'] = statOpenAttackDamage(
                openId,
                damage: preparedDamage,
                level: activeCriticalLevel(),
                power: scoutPowerReserveForActiveSheet().current,
                targets: hatTargets.length,
                index: hit,
              );
              final penalty = statOpenAttackPenalty(openId);
              if (penalty > 0) request['statOpenDominionPenalty'] = penalty;
            }
          }
        }
        if (stat35Attack) {
          request['abilityName'] = stat35Decisive
              ? 'Colpo Decisivo'
              : stat35OculumBlast
              ? 'Scarica Oculum'
              : windStep
              ? 'Wind Step · ${hit + 1}/${hatTargets.length}'
              : 'Colpo ben mirato';
          if (windStep) request['stat35WindStep'] = true;
          if (stat35OculumBlast) request['baseAttack'] = false;
        }
        if (volenterosiWillBonus > 0 && readIntValue(request['damage']) > 0) {
          final share = oculumStatOpenDamageShare(
            volenterosiWillBonus,
            hatTargets.length,
            hit,
          );
          request['damage'] = readIntValue(request['damage']) + share;
          request['damageTotal'] =
              readIntValue(request['damageTotal']) + volenterosiWillBonus;
          if (share > 0) request['volenterosiWillBonus'] = share;
        }
        if (aberionPaid != null && aberionPaid[hit] > 0) {
          final paid = aberionPaid[hit];
          request['damage'] =
              readIntValue(request['damage']) + oculumAberionDamageBonus(paid);
          request['aberionOculumSpent'] = paid;
        }
        if (aberionTotalBonus > 0) {
          request['damageTotal'] =
              readIntValue(request['damageTotal']) + aberionTotalBonus;
        }
        if (participatingWeapons.isNotEmpty &&
            cycleStomp == 0 &&
            slimeCrash == null &&
            freeReaction?['corruptionMentalCounter'] != true &&
            request['senkaShadowStep'] != true &&
            request['bottledCloudAttackPrepared'] != true &&
            !isLusierDerision(request) &&
            !(request['effects'] as List? ?? const []).whereType<Map>().any(
              (effect) =>
                  effect['target'] == 'explosive_cards_damage' ||
                  '${effect['id']}'.startsWith('senka_grapple_'),
            ) &&
            !bottledCloudAttackInterrupted(request) &&
            escapeAttackAllowed(request) &&
            !escapeTokenIsOut(selectedTag)) {
          if (attackWeapons.isNotEmpty) weaponWearTargets.add(selectedTag);
          final charge = _vitaliumWeaponSnapshot(participatingWeapons);
          if (charge != null) request[_vitaliumWeaponClaim] = charge;
        }
        if (oculumFateCoreReflects(
          monsterBookEntryById(monsterBookIdForCombatToken(byId[selectedTag]!)),
          '${request['targetBodyPart']}',
        )) {
          request['kind'] = 'fate_core_reflection';
          request['status'] = 'resolved';
          onlineCombatRequests[requestId] = request;
          unawaited(applyFateCoreReflection(request));
          unawaited(sendOnlineCombatRequest(request));
          continue;
        }
        if (incomingAttack != null && hit > 0) {
          deferredCounterHits.add(request);
        } else if (incomingAttack != null) {
          request['id'] = 'counter:${incomingAttack['id']}';
          incomingAttack['counterAttackResponse'] = request;
          firstCounterResolution = applyResolvedOnlineDefense(
            incomingAttack,
            'controattacco',
            total + readIntValue(request['totalPowerBurstAccuracy']),
            defenseNatural: natural,
          );
        } else if (request['oculiathRayVolley'] == true ||
            moonVolley != null ||
            maskedVolley ||
            boneVolley ||
            cycleSpines > 0) {
          maskedPackets.add(request);
        } else {
          if (weldSpiderBeam != null) {
            sustainWeldSpiderBeam(request, preparedEffects);
          }
          onlineCombatRequests[requestId] = request;
          receiveLocalCombatAttack(request);
          unawaited(sendOnlineCombatRequest(request));
        }
      }
      if (materiaMove != null &&
          !commitStatOpenMateriaMove(materiaMove, after: true, attackId: id)) {
        aggiungiLog(
          '[OPEN MATERIA] Il rientro previsto non è più raggiungibile.',
        );
      }
      if (oculiathRay != null &&
              hatTargets.length > 1 &&
              !stagedReviewCompleted ||
          moonVolley != null ||
          maskedVolley ||
          boneVolley ||
          cycleSpines > 0) {
        startMaskedVolley(maskedPackets);
      }
      if (!weaponWearCommitted && weaponWearTargets.isNotEmpty) {
        weaponWearCommitted = true;
        recordWeaponAttackWear(
          attackWeapons,
          weaponWearTargets,
          weaponWearTokens,
          boosted:
              weaponAttackBoosted ||
              readIntValue(preparedSkill['rollBonus']) > 0,
        );
      }
      planarState.remove('boneFourSlash');
      planarState.remove('cycleSpines');
      planarState.remove('cycleSpineForm');
      planarState.remove('cycleLunarStomp');
      planarState.remove('cycleLunarBite');
      planarState.remove('cycleSkeletonThrow');
      planarState.remove('golemBestElementPending');
      planarState.remove('laerSword');
      if (firstCounterResolution != null) {
        unawaited(
          firstCounterResolution.then((_) {
            if (!mounted || encounter != onlineCombatEncounterId) return;
            if (maskedVolley || cycleSpines > 0) {
              startMaskedVolley(deferredCounterHits);
            } else {
              for (final request in deferredCounterHits) {
                dispatchMaskedVolleyPacket(request);
              }
            }
          }),
        );
      }
      if (shadowDamageForAction > 0 || shadowRollForAction > 0) {
        consumeMaskedShadowAction();
      }
      if (maskedPunch || maskedVolley || maskedArrows) {
        planarState.remove('maskedAttack');
        planarState.remove('scostuPunch');
        planarState.remove('granLeave');
        planarState.remove('granCannon');
      }
      if (suicideExplosion) {
        currentHpController.text = '0';
        feriteMorte = _OculumHomeDeathRules.deathWoundLimit;
        sourceSheet['currentHp'] = '0';
        sourceSheet['feriteMorte'] = _OculumHomeDeathRules.deathWoundLimit;
        aggiungiLog(
          '[ESPLOSIONE SUICIDA] ${thunderBot ? 'Il Thunder Bot' : 'Il Goblin Kamikaze'} muore dopo aver lanciato l’attacco contro tutti gli avversari.',
        );
        syncCurrentSheetDeathStateToInitiative();
        sendRealtimeHpChanged();
      }
      programmaSalvataggio();
    }

    if (rabbitHat) {
      planarState.remove('rabbitHatStage');
      planarState.remove('rabbitHatPaidTurn');
    }
    final allFateCores = controlledPlan.targetIds.every(
      (tag) => oculumFateCoreReflects(
        monsterBookEntryById(monsterBookIdForCombatToken(byId[tag]!)),
        '${chosenBodyParts[tag]?['id']}',
      ),
    );
    bool targetsAvailableForFortune() {
      if (!inMapRange()) return false;
      final active = onlineAttackTokens().map(onlineCombatTokenTag).toSet();
      if (freeReactionId != null && freeReaction != null) {
        final reactionTarget = '${freeReaction['sourceTag'] ?? ''}';
        final currentTokens = onlineCombatTokens();
        final actorActive = currentTokens.any(
          (token) =>
              combatTokenMatchesSheet(token, sourceTag) &&
              _canIssueFightCommand(token),
        );
        final mentalCounter =
            freeReaction['status'] == 'counter_available' &&
            freeReaction['kind'] == 'corruption_command' &&
            freeReaction['masterAuthorized'] == true &&
            freeReaction['controlSuccess'] == false &&
            freeReaction['corruptionMentalCounter'] == true;
        // This action already claimed the free reaction before showing the
        // roll. Preserve only that same live authorization, not a replacement
        // request or a reaction subsequently claimed by another action.
        if (!identical(onlineCombatRequests[freeReactionId], freeReaction) ||
            freeReaction['scope'] != permissionScope ||
            freeReaction['encounterId'] != encounter ||
            freeReaction['targetTag'] != sourceTag ||
            (freeReaction['status'] != 'resolved' && !mentalCounter) ||
            freeReaction['freeReaction'] != true ||
            freeReaction['reactionUsed'] != true ||
            freeReaction['counterAttackId'] != id ||
            controlledPlan.targetIds.length != 1 ||
            controlledPlan.targetId != reactionTarget ||
            !controlsOnlineCombatSheet(sourceTag) ||
            !actorActive ||
            outsideFight ||
            totalPowerExhausted) {
          return false;
        }
        // As in the planner, the authenticated source can precede its token.
        // A known token that has become ineligible must not be reintroduced.
        if (!currentTokens.any(
          (token) => onlineCombatTokenTag(token) == reactionTarget,
        )) {
          active.add(reactionTarget);
        }
      }
      return elementalSphereScrollAvailable?.call() != false &&
          thresholdAttack?.available() != false &&
          riteAttack?.available() != false &&
          riteTargetsCurrent(controlledPlan.targetIds) &&
          sphereSoulOpportunityStillAvailable() &&
          controlledPlan.targetIds.every(active.contains) &&
          (oculiathRay == null ||
              oculiathLiveTargetsInRange(oculiathRay, sourceTag, hatTargets));
    }

    Future<({int natural, int total, int fortune, String note})?> reviewAttack(
      int natural,
      int faces,
      int total,
      int Function(int) totalForNatural,
      bool chaosAtRoll,
    ) async {
      final scope = permissionScope;
      final current = (sheetFeedbackTarget, activeCampaignId);
      final turn = _turnSpendRetryScope(encounter);
      final combatTokens = onlineCombatTokens();
      String fightId(Iterable<Map<String, dynamic>> tokens, String tag) =>
          '${tokens.where((token) => onlineCombatTokenTag(token) == tag).firstOrNull?['fightInstanceId'] ?? ''}';
      bool sameFight() {
        final now = onlineCombatTokens();
        return [
          sourceTag,
          ...hatTargets,
        ].every((tag) => fightId(now, tag) == fightId(combatTokens, tag));
      }

      bool sameTurn() =>
          mounted &&
          scope == permissionScope &&
          current == (sheetFeedbackTarget, activeCampaignId) &&
          encounter == onlineCombatEncounterId &&
          _turnSpendRetryScope(encounter) == turn &&
          controlsOnlineCombatSheet(sourceTag) &&
          sameFight() &&
          currentCombatIsActive();
      bool isCurrent() =>
          sameTurn() &&
          targetsAvailableForFortune() &&
          !outsideFight &&
          preparedAttackStillAvailable();
      if (!isCurrent()) return null;
      stagedFlatAttackBonus = attackFlatBonus();
      stagedAttackPercent = activeStructuredEffectBonus('attacco_percentuale');
      stagedTargetOffsets = {
        for (final tag in hatTargets)
          tag:
              counterBonus +
              (controlledPlan.choiceId == 'schianto' ? schiantoBonus : 0) -
              readIntValue(chosenBodyParts[tag]?['penalty']) +
              lusierReplyBonus(tag).accuracy +
              scostuVeteranAccuracyAgainst(tag) +
              focusBonus(tag),
      };
      final requests = <String, Map<String, dynamic>>{};
      for (var hit = 0; hit < hatTargets.length; hit++) {
        final tag = hatTargets[hit];
        final packetId = attackPacketId(hit, tag);
        requests[packetId] = {
          'id': packetId,
          'attackGroupId': id,
          'focusRound': focusRound,
          'focusSupportId': ?focusSupport[tag],
          'scope': scope,
          'encounterId': encounter,
          'sourceTag': sourceTag,
          'sourceFightInstance': fightId(combatTokens, sourceTag),
          'sourceName': realtimeDisplayName(),
          'sourceVelo': escapeSubtraitAt(schedaCorrente, 'velo'),
          'targetTag': tag,
          'targetFightInstance': fightId(combatTokens, tag),
          'targetName': byId[tag]?['name'],
          'attack': targetAttack(total, tag),
          'difficulty': balenaOutgoingDifficulty(sourceMonsterId),
          'comparison': 'roll',
          'choice': controlledPlan.choiceId,
          'element': element,
          'attackHasEffects':
              targetEffects.isNotEmpty ||
              hasMeccanioCriticalEffect(natural) ||
              hasCorruptionPassive(byId[tag]!),
          'sourceMonsterBookId': sourceMonsterId,
          _nonLethalAttackKey: declaredSafeHit,
          if (oculumIsGranScostumato(sourceMonsterId))
            _granLevelKey: leggiNumero(livelloController),
          if (thresholdAttack != null) 'abilityName': thresholdAttack.name,
          if (riteAttack != null) 'abilityName': riteAttack.name,
          'targetBodyPart': ?chosenBodyParts[tag]?['id'],
          'targetBodyPartLabel': ?chosenBodyParts[tag]?['label'],
          'baseAttack':
              oculiathRay == null &&
              targetEffects.isEmpty &&
              !activeStructuredEffects.any(
                (e) => e['mode'] == 'prossima_azione',
              ),
          'sourcePlanarStats':
              resilienzaTotale() +
              volontaTotale() +
              materiaTotale() +
              oculumTotale(),
          'canHitIntangible': canHitIntangible,
        };
      }
      // Isolate this roll while waiting. A replay of an unrelated packet
      // must not collect its Action and advance the Master to the next turn.
      final reserved = pendingOnlineCombatTurnResourceSpends.where((cost) =>
          cost['sheetTag'] == sourceTag &&
          cost[_turnSpendRetryScopeField] == turn &&
          cost['activityComplete'] != true &&
          !cost.containsKey(_turnSpendRetryTurnField)).toList();
      pendingOnlineCombatTurnResourceSpends.removeWhere(reserved.contains);
      try {
        final answer = await _reviewOpposedAttack(
          label: label,
          chaosAtRoll: chaosAtRoll,
          group: id,
          requests: requests,
          natural: natural,
          faces: faces,
          total: total,
          totalForNatural: totalForNatural,
          targetAttack: targetAttack,
          isCurrent: isCurrent,
        );
        stagedReviewCompleted = answer != null;
        stagedRawTotal = answer?.total;
        return answer;
      } finally {
        // Only the original turn can submit these costs (once, even on an
        // area attack). A new fight or owner must never inherit them.
        if (reserved.isNotEmpty && sameTurn()) {
          pendingOnlineCombatTurnResourceSpends.insertAll(0, reserved);
        }
      }
    }

    if (allFateCores) {
      resolved(0, 0);
      finishArtWeakPointAction();
    } else if (preparedAttackTotal != null) {
      resolved(preparedAttackNatural ?? 0, preparedAttackTotal);
    } else if (willRoll) {
      await tiraValoreSpeciale(
        'Volontà',
        volontaTotale(),
        rollFaces: attackRollFaces,
        attackRoll: true,
        actionLabel: label,
        onResolved: resolved,
        canCommitFortuneRoll: targetsAvailableForFortune,
        reviewOpposed: negotiate ? reviewAttack : null,
      );
    } else if (controlledPlan.choiceId == 'vc') {
      await tiraValoreSpeciale(
        laerSword ? 'Spada' : 'VC',
        laerSword
            ? volontaTotale() ~/ 2 + (sourceMonsterId == 'laer' ? 10 : 0)
            : vc(),
        applyGlobalRollModifier: false,
        rollFaces: attackRollFaces,
        attackRoll: true,
        consumePreparedAttackEffects: oculiathRay == null,
        oculumPowered: oculumPowered,
        actionLabel: label,
        onOculumDamageBonus: (bonus) => attackOculumDamageBonus = bonus,
        onResolved: resolved,
        canCommitFortuneRoll: targetsAvailableForFortune,
        reviewOpposed: negotiate ? reviewAttack : null,
      );
    } else {
      final stat = hiddenEyeStats
          .where(
            (s) =>
                s.id ==
                    (controlledPlan.choiceId == 'precisione_punto_debole'
                        ? 'precisione'
                        : controlledPlan.choiceId) &&
                (oculumCombatSubtraitSelectable(s) ||
                    ((aimed || openMateria) && s.id == 'precisione')),
          )
          .firstOrNull;
      if (stat == null) return;
      await tiraSottotrattoOcchio(
        stat,
        rollFaces: attackRollFaces,
        actionLabel: label,
        appliesAttackDamageBonus: true,
        oculumPowered: oculumPowered,
        onOculumDamageBonus: (bonus) => attackOculumDamageBonus = bonus,
        onResolved: resolved,
        canCommitFortuneRoll: targetsAvailableForFortune,
        reviewOpposed: negotiate ? reviewAttack : null,
      );
      if (!mounted || currentSheetScrollId() != origin) return;
      if (!negotiate || stagedReviewCompleted) {
        clearMeccanioAttack();
        if (consumeNextAttackStructuredEffects()) {
          aggiungiLog(
            '$label · Danni per bersaglio $damagePerTarget, bonus del prossimo attacco consumati una sola volta.',
          );
        }
      }
    }
    if (negotiate &&
        !stagedReviewCompleted &&
        mounted &&
        currentSheetScrollId() == origin &&
        encounter == onlineCombatEncounterId) {
      await flushPendingCombatTurnResources();
    }
    if (oculiathResolved &&
        mounted &&
        currentSheetScrollId() == origin &&
        encounter == onlineCombatEncounterId) {
      consumeNextAttackStructuredEffects();
    }
  }

  bool controlsOnlineCombatSheet(String tag) {
    final index = localSheetIndexForOculumTag(tag);
    if (index >= 0 && parasiteSheetControlledByStaff(tag)) return true;
    if (index < 0 ||
        readBoolValue(schedePersonaggio[index]['realtimeSharedSheet'])) {
      return false;
    }
    return ownPermissionTags.contains(normalizeOculumFriendTag(tag));
  }

  void combatLogFor(String tag, String message) {
    final index = localSheetIndexForOculumTag(tag);
    if (index < 0) return;
    if (index == schedaCorrente) {
      aggiungiLog(message);
    } else {
      final sheet = schedePersonaggio[index];
      final log = List<String>.from(sheet['logEventi'] as List? ?? []);
      log.insert(0, '[${DateTime.now().toIso8601String()}] $message');
      sheet['logEventi'] = log.take(250).toList();
    }
  }

  void grantDoubleCriticalMagicalLuckFor(
    String tag, {
    required String receiptId,
    required int natural,
    required int total,
    required int opposingTotal,
    int naturalMaximum = 20,
  }) {
    if (!controlsOnlineCombatSheet(tag)) return;
    final index = localSheetIndexForOculumTag(tag);
    if (index < 0) return;
    final sheet = schedePersonaggio[index];
    if (index == schedaCorrente) sheet['fortuna'] = fortuna;
    if (!oculumGrantDoubleCriticalMagicalLuck(
      sheet,
      receiptId: receiptId,
      natural: natural,
      total: total,
      opposingTotal: opposingTotal,
      naturalMaximum: naturalMaximum,
    )) {
      return;
    }
    if (index == schedaCorrente) {
      fortuna = readIntValue(sheet['fortuna']);
      invalidateHiddenEyeDerivedCaches();
      notifyActiveSheetSummaryChanged();
    }
    combatLogFor(
      tag,
      '[FORTUNA MAGICA] Doppio critico positivo: +1 Fortuna magica (${sheet['fortuna']}).',
    );
    programmaSalvataggio();
  }

  void _rememberOnlineCombatFightInstances(
    Map<String, dynamic> request, {
    Iterable<Map<String, dynamic>>? tokens,
  }) {
    final participants =
        tokens ?? _onlineCombatFightTokens(request) ?? const [];
    for (final side in const ['source', 'target']) {
      final field = '${side}FightInstance';
      if ('${request[field] ?? ''}'.isNotEmpty) continue;
      final instance = participants
          .where(
            (token) => onlineCombatTokenTag(token) == request['${side}Tag'],
          )
          .map((token) => '${token['fightInstanceId'] ?? ''}')
          .where((instance) => instance.isNotEmpty)
          .firstOrNull;
      if (instance != null) request[field] = instance;
    }
  }

  List<Map<String, dynamic>>? _onlineCombatFightTokens(
    Map<String, dynamic> request,
  ) {
    final encounter = '${request['encounterId'] ?? ''}';
    if (realtimeService?.isConnected == true &&
        !realtimeIsMasterRole &&
        encounter == realtimeVisibleInitiativeSnapshot['encounterId']) {
      final visible = realtimeVisibleInitiativeSnapshot['tokens'];
      if (visible is List) {
        return visible
            .whereType<Map>()
            .map((token) => Map<String, dynamic>.from(token))
            .toList();
      }
    }
    if (encounter.isEmpty || encounter == onlineCombatEncounterId) {
      return onlineCombatTokens();
    }
    final other = realtimeIsMasterRole || localTurnCombat
        ? masterInitiativeGroups
              .where((group) => group['id'] == encounter)
              .firstOrNull
        : realtimeEncounterSnapshots
              .where((group) => group['encounterId'] == encounter)
              .firstOrNull;
    final raw = other?['tokens'];
    if (raw is! List) return null;
    return raw
        .whereType<Map>()
        .map((token) => Map<String, dynamic>.from(token))
        .toList();
  }

  bool _onlineCombatFightIsCurrent(Map<String, dynamic> request) {
    if (request['closedForFightRestart'] == true) return false;
    final tokens = _onlineCombatFightTokens(request);
    if (tokens == null) return false;
    for (final side in const ['source', 'target']) {
      final expected = '${request['${side}FightInstance'] ?? ''}';
      if (expected.isEmpty) continue; // Older packets can omit this field.
      final instances = tokens
          .where(
            (token) => onlineCombatTokenTag(token) == request['${side}Tag'],
          )
          .map((token) => '${token['fightInstanceId'] ?? ''}')
          .where((instance) => instance.isNotEmpty);
      // The authenticated source token may arrive after its attack packet.
      if (instances.isNotEmpty && !instances.contains(expected)) return false;
    }
    return true;
  }

  Future<void> sendOnlineCombatRequest(Map<String, dynamic> request) async {
    if (!_onlineCombatFightIsCurrent(request)) return;
    _rememberOnlineCombatFightInstances(request);
    if (request[_lamaOrbitaCounter] != null) return;
    if (_isMutantRatBite(request)) {
      await dispatchMutantRatBite(request);
      return;
    }
    if (bottledCloudAttackInterrupted(request)) return;
    if (!escapeAttackAllowed(request)) return;
    final shieldImpact = request['oculumShieldBreakImpact'] == true;
    final armorShock = request['posteaArmorShock'] == true;
    final gunFollowup = request['gunFollowup'] == true;
    if (shieldImpact || armorShock || gunFollowup) {
      final payload = {...request, 'senderTag': request['sourceTag']};
      if (request['scope'] != permissionScope ||
          !controlsOnlineCombatSheet('${request['sourceTag']}') ||
          (shieldImpact && !validOculumShieldBreakImpact(payload)) ||
          (armorShock && !validPosteaArmorShock(payload)) ||
          (gunFollowup && !validGunFollowup(payload))) {
        return;
      }
    } else if (request['stat35WindStep'] != true &&
        request['weldSpiderBeamSustained'] != true &&
        request['lamaOrbitaLaunchId'] == null) {
      attachPendingCombatTurnResources(request);
    }
    if (realtimeService?.isConnected != true && localTurnCombat) {
      request['sent'] = true;
      programmaSalvataggio();
      return;
    }
    final delivered = await realtimeService?.sendCombatEvent('combat_attack', {
      ...permissionEnvelope(request),
      if (shieldImpact || armorShock || gunFollowup)
        'senderTag': request['sourceTag'],
    });
    if (!mounted) return;
    final previousDelivery = request['sent'];
    request['sent'] = delivered == true;
    if (delivered != true && previousDelivery != false) {
      combatLogFor(
        '${request['sourceTag']}',
        '[INVIO COMBATTIMENTO] Invio a ${request['targetName'] ?? request['targetTag']} non confermato da Supabase. La richiesta resta in attesa e sarà ritentata alla riconnessione.',
      );
    }
    setState(() {});
    programmaSalvataggio();
  }

  Future<void> sendCombatAcknowledgement(
    Map<String, dynamic> request,
    String phase,
  ) async {
    final expected =
        '${phase == 'defense' ? request['sourceTag'] : request['targetTag']}';
    if (!controlsOnlineCombatSheet(expected)) {
      return;
    }
    await realtimeService?.sendCombatEvent('combat_ack', {
      ...permissionEnvelope({
        'id': request['id'],
        'sourceTag': request['sourceTag'],
        'targetTag': request['targetTag'],
        'encounterId': request['encounterId'],
        'phase': phase,
      }),
      'senderTag': expected,
    });
  }

  void receiveCombatAcknowledgement(Map<String, dynamic> payload) {
    if (payload['phase'] == 'reward_support') {
      receiveRewardSupportAcknowledgement(payload);
      return;
    }
    if (!validPermissionSender(payload) ||
        payload['encounterId'] != onlineCombatEncounterId) {
      return;
    }
    final id = '${payload['id']}';
    final direct = _pendingDirectHelps[id];
    if (direct != null && payload['phase'] == 'help') {
      final packet = direct.packet;
      if (direct.session == realtimeService?.roomSessionId &&
          direct.account == realtimeService?.authenticatedUserId &&
          packet['scope'] == permissionScope &&
          packet['encounterId'] == payload['encounterId'] &&
          packet['sourceTag'] == payload['sourceTag'] &&
          packet['targetTag'] == payload['targetTag'] &&
          packet['targetTag'] == payload['senderTag']) {
        _pendingDirectHelps.remove(id);
      }
      return;
    }
    final request = onlineCombatRequests[id];
    if (request == null ||
        request['scope'] != permissionScope ||
        request['sourceTag'] != payload['sourceTag'] ||
        request['targetTag'] != payload['targetTag']) {
      return;
    }
    final phase = '${payload['phase']}';
    final expected = phase == 'defense'
        ? request['sourceTag']
        : request['targetTag'];
    if (payload['senderTag'] != expected ||
        !const {'attack', 'defense', 'help'}.contains(phase)) {
      return;
    }
    if (phase != 'help' &&
        (request['encounterId'] != payload['encounterId'] ||
            !_onlineCombatFightIsCurrent(request))) {
      return;
    }
    if (phase == 'defense' && _unfinishedDefense(request)) return;
    if (_combatResyncPhase[request] == phase) _combatResyncPhase[request] = null;
    final key = '${phase}Acknowledged';
    if (request[key] == true) {
      return;
    }
    request[key] = true;
    if (phase == 'attack' && !oculumIsFreeProtectiveImpact(request)) {
      combatLogFor(
        '${request['sourceTag']}',
        '[ATTACCO RICEVUTO] ${request['sourceName']} → ${request['targetName'] ?? request['targetTag']} · ${request['abilityName'] ?? request['choice']} ${request['attack']}. Il bersaglio deve difendersi; puoi aiutare attaccante o difensore.',
      );
    }
    if (phase == 'help') request['status'] = 'resolved';
    if (mounted) setState(() {});
    programmaSalvataggio();
  }

  void claimOnlineVampirism(Map<String, dynamic> request) {
    claimCloudBarrierCritical(request);
    claimCycleCriticalSource(request);
    if (request['status'] != 'resolved' ||
        const {
          'help',
          'scout',
          'corruption',
          'corruption_target',
        }.contains(request['kind']) ||
        request['vampirismClaimed'] == true) {
      return;
    }
    final source = '${request['sourceTag'] ?? ''}';
    if (!controlsOnlineCombatSheet(source)) return;
    if (source != sheetTagAt(schedaCorrente)) {
      final index = localSheetIndexForOculumTag(source);
      if (index < 0) return;
      final original = schedaCorrente;
      salvaSchedaCorrenteInMemoria();
      final global = catturaImpostazioniGlobali();
      try {
        schedaCorrente = index;
        caricaStatoDaJson(schedePersonaggio[index]);
        ripristinaImpostazioniGlobali(global);
        claimOnlineVampirism(request);
        claimPlanarBellHealing(request);
        salvaSchedaCorrenteInMemoria();
      } finally {
        schedaCorrente = original;
        caricaStatoDaJson(schedePersonaggio[original]);
        ripristinaImpostazioniGlobali(global);
      }
      return;
    }
    final receipt = request['damageReceipt'];
    if (receipt is! Map) return; // Older clients cannot certify actual HP loss.
    request['vampirismClaimed'] = true;
    final instance = getCondition('vampirismo');
    if (instance == null ||
        request['outcome'] == OculumAttackOutcome.avoided.name) {
      programmaSalvataggio();
      return;
    }
    final hpDamage = max(0, readIntValue(receipt['hpLost']));
    if (hpDamage <= 0) {
      programmaSalvataggio();
      return;
    }
    final groupKey =
        '${request['encounterId']}:${request['attackGroupId'] ?? request['id']}';
    final ledger = instance.metadata['onlineVampirismClaims'] is Map
        ? Map<String, dynamic>.from(
            instance.metadata['onlineVampirismClaims'] as Map,
          )
        : <String, dynamic>{};
    final group = ledger[groupKey] is Map
        ? Map<String, dynamic>.from(ledger[groupKey] as Map)
        : <String, dynamic>{};
    final seen =
        (group['receipts'] is List ? group['receipts'] as List : const [])
            .map((id) => '$id')
            .toSet();
    if (!seen.add('${request['id']}')) return;
    final totalDamage = min(
      100000000,
      readIntValue(group['damage']) + hpDamage,
    );
    final config = {
      ...?conditionDefinitionOverrides['vampirismo'],
      ...instance.metadata,
    };
    final factors = config['onlineDifficultyFactors'];
    final difficulty =
        '${request['difficulty'] ?? normalizedCampaignDifficulty()}';
    final factorRaw = factors is Map
        ? factors[normalizeTemporaryOculumDifficulty(difficulty)]
        : null;
    final potential = oculumOnlineVampirismHealing(
      confirmedHpDamage: totalDamage,
      maximumHp: maxHp(),
      stage: instance.stage,
      difficulty: difficulty,
      percentPerStage:
          double.tryParse('${config['onlinePercentPerStage'] ?? 3}') ?? 3,
      maxHpPercentPerStage:
          double.tryParse('${config['onlineMaxHpPercentPerStage'] ?? 3}') ?? 3,
      difficultyFactor: factorRaw == null
          ? null
          : double.tryParse('$factorRaw'),
    );
    final incremental = max(0, potential - readIntValue(group['potential']));
    ledger[groupKey] = {
      'damage': totalDamage,
      'potential': potential,
      'receipts': seen.take(128).toList(),
    };
    while (ledger.length > 64) {
      ledger.remove(ledger.keys.first);
    }
    instance.metadata['onlineVampirismClaims'] = ledger;
    final before = hpCorrenti();
    final restored = min(
      max(0, maxHp() - before),
      applyConditionHealingAmount(incremental),
    );
    if (restored > 0) {
      writeHealedLife(before + restored);
      showSheetFeedback(OculumFeedbackKind.heal, amount: restored);
      sendRealtimeHpChanged();
      aggiungiLog(
        combatImpactLog(
          t('[CURA] Vampirismo', '[CURA] Vampirism'),
          _CombatLogImpact(hpGained: restored),
        ),
      );
    }
    request['vampirismHealing'] = restored;
    notifyConditionsChanged(conditionTargetsFor(instance));
    programmaSalvataggio(invalidateCaches: false);
  }

  // Older versions could emit a standard roll between marking it resolved
  // and applying its damage. Specialized/legacy replies without this normal
  // roll signature (e.g. theft or an interrupt) have their own rules.
  bool _unfinishedDefense(Map packet) =>
      packet['status'] == 'resolved' &&
      packet['defenseSubtraitTotal'] is num &&
      packet['outcome'] != null &&
      packet['damageReceipt'] is! Map;

  bool _defenseInProgress(Map request) =>
      onlineCombatResolving.contains('defense-result:${request['id']}') ||
      _unfinishedDefense(request);

  void _storeDefenseImpact(
    Map<String, dynamic> request,
    Map rawReceipt,
    Object? display,
  ) {
    request['damageReceipt'] = <String, dynamic>{
      for (final key in const [
        'oculumShieldLost',
        'shieldLost',
        'temporaryHpLost',
        'hpLost',
      ])
        key: readIntValue(rawReceipt[key]).clamp(0, 100000000),
      'pawnPending': rawReceipt['pawnPending'] == true,
      'targetDownedByHit': rawReceipt['targetDownedByHit'] == true,
      if (rawReceipt.containsKey('landedStrikes'))
        'landedStrikes': readIntValue(rawReceipt['landedStrikes']).clamp(
          0,
          readIntValue(request['statOpenGroupHits']).clamp(0, 100),
        ),
    };
    if (display is Map) {
      request['damageDisplayImpact'] = _CombatLogImpact.fromReceipt(
        rawReceipt,
        display: display,
      ).toJson();
    } else {
      request.remove('damageDisplayImpact');
    }
  }

  // Repair a previously accepted partial reply only if the roll and both
  // participants still match. No second debit, hit, retaliation or reward.
  void _completeMissingDefenseImpact(
    Map<String, dynamic> request,
    Map<String, dynamic> payload,
  ) {
    final receipt = payload['damageReceipt'];
    if (receipt is! Map ||
        request['damageReceipt'] != null ||
        request['status'] != 'resolved' ||
        payload['status'] != 'resolved' ||
        request['scope'] != permissionScope ||
        request['sourceFightInstance'] == null ||
        request['targetFightInstance'] == null ||
        !const {'reduced', 'full'}.contains(request['outcome']) ||
        payload['defenseSubtraitTotal'] is! num ||
        request['defense'] is! int ||
        request['defenseChoice'] == null ||
        const [
          'sourceFightInstance',
          'targetFightInstance',
          'attack',
          'outcome',
          'defense',
          'defenseChoice',
          'defenseNatural',
        ].any((key) => request[key] != payload[key])) {
      return;
    }
    _storeDefenseImpact(request, receipt, payload['damageDisplayImpact']);
    _confirmVitaliumWeapon(request);
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
  }

  Future<void> replayOnlineCombatRequests({
    bool retryOnly = false,
    bool initiativeRefresh = false,
  }) async {
    final service = realtimeService;
    if (service == null || !service.isConnected) return;
    final resync = !retryOnly && !initiativeRefresh;
    if (onlineCombatReplayInFlight) {
      // A reconnect can land while an old initiative refresh is awaiting I/O.
      if (resync) _deferredCombatResync[this] = service;
      return;
    }
    bool needsDelivery(Map<String, dynamic> request, String phase) {
      if (request['${phase}Acknowledged'] != true) return true;
      if (resync) _combatResyncPhase[request] = phase;
      return resync || retryOnly && _combatResyncPhase[request] == phase;
    }

    onlineCombatReplayInFlight = true;
    try {
      // Initiative refreshes must not drain the timed direct support budget.
      if (retryOnly) _retryDirectHelps();
      unawaited(_retryGuardDelivery());
      await flushPendingCombatTurnResources(retryOnly: true);
      await replayRewardSupportReceipts();
      final tag = sheetTagAt(schedaCorrente);
      final prefix =
          '${realtimeService?.normalizedRoomId ?? realtimeRoomController.text.trim()}:';
      for (final request in onlineCombatRequests.values.toList()) {
        if (!mounted ||
            realtimeService != service ||
            !service.isConnected ||
            sheetTagAt(schedaCorrente) != tag) {
          break;
        }
        if (_defenseInProgress(request) ||
            request['closedForFightRestart'] == true ||
            request['encounterId'] == onlineCombatEncounterId &&
                !_onlineCombatFightIsCurrent(request)) {
          continue;
        }
        if (request['escapeEvent'] == true || request['kind'] == 'escape') {
          // A flight notice is already the Master's acknowledgement. Retry
          // only our own original offer, with the same roll and spend IDs.
          if (request['escapeEvent'] == true &&
              request['stage'] == 'offer' &&
              request['sourceTag'] == tag &&
              request['senderTag'] == tag &&
              readIntValue(request['noticeRevision']) == 0 &&
              !escapeAuthority &&
              controlsOnlineCombatSheet(tag) &&
              _pendingEscape(request) &&
              (request['passengerTag'] == null ||
                  _escapeCurrentPassenger(request) != null)) {
            final offer = permissionEnvelope(request)
              ..remove('escapePrepared')
              ..['answers'] = <String, dynamic>{};
            await realtimeService?.sendCombatEvent('combat_scout', offer);
          }
          continue;
        }
        if (request['status'] == 'pending' &&
            '${request['id']}'.startsWith(_monsterReactionId)) {
          await _dispatchMonsterReaction(request);
          continue;
        }
        if (_isMutantRatBite(request) &&
            request['status'] == 'pending' &&
            _resolvesMutantRatTurns &&
            request['encounterId'] == selectedMasterInitiativeGroupId) {
          await dispatchMutantRatBite(request);
          continue;
        }
        if (request['helpMode'] == _bunnysHelpMode) {
          await sendQueuedBunnysHeal(request);
          continue;
        }
        if (request['helpMode'] == _elementalSphereIceHelpMode) {
          await _replayElementalSphereIceAlly(request);
          continue;
        }
        if (request['aculotideDeathBurst'] == true &&
            request['aculotideDeathOutbound'] == true) {
          await sendAculotideDeathBurst(request);
          continue;
        }
        if (request['sourceTag'] == tag &&
            !oculumIsFreeProtectiveImpact(request) &&
            request['status'] == 'pending' &&
            '${request['scope']}'.startsWith(prefix) &&
            request['encounterId'] == onlineCombatEncounterId) {
          request['scope'] = permissionScope;
        }
        if (request['scope'] != permissionScope ||
            request['encounterId'] != onlineCombatEncounterId) {
          continue;
        }
        if (!_onlineCombatFightIsCurrent(request)) continue;
        if (oculumCombatRequestIsObservation(request)) {
          if (request['sourceTag'] == tag && request['status'] == 'pending') {
            await realtimeService?.sendCombatEvent(
              'combat_scout',
              permissionEnvelope(request),
            );
          }
          continue;
        }
        if (request['kind'] == 'corruption') {
          if (request['sourceTag'] == tag && request['status'] == 'pending') {
            attachPendingCombatTurnResources(request);
            await realtimeService?.sendCombatEvent(
              'corruption_apply',
              permissionEnvelope(request),
            );
          }
          continue;
        }
        claimOnlineVampirism(request);
        _confirmVitaliumWeapon(request);
        claimPiovraBite(request);
        claimLamaOrbitaAttack(request);
        if (request[_lamaOrbitaCounter] != null &&
            controlsOnlineCombatSheet('${request['targetTag']}')) {
          unawaited(resolveLamaOrbitaAutomaticHit(request));
        }
        if (request['sanguifangHit'] == true) {
          claimSanguifangBite(request, hit: true);
        }
        claimPlanarBellHealing(request);
        if (request['kind'] == 'help') {
          if (request['sourceTag'] == tag &&
              request['status'] == 'pending' &&
              request['helpAcknowledged'] != true) {
            attachPendingCombatTurnResources(request);
            await realtimeService?.sendCombatEvent(
              'combat_help',
              permissionEnvelope(request),
            );
          }
          continue;
        }
        if (request['sourceTag'] == tag &&
            request['status'] == 'pending' &&
            needsDelivery(request, 'attack')) {
          await sendOnlineCombatRequest(request);
        } else if (request['targetTag'] == tag &&
            request['status'] == 'resolved' &&
            needsDelivery(request, 'defense')) {
          if (!oculumIsFreeProtectiveImpact(request)) {
            attachPendingCombatTurnResources(request);
          }
          attachRewardSupportReceipts(request);
          await realtimeService?.sendCombatEvent(
            'combat_defense',
            permissionEnvelope(request),
          );
        }
      }
    } finally {
      onlineCombatReplayInFlight = false;
      final deferred = _deferredCombatResync[this];
      _deferredCombatResync[this] = null;
      if (mounted && deferred != null && deferred == realtimeService) {
        unawaited(replayOnlineCombatRequests());
      }
    }
  }

  // This is a missed contact, not a successful attack reduced to zero:
  // critical shield breaks, debuffs and reactions must not be evaluated.
  void _resolveVentusMiss(Map<String, dynamic> request, String logTag) {
    if (request['status'] != 'pending') return;
    request
      ..remove('damageDisplayImpact')
      ..['status'] = 'resolved'
      ..['ventusBodyProtected'] = true
      ..['defenseChoice'] = 'nessuna'
      ..['defense'] = 0
      ..['defenseNatural'] = 0
      ..['outcome'] = OculumAttackOutcome.avoided.name
      ..['freeReaction'] = false
      ..['criticalReaction'] = false
      ..['damageReceipt'] = <String, int>{
        'hpLost': 0,
        'temporaryHpLost': 0,
        'shieldLost': 0,
        'oculumShieldLost': 0,
      };
    combatLogFor(logTag, '[VENTUS] Il colpo attraversa il corpo intangibile.');
    if (mounted) setState(() {});
    programmaSalvataggio();
  }

  void receiveLocalCombatAttack(Map<String, dynamic> request) {
    if (!_onlineCombatFightIsCurrent(request)) return;
    _rememberOnlineCombatFightInstances(request);
    if (bottledCloudAttackInterrupted(request)) return;
    if (!escapeAttackAllowed(request) ||
        escapeTokenIsOut('${request['targetTag']}')) {
      request['status'] = 'cancelled';
      return;
    }
    _rememberRiteSkill(request);
    recordEscapeAttack(request);
    recordMutantRatAttackAttempt(request);
    if (request['received'] == true ||
        !controlsOnlineCombatSheet('${request['targetTag']}')) {
      return;
    }
    // Keep the protection observed at receipt even if another sheet is
    // selected and the last core is destroyed before opening the defense.
    final targetIndex = localSheetIndexForOculumTag('${request['targetTag']}');
    if (targetIndex >= 0 &&
        isVentusBodyProtected(schedePersonaggio[targetIndex]) &&
        request['kind'] != 'fauna_revive') {
      request['received'] = true;
      request['ventusBodyProtected'] = true;
      return;
    }
    if (request['kind'] != oculumOculumTheftKind) {
      applyTotalPowerExposure(request);
    }
    request['received'] = true;
    if (request[_lamaOrbitaCounter] != null) {
      unawaited(resolveLamaOrbitaAutomaticHit(request));
      return;
    }
    if (oculumIsFreeProtectiveImpact(request)) return;
    if (request['kind'] == 'fate_core_reflection') {
      final target = onlineCombatTokens()
          .where((token) => onlineCombatTokenTag(token) == request['targetTag'])
          .firstOrNull;
      if (target != null &&
          oculumFateCoreReflects(
            monsterBookEntryById(monsterBookIdForCombatToken(target)),
            '${request['targetBodyPart']}',
          )) {
        request['status'] = 'resolved';
        combatLogFor(
          '${request['targetTag']}',
          '[NUCLEO CON FATA] Il colpo di ${request['sourceName']} torna all’attaccante: nessun tiro contrapposto, nessun danno al golem.',
        );
        return;
      }
    }
    combatLogFor(
      '${request['targetTag']}',
      '[DIFESA] ${request['sourceName']} → ${request['targetName'] ?? 'bersaglio'} · ${request['abilityName'] ?? request['choice']}. In attesa di difesa.',
    );
  }

  void receiveOnlineCombatEvent(String event, Map<String, dynamic> payload) {
    // Authenticate before changing context, then use the same encounter
    // dispatch as attacks. The selected handler validates the turn itself.
    final turnIntent =
        event == 'combat_help' && payload['helpMode'] == _quickModeEvent;
    if (turnIntent &&
        (!_quickAuthority ||
            realtimeService?.isConnected != true ||
            !validPermissionSender(payload))) {
      return;
    }
    final requested = '${payload['encounterId'] ?? ''}';
    final previous = selectedMasterInitiativeGroupId;
    if (!realtimeIsMasterRole &&
        requested.isNotEmpty &&
        requested != onlineCombatEncounterId) {
      if (!controlsOnlineCombatSheet('${payload['targetTag']}') &&
          !controlsOnlineCombatSheet('${payload['sourceTag']}')) {
        return;
      }
      final encounter = realtimeEncounterSnapshots
          .where((group) => group['encounterId'] == requested)
          .firstOrNull;
      if (encounter == null) return;
      final previousSnapshot = realtimeVisibleInitiativeSnapshot;
      final previousSelection = realtimeSelectedEncounterId;
      realtimeVisibleInitiativeSnapshot = encounter;
      realtimeSelectedEncounterId = requested;
      try {
        receiveOnlineCombatEventForSelectedEncounter(event, payload);
      } finally {
        realtimeVisibleInitiativeSnapshot = previousSnapshot;
        realtimeSelectedEncounterId = previousSelection;
      }
      return;
    }
    if (realtimeIsMasterRole && requested.isNotEmpty && requested != previous) {
      captureActiveMasterInitiativeGroup();
      final group = masterInitiativeGroups
          .where(
            (group) =>
                group['id'] == requested && readBoolValue(group['published']),
          )
          .firstOrNull;
      if (group == null || (turnIntent && _isPrivateTurnOrder(group))) return;
      selectMasterInitiativeGroup(requested);
      try {
        receiveOnlineCombatEventForSelectedEncounter(event, payload);
      } finally {
        captureActiveMasterInitiativeGroup();
        selectMasterInitiativeGroup(previous);
      }
      return;
    }
    receiveOnlineCombatEventForSelectedEncounter(event, payload);
  }

  void receiveOnlineCombatEventForSelectedEncounter(
    String event,
    Map<String, dynamic> payload,
  ) {
    if (event=='combat_help' && payload['helpMode']==_quickModeEvent) {
      _receiveTurnIntent(payload);
      return;
    }
    final requestId = '${payload['id'] ?? ''}';
    if (event == 'combat_help' && _isGenericCombatHelp(payload)) {
      // Reject stale help before its attached Action/Reaction can be posted.
      if (!_genericCombatHelpFightIsCurrent(payload)) return;
      // Older senders can omit the Fight identity. Bind only the local copy
      // so retries retain it without mutating the transport's envelope.
      payload = Map<String, dynamic>.of(payload);
      _rememberGenericHelpFightInstances(payload);
    }
    if (event == 'combat_attack' || event == 'combat_defense') {
      final existing = onlineCombatRequests[requestId];
      if (!_onlineCombatFightIsCurrent(payload) ||
          existing != null && !_onlineCombatFightIsCurrent(existing)) {
        return;
      }
    }
    try {
      _receiveOnlineCombatEventForSelectedEncounter(event, payload);
    } finally {
      final request = onlineCombatRequests[requestId];
      if (realtimeIsMasterRole &&
          request?['masterActionResourceApplied'] == true) {
        final tag = '${request?['masterActionResourceTag'] ?? ''}';
        request!['masterActionResourceApplied'] = false;
        request['masterTurnResourcesApplied'] = false;
        advanceMasterInitiativeAfterAction(tag);
      } else if (realtimeIsMasterRole &&
          request?['masterTurnResourcesApplied'] == true) {
        request!['masterTurnResourcesApplied'] = false;
        sendRealtimeInitiativeSnapshotIfPublished();
      }
    }
  }

  void _receiveOnlineCombatEventForSelectedEncounter(
    String event,
    Map<String, dynamic> payload,
  ) {
    if (event == 'combat_attack' && payload['mutantRatBite'] == true) {
      if (!validPermissionSender(payload, staff: true) ||
          payload['senderRole'] != 'master' ||
          !validMutantRatBite(payload) ||
          !controlsOnlineCombatSheet('${payload['targetTag']}')) {
        return;
      }
      final id = '${payload['id']}';
      final request = onlineCombatRequests.putIfAbsent(
        id,
        () => {
          'id': id,
          'scope': permissionScope,
          'encounterId': payload['encounterId'],
          'sourceTag': payload['sourceTag'],
          'sourceName': payload['sourceName'],
          'targetTag': payload['targetTag'],
          'kind': 'fauna_burst',
          'choice': oculumMutantRatBite,
          'abilityName': 'Morso del topolino',
          'mutantRatBite': true,
          'faunaBurst': true,
          'baseAttack': false,
          'attack': 1,
          'natural': 10,
          'damage': oculumMutantRatBiteDamage,
          'element': 'fisico',
          'difficulty': 'normale',
          'effects': <Map<String, dynamic>>[],
          'status': 'pending',
        },
      );
      if (_isMutantRatBite(request) &&
          request['sourceTag'] == payload['sourceTag'] &&
          request['targetTag'] == payload['targetTag']) {
        unawaited(resolveMutantRatBiteForTarget(request));
      }
      return;
    }
    if (event == 'combat_attack' &&
        payload['kind'] == oculumOculumTheftKind &&
        !oculumTheftPacketFightMatches(payload)) {
      return;
    }
    // Reject malformed interception dice before acknowledging or mirroring any
    // claimed resource expenditure into the Master's authoritative tracker.
    if (event == 'combat_attack' && !oculumEscapeAttackDieIsValid(payload)) {
      return;
    }
    if (event == 'combat_attack' &&
        payload['oculumShieldBreakImpact'] == true &&
        !validOculumShieldBreakImpact(payload)) {
      return;
    }
    if (event == 'combat_attack' &&
        payload['posteaArmorShock'] == true &&
        !validPosteaArmorShock(payload)) {
      return;
    }
    if (event == 'combat_attack' &&
        payload['gunFollowup'] == true &&
        !validGunFollowup(payload)) {
      return;
    }
    final aculotideBurst =
        event == 'combat_attack' && payload['aculotideDeathBurst'] == true;
    if (aculotideBurst && !validAculotideDeathBurst(payload)) return;
    if (event == 'combat_help' &&
        payload['helpMode'] == _elementalSphereIceHelpMode) {
      receiveElementalSphereIceAlly(payload);
      return;
    }
    if (event == 'combat_help' &&
        payload['helpMode'] == _stat35ResGroupHealMode &&
        !validStat35ResGroupHeal(payload)) {
      return;
    }
    if (event == 'combat_help' &&
        payload['helpMode'] == _bunnysHelpMode &&
        !validBunnysHeal(payload)) {
      return;
    }
    if (const {
          'combat_help',
          'combat_attack',
          'combat_scout',
        }.contains(event) &&
        payload['turnResourceSpends'] is List) {
      if (!validPermissionSender(payload) ||
          !_applyIncomingCombatTurnResources(event, payload)) {
        return;
      }
    }
    if (event == 'combat_scout') {
      if (payload.containsKey('opposedRollReviewStage')) {
        _receiveOpposedReviewEvent(payload);
        return;
      }
      if (payload['guardianGoldEvent'] == true) {
        receiveGuardianGoldState(payload);
        return;
      }
      if (payload['guardianSecondaryEvent'] == true) {
        unawaited(receiveGuardianSecondaryAttack(payload));
        return;
      }
      if (payload['corruptionCommandEvent'] == true) {
        receiveCorruptionCommand(payload);
        return;
      }
      if (payload['piovraGripReply'] is String) {
        receivePiovraGripReply(payload);
        return;
      }
      if (payload['necthrallEvent'] is String) {
        receiveNecthrallEvent(payload);
        return;
      }
      if (payload['provokerEvent'] == true) {
        receiveProvokerState(payload);
        return;
      }
      if (payload['escapeEvent'] == true) {
        receiveEscapeEvent(payload);
        return;
      }
      if (payload['imbrytoadSpitEvent'] != null) {
        receiveImbrytoadSpitEvent(payload);
        return;
      }
      receiveCombatScout(payload);
      return;
    }
    if (event == 'combat_ack') {
      receiveCombatAcknowledgement(payload);
      return;
    }
    if (event == 'combat_help') {
      receiveCombatHelp(payload);
      return;
    }
    if (event == 'corruption_apply') {
      receiveCorruptionApplication(payload);
      return;
    }
    if (event == 'corruption_target') {
      receiveCorruptionTarget(payload);
      return;
    }
    if (event != 'combat_attack' && event != 'combat_defense') return;
    if (!validPermissionSender(payload)) return;
    if (event == 'combat_defense' && receiveMaskedInterrupt(payload)) return;
    final id = '${payload['id'] ?? ''}';
    if (id.isEmpty ||
        id.length > 160 ||
        payload['encounterId'] != onlineCombatEncounterId) {
      return;
    }
    final tags = onlineCombatTokens().map(onlineCombatTokenTag).toSet();
    final source = '${payload['sourceTag'] ?? ''}',
        target = '${payload['targetTag'] ?? ''}';
    // A player can receive a packet just before the source token reaches its
    // local initiative snapshot.  The sender was already authenticated by
    // Presence and the selected recipient is still required to be in this
    // fight, so retain the request instead of silently dropping its defense.
    if (!tags.contains(target) ||
        source == target ||
        (!tags.contains(source) && !controlsOnlineCombatSheet(target))) {
      return;
    }
    if (event == 'combat_attack') {
      if ((payload['senderTag'] != source &&
              !parasiteStaffPacket(payload, source) &&
              !escapeNpcStaffAttack(payload) &&
              !aculotideBurst) ||
          readIntValue(payload['damage']) < 0 ||
          readIntValue(payload['damage']) > 100000000) {
        return;
      }
      if (payload['opposedRollFinal'] == true &&
          controlsOnlineCombatSheet(target)) {
        final existing = onlineCombatRequests[id];
        if (_acceptOpposedFinalAttack(payload) ||
            existing?['opposedRollFinal'] == true) {
          unawaited(
            sendCombatAcknowledgement(onlineCombatRequests[id]!, 'attack'),
          );
        }
        return;
      }
      if (payload[_lamaOrbitaCounter] != null) return;
      if (onlineCombatRequests[id]?['opposedRollDraft'] == true) return;
      if (!onlineCombatRequests.containsKey(id) &&
          (payload['sourceRewardTotalPower'] is num ||
              payload['rewardTotalPowerCurrent'] is num)) {
        recordFightRewardPowerSample(
          source,
          readIntValue(
            payload['sourceRewardTotalPower'] ??
                payload['rewardTotalPowerCurrent'],
          ).clamp(0, 100000000).toInt(),
          encounterId: '${payload['encounterId']}',
        );
      }
      if (!onlineCombatRequests.containsKey(id) &&
          onlineCombatRequests.length >= 200) {
        final old = onlineCombatRequests.entries
            .where((e) => e.value['status'] != 'pending')
            .firstOrNull;
        if (old == null) return;
        onlineCombatRequests.remove(old.key);
      }
      final request = onlineCombatRequests[id] ??=
          ({...payload, 'status': 'pending', 'received': false}
            ..remove('damageDisplayImpact')
            ..remove('ventusBodyProtected'));
      // A free critical counterattack must refer to an actual resolved defense.
      if (request['forcedCritical'] == true || request['reactionOf'] != null) {
        final original = onlineCombatRequests['${request['reactionOf']}'];
        final mental =
            original?['kind'] == 'corruption_command' &&
            original?['masterAuthorized'] == true &&
            original?['controlSuccess'] == false &&
            original?['corruptionMentalCounter'] == true;
        if (original == null ||
            original['targetTag'] != source ||
            original['sourceTag'] != target ||
            (original['counterAttackId'] != null &&
                original['counterAttackId'] != id) ||
            !(mental ||
                oculumDefenseGrantsFreeReaction(
                  readIntValue(original['attack']),
                  readIntValue(original['defense']),
                ) ||
                original['defenseChoice'] == 'resistenza' &&
                    readIntValue(original['defense']) >=
                        readIntValue(original['attack'])) ||
            request['forcedCritical'] == true &&
                !oculumDefenseGrantsFreeReaction(
                  readIntValue(original['attack']),
                  readIntValue(original['defense']),
                )) {
          onlineCombatRequests.remove(id);
          return;
        }
        original['counterAttackId'] = id;
      }
      if (request['corruptionCommandId'] != null && realtimeIsMasterRole) {
        final command =
            onlineCombatRequests['${request['corruptionCommandId']}'];
        if (command == null ||
            command['masterAuthorized'] != true ||
            command['controlSuccess'] != true ||
            command['targetTag'] != source ||
            command['attackTarget'] != target ||
            command['executedAttackId'] != null &&
                command['executedAttackId'] != id) {
          onlineCombatRequests.remove(id);
          return;
        }
        command['executedAttackId'] = id;
        command['status'] = 'resolved';
      }
      if (request['schiantoReactionOf'] != null) {
        final original =
            onlineCombatRequests['${request['schiantoReactionOf']}'];
        if (original == null ||
            original['schiantoActionSkipped'] != true ||
            original['schiantoReactionAvailable'] != true ||
            original['schiantoReactionUsed'] == true ||
            original['targetTag'] != source ||
            original['sourceTag'] != target ||
            request['choice'] != 'schianto' ||
            readIntValue(request['schiantoReactionBonus']) != 10) {
          onlineCombatRequests.remove(id);
          return;
        }
        if (realtimeIsMasterRole && !consumeMasterReactionForSheetTag(source)) {
          original['schiantoReactionRejected'] = true;
          onlineCombatRequests.remove(id);
          combatLogFor(
            source,
            '[SCHIANTO] Reazione non accettata: il Master non trova una Reazione disponibile nella turnistica.',
          );
          return;
        }
        original['schiantoReactionUsed'] = true;
      }
      receiveLocalCombatAttack(request);
      if (request['kind'] == 'fauna_revive') {
        unawaited(receiveFaunaReanimation(request));
        return;
      }
      if (request['faunaBurst'] == true &&
          request['kind'] == 'fauna_burst' &&
          controlsOnlineCombatSheet(target)) {
        unawaited(resolveAutomaticFaunaDamage(request));
      }
      unawaited(sendCombatAcknowledgement(request, 'attack'));
      if (request['status'] == 'resolved' &&
          !_defenseInProgress(request) &&
          controlsOnlineCombatSheet(target) &&
          sheetTagAt(schedaCorrente) == target) {
        if (request['ventusBodyProtected'] != true) {
          if (!oculumIsFreeProtectiveImpact(request)) {
            attachPendingCombatTurnResources(request);
          }
          attachRewardSupportReceipts(request);
        }
        unawaited(
          realtimeService?.sendCombatEvent(
            'combat_defense',
            permissionEnvelope(request),
          ),
        );
      }
    } else {
      final request = onlineCombatRequests[id];
      if (request == null ||
          (payload['senderTag'] != request['targetTag'] &&
              !parasiteStaffPacket(payload, '${request['targetTag']}')) ||
          payload['sourceTag'] != request['sourceTag'] ||
          payload['targetTag'] != request['targetTag']) {
        return;
      }
      // A spend envelope can create a pending request for a new attack.
      // A defense must never create its own attack or debit a replay.
      if (request['encounterId'] != payload['encounterId'] ||
          _unfinishedDefense(payload)) {
        return;
      }
      if (request['status'] == 'pending' &&
          !_applyIncomingCombatTurnResources(event, payload)) {
        return;
      }
      if (payload['ventusBodyProtected'] == true &&
          onlineCombatTokens().any(
            (token) =>
                onlineCombatTokenTag(token) == target &&
                !isVentusCoreToken(token) &&
                monsterBookIdForCombatToken(token) == oculumVentusId,
          )) {
        unawaited(sendCombatAcknowledgement(request, 'defense'));
        _resolveVentusMiss(request, source);
        return;
      }
      if (request['kind'] == oculumOculumTheftKind) {
        if (request['status'] == 'resolved' ||
            (request['status'] == 'pending' &&
                acceptOculumTheftDefense(request, payload))) {
          unawaited(sendCombatAcknowledgement(request, 'defense'));
        }
        return;
      }
      unawaited(sendCombatAcknowledgement(request, 'defense'));
      if (request['kind'] == 'fauna_revive') {
        if (request['status'] == 'pending') {
          request['status'] = 'resolved';
          finishFaunaReanimation(payload);
        }
        return;
      }
      if (request['status'] != 'pending') {
        _completeMissingDefenseImpact(request, payload);
        receiveRewardSupportReceiptsFromReply(payload);
        return;
      }
      if (_isMutantRatBite(request)) {
        if (!_resolvesMutantRatTurns || payload['mutantRatBite'] != true) {
          return;
        }
        request['status'] = 'resolved';
        finishMutantRatBite(request);
        programmaSalvataggio();
        return;
      }
      final defense = readIntValue(payload['defense']);
      if (payload['targetRewardTotalPower'] is num) {
        recordFightRewardPowerSample(
          '${request['targetTag']}',
          readIntValue(
            payload['targetRewardTotalPower'],
          ).clamp(0, 100000000).toInt(),
          encounterId: '${request['encounterId']}',
        );
      }
      if (payload['stat35PressurePenalty'] is num &&
          request['stat35PressurePenalty'] == null) {
        final penalty = readIntValue(
          payload['stat35PressurePenalty'],
        ).clamp(0, 1000000).toInt();
        request['attack'] = readIntValue(request['attack']) - penalty;
        request['stat35PressurePenalty'] = penalty;
      }
      if (payload['guardianGoldAppliedPenalty'] is num &&
          request['guardianGoldAppliedPenalty'] == null) {
        final penalty = readIntValue(
          payload['guardianGoldAppliedPenalty'],
        ).clamp(-1000000, 0).toInt();
        request['attack'] = readIntValue(request['attack']) + penalty;
        request['guardianGoldAppliedPenalty'] = penalty;
      }
      if (payload['lusierDisdainPenalty'] == 5 &&
          request.containsKey('lusierDisdainSourceHp') &&
          request['lusierDisdainChecked'] != true) {
        request['attack'] = readIntValue(request['attack']) - 5;
        request['lusierDisdainChecked'] = true;
        request['lusierDisdainPenalty'] = 5;
      }
      acceptEscapeReturnReply(request, payload);
      if (!request.containsKey('totalPowerExposureAccuracy') &&
          payload.containsKey('totalPowerExposureAccuracy')) {
        final exposure = max(
          0,
          readIntValue(payload['totalPowerExposureAccuracy']),
        );
        request['totalPowerExposureAccuracy'] = exposure;
        request['attack'] = readIntValue(request['attack']) + exposure;
      }
      if (request['stat20WillPressureAppliedBonus'] == null &&
          payload['stat20WillPressureAppliedBonus'] is num) {
        final bonus = readIntValue(
          payload['stat20WillPressureAppliedBonus'],
        ).clamp(0, 1000000);
        request['stat20WillPressureAppliedBonus'] = bonus;
        request['attack'] = readIntValue(request['attack']) + bonus;
      }
      final attack = readIntValue(request['attack']);
      final materiaDodge =
          payload['defenseChoice'] == _materia20FreeDodge &&
          oculumMateria20CanDodgeAttack(request);
      if (payload['counterAttackResponse'] is Map) {
        final candidate = {
          ...request,
          'counterAttackResponse': payload['counterAttackResponse'],
        };
        final response = counterAttackResponse(candidate);
        if (response == null || readIntValue(response['attack']) != defense) {
          return;
        }
        request['counterAttackResponse'] = response;
      }
      final counterPercent = counterAttackDamagePercent(request, defense);
      final isCounter = counterPercent != null;
      final shadowAvoided =
          payload['senkaShadowAvoided'] == true ||
          payload['senkaImpaleUnavailable'] == true;
      final maskedShadowAvoided =
          payload['maskedShadowAvoided'] == true &&
          _oculumMaskedShadowPhysicalElement(
            '${request['element'] ?? 'fisico'}',
          );
      final anatomicalUnavailable =
          payload['referenceAnatomicalTargetUnavailable'] == true;
      if (anatomicalUnavailable) {
        request['referenceAnatomicalTargetUnavailable'] = true;
      }
      if (shadowAvoided) request['senkaShadowAvoided'] = true;
      if (maskedShadowAvoided) request['maskedShadowAvoided'] = true;
      final guardTag = '${payload['goblinGuardianIntercepted'] ?? ''}';
      final guardRound = readIntValue(
        payload['goblinGuardianReactionRound'],
        fallback: -1,
      );
      final guard = guardTag.isEmpty
          ? null
          : _writableOnlineCombatTokens()
                .where(
                  (token) =>
                      _isGoblinRoyalGuard(token) &&
                      combatTokenMatchesSheet(token, guardTag),
                )
                .firstOrNull;
      final kingToken = guard == null
          ? null
          : _writableOnlineCombatTokens()
                .where(
                  (token) =>
                      combatTokenMatchesSheet(token, '${request['targetTag']}'),
                )
                .firstOrNull;
      final goblinGuardIntercepted =
          guard != null &&
          kingToken != null &&
          combatParticipantsShareTeam(guard, kingToken) &&
          oculumSameSheetIdentity(guard['summonerTag'], request['targetTag']);
      if (guard != null && goblinGuardIntercepted) {
        request['goblinGuardianIntercepted'] = guardTag;
        if (guardRound ==
            readIntValue(guard['reactionPoolRound'], fallback: -2)) {
          guard['reactionUsed'] = 1;
          guard['reactionUsedRound'] = guardRound;
          guard['updatedAt'] = DateTime.now().toIso8601String();
        }
      }
      final outcome =
          shadowAvoided ||
              maskedShadowAvoided ||
              anatomicalUnavailable ||
              materiaDodge ||
              (goblinGuardIntercepted &&
                  payload['outcome'] == OculumAttackOutcome.avoided.name)
          ? OculumAttackOutcome.avoided
          : isCounter
          ? (counterPercent > 0
                ? OculumAttackOutcome.full
                : OculumAttackOutcome.avoided)
          : oculumAttackOutcome(
              attack,
              defense,
              difficulty: '${request['difficulty'] ?? 'normale'}',
            );
      applyVcCmDisadvantage(request, '${payload['defenseChoice']}', defense);
      if (outcome == OculumAttackOutcome.avoided &&
          payload['chaosDefensePenalty'] == true) {
        applyChaosPenaltyGroup(
          request,
          attackingSide: true,
          source: '${request['targetName']}',
          receipt: 'defense:${request['id']}',
        );
      }
      if (outcome != OculumAttackOutcome.avoided &&
          request['sourceChaos'] == true &&
          payload['chaosAttackPenalty'] == true) {
        request['defenseHelpers'] = payload['defenseHelpers'];
        applyChaosPenaltyGroup(
          request,
          attackingSide: false,
          source: '${request['sourceName']}',
          receipt:
              'attack:${request['chaosTurn']}:${request['sourceTag']}:${request['targetTag']}',
        );
      }
      request['status'] = 'resolved';
      request['criticalShieldProtected'] =
          payload['criticalShieldProtected'] == true;
      request['defense'] = defense;
      request['defenseChoice'] = payload['defenseChoice'];
      request['defenseNatural'] = readIntValue(payload['defenseNatural']);
      if (payload['bodyPointDiscovery'] is Map) {
        request['bodyPointDiscovery'] = payload['bodyPointDiscovery'];
        rememberPrecisionBodyDiscovery(request);
      }
      advanceMaskedVolley(
        request,
        readIntValue(payload['defenseNatural']),
        defense,
      );
      request['defenseHelp'] = readIntValue(payload['defenseHelp']);
      request['defenseHelpers'] = payload['defenseHelpers'] is List
          ? payload['defenseHelpers']
          : const <String>[];
      request['defenseHelpersContributions'] =
          payload['defenseHelpersContributions'] is List
          ? payload['defenseHelpersContributions']
          : const <Map<String, dynamic>>[];
      if (request['choice'] == 'parasite_infiltration' &&
          outcome != OculumAttackOutcome.avoided) {
        final index = localSheetIndexForOculumTag('${request['sourceTag']}');
        if (index >= 0) {
          schedePersonaggio[index]['planarRuntime'] = {
            ...(schedePersonaggio[index]['planarRuntime'] as Map? ?? {}),
            'parasiteHostTag': request['targetTag'],
          };
        }
      }
      request['doubleDefense'] = payload['doubleDefense'] == true;
      grantDoubleCriticalMagicalLuckFor(
        '${request['sourceTag']}',
        receiptId: 'attack:${request['attackGroupId'] ?? request['id']}',
        natural: readIntValue(request['natural']),
        total: attack,
        opposingTotal: defense,
        naturalMaximum: oculumAttackRollFaces(request),
      );
      if (controlsOnlineCombatSheet('${request['sourceTag']}') &&
          sheetTagAt(schedaCorrente) == request['sourceTag'] &&
          oculumIsDoubleCritical(
            natural: readIntValue(request['natural']),
            total: attack,
            opposingTotal: defense,
            naturalMaximum: oculumAttackRollFaces(request),
          )) {
        recoverPlanePressureCritical(
          doubleCritical: true,
          receiptId: 'attack:${request['attackGroupId'] ?? request['id']}',
        );
      }
      if (readIntValue(payload['bringiRetaliation']) > 0) {
        final friendlyFire = _friendlyFireFor(request);
        unawaited(
          applyPlanarSeedDamage(
            '${request['sourceTag']}',
            readIntValue(payload['bringiRetaliation']).clamp(1, 120),
            attack: request,
            defenseReply: payload,
            friendlyFire: friendlyFire.friendly,
            friendlyFireResisted: friendlyFire.resisted,
          ),
        );
      }
      final provokerReflection = readIntValue(
        payload['provokerReflectedDamage'],
      ).clamp(0, 100000000);
      if (provokerReflection > 0 &&
          controlsOnlineCombatSheet('${request['sourceTag']}')) {
        unawaited(
          applyRunicReflectedDamage(
            '${request['sourceTag']}',
            provokerReflection,
            source: 'Scudo del provocatore',
            attack: request,
            defenseReply: payload,
          ),
        );
      }
      final reflected = readIntValue(
        payload['runicReflectedDamage'],
      ).clamp(0, max(0, readIntValue(request['damage']))).toInt();
      if (reflected > 0 &&
          controlsOnlineCombatSheet('${request['sourceTag']}')) {
        unawaited(
          applyRunicReflectedDamage(
            '${request['sourceTag']}',
            reflected,
            attack: request,
            defenseReply: payload,
          ),
        );
      }
      request['outcome'] = outcome.name;
      _appliedMonsterImpact(request, payload, outcome);
      resolveAculotideDodge(
        request,
        choice: '${payload['defenseChoice']}',
        attack: attack,
        defense: defense,
        outcome: outcome,
        rise: readDoubleValue(payload['aculotideDodgeRise']),
      );
      for (final key in const [
        'corruptionFullHits',
        'corruptionRequiredHits',
        'corruptionApplicationId',
      ]) {
        if (payload.containsKey(key)) request[key] = payload[key];
      }
      claimCorruptionMasteryCooldown(request);
      request['schiantoActionSkipped'] =
          payload['schiantoActionSkipped'] == true;
      request['schiantoReactionBonus'] = readIntValue(
        payload['schiantoReactionBonus'],
      );
      request['schiantoReactionAvailable'] =
          payload['schiantoReactionAvailable'] == true;
      final rawReceipt = payload['damageReceipt'];
      final rawStructuralReceipt = payload['structuralDamageReceipt'];
      if (rawStructuralReceipt is Map &&
          rawStructuralReceipt['id'] == request['id'] &&
          rawStructuralReceipt['scope'] == request['scope'] &&
          rawStructuralReceipt['encounterId'] == request['encounterId'] &&
          rawStructuralReceipt['targetTag'] == request['targetTag']) {
        request['structuralDamageReceipt'] = {
          'id': request['id'],
          'scope': request['scope'],
          'encounterId': request['encounterId'],
          'targetTag': request['targetTag'],
          'hpLost': readIntValue(
            rawStructuralReceipt['hpLost'],
          ).clamp(0, 100000000),
          'lethalBeforeRecovery':
              rawStructuralReceipt['lethalBeforeRecovery'] == true,
        };
      }
      if (rawReceipt is Map) {
        _storeDefenseImpact(request, rawReceipt, payload['damageDisplayImpact']);
        recordStat35OculumHit(request);
        _acceptBanditReceipt(request, payload, rawReceipt);
        final friendlyFire = _friendlyFireFor(request);
        if (realtimeIsMasterRole && payload['friendlyFireDowned'] is bool) {
          final downed = payload['friendlyFireDowned'] == true;
          final training = isNonLethalTrainingForSheet(
            encounterId: request['encounterId']?.toString(),
            participantTag: '${request['targetTag'] ?? ''}',
          );
          for (final token in masterInitiativeTokens.where(
            (token) =>
                combatTokenMatchesSheet(token, '${request['targetTag']}'),
          )) {
            if (downed &&
                (friendlyFire.friendly || training ||
                  _damageRule(request).protectedHit) &&
                !masterInitiativeTokenIsDead(token)) {
              token['friendlyFireDowned'] = true;
              token['currentHp'] = 0;
              token['downed'] = true;
              token['status'] = 'downed';
            } else if (!downed && token['friendlyFireDowned'] == true) {
              token['friendlyFireDowned'] = false;
            }
          }
          captureActiveMasterInitiativeGroup();
          sendRealtimeInitiativeSnapshotIfPublished();
        }
        if (readIntValue(rawReceipt['hpLost']) > 0 &&
            realtimeIsMasterRole &&
            !friendlyFire.friendly) {
          final targetIndex = localSheetIndexForOculumTag(
            '${request['targetTag']}',
          );
          final ids = List<String>.from(
            (request['titleItemIds'] as List? ?? []).map((id) => '$id'),
          );
          if (targetIndex >= 0) {
            schedePersonaggio[targetIndex]['lastDamageSourceTag'] =
                request['sourceTag'];
            schedePersonaggio[targetIndex]['lastDamageTitleItemIds'] = ids;
            schedePersonaggio[targetIndex]['lastDamagePowerRecord'] = {
              'totalPower': payload['targetTotalPower'],
              'killerTotalPower': request['sourceTotalPower'],
            };
          }
          for (final token in masterInitiativeTokens.where(
            (t) => publicInitiativeSourceTag(t) == request['targetTag'],
          )) {
            token['lastDamageSourceTag'] = request['sourceTag'];
            token['lastDamageTitleItemIds'] = ids;
            token['totalPower'] = payload['targetTotalPower'];
            token['killerTotalPower'] = request['sourceTotalPower'];
          }
        }
      }
      if (payload['guardianGoldReflection'] is Map) {
        request['guardianGoldReflection'] = Map<String, dynamic>.from(
          payload['guardianGoldReflection'] as Map,
        );
      }
      if (!_friendlyFireFor(request).friendly) {
        recordEncounterRewardCombatResult(request);
        recordWhaleDamageAttribution(request);
      }
      applyBottledCloudStopResult(
        request,
        hit:
            outcome != OculumAttackOutcome.avoided &&
            !(payload['defenseChoice'] == 'resistenza' && defense >= attack),
        resolution: payload['bottledCloudStopReceipt'] is Map
            ? Map<String, dynamic>.from(
                payload['bottledCloudStopReceipt'] as Map,
              )
            : null,
      );
      receiveRewardSupportReceiptsFromReply(payload);
      unawaited(retryGuardianSecondaryOffers());
      if (request['guardianSecondaryEvent'] != true &&
          controlsOnlineCombatSheet('${request['sourceTag']}')) {
        unawaited(dispatchGuardianSecondaryAttack(request));
      }
      if (payload['brambleTargetMultiplier'] is num) {
        request['brambleTargetMultiplier'] = payload['brambleTargetMultiplier'];
        claimBrambleChallengeForSource(request);
      }
      final thornDamage = readIntValue(
        payload['brambleRetaliation'],
      ).clamp(0, 100000);
      if (thornDamage > 0 &&
          controlsOnlineCombatSheet('${request['sourceTag']}')) {
        unawaited(
          applyRunicReflectedDamage(
            '${request['sourceTag']}',
            thornDamage,
            element: 'natura',
            source: 'Scudo di rovi',
            attack: request,
            defenseReply: payload,
          ),
        );
      }
      final reflexBonusReaction =
          payload['defenseChoice'] == 'riflessi' &&
          oculumReflexGrantsCounterReaction(
            reflexesTotal: readIntValue(payload['defenseSubtraitTotal']),
            naturalRoll: readIntValue(payload['defenseNatural']),
            targetMovement: readIntValue(
              request['sourceMovement'],
              fallback: -1,
            ),
            characterMovement: readIntValue(
              payload['targetMovement'],
              fallback: -1,
            ),
          );
      request['reflexBonusReaction'] = reflexBonusReaction;
      request['freeReaction'] =
          !totalPowerExhaustedForTag('${request['targetTag']}') &&
          !isCounter &&
          request['reactionOf'] == null &&
          (oculumDefenseGrantsFreeReaction(attack, defense) ||
              payload['defenseChoice'] == 'resistenza' && defense >= attack ||
              reflexBonusReaction);
      request['criticalReaction'] =
          !totalPowerExhaustedForTag('${request['targetTag']}') &&
          !isCounter &&
          oculumDefenseGrantsFreeReaction(attack, defense);
      if (realtimeIsMasterRole || realtimeIsCoMasterRole) {
        applyOnlineSchiantoActionSkip(payload);
      }
      claimOnlineVampirism(request);
      claimPiovraBite(request);
      claimLamaOrbitaAttack(request);
      if (payload['sanguifangHit'] == true &&
          outcome != OculumAttackOutcome.avoided &&
          (isCounter || attack > defense)) {
        request['sanguifangHit'] = true;
        claimSanguifangBite(request, hit: true);
      }
      senkaConfirmDamage(request);
      confirmPosteaSwordHit(request);
      _confirmVitaliumWeapon(request);
      faunaForOwnedSheet(source, () => offerGunbladeFollowup(request));
      applySwordBreakerParry(request, payload);
      confirmLusierRegalStrike(request);
      confirmSenkaStepAttack(request);
      if (outcome != OculumAttackOutcome.avoided &&
          readIntValue(request['natural']) == oculumAttackRollFaces(request)) {
        faunaForOwnedSheet('${request['sourceTag']}', () {
          final receiptId = '${request['attackGroupId'] ?? request['id']}';
          final names = <String>{
            '${request['abilityName'] ?? ''}',
            for (final e
                in (request['effects'] as List? ?? []).whereType<Map>())
              '${e['id'] ?? ''}',
          };
          for (final name in names.where((s) => s.isNotEmpty)) {
            recordPersonalProgressionCritical(receiptId, name);
          }
        });
      }
      recordEscapeDamage(request);
      claimPlanarBellHealing(request);
      claimMeccanioResults(request);
      claimStormBanditAttack(request);
      scostuResolveCoordination(request);
      if (isCounter) unawaited(applyCounterAttackReplyDamage(request));
      combatLogFor(source, combatDamageReceiptLog(request, outcome));
    }
    while (onlineCombatRequests.length > 200) {
      final old = onlineCombatRequests.entries
          .where((e) => e.value['status'] != 'pending')
          .firstOrNull;
      if (old == null) break;
      onlineCombatRequests.remove(old.key);
    }
    setState(() {});
    programmaSalvataggio();
  }

  Future<void> defendOnlineAttack(
    Map<String, dynamic> request,
    String choice, {
    bool automaticMonster = false,
  }) async {
    if (automaticMonster) {
      final work = _monsterControl[this];
      if (work == null ||
          work.task.defense != request['id'] ||
          !_monsterSession(work.anchor, actingAs: work.task.actor) ||
          !_monsterIncoming(work.anchor, request)) {
        return;
      }
    }
    if (!_onlineCombatFightIsCurrent(request)) return;
    _rememberOnlineCombatFightInstances(request);
    if (request['kind'] == 'corruption' && _ventusBodyProtectedNow) {
      await defendCorruptionApplication(request, choice);
      return;
    }
    if (_ventusBodyProtectedNow ||
        request['ventusBodyProtected'] == true ||
        goblinRoyalGuardActiveSheet ||
        mutantRatPupActiveSheet ||
        elementalSphereFrozen ||
        elementalSphereSoulSeparated) {
      await applyResolvedOnlineDefense(request, 'nessuna', -1000000);
      return;
    }
    if (request['kind'] == oculumOculumTheftKind) {
      await defendOculumTheft(request, choice);
      return;
    }
    if (request['kind'] == 'corruption') {
      await defendCorruptionApplication(request, choice);
      return;
    }
    final tag = sheetTagAt(schedaCorrente);
    final id = '${request['id']}';
    if (request['opposedRollDefenseReply'] != null &&
        !(request['opposedRollFinal'] == true &&
            request['defenseRetryApproved'] == true)) {
      return;
    }
    if (request['firstDefense'] != null &&
        request['defenseRetryApproved'] != true) {
      return;
    }
    if (request['kind'] == 'guardian_secondary') return;
    // Automatic protections above still resolve. A manual roll can outlive
    // the fighter if another hit lands while the defense menu is visible.
    bool mayRoll() =>
        mounted &&
        sheetTagAt(schedaCorrente) == tag &&
        request['status'] == 'pending' &&
        _canUseFightCommands(tag);
    if (!mayRoll()) return;
    prepareGuardianGoldIncomingAttack(request);
    lunarGuardianResolveIncomingElement(request);
    if (parasiteOwnerLocked) return;
    if (request['status'] != 'pending' ||
        request['targetTag'] != tag ||
        request['scope'] != permissionScope ||
        request['encounterId'] != onlineCombatEncounterId ||
        !controlsOnlineCombatSheet(tag) ||
        pawnPendingDamage.isNotEmpty ||
        !onlineCombatResolving.add(id)) {
      return;
    }
    try {
      if ((request['referenceMadnessWave'] == true ||
              isLusierDerision(request)) &&
          !const {
            'volonta',
            'resistenza',
            'canalizzazione',
            'memoria',
            'controllo_corporeo',
            'crepa',
          }.contains(choice)) {
        return;
      }
      if (cycleCloudBlocksDefense(request)) {
        await applyResolvedOnlineDefense(request, 'nube_rigida', -1000000);
        return;
      }
      if (choice == 'coda_sabbia') {
        await applyResolvedOnlineDefense(
          request,
          choice,
          sandParryCriticalReference,
        );
        return;
      }
      if (readIntValue(request['cycleLunarStomp']) > 0) choice = 'resistenza';
      if (request['firstDefense'] == null) {
        recordMeccanioAggression(request);
        aggiungiLog(
          '[TURNISTICA] Il primo tiro di difesa non consuma Azione o Reazione.',
        );
      }
      if (!mayRoll()) return;
      if (choice == 'manifestazione_potere') {
        var description = '';
        final accepted = await showDialog<bool>(
          context: context,
          builder: (dialog) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
              title: const Text('Manifestazione del Potere · Difesa'),
              content: TextField(
                autofocus: true,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Come usi il potere per difenderti?',
                ),
                onChanged: (value) => update(() => description = value.trim()),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog, false),
                  child: const Text('Annulla'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialog, true),
                  child: const Text('Tira · descrizione anche a voce'),
                ),
              ],
            ),
          ),
        );
        if (accepted != true || !mayRoll()) return;
        request['defenseReason'] = description;
        aggiungiLog('[DIFESA · MANIFESTAZIONE] $description');
      }
      final guizzoBonus = aculotideDodgeBonus(choice);
      final guizzoRise = guizzoBonus > 0
          ? await chooseAculotideDodgeRise()
          : 0.0;
      if (guizzoRise == null || !mayRoll()) return;
      final usePuppetReaction =
          _necthrallDefenseOffer(request) > 0 &&
          await chooseNecthrallDefense(request);
      if (!mayRoll()) return;
      int? defense;
      final guardEncounter = '${request['encounterId'] ?? ''}';
      final guard = choice == 'cm' ? _guardFor(tag, guardEncounter) : null;
      final defenseBase = choice == 'cm'
          ? cm()
          : (() {
              final stat = hiddenEyeStats
                  .where((s) => s.id == choice)
                  .firstOrNull;
              return stat == null
                  ? 0
                  : hiddenEyeTotal(stat) +
                        hiddenEyeStatRollQuickBonus(stat) +
                        tiroGlobaleBonus();
            })();
      // A passed turn affects only CM, never the d20, other modifiers,
      // Reflexes, a second attempt, or the actor's permanent sheet.
      final passBonus = guard == null ? 0 : max(0, defenseBase) ~/ 4;
      final emergencyBonus = meccanioEmergencyDefense(request, defenseBase);
      int defenseNatural = 0;
      request['defenseHelp'] = _pendingCombatHelpAt(schedaCorrente);
      final concentrationPending =
          schedePersonaggio[schedaCorrente]['combatConcentrationPending'] ==
          true;
      final stagedDefense = request['opposedRollDraft'] == true;
      final collectorDefensePenalty = oculumElementCollectorDefensePenalty(
        sourceMonsterBookId: '${request['sourceMonsterBookId'] ?? ''}',
        incomingElement: '${request['element'] ?? ''}',
        defenseElement: '${request['defenseElement'] ?? ''}',
      );
      final supportId = request['focusSupportId'];
      final support = supportId is String ? onlineCombatRequests[supportId] : null;
      final focusPenalty = support != null &&
              oculumFocusSupport(
                scope: permissionScope,
                encounter: onlineCombatEncounterId,
                round: readIntValue(request['focusRound'], fallback: -1),
                source: '${request['sourceTag']}',
                target: tag,
                roster: {
                  for (final token in onlineCombatTokens())
                    onlineCombatTokenTag(token): token,
                },
                history: [support],
              ) == supportId
          ? oculumFocusRollAdjustment(vantaggioTiroBonus(), defense: true)
          : 0;
      int defenseTotalForRoll(
        int total, {
        required int senkaBonus,
        int necthrallBonus = 0,
      }) {
        final penalized =
            total +
            focusPenalty +
            guardianGoldDefenseBonus(request) +
            emergencyBonus -
            collectorDefensePenalty +
            guizzoBonus +
            (choice == 'cm'
                ? max(0, readIntValue(request['posteaCmBonus'])).toInt()
                : 0) +
            senkaBonus +
            necthrallBonus;
        return penalized;
      }

      bool defenseSucceeds(int _, int total) {
        var defense = defenseTotalForRoll(
          total,
          senkaBonus: readIntValue(senkaRuntime['stepRollBonus']),
          necthrallBonus: usePuppetReaction
              ? _necthrallDefenseOffer(request)
              : 0,
        );
        if (concentrationPending) defense += (defense * 0.12).ceil();
        final reply = _opposedDefenseComparison(request, choice, defense);
        if (reply['comparison'] != 'roll') return true;
        final original = request['opposedRollDefenseReply'];
        final attack = request['opposedRollFinal'] == true && original is Map
            ? readIntValue(request['opposedRollFinalAttack']) +
                readIntValue(original['attackAdjustment'])
            : readIntValue(request['opposedDraftAttack']) +
                readIntValue(reply['attackAdjustment']);
        return oculumAttackOutcome(
              attack,
              readIntValue(reply['defense']),
              difficulty: '${request['difficulty'] ?? 'normale'}',
            ) ==
            OculumAttackOutcome.avoided;
      }

      void resolved(int natural, int total) {
        if (!stagedDefense) {
          request.putIfAbsent(
            'unusedFastDefenseBonus',
            () => consumePendingFastReactionConsequenceBonus(),
          );
        }
        defenseNatural = natural;
        final senkaBonus = stagedDefense
            ? readIntValue(senkaRuntime['stepRollBonus'])
            : consumeSenkaStepBonus();
        if (stagedDefense && senkaBonus != 0) {
          request['opposedDefenseSenkaBonus'] = senkaBonus;
        }
        var penalized = defenseTotalForRoll(
          total,
          senkaBonus: senkaBonus,
          necthrallBonus: usePuppetReaction
              ? spendNecthrallDefense(request)
              : 0,
        );
        if (request['senkaStepDefense'] == true &&
            penalized > readIntValue(request['attack'])) {
          if (stagedDefense) {
            request['opposedDefenseSenkaReward'] = true;
          } else {
            grantSenkaStepReward('${request['id']}', defense: true);
          }
          penalized += 5;
        }
        if (collectorDefensePenalty > 0) {
          request['collectorDefensePenalty'] = collectorDefensePenalty;
          aggiungiLog(
            '[COLLEZIONISTA DI ELEMENTI] Parare con ${elementDisplayName('${request['defenseElement']}')} il suo stesso elemento: -$collectorDefensePenalty al tiro difensivo ($total → $penalized).',
          );
        }
        if (!concentrationPending) {
          defense = penalized;
          return;
        }
        final bonus = (penalized * 0.12).ceil();
        request['concentrationDefenseBonus'] = bonus;
        defense = penalized + bonus;
        if (stagedDefense) return;
        schedePersonaggio[schedaCorrente]['combatConcentrationPending'] = false;
        endWeldSpiderBeamConcentration();
        aggiungiLog(
          '[CONCENTRAZIONE] Difesa +$bonus (+12%) per questa risposta.',
        );
        programmaSalvataggio();
      }

      bool stillPending() =>
          (!automaticMonster || _monsterDefenseIsCurrent(request)) &&
          (guard == null || _guardFor(tag, guardEncounter) == guard) &&
          mayRoll() &&
          request['targetTag'] == tag &&
          request['scope'] == permissionScope &&
          request['encounterId'] == onlineCombatEncounterId &&
          _onlineCombatFightIsCurrent(request) &&
          identical(onlineCombatRequests[id], request) &&
          controlsOnlineCombatSheet(tag) &&
          pawnPendingDamage.isEmpty &&
          !outsideFight;

      final reviewFailure =
          !automaticMonster &&
          request['senkaStepDefense'] != true &&
          (_eivaRoute?.isActive == true || (choice == 'cm' && stagedDefense));
      if (choice == 'volonta') {
        await tiraValoreSpeciale(
          'Volontà',
          volontaTotale(),
          defenseRoll: true,
          actionLabel: 'Difesa mentale contro ${request['sourceName']}',
          onResolved: resolved,
          canCommitFortuneRoll: stillPending,
          reviewFailure: reviewFailure,
          reviewSucceeded: defenseSucceeds,
        );
      } else if (choice == 'cm') {
        await tiraValoreSpeciale(
          'CM',
          defenseBase + passBonus,
          applyGlobalRollModifier: false,
          actionLabel: 'Difesa contro ${request['sourceName']}',
          onResolved: resolved,
          canCommitFortuneRoll: stillPending,
          reviewFailure: reviewFailure,
          reviewSucceeded: defenseSucceeds,
        );
      } else {
        final stat = hiddenEyeStats
            .where((s) => s.id == choice && oculumCombatSubtraitSelectable(s))
            .firstOrNull;
        if (stat == null) return;
        await tiraSottotrattoOcchio(
          stat,
          defenseRoll: true,
          actionLabel: 'Difesa contro ${request['sourceName']}',
          onResolved: resolved,
          canCommitFortuneRoll: stillPending,
          reviewFailure: reviewFailure,
          reviewSucceeded: defenseSucceeds,
        );
      }
      if (!mounted ||
          defense == null ||
          !stillPending() ||
          sheetTagAt(schedaCorrente) != tag) {
        return;
      }
      if (guard != null) {
        if (stagedDefense) {
          request[_draftQuickGuard] = guard;
        } else {
          _useGuard(tag, guardEncounter, guard);
        }
      }
      bindAculotideDodgeToDefense(request, choice, guizzoRise);
      if (request['opposedRollDraft'] == true) {
        await _submitOpposedDefense(request, choice, defense!, defenseNatural);
        return;
      }
      if (request['firstDefense'] == null &&
          request['lunarGuardianStone'] != true &&
          readIntValue(request['damage']) > 0 &&
          oculumAttackOutcome(
                readIntValue(request['attack']),
                defense!,
                difficulty: '${request['difficulty'] ?? 'normale'}',
              ) !=
              OculumAttackOutcome.avoided) {
        request['firstDefense'] = defense;
        request['firstDefenseChoice'] = choice;
        request['firstDefenseNatural'] = defenseNatural;
        aggiungiLog(
          '[DIFESA NON RIUSCITA] ${request['targetName'] ?? nomeController.text}: $choice $defense contro ${request['sourceName']} ${request['attack']}. Danni o un solo reroll; puoi aiutare il difensore.',
        );
        notifyActiveSheetSummaryChanged();
        programmaSalvataggio();
        return;
      }
      final retried = request['defenseRetryApproved'] == true;
      request['defenseRetryApproved'] = false;
      await applyResolvedOnlineDefense(
        request,
        choice,
        defense!,
        defenseNatural: defenseNatural,
        retried: retried,
      );
    } finally {
      onlineCombatResolving.remove(id);
    }
  }

  bool _pendingDefenseHere(Map<String, dynamic> request) {
    if (!mounted) return false;
    final tag = sheetTagAt(schedaCorrente);
    return request['status'] == 'pending' &&
        request['targetTag'] == tag &&
        request['scope'] == permissionScope &&
        request['encounterId'] == onlineCombatEncounterId &&
        identical(onlineCombatRequests['${request['id']}'], request) &&
        !oculumCombatRequestIsObservation(request) &&
        _onlineCombatFightIsCurrent(request) &&
        controlsOnlineCombatSheet(tag) &&
        pawnPendingDamage.isEmpty &&
        !outsideFight;
  }

  bool _canPayDefenseRetry(Map<String, dynamic> request) {
    if (request['lunarGuardianStone'] == true ||
        request['defenseRetryUsed'] == true ||
        request['opposedRollDraft'] == true ||
        !currentTurnTrackerIsActive() ||
        !_canUseFightCommands(sheetTagAt(schedaCorrente)) ||
        totalPowerExhausted ||
        elementalSphereFrozen ||
        elementalSphereSoulSeparated ||
        stat20OculumChargeActive ||
        hasCondition('paralisi_fato')) {
      return false;
    }
    final available = currentSheetTurnResourceCounts();
    return (available['reactions'] ?? 0) > 0 ||
        (available['fast'] ?? 0) > 0 ||
        onlineCombatRequests.values.any(
          (other) => _availableFreeReaction(other, sheetTagAt(schedaCorrente)),
        );
  }

  Future<void> requestDefenseRetry(Map<String, dynamic> request) async {
    if (request['lunarGuardianStone'] == true) {
      aggiungiLog(
        '[PIETRE LUNARI] La prima difesa non si ritenta: la Reazione può evitare gli spuntoni successivi.',
      );
      return;
    }
    final id = '${request['id']}';
    if (request['firstDefense'] == null ||
        !_pendingDefenseHere(request) ||
        !_canPayDefenseRetry(request) ||
        !onlineCombatResolving.add(id)) {
      return;
    }
    try {
      if (!await spendCombatRollResource(
            forceReaction: true,
            defenseRetry: request,
          ) ||
          !_pendingDefenseHere(request)) {
        return;
      }
      request['defenseRetryUsed'] = true;
      request['defenseRetryApproved'] = true;
      aggiungiLog(
        '[REAZIONE] Secondo tentativo disponibile: tira una volta ancora prima dei danni.',
      );
      notifyActiveSheetSummaryChanged();
      programmaSalvataggio();
    } finally {
      onlineCombatResolving.remove(id);
    }
  }

  void receiveDefenseRetryPermission(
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
    final request = onlineCombatRequests['${payload['attackId']}'];
    if (request == null ||
        request['status'] != 'pending' ||
        request['targetTag'] != payload['targetTag'] ||
        payload['id'] != 'defense_retry:${request['id']}') {
      return;
    }
    if (event == 'permission_request') {
      if (!realtimeIsMasterRole ||
          payload['senderTag'] != request['targetTag']) {
        return;
      }
      final existing = request['defenseRetryDecision'];
      Map<String, dynamic> decision;
      if (existing is Map) {
        decision = Map<String, dynamic>.from(existing);
      } else {
        final allowed =
            request['defenseRetryUsed'] != true &&
            consumeMasterReactionForSheetTag('${request['targetTag']}');
        decision = {...payload, 'status': allowed ? 'approved' : 'rejected'};
        request['defenseRetryDecision'] = decision;
        if (allowed) request['defenseRetryUsed'] = true;
      }
      final envelope = permissionEnvelope(decision);
      if (controlsOnlineCombatSheet('${request['targetTag']}')) {
        receiveDefenseRetryPermission(
          'permission_decision',
          envelope,
          local: true,
        );
      }
      unawaited(
        realtimeService?.sendPermissionEvent('permission_decision', envelope),
      );
      programmaSalvataggio();
    } else if (event == 'permission_decision' &&
        controlsOnlineCombatSheet('${request['targetTag']}')) {
      if (request['defenseRetryDecisionApplied'] == true) return;
      request['defenseRetryDecisionApplied'] = true;
      request['defenseRetryUsed'] = true;
      request['defenseRetryApproved'] = payload['status'] == 'approved';
      aggiungiLog(
        request['defenseRetryApproved'] == true
            ? '[REAZIONE] Secondo tentativo autorizzato: puoi usare un tiro o una skill difensiva prima dei danni.'
            : '[REAZIONE] Nessuna reazione disponibile: conferma il danno del primo tiro.',
      );
      notifyActiveSheetSummaryChanged();
      programmaSalvataggio();
    }
  }

  Future<void> applyResolvedOnlineDefense(
    Map<String, dynamic> request,
    String choice,
    int defense, {
    int defenseNatural = 0,
    bool retried = false,
  }) async {
    // 'resolved' blocks double application before asynchronous saves,
    // interceptions and damage processing have finished. It is not yet a
    // transport receipt. Hold duplicates and retries until the reply is ready.
    final gate = 'defense-result:${request['id']}';
    if (!onlineCombatResolving.add(gate)) return;
    try {
      await _finishOnlineDefense(
        request,
        choice,
        defense,
        defenseNatural: defenseNatural,
        retried: retried,
      );
    } finally {
      onlineCombatResolving.remove(gate);
    }
  }

  Future<void> _finishOnlineDefense(
    Map<String, dynamic> request,
    String choice,
    int defense, {
    required int defenseNatural,
    required bool retried,
  }) async {
    final tag = sheetTagAt(schedaCorrente);
    final id = '${request['id']}';
    if (!mounted ||
        request['status'] != 'pending' ||
        request['targetTag'] != tag ||
        request['scope'] != permissionScope ||
        request['encounterId'] != onlineCombatEncounterId ||
        !_onlineCombatFightIsCurrent(request) ||
        !identical(onlineCombatRequests[id], request) ||
        !controlsOnlineCombatSheet(tag) ||
        pawnPendingDamage.isNotEmpty) {
      return;
    }
    _rememberOnlineCombatFightInstances(request);
    if (request['opposedRollFinal'] == true &&
        request['opposedRollDefenseReply'] == null) {
      return;
    }
    if (outsideFight) {
      request['status'] = 'cancelled';
      return;
    }
    if (_ventusBodyProtectedNow || request['ventusBodyProtected'] == true) {
      if (request['opposedRollDraft'] == true) {
        await _submitOpposedDefense(request, 'nessuna', 0, 0);
        return;
      }
      _resolveVentusMiss(request, tag);
      if (request['counterAttackDamageOf'] == null) {
        await realtimeService?.sendCombatEvent(
          'combat_defense',
          permissionEnvelope(request),
        );
      }
      return;
    }
    final isCounterReflection = request['counterReflectionOf'] != null;
    if (isCounterReflection) {
      // Rebuild from the accepted pair, not from a client's extra effects.
      if (counterAttackDamagePercent(request, defense) != 100) return;
      final element = '${request['element'] ?? 'fisico'}';
      final percentage = oculumIncomingDamagePercentMultiplier(
        configuredIncomingDamagePercentForType(element),
      );
      final regenerates =
          isMeccanio && oculumNormalizeElementId(element) == 'fulmine' ||
          percentage == null &&
              modificatoreDannoDaNome(
                    configuredIncomingDamagePreset(element),
                  ).multiplier <
                  0;
      if (hpCorrenti() <= 0 || regenerates) {
        request['status'] = 'resolved';
        request['counterReflectionSkipped'] = regenerates
            ? 'regeneration'
            : 'already_downed';
        request['damageReceipt'] = <String, int>{
          'hpLost': 0,
          'shieldLost': 0,
          'oculumShieldLost': 0,
          'temporaryHpLost': 0,
        };
        aggiungiLog(
          regenerates
              ? '[CONTROATTACCO] Colpo non rimandato: il suo elemento rigenererebbe Vita al nemico.'
              : '[CONTROATTACCO] Colpo non rimandato: nemico già a terra.',
        );
        programmaSalvataggio();
        return;
      }
    }
    if ((choice == _materia20FreeDodge || choice == 'mantello') &&
        (elementalSphereFrozen || elementalSphereSoulSeparated)) {
      return;
    }
    if (request['opposedRollDraft'] == true) {
      await _submitOpposedDefense(request, choice, defense, defenseNatural);
      return;
    }
    final friendlyFire = _friendlyFireFor(request);
    final wasFriendlyFireDowned = friendlyFireDowned;
    final capturedBefore = _alreadyCapturedByBandits;
    // The defender rolls the accident once. Never trust a face carried by
    // an incoming, unresolved attack or by a copied counterattack.
    request.remove(_granD100Key);
    request.remove(_granChanceKey);
    if (request['kind'] == oculumOculumTheftKind) {
      await resolveOculumTheftDefense(request, choice, defense);
      return;
    }
    if (bottledCloudAttackInterrupted(request)) return;
    if (request['guardianSecondaryEvent'] != true) {
      prepareGuardianGoldIncomingAttack(request);
    }
    request['targetTotalPower'] = scoutTotalPowerAt(schedaCorrente);
    request['targetRewardTotalPower'] = currentEncounterRewardTotalPower();
    recordFightRewardPowerSample(
      tag,
      readIntValue(request['targetRewardTotalPower']),
      encounterId: '${request['encounterId']}',
    );
    request['targetLevel'] = leggiNumero(livelloController);
    final mutantRatBite = _isMutantRatBite(request);
    final automaticOrbit =
        request[_lamaOrbitaCounter] != null &&
        choice == 'lama_orbita_passiva' &&
        validLamaOrbitaCounter(request);
    final shieldImpact =
        oculumIsFreeProtectiveImpact(request) ||
        mutantRatBite ||
        automaticOrbit;
    final materiaDodge = choice == _materia20FreeDodge;
    if (materiaDodge && !claimMateria20FreeDodge(request)) return;
    final mantleDefense = choice == 'mantello';
    final tailDefense = choice == 'coda_sabbia';
    if (mantleDefense && !referenceMantleAvailable) return;
    if ((request['referenceMadnessWave'] == true ||
            isLusierDerision(request)) &&
        !const {
          'volonta',
          'resistenza',
          'canalizzazione',
          'memoria',
          'controllo_corporeo',
          'crepa',
        }.contains(choice)) {
      return;
    }
    if (tailDefense) {
      if (!canPrepareSandTail('parry')) return;
      if ((sandTailState['mode'] != 'parry' ||
              sandTailState['fight'] != sandFightKey) &&
          !prepareSandTail('parry')) {
        return;
      }
      if (!claimSandTail('parry', packetId: id)) return;
      defense = sandParryCriticalReference;
      defenseNatural = 0;
      request['sandTailParry'] = true;
    }
    final reviewReply = request['opposedRollFinal'] == true
        ? request['opposedRollDefenseReply'] as Map?
        : null;
    if (reviewReply != null) {
      final senkaBonus = request.remove('opposedDefenseSenkaBonus');
      if (senkaBonus != null && senkaRuntime['stepRollBonus'] == senkaBonus) {
        consumeSenkaStepBonus();
      }
      if (request.remove('opposedDefenseSenkaReward') == true) {
        grantSenkaStepReward(id, defense: true);
      }
      final concentrationBonus = request['concentrationDefenseBonus'];
      final sheet = schedePersonaggio[schedaCorrente];
      if (concentrationBonus != null &&
          sheet['combatConcentrationPending'] == true) {
        sheet['combatConcentrationPending'] = false;
        endWeldSpiderBeamConcentration();
        aggiungiLog(
          '[CONCENTRAZIONE] Difesa +$concentrationBonus (+12%) per questa risposta.',
        );
      }
    }
    applyEscapeReturnBonus(request);
    final counterPercent = counterAttackDamagePercent(request, defense);
    final isCounter = counterPercent != null;
    final unusedFastDefenseBonus =
        isCounter || tailDefense || shieldImpact || materiaDodge
        ? 0
        : readIntValue(
            request.putIfAbsent(
              'unusedFastDefenseBonus',
              () => consumePendingFastReactionConsequenceBonus(),
            ),
          );
    if (!isCounter &&
        !mantleDefense &&
        !tailDefense &&
        !shieldImpact &&
        !materiaDodge) {
      defense -= preparedArtWeakPointPenalty;
      if (choice == 'riflessi' &&
          readIntValue(planarState['evergreenDodge']) > 0) {
        defense += max(
          0,
          readIntValue(planarState.remove('evergreenDodge')) -
              max(0, vantaggioTiroBonus()),
        );
      }
      defense += readIntValue(takePreparedSkill('difesa')['rollBonus']);
      defense += planarDefenseRollBonus();
      planarState.remove('maskedTeleport');
      planarState.remove('defenseRollPenalty');
    }
    if (!isCounter &&
        !mantleDefense &&
        !tailDefense &&
        !shieldImpact &&
        choice != 'cm') {
      defense += lunarDefenseRollBonus + referenceDefenseRollBonus;
    }
    if (!isCounter &&
        !mantleDefense &&
        !tailDefense &&
        !shieldImpact &&
        planarState['doppioneCopy'] == true) {
      defense = (defense / 4).floor();
    }
    if (mantleDefense) defense = referenceResistanceValue;
    // Apply the prepared resources once above, then use the comparison that
    // this defender already accepted for the whole attack group's review.
    if (!retried &&
        reviewReply != null &&
        reviewReply['comparison'] == 'roll') {
      defense = readIntValue(reviewReply['defense']);
    }
    final incomingPlanar = (request['effects'] as List? ?? [])
        .whereType<Map>()
        .where((e) => e['type'] == 'planar')
        .toList();
    final bell = incomingPlanar.any((e) => e['target'] == 'bell_paralysis');
    applyLusierDisdain(request);
    if (!bell &&
        request['stat35PressurePenalty'] == null &&
        request['shieldBreakImpact'] != true &&
        request['posteaArmorShock'] != true) {
      final penalty = will35PressurePenalty;
      if (penalty > 0) {
        request['attack'] = readIntValue(request['attack']) - penalty;
        request['stat35PressurePenalty'] = penalty;
      }
    }
    final pressure = stat20WillPressureAttackModifiers(request);
    if (!bell &&
        !shieldImpact &&
        pressure.bonus > 0 &&
        !request.containsKey('stat20WillPressureAppliedBonus')) {
      request['stat20WillPressureAppliedBonus'] = pressure.bonus;
      request['attack'] = readIntValue(request['attack']) + pressure.bonus;
    }
    final attack = reviewReply != null
        ? readIntValue(request['opposedRollFinalAttack']) +
              readIntValue(reviewReply['attackAdjustment'])
        : bell
        ? 25
        : readIntValue(request['attack']);
    if (reviewReply != null) request['attack'] = attack;
    if (materiaDodge) {
      defense = attack;
      defenseNatural = 0;
    }
    final defenderMonster = monsterBookEntryById(
      '${schedePersonaggio[schedaCorrente]['monsterBookSourceId'] ?? ''}',
    );
    if (request['rabbitHatAdaptRoll'] is num &&
        request['rabbitHatElementResolved'] != true) {
      final catalogue = _catalogueIncomingDamagePresets;
      final multipliers = <String, double>{
        for (final id in {
          ...incomingDamagePresets.keys,
          ...dannoSubitoPercentPerTipo.keys,
          ...catalogue.keys,
        })
          id: _adaptiveIncomingMultiplier(id, catalogue),
      };
      final adapted = oculumRabbitHatElement(
        multipliers,
        '${request['element']}',
        readIntValue(request['rabbitHatAdaptRoll']),
      );
      request['element'] = adapted;
      request['rabbitHatElementResolved'] = true;
      aggiungiLog(
        '[CAPPELLO] Colpo ${request['id']}: ${elementDisplayName(adapted)} · adattamento ${readIntValue(request['rabbitHatAdaptRoll']) < 60 ? 'riuscito (60%)' : 'casuale'}.',
      );
    }
    if (request['cycleLunarBite'] == true &&
        request['cycleLunarBiteResolved'] != true) {
      request['element'] = cycleLunarBiteElement();
      request['cycleLunarBiteResolved'] = true;
      aggiungiLog(
        '[MORSO LUNARE] ${elementDisplayName('${request['element']}')}: elemento più efficace contro questo bersaglio.',
      );
    }
    if (request['golemBestElement'] == true &&
        request['golemBestElementResolved'] != true) {
      request['element'] = mostEffectiveIncomingElement([
        'nuvola',
        'roccia',
        'fulmine',
      ]);
      request['golemBestElementResolved'] = true;
      aggiungiLog(
        '[PUGNO ELETTRICO] ${elementDisplayName('${request['element']}')}: elemento più efficace sul bersaglio.',
      );
    }
    if (request['corallwhirlDash'] == true &&
        request['corallwhirlDashResolved'] != true) {
      request['element'] = mostEffectiveIncomingElement(const [
        'acqua',
        'contundente',
      ], tieIndex: readIntValue(request['corallwhirlTie']));
      request['corallwhirlDashResolved'] = true;
    }
    var packetPercent = counterPercent ?? 100;
    if (!isCounterReflection &&
        request['counterAttackDamageOf'] != null &&
        const {
          'observers_tear',
          'obser_sunshine',
        }.contains(defenderMonster?.id)) {
      final original =
          onlineCombatRequests['${request['counterAttackDamageOf']}'];
      if (original != null &&
          readIntValue(request['attack']) >=
              readIntValue(original['attack']) - 3) {
        packetPercent = (packetPercent * 220 / 100).floor();
        aggiungiLog(
          '[PUNTO DEBOLE] ${defenderMonster!.nameIt}: controattacco +120% Danni, prima delle protezioni.',
        );
      }
    }
    final exposed = readIntValue(planarState['physicalExposure']) > 0;
    if (exposed) planarState['physicalExposure'] = 0;
    if (defenderMonster?.id == 'fire_shield' && request['element'] == 'acqua') {
      planarState['physicalExposure'] = 1;
    }
    var outcome = isCounter
        ? (counterPercent > 0
              ? OculumAttackOutcome.full
              : OculumAttackOutcome.avoided)
        : oculumAttackOutcome(
            attack,
            defense,
            difficulty: '${request['difficulty'] ?? 'normale'}',
          );
    if (mantleDefense || tailDefense || shieldImpact) {
      outcome = OculumAttackOutcome.full;
    }
    if (materiaDodge) outcome = OculumAttackOutcome.avoided;
    if (!referenceAnatomicalTargetAvailable(
      '${request['targetBodyPart'] ?? ''}',
    )) {
      outcome = OculumAttackOutcome.avoided;
      request['referenceAnatomicalTargetUnavailable'] = true;
      aggiungiLog(
        '[ANATOMIA] La parte mirata è nascosta o non più presente; nessun danno.',
      );
    }
    if (isLunarGuardianCoreCreature &&
        request['targetBodyPart'] == 'core' &&
        !lunarGuardianCoreExposed) {
      outcome = OculumAttackOutcome.avoided;
      request['lunarGuardianCoreUnavailable'] = true;
      aggiungiLog(
        '[NUCLEO LUNARE] Il nucleo è ancora nascosto e non può essere mirato.',
      );
    }
    if (senkaEvadesAsShadow(request)) {
      outcome = OculumAttackOutcome.avoided;
      request['senkaShadowAvoided'] = true;
      aggiungiLog(
        'La forma ombra attraversa il colpo, incapace di raggiungere immateriali.',
      );
    }
    if (maskedShadowActive) lunarGuardianResolveIncomingElement(request);
    if (maskedShadowAvoidsPhysicalDamage('${request['element'] ?? 'fisico'}')) {
      outcome = OculumAttackOutcome.avoided;
      request['maskedShadowAvoided'] = true;
      aggiungiLog('[L’OMBRA] Il colpo fisico attraversa la sagoma.');
    }
    if (outcome != OculumAttackOutcome.avoided &&
        _cynervailPhasesThroughAttack(request)) {
      outcome = OculumAttackOutcome.avoided;
      request['cynervailBodyPhased'] = true;
      aggiungiLog('[IMMATERIALE] Il colpo attraversa Cynervail.');
    }
    final senkaImpale = (request['effects'] as List? ?? [])
        .whereType<Map>()
        .any((e) => e['target'] == 'senka_shadow_impale');
    if (senkaImpale &&
        !(activeConditions.any((c) => c.conditionType == 'immobilizzato') &&
            planarState['senkaHeldBy'] == request['sourceTag'])) {
      outcome = OculumAttackOutcome.avoided;
      request['senkaImpaleUnavailable'] = true;
      aggiungiLog(
        'Impalamento: manca una presa ancora attiva dei Tentacoli di questo attaccante.',
      );
    }
    // Derision is an opposed mental effect, never an HP damage packet.
    if (isLusierDerision(request)) outcome = OculumAttackOutcome.avoided;
    if (defenderMonster?.id == 'smiling_storm' &&
        request['baseAttack'] == true &&
        readIntValue(request['sourcePlanarStats']) <=
            resilienzaTotale() +
                volontaTotale() +
                materiaTotale() +
                oculumTotale()) {
      outcome = OculumAttackOutcome.avoided;
    }
    if (reviewReply?['comparison'] == 'avoid') {
      outcome = OculumAttackOutcome.avoided;
    }
    final pressureCritical =
        !isCounterReflection &&
        !materiaDodge &&
        !shieldImpact &&
        outcome != OculumAttackOutcome.avoided &&
        attack > defense &&
        oculumAttackRollFaces(request) == 20 &&
        readIntValue(request['natural']) >= pressure.criticalMin;
    if (pressureCritical) request['forcedCritical'] = true;
    final critical = automaticOrbit
        ? request['lamaOrbitaCritical'] == true
        : !isCounterReflection &&
              !materiaDodge &&
              (request['forcedCritical'] == true ||
                  oculumScostuPacketCritical(request) ||
                  oculumAttackIsCritical(attack, defense));
    final doubleCritical =
        !isCounterReflection &&
        !automaticOrbit &&
        !materiaDodge &&
        oculumIsDoubleCritical(
          natural: readIntValue(request['natural']),
          total: attack,
          opposingTotal: defense,
          naturalMaximum: oculumAttackRollFaces(request),
        );
    final doubleDefense =
        !isCounter &&
        oculumIsDoubleCritical(
          natural: defenseNatural,
          total: defense,
          opposingTotal: attack,
        );
    if (outcome != OculumAttackOutcome.avoided &&
        !await chooseLunarDoubleCriticalCrystal(request, doubleCritical)) {
      return;
    }
    if (!mounted ||
        sheetTagAt(schedaCorrente) != tag ||
        !_onlineCombatFightIsCurrent(request) ||
        request['status'] != 'pending') {
      return;
    }
    if (doubleDefense) {
      grantDoubleCriticalMagicalLuckFor(
        '${request['targetTag']}',
        receiptId: 'defense:${request['id']}',
        natural: defenseNatural,
        total: defense,
        opposingTotal: attack,
      );
      recoverPlanePressureCritical(
        doubleCritical: true,
        receiptId: 'defense:${request['id']}',
      );
    }
    request['doubleCritical'] = doubleCritical;
    request['doubleDefense'] = doubleDefense;
    if (mantleDefense) {
      final initial = referenceRule(
        'mantleInitialProtection',
        referenceRule(
          'mantleProtectionPercent',
          faunaCurrentMonsterId.endsWith('_solare') ? 45 : 90,
        ),
      );
      final beforeWear = max(0, readIntValue(planarState['mantleWear']));
      final protection = oculumMantleProtection(
        initial: initial,
        wear: beforeWear,
        critical: critical,
        doubleCritical: doubleCritical,
        criticalWear: referenceRule('mantleCriticalWear', 5),
        doubleCriticalWear: referenceRule('mantleDoubleCriticalWear', 20),
      );
      planarState['mantleWear'] = initial - protection;
      request['mantleProtectionPercent'] = protection;
    }
    if (isWrongBandit && planarState['wrongBanditShieldActive'] == true) {
      request['magicShieldAbsorptionPercent'] = oculumMagicShieldAbsorption(
        attack: attack,
        defense: defense,
        doubleCritical: doubleCritical,
        maximum: referenceRule('magicShieldMaximumAbsorption', 90),
        minimum: referenceRule('magicShieldMinimumAbsorption', 25),
        lossPerMargin: referenceRule('magicShieldLossPerMargin', 5),
      );
    }
    if (doubleDefense && !isLusierDerision(request)) {
      request['counterAttackRollBonus'] = 9;
      aggiungiLog(
        '[DOPPIO CRITICO DIFESA] +9 al tiro della reazione di attacco contro ${request['sourceName']}.',
      );
    }
    final resisted = choice == 'resistenza' && defense >= attack;
    if (!resisted) applyStatOpenDominionPenalty(request, outcome: outcome);
    final reflexStat = choice == 'riflessi'
        ? hiddenEyeStats.where((stat) => stat.id == 'riflessi').firstOrNull
        : null;
    final reflexesTotal = reflexStat == null ? 0 : hiddenEyeTotal(reflexStat);
    final reflexBonusReaction = oculumReflexGrantsCounterReaction(
      reflexesTotal: reflexesTotal,
      naturalRoll: defenseNatural,
      targetMovement: readIntValue(request['sourceMovement'], fallback: -1),
      characterMovement: movimento(),
    );
    request['defenseHelpers'] = List<dynamic>.from(
      schedePersonaggio[schedaCorrente]['combatHelpLastSources'] as List? ?? [],
    );
    request['defenseHelpersContributions'] = List<dynamic>.from(
      schedePersonaggio[schedaCorrente]['combatHelpLastContributions']
              as List? ??
          const [],
    );
    resolveChaosIncomingAttack(request, outcome);
    applyVcCmDisadvantage(request, choice, defense);
    if (request['choice'] == 'parasite_infiltration' &&
        outcome != OculumAttackOutcome.avoided) {
      installParasite(request);
    }
    request['status'] = 'resolved';
    resolveLusierDerision(request, attack, defense, defenseNatural);
    request['defense'] = defense;
    request['defenseChoice'] = choice;
    request['defenseNatural'] = defenseNatural;
    final maskedCriticalStop =
        request['maskedVolley'] == true &&
        oculumMaskedVolleyStops(
          defenseNatural,
          defense,
          readIntValue(request['attack']),
          readIntValue(request['maskedHitIndex']),
        );
    request['defenseSubtraitTotal'] = reflexesTotal;
    request['targetMovement'] = movimento();
    request['reflexBonusReaction'] = reflexBonusReaction;
    final schiantoActionSkipped =
        request['choice'] == 'schianto' &&
        oculumSchiantoSkipsAction(
          targetGrade: activeCriticalGrade(),
          attackAvoided: outcome == OculumAttackOutcome.avoided,
          resisted: resisted,
        );
    if (schiantoActionSkipped && !totalPowerExhausted) {
      request['schiantoActionSkipped'] = true;
      request['schiantoReactionBonus'] = 10;
      request['schiantoReactionAvailable'] = true;
      schedePersonaggio[schedaCorrente]['combatSchiantoReactionBonusPending'] =
          10;
      aggiungiLog(
        '[SCHIANTO] Bersaglio di Grado ${activeCriticalGrade()} salta l’azione ma conserva la Reazione: può rispondere con Schianto +10 contro l’attaccante.',
      );
      programmaSalvataggio();
    }
    request['outcome'] = outcome.name;
    final vitaliumProtection = _vitaliumProtectionSnapshot();
    resolveAculotideDodge(
      request,
      choice: choice,
      attack: attack,
      defense: defense,
      outcome: outcome,
      rise: readDoubleValue(request['aculotideDodgeRise']),
    );
    rewardMeccanioProtection(request);
    offerGunShieldFollowup(request);
    attachSwordBreakerParry(request);
    if (outcome == OculumAttackOutcome.avoided && !isCounter && !shieldImpact) {
      confirmPosteaPerfectParry(
        request,
        attack: attack,
        defense: defense,
        natural: defenseNatural,
        choice: choice,
      );
    }
    request['freeReaction'] =
        !materiaDodge &&
        !totalPowerExhausted &&
        !isCounter &&
        !tailDefense &&
        request['reactionOf'] == null &&
        (oculumDefenseGrantsFreeReaction(attack, defense) ||
            resisted ||
            reflexBonusReaction);
    request['criticalReaction'] =
        !totalPowerExhausted &&
        !isCounter &&
        !tailDefense &&
        oculumDefenseGrantsFreeReaction(attack, defense);
    if (resisted) {
      if (isMeccanio) sendMeccanioDischarge(request, defense);
    }
    final rayEffects = (request['effects'] as List? ?? const [])
        .whereType<Map>()
        .where((effect) => oculumIsAngelRayEffectId('${effect['id'] ?? ''}'))
        .toList(growable: false);
    var resolvedAttackBaseDamage = readIntValue(request['damage']);
    final soulFighterCut = (request['effects'] as List? ?? const [])
        .whereType<Map>()
        .where(
          (effect) =>
              effect['id'] == oculumSoulFighterCutEffect &&
              effect['type'] == 'danno_percentuale',
        )
        .firstOrNull;
    if (soulFighterCut != null) {
      resolvedAttackBaseDamage =
          oculumSoulFighterDamage(
            currentHp: hpCorrenti(),
            percent: readIntValue(soulFighterCut['valueExpression']),
          ) +
          (request['sourceMonsterBookId'] == oculumVolenterosiId
              ? readIntValue(request['volenterosiWillBonus'])
              : 0);
      request['element'] = 'spirituale';
    }
    resolvedAttackBaseDamage += await cycleSkeletonCollision(request, defense);
    if (!mounted ||
        sheetTagAt(schedaCorrente) != tag ||
        !_onlineCombatFightIsCurrent(request)) {
      return;
    }
    resolvedAttackBaseDamage = oculumCycleCelestialDamage(
      resolvedAttackBaseDamage,
      source: '${request['sourceCelestial'] ?? 'nessuna'}',
      target: celestialAllegiance,
      sourceSolarPercent: readIntValue(request['cycleSolarPercent']),
      targetSolarPercent: readIntValue(cycleRules['cycleLunarDamagePercent']),
    );
    if (rayEffects.isNotEmpty) {
      final targetMonster = monsterLootSourceForSheet(
        schedePersonaggio[schedaCorrente],
      );
      final targetKind = <String>[
        targetMonster?.id ?? '',
        targetMonster?.nameIt ?? '',
        if (targetMonster != null) ...targetMonster.formTags,
        nomeController.text,
        tipoSchedaPersonaggio(schedaCorrente),
      ].join(' ');
      final sourceKarma = readIntValue(request['sourceKarma']);
      final targetKarma = karmaTotale();
      resolvedAttackBaseDamage = oculumAngelRayDamage(
        baseDamage: resolvedAttackBaseDamage,
        attackerKarma: sourceKarma,
        targetKarma: targetKarma,
        targetKind: targetKind,
      );
    }
    if (identityIsChaos &&
        (request['angelicChaosPercent'] is num ||
            request['sourceMonsterBookId'] == 'uomo_maschera_angelica')) {
      final percent = max(
        0,
        readIntValue(request['angelicChaosPercent'], fallback: 25),
      );
      resolvedAttackBaseDamage =
          (resolvedAttackBaseDamage * (1 + percent / 100)).floor();
    }
    var damage = outcome == OculumAttackOutcome.avoided || maskedCriticalStop
        ? 0
        : automaticOrbit && critical
        ? oculumOpposedDamage(
            resolvedAttackBaseDamage,
            max(1, attack),
            0,
            forcedCritical: true,
            difficulty: '${request['difficulty'] ?? 'normale'}',
          )
        : (tailDefense || mantleDefense || shieldImpact)
        ? resolvedAttackBaseDamage
        : isCounter
        ? (counterPercent > 0 ? resolvedAttackBaseDamage : 0)
        : resisted && isMeccanio
        ? 0
        : resisted
        ? 1
        : oculumOpposedDamage(
            resolvedAttackBaseDamage,
            attack,
            defense,
            forcedCritical:
                request['forcedCritical'] == true ||
                oculumScostuPacketCritical(request),
            difficulty: '${request['difficulty'] ?? 'normale'}',
          );
    if (request['meccanioEmergency'] == true) {
      damage = meccanioEmergencyDamage(
        damage,
        avoided: outcome == OculumAttackOutcome.avoided,
        nearMiss: attack - defense <= 5,
      );
    }
    if (readIntValue(request['cycleLunarStomp']) > 0 ||
        request['stat20WillPressure'] == true) {
      damage = 0;
    }
    if (request['stat20OculumSphere'] == true) {
      damage = stat20OculumSphereDamageOnTarget(
        damage,
        readIntValue(request['stat20OculumSphereFactor'], fallback: 2),
      );
    }
    final echoEffect = (request['effects'] as List? ?? const [])
        .whereType<Map>()
        .where(
          (effect) =>
              effect['type'] == 'planar' &&
              oculumIsSonoreyeEchoEffect('${effect['id'] ?? ''}') &&
              effect['target'] == oculumSonoreyeEchoMinimumEffect,
        )
        .firstOrNull;
    final echoMinimum =
        echoEffect == null ||
            isCounter ||
            shieldImpact ||
            maskedCriticalStop ||
            readIntValue(request['natural']) == 1 ||
            request['referenceAnatomicalTargetUnavailable'] == true ||
            request['lunarGuardianCoreUnavailable'] == true ||
            request['senkaShadowAvoided'] == true ||
            request['maskedShadowAvoided'] == true ||
            request['cynervailBodyPhased'] == true
        ? 0
        : oculumSonoreyeEchoDamageFloor(
            resolvedAttackBaseDamage,
            readIntValue(echoEffect['valueExpression']),
          );
    if (echoMinimum > 0) {
      request['minimumDamageBeforeProtections'] = echoMinimum;
      damage = max(damage, echoMinimum);
    }
    recordAculotideMeleeHit(
      request,
      hit:
          damage > 0 &&
          !resisted &&
          !friendlyFire.friendly &&
          outcome != OculumAttackOutcome.avoided,
    );
    lunarGuardianResolveIncomingElement(request);
    final incomingElement = oculumNormalizeElementId(
      '${request['element'] ?? 'fisico'}',
    );
    if (choice == 'resistenza' &&
        defenseNatural > 0 &&
        !shieldImpact &&
        resolvedAttackBaseDamage > 0) {
      recordStat20PhysicalResistance(
        element: incomingElement,
        attackTotal: attack,
        resistanceTotal: defense,
        packetId: id,
      );
    }
    if (request['stat20WillPressure'] == true &&
        outcome != OculumAttackOutcome.avoided &&
        attack > defense) {
      request['stat20WillPressureApplied'] = applyStat20WillPressure(request);
    }
    final posteaWeakPointProtected = posteaArmorCoversWeakPoints;
    final defenseElement = resolveCombatDefenseElement(request);
    if (outcome != OculumAttackOutcome.avoided &&
        request['targetBodyPart'] != null) {
      final point = currentPrecisionBodyPartForId(request['targetBodyPart']);
      if (point?['weak'] == true) request['targetWeakPointPrecision'] = true;
    }
    if (posteaWeakPointProtected) request.remove('targetWeakPointPrecision');
    if (request['lusierThinPrecision'] == true &&
        request['targetWeakPointPrecision'] == true &&
        outcome != OculumAttackOutcome.avoided &&
        request['lusierThinExtraPrepared'] != true) {
      request['lusierThinExtraPrepared'] = true;
      request['lusierBeyondDefense'] =
          readIntValue(request['lusierBeyondDefense']) + 15;
    }
    final elementalDefenseMultiplier = oculumElementalDefenseMultiplier(
      incomingElement: incomingElement,
      defenseElement: defenseElement,
      currentHp: hpCorrenti(),
      maximumHp: maxHp(),
    );
    request['defenseElement'] = defenseElement;
    request['elementalDefenseMultiplier'] = elementalDefenseMultiplier;
    // Read the configured stage before Precision or the critical advances it.
    request['brambleTargetMultiplier'] =
        (oculumIncomingDamagePercentMultiplier(
              configuredIncomingDamagePercentForType(incomingElement),
            ) ??
            modificatoreDannoDaNome(
              configuredIncomingDamagePreset(incomingElement),
            ).multiplier) *
        elementalDefenseMultiplier;
    final brambleShieldBefore = readIntValue(planarState['brambleShield']);
    final precisionStages =
        (request['thunderTeleportFragility'] == true ||
                const {
                  'precisione',
                  'precisione_punto_debole',
                }.contains(request['choice'])) &&
            !resisted &&
            outcome != OculumAttackOutcome.avoided
        ? max(
            request['thunderTeleportFragility'] == true ? 1 : 0,
            readIntValue(
              request['precisionFragilityStages'],
            ).clamp(0, 3).toInt(),
          )
        : 0;
    final precisionDamagePercent =
        const {
              'precisione',
              'precisione_punto_debole',
            }.contains(request['choice']) &&
            !resisted &&
            outcome != OculumAttackOutcome.avoided
        ? readIntValue(
            request['precisionDamagePercent'],
          ).clamp(100, 350).toInt()
        : 100;
    final beforeOculumShield = scudoOculum();
    planarState.remove('provokerPendingReflection');
    final beforeShield = scudo();
    final beforeTemporaryHp = hpTemp();
    final beforeHp = hpCorrenti();
    // Snapshot before this hit consumes a shield, including its last charge.
    request['criticalShieldProtected'] = scudoCritico() > 0;
    final lunarCrystalHit = resolveLunarCrystalHit(
      request,
      hit: outcome != OculumAttackOutcome.avoided,
      critical: critical,
      doubleCritical: doubleCritical,
    );
    if (lunarCrystalHit) damage = 0;
    final groupHits =
        statOpenTrack('${request['statOpenId'] ?? ''}') == 'will_knights'
        ? readIntValue(request['statOpenGroupHits'], fallback: 1).clamp(1, 100)
        : 1;
    final goblinInterceptedFirstHit = await interceptWithGoblinRoyalGuard(
      request,
      damage: damage,
      defense: defense,
      defenseChoice: choice,
      defenseNatural: defenseNatural,
      critical: critical,
      doubleCritical: doubleCritical,
      wholePacket: groupHits == 1,
    );
    if (goblinInterceptedFirstHit && groupHits == 1) return;
    if (!mounted ||
        sheetTagAt(schedaCorrente) != tag ||
        !_onlineCombatFightIsCurrent(request)) {
      return;
    }
    // Persist the resolved request and crystal receipt before applying HP damage.
    await salvaDatiSoloLocale();
    if (!mounted ||
        sheetTagAt(schedaCorrente) != tag ||
        !_onlineCombatFightIsCurrent(request)) {
      return;
    }
    _CombatLogImpact? displayImpact;
    void captureImpact(_CombatLogImpact impact) {
      displayImpact = displayImpact?.merge(impact) ?? impact;
    }

    var groupOculumShieldLost = 0;
    var groupShieldLost = 0;
    var groupTempHpLost = 0;
    var groupHpLost = 0;
    var landedStrikes = 0;
    if (damage > 0) {
      if (request['granCannon'] == true) {
        final normalBeforeBreak = scudo();
        final oculumBeforeBreak = scudoOculum();
        request['granCriticalShieldBroken'] = granBreakShields(request);
        final normalAfterBreak = scudo();
        final oculumAfterBreak = scudoOculum();
        captureImpact(
          _CombatLogImpact(
            shieldLost: max(0, normalBeforeBreak - normalAfterBreak),
            shieldBroken: normalBeforeBreak > 0 && normalAfterBreak == 0,
            oculumShieldLost: max(0, oculumBeforeBreak - oculumAfterBreak),
            oculumShieldBroken: oculumBeforeBreak > 0 && oculumAfterBreak == 0,
          ),
        );
      }
      final previousElement = incomingDamageElement;
      incomingDamageElement = '${request['element'] ?? 'fisico'}';
      final discoveredWeakPoint =
          !posteaWeakPointProtected &&
          oculumMonsterHasAnatomicalWeakPoint(
            monsterBookEntryById(faunaCurrentMonsterId),
          ) &&
          (!oculumLunarGuardianCoreMonsterIds.contains(faunaCurrentMonsterId) ||
              lunarGuardianCoreExposed) &&
          combatDiscoveries[combatDiscoveryKey(
                tag,
                combatScoutSide('${request['sourceTag']}'),
              )]?['weakPoint'] ==
              true;
      final precisionPercentage = precisionStages > 0
          ? oculumIncomingDamagePercentMultiplier(
              configuredIncomingDamagePercentForType(incomingElement),
            )
          : null;
      final precisionPreset = precisionStages > 0
          ? oculumAdvanceDamagePreset(
              precisionPercentage == null
                  ? configuredIncomingDamagePreset(incomingElement)
                  : prossimoStadioCriticoPercentualeLibera(
                      precisionPercentage,
                    ).name,
              precisionPercentage == null
                  ? precisionStages
                  : precisionStages - 1,
              scalaCriticaDanno(),
            )
          : null;
      final precisionAdjustedDamage = (damage * precisionDamagePercent / 100)
          .ceil();
      final weakPointFragilityAdjustment = discoveredWeakPoint ? 250 : 0;
      final sourceTag = '${request['sourceTag'] ?? ''}';
      final discovery = discoveredCombatTarget(sourceTag);
      final automaticSight = oculumSeesVeilAutomatically(
        conditionType: request['sourceInvisibility'] == true
            ? 'invisibile'
            : 'trasparenza',
        targetGrade: readIntValue(request['grade']),
        observerGrade: activeCriticalGrade(),
      );
      final identified =
          automaticSight ||
          ((discovery?['bodyObservers'] as List?) ?? const []).contains(tag);
      final transparencyDefense = oculumTransparencyDefenseBonus(
        observerLevel: activeCriticalLevel(),
        transparent: request['sourceTransparency'] == true,
        identified: identified,
      );
      try {
        for (
          var strike = goblinInterceptedFirstHit ? 1 : 0;
          strike < groupHits;
          strike++
        ) {
          final strikeId = groupHits == 1 ? id : '$id:strike:$strike';
          final strikeOculumShield = scudoOculum();
          final strikeShield = scudo();
          final strikeTempHp = hpTemp();
          final strikeHp = hpCorrenti();
          await applicaDannoSubito(
            onImpact: captureImpact,
            combatFightContext: request,
            damageIsCurrent: () =>
                sheetTagAt(schedaCorrente) == tag &&
                _onlineCombatFightIsCurrent(request),
            damageEncounterId: request['encounterId']?.toString(),
            suppressRegenerativeHit: isCounterReflection,
            meleeAttack: oculumGuardianMeleeAttack(request),
            mantleProtectionPercent: readIntValue(
              request['mantleProtectionPercent'],
            ),
            hitBodyPart: '${request['targetBodyPart'] ?? ''}',
            damagePacketId: strikeId,
            magicShieldAbsorptionPercent: readIntValue(
              request['magicShieldAbsorptionPercent'],
            ),
            resistanceBypassDamage: oculumCounterAttackDamage(
              (request['effects'] as List? ?? const [])
                  .whereType<Map>()
                  .where(
                    (e) =>
                        e['type'] == 'danno' &&
                        readBoolValue(e['bypassResistance']),
                  )
                  .fold<int>(
                    0,
                    (sum, e) =>
                        sum + max(0, readIntValue(e['valueExpression'])),
                  ),
              packetPercent,
            ),
            enemyGrade: readIntValue(request['grade']),
            attackKind: '${request['choice'] ?? ''}',
            magicalAttack: (request['effects'] as List? ?? []).isNotEmpty,
            canHitIntangible: request['canHitIntangible'] == true,
            friendlyFire: friendlyFire.friendly,
            friendlyFireResisted: friendlyFire.resisted,
            nonLethalRobberyPercent: readIntValue(
              request['faunaRobberyPercent'],
              fallback: 75,
            ),
            criticalShieldAlreadyBroken:
                request['granCriticalShieldBroken'] == true,
            additionalDefense: transparencyDefense + unusedFastDefenseBonus,
            dannoEsplicito: precisionAdjustedDamage,
            confirmedAttack: true,
            minimumDamageBeforeProtections: echoMinimum,
            critico:
                critical &&
                (echoMinimum == 0 || outcome != OculumAttackOutcome.avoided),
            doubleCritical:
                doubleCritical &&
                (echoMinimum == 0 || outcome != OculumAttackOutcome.avoided),
            criticalBonusMultiplier: critical ? 2 : 1,
            criticalDamageBonusOverride: doubleCritical
                ? oculumDoubleCriticalDamageBonus(
                    readIntValue(request['level']),
                    readIntValue(request['grade']),
                  )
                : null,
            extraFragilityPercent:
                isLunarGuardianCoreCreature &&
                    lunarGuardianInfernalCore &&
                    request['targetBodyPart'] == 'core'
                ? 0
                : doubleCritical
                ? 10
                : 0,
            incomingDamageMultiplier:
                elementalDefenseMultiplier *
                (ownsCorruptionPage && request['sourceCorrupted'] == true
                    ? .85
                    : 1) *
                (defenderMonster?.id == 'ogor' &&
                        !(request['targetWeakPointPrecision'] == true &&
                            discoveredWeakPoint)
                    ? .5
                    : 1) *
                (faunaPassive('lavastrello_hunter') != null &&
                        '${request['sourceMonsterBookId']}'.startsWith(
                          'lavastrello',
                        )
                    ? .5
                    : 1),
            incomingPacketPercent: packetPercent,
            bypassDefense:
                mutantRatBite ||
                activeStructuredEffectBonus('meccanio_oltre_difesa') > 0 ||
                (readIntValue(planarState['armorHits']) > 0 &&
                    request['choice'] == 'schianto') ||
                (request['effects'] as List? ?? const []).whereType<Map>().any(
                  (effect) =>
                      effect['type'] == 'danno' &&
                      readBoolValue(effect['bypassDefense']),
                ),
            bypassPhysicalArmor:
                request['dreadBowIgnoresPhysicalArmor'] == true &&
                const {'oscuro', 'gravita'}.contains(incomingElement),
            bypassShields: (request['effects'] as List? ?? const [])
                .whereType<Map>()
                .any(
                  (effect) =>
                      effect['type'] == 'danno' &&
                      readBoolValue(effect['bypassShields']),
                ),
            suppressDifficultyShieldBypass: mutantRatBite,
            shieldDamageBonusPercent: (request['effects'] as List? ?? const [])
                .whereType<Map>()
                .where((effect) => effect['type'] == 'danno')
                .fold<int>(
                  request['granCannon'] == true ? 50 : 0,
                  (total, effect) => max(
                    total,
                    readIntValue(
                      effect['shieldDamageBonusPercent'],
                    ).clamp(0, 1000),
                  ),
                ),
            defenseMultiplier:
                !critical && outcome == OculumAttackOutcome.reduced ? 1.5 : 1,
            enemyLevel: readIntValue(request['level']),
            enemyDifficulty: '${request['difficulty']}',
            resolvedResistance: resisted && echoMinimum == 0,
            resistancePresetOverride:
                isLunarGuardianCoreCreature &&
                    request['targetBodyPart'] == 'core'
                ? 'Normale'
                : exposed &&
                      const {
                        'fisico',
                        'taglio',
                        'contundente',
                        'perforante',
                      }.contains('${request['element']}')
                ? 'Normale'
                : precisionPreset,
            incomingDamagePercentAdjustment:
                (isLunarGuardianCoreCreature &&
                        request['targetBodyPart'] == 'core'
                    ? lunarGuardianCoreDamagePercentFor(incomingElement) - 100
                    : 0) +
                (isLunarGuardianCoreCreature &&
                        lunarGuardianInfernalCore &&
                        request['targetBodyPart'] == 'core'
                    ? 0
                    : weakPointFragilityAdjustment) +
                (request['sourceFirearm'] == true
                    ? readIntValue(
                        defenderMonster?.encounterRules['firearmWeaknessPercent'],
                      ).clamp(0, 100)
                    : 0),
          );
          if (!mounted ||
              sheetTagAt(schedaCorrente) != tag ||
              !_onlineCombatFightIsCurrent(request)) {
            return;
          }
          if (groupHits == 1) break;
          final oculumShieldLost = max(0, strikeOculumShield - scudoOculum());
          final shieldLost = max(0, strikeShield - scudo());
          final tempHpLost = max(0, strikeTempHp - hpTemp());
          final hpLost = min(max(0, strikeHp), max(0, strikeHp - hpCorrenti()));
          groupOculumShieldLost += oculumShieldLost;
          groupShieldLost += shieldLost;
          groupTempHpLost += tempHpLost;
          groupHpLost += hpLost;
          if (oculumShieldLost + shieldLost + tempHpLost + hpLost > 0) {
            landedStrikes++;
          }
          healStatOpenVitalEcho(hpLost, packetId: strikeId);
          recordStat35ResHpHit(hpLost: hpLost, packetId: strikeId);
          completePosteaArmorShocks(damagePacketId: strikeId);
          if (hpCorrenti() <= 0 || pawnPendingDamage.isNotEmpty) break;
        }
        if (readIntValue(request['lusierBeyondDefense']) > 0 &&
            outcome != OculumAttackOutcome.avoided) {
          await applicaDannoSubito(
            onImpact: captureImpact,
            combatFightContext: request,
            damageIsCurrent: () =>
                sheetTagAt(schedaCorrente) == tag &&
                _onlineCombatFightIsCurrent(request),
            damageEncounterId: request['encounterId']?.toString(),
            meleeAttack: oculumGuardianMeleeAttack(request),
            dannoEsplicito: readIntValue(request['lusierBeyondDefense']),
            confirmedAttack: true,
            bypassDefense: true,
            enemyLevel: readIntValue(request['level']),
            magicalAttack: request['magicalAttack'] == true,
            friendlyFire: friendlyFire.friendly,
            friendlyFireResisted: friendlyFire.resisted,
          );
        }
      } finally {
        if (mounted && sheetTagAt(schedaCorrente) == tag) {
          incomingDamageElement = previousElement;
        }
      }
    }
    if (!mounted ||
        sheetTagAt(schedaCorrente) != tag ||
        !_onlineCombatFightIsCurrent(request)) {
      return;
    }
    final receipt = <String, dynamic>{
      'oculumShieldLost': groupHits > 1
          ? groupOculumShieldLost
          : max(0, beforeOculumShield - scudoOculum()),
      'shieldLost': groupHits > 1
          ? groupShieldLost
          : max(0, beforeShield - scudo()),
      'temporaryHpLost': groupHits > 1
          ? groupTempHpLost
          : max(0, beforeTemporaryHp - hpTemp()),
      'hpLost': groupHits > 1
          ? groupHpLost
          : min(max(0, beforeHp), max(0, beforeHp - hpCorrenti())),
      'targetDownedByHit':
          beforeHp > 0 &&
          hpCorrenti() <= 0 &&
          outcome != OculumAttackOutcome.avoided,
      if (groupHits > 1) 'landedStrikes': landedStrikes,
      'pawnPending': pawnPendingDamage.isNotEmpty,
    };
    if (!isCounterReflection &&
        outcome != OculumAttackOutcome.avoided &&
        const [
          'oculumShieldLost',
          'shieldLost',
          'temporaryHpLost',
          'hpLost',
        ].any((key) => readIntValue(receipt[key]) > 0)) {
      applyHighRollWear(
        natural: readIntValue(request['natural']),
        faces: oculumAttackRollFaces(request),
        critical: critical || doubleCritical,
        shieldActive:
            beforeShield > 0 ||
            beforeOculumShield > 0 ||
            request['criticalShieldProtected'] == true,
      );
    }
    request['provokerReflectedDamage'] = max(
      0,
      readIntValue(planarState.remove('provokerPendingReflection')),
    );
    lunarGuardianAfterIncomingAttack(
      request,
      hit: outcome != OculumAttackOutcome.avoided,
      critical: critical,
      doubleCritical: doubleCritical,
      receipt: receipt,
    );
    if (readIntValue(request['provokerReflectedDamage']) > 0 &&
        controlsOnlineCombatSheet('${request['sourceTag']}')) {
      await applyRunicReflectedDamage(
        '${request['sourceTag']}',
        readIntValue(request['provokerReflectedDamage']),
        source: 'Scudo del provocatore',
        attack: request,
      );
      if (!mounted ||
          sheetTagAt(schedaCorrente) != tag ||
          !_onlineCombatFightIsCurrent(request)) {
        return;
      }
    }
    if (receipt.values.whereType<int>().any((v) => v > 0)) {
      planarState['lastMaskedAttacker'] = request['sourceTag'];
    }
    resolveSaltalungoTail(request, readIntValue(receipt['hpLost']));
    resolveBoneRuneWeakPoint(
      request,
      receipt.values.whereType<int>().fold<int>(0, (a, b) => a + b),
    );
    if (outcome == OculumAttackOutcome.avoided) {
      ogorCoreSuccessfulRoll('defense:${request['id']}');
    }
    if (defenderMonster?.id == 'fuocherelli' &&
        incomingElement == 'acqua' &&
        receipt.values.whereType<int>().any((v) => v > 0)) {
      planarState['fuocherelliWaterSuppressedActions'] = 1;
    }
    final attackerIndex = localSheetIndexForOculumTag(
      '${request['sourceTag']}',
    );
    final sourceMonsterId = attackerIndex < 0
        ? '${request['sourceMonsterBookId'] ?? ''}'
        : '${schedePersonaggio[attackerIndex]['monsterBookSourceId'] ?? ''}';
    if (hpCorrenti() <= 0 &&
        readIntValue(receipt['hpLost']) > 0 &&
        sourceMonsterId == 'famelico_oblio') {
      schedePersonaggio[schedaCorrente]['forgottenByOblivion'] = true;
      final forgotten = (partyChest['forgottenCharacterTags'] as List? ?? [])
          .map((e) => '$e')
          .toSet();
      forgotten.add(sheetTagAt(schedaCorrente));
      partyChest['forgottenCharacterTags'] = forgotten.toList();
      final forgottenMonster =
          '${schedePersonaggio[schedaCorrente]['monsterBookSourceId'] ?? ''}';
      if (forgottenMonster.isNotEmpty) {
        final ids = (partyChest['forgottenMonsterIds'] as List? ?? const [])
            .map((e) => '$e')
            .toSet();
        ids.add(forgottenMonster);
        partyChest['forgottenMonsterIds'] = ids.toList();
      }

      partyChest['revision'] = readIntValue(partyChest['revision']) + 1;
      for (final token in _writableOnlineCombatTokens().where(
        (t) => onlineCombatTokenTag(t) == tag,
      )) {
        token['name'] = 'Identità dimenticata';
      }
      aggiungiLog(
        '[OBLIO] Il party ha dimenticato chi è caduto. Scheda, progressi e premi conservati.',
      );
      unawaited(sendPartyChestState());
    }
    if (!friendlyFire.friendly &&
        readIntValue(receipt['hpLost']) > 0 &&
        schedePersonaggio.isNotEmpty) {
      schedePersonaggio[schedaCorrente]['lastDamageSourceTag'] =
          request['sourceTag'];
      schedePersonaggio[schedaCorrente]['lastDamageTitleItemIds'] =
          List<String>.from(
            (request['titleItemIds'] as List? ?? []).map((id) => '$id'),
          );
      schedePersonaggio[schedaCorrente]['lastDamagePowerRecord'] = {
        'totalPower': request['targetTotalPower'],
        'killerTotalPower': request['sourceTotalPower'],
      };
    }
    if (!friendlyFire.friendly && readIntValue(receipt['hpLost']) > 0) {
      planarState['deadlyLastHpDamage'] = {
        'id': request['id'],
        'hpLost': readIntValue(receipt['hpLost']),
        'claimed': false,
      };
      schedePersonaggio[schedaCorrente]['lastPlanarFinisher'] = {
        'sourceTag': request['sourceTag'],
        'choice': request['choice'],
        'weakPoint': request['targetWeakPointPrecision'] == true,
        'abilityName': request['abilityName'] ?? '',
        'element': request['element'],
        'baseAttack': request['baseAttack'] == true,
        'skillId': request['faunaSkillId'] ?? '',
        'helpers': request['sourceHelpers'] ?? const [],
        'boneBrokenArms': readIntValue(planarState['boneBrokenArms']),
        'ogorCoreHits': readIntValue(planarState['ogorCoreHits']),
        'sourceMortalKi': readIntValue(request['sourceMortalKi']),
        'stun': (request['effects'] as List? ?? []).whereType<Map>().any(
          (e) =>
              e['appliedState'] == 'stordito' ||
              critical &&
                  const {
                    'critical_stun',
                    'thunderbird_claw',
                  }.contains(e['target']),
        ),
        'soulOnly': const {'anima', 'danno_anima'}.contains(request['element']),
      };
    }
    if (!friendlyFireDowned && !_alreadyCapturedByBandits &&
        !oculumCombatConfirmedDeath(hp: hpCorrenti(), deathWounds: feriteMorte)) {
      planarAfterHpDamage();
    }
    if ((request['referenceMadnessWave'] == true ||
            isLusierDerision(request)) &&
        outcome != OculumAttackOutcome.avoided &&
        faunaReceipt('doppione-wave:$id')) {
      modificaFollia(1, daMostro: true);
    }
    if (!friendlyFire.friendly &&
        planarState['doppioneCopy'] == true &&
        outcome != OculumAttackOutcome.avoided &&
        readIntValue(request['damage']) > 0) {
      currentHpController.text = '0';
      feriteMorte = 3;
      schedePersonaggio[schedaCorrente]['summonExpired'] = true;
      controllaCadutaDopoDanno();
    }
    boneRuneAfterHpDamage();
    request['damageReceipt'] = receipt;
    _confirmVitaliumProtection(
      request,
      vitaliumProtection,
      parried:
          choice == 'cm' &&
          !isCounter &&
          !shieldImpact &&
          !isLusierDerision(request) &&
          outcome == OculumAttackOutcome.avoided,
    );
    _confirmVitaliumWeapon(request);
    claimPiovraBite(request);
    claimLamaOrbitaAttack(request);
    final actualHpLost = readIntValue(receipt['hpLost']);
    applyStat20WillSlamFracture(request, hpLost: actualHpLost);
    if (groupHits == 1) {
      healStatOpenVitalEcho(actualHpLost, packetId: id);
      recordStat35ResHpHit(hpLost: actualHpLost, packetId: id);
      completePosteaArmorShocks(damagePacketId: id);
    }
    recordStat35OculumHit(request);
    resolveObserverAndBiterHit(
      request,
      hit:
          outcome != OculumAttackOutcome.avoided &&
          !resisted &&
          (isCounter || attack > defense),
      critical: critical,
      doubleCritical: doubleCritical,
    );
    confirmPosteaSwordHit(request);
    faunaForOwnedSheet(
      '${request['sourceTag'] ?? ''}',
      () => offerGunbladeFollowup(request),
    );
    applySwordBreakerParry(request, request);
    if (displayImpact != null) {
      request['damageDisplayImpact'] = displayImpact!.toJson();
    }
    final structuralReceipt = structuralDamageReceiptFor(request);
    if (structuralReceipt != null) {
      request['structuralDamageReceipt'] = structuralReceipt;
    }
    resolveBottledCloudPhase(request, critical: critical);
    applyBottledCloudStopResult(
      request,
      hit: !resisted && outcome != OculumAttackOutcome.avoided,
    );
    if (!friendlyFire.friendly) {
      recordEncounterRewardCombatResult(request);
      recordWhaleDamageAttribution(request);
    }
    // The hit is absorbed with the equipment that was active when it landed.
    // Only then may the critical interrupt the transformation.
    if (outcome != OculumAttackOutcome.avoided) {
      senkaResolveMaskHit(request, critical: critical);
    }
    faunaForOwnedSheet(
      '${request['sourceTag']}',
      () => confirmLusierRegalStrike(request),
    );
    queueCloudBarrierResponse(request, receipt);
    claimCloudBarrierCritical(request);
    recordEscapeDamage(request);
    if (outcome != OculumAttackOutcome.avoided &&
        (const [
                  'hpLost',
                  'shieldLost',
                  'oculumShieldLost',
                  'temporaryHpLost',
                ].fold<int>(0, (n, k) => n + readIntValue(receipt[k])) >
                0 ||
            structuralHpLostForRequest(
                  request,
                  readIntValue(receipt['hpLost']),
                ) >
                0)) {
      resolvePrecisionBodyHit(request);
      rememberPrecisionBodyDiscovery(request);
      await resolveAnatomicalTargetHit(
        request,
        hpLost: structuralHpLostForRequest(
          request,
          readIntValue(receipt['hpLost']),
        ),
        critical: critical,
      );
      if (!mounted ||
          sheetTagAt(schedaCorrente) != tag ||
          !_onlineCombatFightIsCurrent(request)) {
        return;
      }
    }
    if (outcome != OculumAttackOutcome.avoided) {
      faunaForOwnedSheet(
        '${request['sourceTag']}',
        () => ogorCoreSuccessfulRoll(
          'attack:${request['attackGroupId'] ?? request['id']}',
        ),
      );
    }
    claimBrambleChallengeForSource(request);
    if (sourceMonsterId == 'caprone_scheletrico_nero' &&
        (critical ||
            readIntValue(request['natural']) >=
                oculumAttackRollFaces(request)) &&
        outcome != OculumAttackOutcome.avoided &&
        (isCounter || attack > defense) &&
        !criticalShieldBlocksDebuffs(request)) {
      final duration = readIntValue(
        request[oculumBoneGoatAphoniaRule] ??
            monsterById(
              sourceMonsterId,
            )?.encounterRules[oculumBoneGoatAphoniaRule],
      );
      final encounter = '${request['encounterId'] ?? ''}';
      final campaign = permissionCampaignId;
      if (duration > 0 && faunaReceipt('bone-goat-aphonia:$id')) {
        applyCondition(
          'vita_afona',
          duration: duration,
          source: 'Caprone scheletrico nero',
          metadata: {
            'referenceCurseSource': 'bone-goat:$campaign:$encounter',
            'boneGoatAphoniaEncounter': encounter,
            'boneGoatAphoniaCampaign': campaign,
          },
        );
      }
    }
    if (request['sourceMonsterBookId'] == 'gigante_scheletro' &&
        readIntValue(request['natural']) >= 19 &&
        attack > defense &&
        !criticalShieldBlocksDebuffs(request) &&
        faunaReceipt('skeleton-curse:$id')) {
      final turns = Random.secure().nextInt(3) + 1;
      applyCondition(
        'vita_afona',
        duration: turns,
        source: 'Maledizione del Gigante Scheletro',
      );
      aggiungiLog('[MALEDIZIONE] Vita Afona per $turns turni.');
    }
    cycleIncomingCritical(
      request,
      critical: critical,
      hit: outcome != OculumAttackOutcome.avoided,
    );
    if (readIntValue(request['cycleLunarStomp']) > 0 && attack > defense) {
      applyCondition(
        'pressione_lupo_lunare',
        duration: 1,
        source: '${request['sourceName']}',
      );
      aggiungiLog(
        '[PEDATA LUNARE] Resistenza $defense contro $attack: −6 a tutti i tiri per un turno.',
      );
    }
    scostuShieldResponse(request, receipt);
    claimStormBanditAttack(request);
    scostuResolveCoordination(request);
    faunaForOwnedSheet(
      '${request['sourceTag']}',
      () => confirmSenkaStepAttack(request),
    );
    if (critical && outcome != OculumAttackOutcome.avoided) {
      faunaForOwnedSheet('${request['sourceTag']}', () {
        final receiptId = '${request['attackGroupId'] ?? request['id']}';
        final names = <String>{
          '${request['abilityName'] ?? ''}',
          for (final e in (request['effects'] as List? ?? []).whereType<Map>())
            '${e['id'] ?? ''}',
        };
        for (final name in names.where((s) => s.isNotEmpty)) {
          recordPersonalProgressionCritical(receiptId, name);
        }
      });
    }
    if (localMeccanioCombat) claimMeccanioResults(request);
    final damageLog = combatDamageReceiptLog(request, outcome);
    risultato = damageLog;
    aggiungiLog(damageLog);
    final sourceTag = '${request['sourceTag'] ?? ''}';
    if (sourceTag != tag && controlsOnlineCombatSheet(sourceTag)) {
      combatLogFor(sourceTag, damageLog);
    }
    if (!resisted &&
        outcome != OculumAttackOutcome.avoided &&
        mounted &&
        sheetTagAt(schedaCorrente) == tag) {
      final rawEffects = lunarCrystalHit ? null : request['effects'];
      if (rawEffects is List) {
        for (final raw in rawEffects.take(30).whereType<Map>()) {
          final effect = OculumStructuredEffect.fromJson(
            Map<String, dynamic>.from(raw),
          )..recipient = 'se_stesso';
          if (effect.type == 'danno_percentuale') {
            if (effect.id == oculumSoulFighterCutEffect) continue;
            final amount = oculumTargetPercentageDamage(
              percent: readIntValue(effect.valueExpression),
              hp: hpCorrenti(),
              temporaryHp: hpTemp(),
              shield: scudo(),
              oculumShield: scudoOculum(),
              bypassShields: effect.bypassShields,
            );
            await applicaDannoSubito(
              dannoEsplicito: amount,
              combatFightContext: request,
              damageIsCurrent: () =>
                  sheetTagAt(schedaCorrente) == tag &&
                  _onlineCombatFightIsCurrent(request),
              damageEncounterId: request['encounterId']?.toString(),
              confirmedAttack: true,
              meleeAttack: oculumGuardianMeleeAttack(request),
              bypassDefense: effect.bypassDefense,
              bypassShields: effect.bypassShields,
              resistanceBypassDamage: effect.bypassResistance ? amount : 0,
              friendlyFire: friendlyFire.friendly,
              friendlyFireResisted: friendlyFire.resisted,
            );
            if (!mounted ||
                sheetTagAt(schedaCorrente) != tag ||
                !_onlineCombatFightIsCurrent(request)) {
              return;
            }
            continue;
          }
          if (effect.type == 'danno' ||
              const {
                'explosive_cards_damage',
                'lusier_regal_strike',
                'lusier_open_ray',
                'lusier_thin_ray',
                'bottled_cloud_open',
                'bottled_cloud_stop',
                'senka_thousand_cuts',
                'senka_moon_cuts',
                'senka_shadow_step',
                oculumBiterBiteEffect,
              }.contains(effect.target)) {
            continue; // Included in the single damage packet.
          }
          if (criticalShieldBlocksDebuffs(request) &&
              (raw['criticalOnly'] == true ||
                  oculumEffectRequiresCritical(effect))) {
            continue;
          }
          if (!planarIsCriticalEffectAllowed(request, effect)) {
            continue;
          }
          final elementalSphere =
              effect.type == 'planar' &&
              effect.target == oculumElementalSphereEffect &&
              const {
                'acido',
                'gelo',
                'spirituale',
              }.contains(effect.elementType);
          final netHpLost = readIntValue(receipt['hpLost']);
          final resolvedHpLost = elementalSphere
              ? oculumElementalSphereLifeLost(
                  impactLifeLost: displayImpact?.hpLost,
                  netLifeLost: netHpLost,
                )
              : netHpLost;
          if (effect.requiresHpDamage && resolvedHpLost <= 0) {
            continue;
          }
          if (elementalSphere) {
            if (friendlyFire.friendly || criticalShieldBlocksDebuffs(request)) {
              continue;
            }
            final naturalMinimum = readIntValue(
              effect.valueExpression,
            ).clamp(18, 20).toInt();
            final natural = readIntValue(request['natural']);
            final difficulty = normalizedCampaignDifficulty(
              '${request['difficulty'] ?? campaignDifficulty}',
            );
            final duration = int.tryParse(effect.duration) ?? 3;
            final isSphereDoubleCritical =
                oculumAttackRollFaces(request) == 20 &&
                natural >= naturalMinimum &&
                oculumIsDoubleCritical(
                  natural: 20,
                  total: attack,
                  opposingTotal: defense,
                );
            final hpLost = resolvedHpLost;
            if (effect.elementType == 'gelo') {
              if (oculumElementalSphereCriticalTriggers(
                    doubleCritical: isSphereDoubleCritical,
                    hpLost: hpLost,
                  ) &&
                  faunaReceipt('sphere-ice:$id')) {
                applyElementalSphereFreeze(
                  request,
                  durationTurns: duration,
                  difficulty: difficulty,
                );
              }
              continue;
            }
            if (effect.elementType == 'spirituale') {
              if (oculumElementalSphereCriticalTriggers(
                    doubleCritical: isSphereDoubleCritical,
                    hpLost: hpLost,
                  ) &&
                  faunaReceipt('sphere-soul:$id')) {
                applyElementalSphereSoulSeparation(
                  request,
                  durationTurns: duration,
                  difficulty: difficulty,
                );
              }
              continue;
            }
            final plan = oculumPlanElementalSphereAcid(
              doubleCritical: isSphereDoubleCritical,
              hpLost: hpLost,
              casterGrade: readIntValue(request['grade']),
              targetGrade: activeCriticalGrade(),
              durationTurns: duration,
              difficulty: difficulty,
            );
            if (plan != null && faunaReceipt('sphere-acid:$id')) {
              applyElementalSphereAcidCondition(plan);
            }
            continue;
          }
          if (effect.target == 'oblivion_forget_next') {
            if (readIntValue(receipt['hpLost']) > 0) {
              resolveOblivionForgetFlame(
                request,
                losses: max(
                  0,
                  oculumEvaluateStructuredEffectValue(
                    effect,
                    variables: formulaValueContext(),
                    subtraits: hiddenEyeStats,
                  ),
                ),
              );
            }
            continue;
          }
          if (effect.type == 'stato' &&
              effect.appliedState == 'corruzione' &&
              effect.resource.startsWith('corruption_mastery:')) {
            if (outcome != OculumAttackOutcome.full) {
              aggiungiLog(
                '[CORRUZIONE] Il colpo non è pieno: non conta per il contagio.',
              );
            } else if (recordCorruptionMasteryHit(request)) {
              final applicationId = 'mastery:$id';
              request['corruptionApplicationId'] = applicationId;
              claimCorruptionMasteryCooldown(request);
              queueCorruptionApplication(
                targetTag: tag,
                scrollGrade: readIntValue(request['grade']),
                sourceTag: '${request['sourceTag']}',
                sourceName: '${request['sourceName']}',
                sourceTotal: attack,
                sourceLevel: readIntValue(request['level']),
                requestId: applicationId,
                fromMastery: true,
                attackRequestId: id,
                controlChancePercent: readIntValue(
                  request['corruptionControlChancePercent'],
                  fallback: oculumCorruptionMasteryTargetControlPercent,
                ),
              );
            }
            continue;
          }
          if (request['kind'] == 'corruption_target') continue;
          if (effect.type == 'stato' &&
              effect.appliedState == 'corruzione' &&
              effect.resource == 'corruption_red' &&
              memoryOfSelfBlocksCorruption(const {'corruptionKind': 'rossa'})) {
            aggiungiLog(memoryOfSelfRedCorruptionMessage);
            continue;
          }
          if (effect.type == 'stato' && effect.appliedState == 'corruzione') {
            final resisted = await offerCorruptionResistance(request);
            if (!mounted ||
                sheetTagAt(schedaCorrente) != tag ||
                !_onlineCombatFightIsCurrent(request)) {
              return;
            }
            if (resisted) continue;
          }
          if (effect.id == 'runic_wound_on_hp' &&
              readIntValue(receipt['hpLost']) <= 0) {
            continue;
          }
          if (outcome == OculumAttackOutcome.reduced) {
            final duration = int.tryParse(effect.duration);
            if (duration != null || effect.type == 'stato') {
              final reduced = oculumOpposedEffectDuration(
                duration ?? 1,
                outcome,
              );
              if (reduced == 0) {
                aggiungiLog(
                  '[EFFETTO RIDOTTO] ${effect.appliedState.isEmpty ? effect.type : effect.appliedState}: durata 0, non applicato.',
                );
                continue;
              }
              effect.duration = '$reduced';
            }
          }
          final messages = applyStructuredEffectsOnActivation(
            [effect],
            source: '${request['sourceName']} · attacco $id',
            applyFusionBonus: false,
            rewardRequest: request,
            resolvedHpDamage: readIntValue(receipt['hpLost']),
            friendlyFire: friendlyFire.friendly,
            friendlyFireResisted: friendlyFire.resisted,
          );
          if (effect.id.startsWith('senka_grapple_') &&
              activeConditions.any((c) => c.conditionType == 'immobilizzato')) {
            planarState['senkaHeldBy'] = request['sourceTag'];
          }
          if (effect.type == 'planar' && effect.target == 'oblivion_memory') {
            planarState['oblivionMemoryDifficulty'] = attack;
          }
          if (effect.type == 'planar' && effect.target == 'rabbit_chains') {
            planarState['rabbitChainsDifficulty'] = attack;
          }
          if (effect.type == 'planar' &&
              effect.target == 'bell_paralysis' &&
              !criticalShieldBlocksDebuffs(request) &&
              readIntValue(request['natural']) == 20) {
            applyCondition('stordito', duration: 1, source: 'Rintocco critico');
          }
          for (final message in messages) {
            aggiungiLog('[EFFETTO ${outcome.label}] $message');
          }
          if (effect.type == 'stato' && effect.appliedState == 'corruzione') {
            sendRealtimeInitiativeSnapshotIfPublished();
          }
        }
      }
    }
    var bringiRetaliation = 0;
    if (defenderMonster?.id == 'bringi') {
      final seen = planarState['bringiFirstResponse'] == true;
      var hits = readIntValue(planarState['bringiHits']);
      if (outcome != OculumAttackOutcome.avoided) hits++;
      if (!seen) {
        bringiRetaliation = Random.secure().nextInt(20) + 1;
        planarState['bringiFirstResponse'] = true;
      }
      if (hits >= 3) {
        bringiRetaliation = Random.secure().nextInt(100) + 21;
        hits = 0;
      }
      planarState['bringiHits'] = hits;
      if (bringiRetaliation > 0) {
        aggiungiLog(
          '[BRINGI] ${request['sourceName']}: $bringiRetaliation semi da 1 Vita.',
        );
      }
    }
    if (request['counterAttackDamageOf'] != null) {
      programmaSalvataggio();
      return;
    }
    if (counterAttackResponse(request) != null) {
      await applyCounterAttackReplyDamage(request);
      if (!mounted ||
          sheetTagAt(schedaCorrente) != tag ||
          !_onlineCombatFightIsCurrent(request)) {
        return;
      }
    }
    if (request['guardianSecondaryEvent'] != true) {
      if (outcome != OculumAttackOutcome.avoided &&
          !criticalShieldBlocksDebuffs(request)) {
        receiveGuardianGoldCritical(
          request,
          criticalCount: doubleCritical
              ? 2
              : critical
              ? 1
              : 0,
          bodyPart: '${request['targetBodyPart'] ?? ''}',
        );
      }
      request['guardianGoldHelpers'] = request['sourceHelpers'] ?? const [];
      request['attackTotal'] =
          request['guardianGoldOriginalAttack'] ?? request['attack'];
      final received = const [
        'oculumShieldLost',
        'shieldLost',
        'temporaryHpLost',
        'hpLost',
      ].fold<int>(0, (sum, key) => sum + max(0, readIntValue(receipt[key])));
      final reflection = guardianGoldAfterIncomingAttack(
        request,
        hit: outcome != OculumAttackOutcome.avoided,
        receivedDamage: received,
        melee: oculumGuardianMeleeAttack(request),
        lunar:
            oculumNormalizeElementId('${request['element'] ?? ''}') == 'lunare',
      );
      if (reflection != null) request['guardianGoldReflection'] = reflection;
    }
    final details = <String, dynamic>{
      if (friendlyFire.friendly || wasFriendlyFireDowned || friendlyFireDowned)
        'friendlyFireDowned': friendlyFireDowned,
      if (!capturedBefore && _alreadyCapturedByBandits && hpCorrenti() == 1)
        'banditCaptured': true,
      if (request[_granD100Key] != null) ...{
        _granD100Key: request[_granD100Key],
        _granChanceKey: request[_granChanceKey],
      },
      'bringiRetaliation': bringiRetaliation,
      'brambleRetaliation':
          brambleShieldBefore > readIntValue(planarState['brambleShield']) &&
              oculumBrambleMelee(request)
          ? max(0, readIntValue(planarState['brambleRetaliation']))
          : 0,
      'runicReflectedDamage': isCounter
          ? 0
          : defense > attack
          ? (readIntValue(request['damage']) *
                    activeStructuredEffectBonus('runic_reflection_percent') /
                    100)
                .floor()
          : 0,
      'defense': defense,
      'defenseChoice': choice,
      'defenseElement': defenseElement,
      'elementalDefenseMultiplier': elementalDefenseMultiplier,
    };
    // The defender owns the returning blow, including on a replayed reply.
    // Leave the original attacker's declaration untouched.
    if (bringiRetaliation > 0 ||
        readIntValue(request['provokerReflectedDamage']) > 0 ||
        readIntValue(details['brambleRetaliation']) > 0 ||
        readIntValue(details['runicReflectedDamage']) > 0) {
      details['retaliationNonLethal'] = _savedDamageIntent();
    }
    final reply = {...request, ...details};
    if (readIntValue(reply['brambleRetaliation']) > 0 &&
        controlsOnlineCombatSheet('${request['sourceTag']}')) {
      await applyRunicReflectedDamage(
        '${request['sourceTag']}',
        readIntValue(reply['brambleRetaliation']),
        element: 'natura',
        source: 'Scudo di rovi',
        attack: request,
      );
    }
    if (!mounted ||
        sheetTagAt(schedaCorrente) != tag ||
        !_onlineCombatFightIsCurrent(request)) {
      return;
    }
    if (readIntValue(reply['runicReflectedDamage']) > 0 &&
        controlsOnlineCombatSheet('${request['sourceTag']}')) {
      await applyRunicReflectedDamage(
        '${request['sourceTag']}',
        readIntValue(reply['runicReflectedDamage']),
        attack: request,
      );
    }
    if (!mounted ||
        sheetTagAt(schedaCorrente) != tag ||
        !_onlineCombatFightIsCurrent(request)) {
      return;
    }
    // The attack and the defense share a request ID, not a payer. Do not
    // echo an incoming attacker's receipts or let an old reply drain a later
    // spend. The paid retry is also a fallback if its first packet was lost.
    final prior = reply.remove('turnResourceSpends');
    if (!shieldImpact && !materiaDodge) {
      attachPendingCombatTurnResources(reply);
      final costs = [
        if (prior is List && request['defenseRetryUsed'] == true)
          for (final cost in prior.whereType<Map>())
            if (cost['sheetTag'] == tag &&
                appliedOnlineCombatTurnResourceSpendIds.contains(cost['id']))
              cost,
        ...?reply['turnResourceSpends'] as List?,
      ];
      if (costs.isNotEmpty) reply['turnResourceSpends'] = costs;
    }
    request.addAll(details);
    request['turnResourceSpends'] = reply['turnResourceSpends'] ?? const [];
    attachRewardSupportReceipts(reply);
    await realtimeService?.sendCombatEvent(
      'combat_defense',
      permissionEnvelope(reply),
    );
    if (!mounted || !_onlineCombatFightIsCurrent(request)) return;
    triggerLamaOrbitaCounter(request);
    if (request['guardianSecondaryEvent'] != true) {
      await dispatchGuardianSecondaryAttack(request);
      if (!mounted || !_onlineCombatFightIsCurrent(request)) return;
      if (request['guardianGoldReflection'] is Map) {
        await dispatchGuardianSecondaryAttack(
          request,
          reflection: request['guardianGoldReflection'] as Map,
        );
        if (!mounted || !_onlineCombatFightIsCurrent(request)) return;
      }
    }
    advanceMaskedVolley(request, defenseNatural, defense);
    if (mounted) setState(() {});
    programmaSalvataggio();
  }

  void applyVcCmDisadvantage(
    Map<String, dynamic> request,
    String defenseChoice,
    int defense,
  ) {
    final attack = readIntValue(request['attack']);
    final vcWins =
        request['maskedShadowAvoided'] != true &&
        oculumVcCmInflictsDisadvantage('${request['choice']}', attack, defense);
    final cmWins = oculumVcCmInflictsDisadvantage(
      defenseChoice,
      defense,
      attack,
    );
    if (!vcWins && !cmWins) return;
    final target = '${request[vcWins ? 'targetTag' : 'sourceTag']}';
    if (!controlsOnlineCombatSheet(target)) return;
    final index = localSheetIndexForOculumTag(target);
    if (index < 0) return;
    final original = schedaCorrente;
    salvaSchedaCorrenteInMemoria();
    final global = catturaImpostazioniGlobali();
    try {
      if (index != original) {
        schedaCorrente = index;
        caricaStatoDaJson(schedePersonaggio[index]);
        ripristinaImpostazioniGlobali(global);
      }
      applyCondition(
        'duello_vc_cm_svantaggio',
        duration: 1,
        source: 'VC/CM · ${request['id']}',
      );
      aggiungiLog('[SVANTAGGIO VC/CM] Svantaggio applicato.');
      salvaSchedaCorrenteInMemoria();
    } finally {
      if (index != original && mounted) {
        schedaCorrente = original;
        caricaStatoDaJson(schedePersonaggio[original]);
        ripristinaImpostazioniGlobali(global);
      }
    }
    programmaSalvataggio();
  }

  // Rebuild only the identities used for the return hit. Copying an attack
  // would also copy its monster, level, damage mode and any Gran die roll.
  Map<String, dynamic> _retaliationContext(
    Map<String, dynamic> attack,
    Map<String, dynamic>? defenseReply,
  ) => {
    if ('${attack['id'] ?? ''}'.isNotEmpty) 'id': 'return:${attack['id']}',
    'sourceTag': attack['targetTag'],
    'targetTag': attack['sourceTag'],
    'sourceFightInstance': attack['targetFightInstance'],
    'targetFightInstance': attack['sourceFightInstance'],
    'encounterId': attack['encounterId'],
    // A public roster may omit levels. The defender already supplies its
    // own in the authenticated reply, used only if sheet and roster lack it.
    if (defenseReply?['targetLevel'] case final int level) 'level': level,
    if (defenseReply?['retaliationNonLethal'] case final bool safe)
      _nonLethalAttackKey: safe,
  };

  Future<void> applyRunicReflectedDamage(
    String target,
    int damage, {
    String element = '',
    String source = 'Specchio runico',
    Map<String, dynamic>? attack,
    Map<String, dynamic>? defenseReply,
  }) async {
    if (attack != null && !_onlineCombatFightIsCurrent(attack)) return;
    final friendlyFire = attack == null ? null : _friendlyFireFor(attack);
    final index = localSheetIndexForOculumTag(target);
    if (index < 0) return;
    final original = schedaCorrente;
    salvaSchedaCorrenteInMemoria();
    final global = catturaImpostazioniGlobali();
    try {
      if (index != original) {
        schedaCorrente = index;
        caricaStatoDaJson(schedePersonaggio[index]);
        ripristinaImpostazioniGlobali(global);
      }
      aggiungiLog('[$source] Colpo di risposta.');
      final previousElement = incomingDamageElement;
      if (element.isNotEmpty) incomingDamageElement = element;
      try {
        await applicaDannoSubito(
          dannoEsplicito: damage,
          // Falling on damaged wings uses this same damage path but still
          // hits the original target. Only a return hit swaps the roles.
          combatFightContext: attack != null && target == attack['sourceTag']
              ? _retaliationContext(attack, defenseReply)
              : attack,
          damageIsCurrent: () =>
              sheetTagAt(schedaCorrente) == target &&
              (attack == null || _onlineCombatFightIsCurrent(attack)),
          damageEncounterId: attack?['encounterId']?.toString(),
          confirmedAttack: true,
          friendlyFire: friendlyFire?.friendly == true,
          friendlyFireResisted: friendlyFire?.resisted == true,
        );
      } finally {
        incomingDamageElement = previousElement;
      }
      if (!mounted || attack != null && !_onlineCombatFightIsCurrent(attack)) {
        return;
      }
      salvaSchedaCorrenteInMemoria();
    } finally {
      if (index != original && mounted) {
        schedaCorrente = original;
        caricaStatoDaJson(schedePersonaggio[original]);
        ripristinaImpostazioniGlobali(global);
      }
    }
    programmaSalvataggio();
  }

  void applyOnlineSchiantoActionSkip(Map<String, dynamic> result) {
    if (result['schiantoActionSkipped'] != true ||
        result['choice'] != 'schianto' ||
        '${result['encounterId'] ?? ''}' != onlineCombatEncounterId ||
        '${result['outcome'] ?? ''}' == OculumAttackOutcome.avoided.name) {
      return;
    }
    final targetTag = '${result['targetTag'] ?? ''}';
    final token = masterInitiativeTokens
        .where(
          (entry) => '${entry['sheetTag'] ?? entry['id'] ?? ''}' == targetTag,
        )
        .firstOrNull;
    if (token == null || masterInitiativeTokenGrade(token) > 2) return;
    token['actionUsed'] = true;
    token['schiantoActionSkipped'] = true;
    token['schiantoReactionBonus'] = 10;
    token['updatedAt'] = DateTime.now().toIso8601String();
    risultato =
        '[SCHIANTO] ${token['name'] ?? targetTag} salta l’azione; Reazione disponibile con Schianto +10.';
    aggiungiLog(risultato);
    final autoAdvanced = advanceMasterInitiativeAfterAction(targetTag);
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    if (!autoAdvanced) sendRealtimeInitiativeSnapshotIfPublished();
  }

  Future<void> chooseDefenseElement(Map<String, dynamic> request) async {
    final specific = specificStructuredActionElement(defense: true);
    if (specific.isNotEmpty) {
      request['defenseElement'] = specific;
      aggiungiLog('La Skill difensiva usa ${elementDisplayName(specific)}.');
      return;
    }
    final options = allDamageElementIds();
    if (options.isEmpty) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Affinità elementale · Difesa'),
        content: SizedBox(
          width: 360,
          height: MediaQuery.sizeOf(dialog).height * .6,
          child: ListView.builder(
            itemCount: options.length,
            itemBuilder: (context, index) {
              final id = options[index];
              return ListTile(
                leading: Icon(Icons.circle, color: elementColor(id), size: 16),
                title: Text(elementDisplayName(id)),
                selected: id == request['defenseElement'],
                onTap: () => Navigator.pop(dialog, id),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Annulla'),
          ),
        ],
      ),
    );
    if (selected == null || !mounted || request['status'] != 'pending') return;
    request['defenseElement'] = selected;
    setState(() {});
  }

  Widget onlineCombatRequestsPanel({
    bool fight = false,
    eiva_settings.FightPanels? panels,
    Widget? Function(Map<String, dynamic>)? otherDefenseButton,
  }) {
    if (realtimeService?.isConnected != true &&
        !localTurnCombat &&
        !onlineCombatRequests.values.any(
          (r) => r['kind'] == 'corruption' && r['status'] == 'pending',
        )) {
      return guardianSecondaryPanel();
    }
    final tag = sheetTagAt(schedaCorrente);
    final helpBonus =
        schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length
        ? _pendingCombatHelpAt(schedaCorrente)
        : 0;
    final outgoing = onlineCombatRequests.values
        .where(
          (r) =>
              r['scope'] == permissionScope &&
              r['encounterId'] == onlineCombatEncounterId &&
              r['sourceTag'] == tag &&
              r['status'] == 'pending' &&
              !const {'help', 'escape'}.contains(r['kind']) &&
              !oculumCombatRequestIsObservation(r),
        )
        .toList();
    final canAnswer = !fight || _canUseFightCommands(tag);
    final requests = onlineCombatRequests.values
        .where(
          (r) =>
              canAnswer &&
              r['scope'] == permissionScope &&
              r['encounterId'] == onlineCombatEncounterId &&
              r['targetTag'] == tag &&
              !const {'help', 'escape'}.contains(r['kind']) &&
              !oculumCombatRequestIsObservation(r) &&
              (r['status'] == 'pending' ||
                  _availableFreeReaction(r, tag) ||
                  (r['schiantoReactionAvailable'] == true &&
                      r['schiantoReactionUsed'] != true)) &&
              _onlineCombatFightIsCurrent(r),
        )
        .toList();
    final otherTargets = <String, Map<String, dynamic>>{
      for (final request in onlineCombatRequests.values)
        if (request['scope'] == permissionScope &&
            request['encounterId'] == onlineCombatEncounterId &&
            request['status'] == 'pending' &&
            request['targetTag'] != tag &&
            !const {'help', 'escape'}.contains(request['kind']) &&
            !oculumCombatRequestIsObservation(request) &&
            (otherDefenseButton == null || _onlineCombatFightIsCurrent(request)) &&
            controlsOnlineCombatSheet('${request['targetTag']}'))
          '${request['targetTag']}': request,
    };
    final defenseButtons = <String, Widget>{};
    if (otherDefenseButton != null) {
      otherTargets.removeWhere((target, request) {
        final button = otherDefenseButton(request);
        if (button == null) return true;
        defenseButtons[target] = button;
        return false;
      });
    }
    if (requests.isEmpty &&
        outgoing.isEmpty &&
        otherTargets.isEmpty &&
        helpBonus == 0) {
      return guardianSecondaryPanel();
    }
    // A pending attack can already have its defense on record. Count only
    // unrolled first defenses, not optional retries or an opposed roll reply.
    var showVitalium = false;
    var defensesToRoll = 0;
    for (final request in requests) {
      if (request['status'] != 'pending' ||
          request['attack'] == null ||
          onlineCombatResolving.contains('${request['id']}')) {
        continue;
      }
      showVitalium = true;
      if (request['firstDefense'] == null &&
          request['opposedRollDefenseReply'] == null &&
          !const {'corruption', 'corruption_target', 'guardian_secondary'}
              .contains(request['kind'])) {
        defensesToRoll++;
      }
    }
    final reactionsOnly =
        fight &&
        requests.isNotEmpty &&
        outgoing.isEmpty &&
        otherTargets.isEmpty &&
        requests.every((r) => r['status'] != 'pending');
    final actionStyle = fight ? oculumFightActionStyle() : null;
    return gothicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          guardianSecondaryPanel(),
          if (helpBonus != 0)
            Text(
              'Aiuta compagno: ${helpBonus > 0 ? '+' : ''}$helpBonus al prossimo tiro · applicazione automatica',
              style: TextStyle(
                color: helpBonus > 0
                    ? Colors.lightBlueAccent
                    : Colors.redAccent,
              ),
            ),
          for (final entry in otherTargets.entries)
            defenseButtons[entry.key] ?? OutlinedButton.icon(
              onPressed: () async {
                final index = localSheetIndexForOculumTag(entry.key);
                if (index >= 0) await cambiaSchedaPersonaggio(index);
              },
              icon: const Icon(Icons.shield_outlined),
              label: Text(
                '${entry.value['targetName'] ?? entry.key} · attaccato: apri la scheda per difenderti',
              ),
            ),
          for (final request in outgoing)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                '${request['targetName'] ?? request['targetTag']} · ${request['attackAcknowledged'] == true ? 'Attacco ricevuto: attende la difesa' : 'Consegna in attesa: reinvio automatico'}',
                style: TextStyle(color: primaryColor),
              ),
            ),
          Text(
            reactionsOnly
                ? t('Reazioni disponibili', 'Available reactions')
                : 'Difese e reazioni in attesa',
            style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.bold),
          ),
          for (final request in requests)
            if (request['kind'] == 'corruption_target')
              FilledButton.icon(
                style: actionStyle,
                onPressed: () => answerCorruptionTargetRequest(request),
                icon: const Icon(Icons.visibility),
                label: Text(
                  'Corruzione · scegli i bersagli di ${request['sourceName']}',
                ),
              )
            else if (request['kind'] == 'corruption')
              corruptionApplicationPanel(request)
            else if (request['kind'] == oculumOculumTheftKind)
              ListTile(
                title: Text(
                  '${request['abilityName']} · ${request['sourceName']}',
                ),
                subtitle: Text(
                  request['status'] == 'pending'
                      ? 'Manifestazione del Potere ${request['attack']} · pareggia o supera con Canalizzazione.'
                      : '${request['theftStolen'] ?? 0} Oculum sottratto.',
                ),
                trailing: request['status'] == 'pending'
                    ? OutlinedButton(
                        onPressed:
                            onlineCombatResolving.contains('${request['id']}')
                            ? null
                            : () =>
                                  defendOnlineAttack(request, 'canalizzazione'),
                        child: const Text('Canalizzazione'),
                      )
                    : null,
              )
            else if (request['opposedRollDefenseReply'] != null &&
                request['firstDefense'] == null &&
                request['status'] == 'pending')
              ListTile(
                title: Text(
                  '${request['sourceName']} · ${request['targetName'] ?? nomeController.text}',
                ),
                subtitle: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request['opposedRollDraft'] == true
                          ? 'Difesa registrata. In attesa del risultato finale dell’attacco.'
                          : 'Attacco confermato. La difesa già registrata verrà applicata.',
                    ),
                    if (request['opposedRollDraft'] != true)
                      TextButton(
                        onPressed: () => _finishOpposedDefense(request),
                        child: const Text('Applica il risultato'),
                      ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      fight && request['status'] != 'pending'
                          ? [
                              "${request['sourceName']} → ${request['targetName'] ?? nomeController.text}",
                              if ((request['abilityName'] ?? request['choice'])
                                  case final String name
                                  when name.trim().isNotEmpty)
                                name == 'vc' ? 'VC' : name,
                              if (request['attack'] is num)
                                "${t('Attacco', 'Attack')} ${request['attack']}",
                              if (request['defense'] is num)
                                "${t('Difesa', 'Defense')} ${request['defense']}",
                              if (request['reason'] case final String reason
                                  when reason.trim().isNotEmpty)
                                reason,
                            ].join(' · ')
                          : '${request['sourceName']} → ${request['targetName'] ?? nomeController.text} · ${request['abilityName'] ?? request['choice']} · tiro nemico ${request['attack']} · DT da superare ${request['attack']} · ${request['reason'] ?? ''}',
                    ),
                    if ('${request['targetBodyPartLabel'] ?? ''}'
                        .trim()
                        .isNotEmpty)
                      Text('Parte mirata: ${request['targetBodyPartLabel']}'),
                    if (request['firstDefense'] != null &&
                        request['status'] == 'pending')
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Text(
                            'Prima difesa: ${request['firstDefense']} · danni ancora sospesi',
                          ),
                          if (_pendingDefenseHere(request) &&
                              _canPayDefenseRetry(request))
                            OutlinedButton.icon(
                              onPressed: () => requestDefenseRetry(request),
                              icon: const Icon(Icons.refresh),
                              label: const Text(
                                'Spendi Reazione · seconda difesa',
                              ),
                            ),
                          if (request['defenseRetryApproved'] == true)
                            const Text(
                              'Reazione consumata: scegli un nuovo tiro o una skill e poi tira.',
                            ),
                          FilledButton(
                            style: actionStyle,
                            onPressed:
                                onlineCombatResolving.contains(
                                  '${request['id']}',
                                )
                                ? null
                                : () async {
                                    final id = '${request['id']}';
                                    if (!onlineCombatResolving.add(id)) return;
                                    try {
                                      await applyResolvedOnlineDefense(
                                        request,
                                        '${request['firstDefenseChoice']}',
                                        readIntValue(request['firstDefense']),
                                        defenseNatural: readIntValue(
                                          request['firstDefenseNatural'],
                                        ),
                                      );
                                    } finally {
                                      onlineCombatResolving.remove(id);
                                    }
                                  },
                            child: const Text('Conferma danni · prima difesa'),
                          ),
                        ],
                      ),
                    if (request['status'] == 'pending' &&
                        (request['firstDefense'] == null ||
                            request['defenseRetryApproved'] == true))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () => chooseDefenseElement(request),
                          icon: Icon(
                            Icons.water_drop_outlined,
                            color: elementColor(
                              resolveCombatDefenseElement(request),
                            ),
                          ),
                          label: Text(
                            'Difesa · ${elementDisplayName(resolveCombatDefenseElement(request))} · attacco ${elementDisplayName('${request['element'] ?? 'fisico'}')}',
                            style: TextStyle(
                              color: elementColor(
                                resolveCombatDefenseElement(request),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (request['status'] == 'pending' &&
                        (request['firstDefense'] == null ||
                            request['defenseRetryApproved'] == true))
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (canUseMateria20FreeDodge(request))
                            OutlinedButton.icon(
                              key: ValueKey('materia20_dodge_${request['id']}'),
                              onPressed: () => useMateria20FreeDodge(request),
                              icon: const Icon(Icons.air),
                              label: const Text('Schivata Gratuita'),
                            ),
                          if (request['firstDefense'] == null &&
                              request['referenceMadnessWave'] != true &&
                              !isLusierDerision(request) &&
                              canPrepareSandTail('parry'))
                            OutlinedButton.icon(
                              key: ValueKey('sand_tail_parry_${request['id']}'),
                              onPressed:
                                  onlineCombatResolving.contains(
                                    '${request['id']}',
                                  )
                                  ? null
                                  : () => defendOnlineAttack(
                                      request,
                                      'coda_sabbia',
                                    ),
                              icon: const Icon(Icons.shield_outlined),
                              label: const Text(
                                'Coda · parata gratuita senza tiro',
                              ),
                            ),
                          if (request['firstDefense'] == null &&
                              request['referenceMadnessWave'] != true &&
                              request['opposedRollDraft'] != true)
                            Tooltip(
                              message:
                                  'Rispondi con un attacco: parità 50% a entrambi; vittoria infligge i tuoi Danni; perdi di 1–3: 75% ricevuto e 25% inflitto; altrimenti Danni ricevuti pieni. Se vinci con naturale almeno ${oculumCounterReflectionNaturalMinimum(activeCriticalGrade())}, rimandi anche il colpo originale con le protezioni nemiche, salvo che rigeneri Vita. Una sola Azione (anche anticipata se sei il prossimo) o una Reazione.',
                              child: OutlinedButton.icon(
                                key: ValueKey(
                                  'counter_attack_${request['id']}',
                                ),
                                onPressed:
                                    onlineCombatResolving.contains(
                                      '${request['id']}',
                                    )
                                    ? null
                                    : () => counterOnlineAttack(request),
                                icon: const Icon(Icons.compare_arrows),
                                label: const Text(
                                  'Contrattacca · attacco contro attacco',
                                ),
                              ),
                            ),
                          Tooltip(
                            message:
                                'Applica prima una skill difensiva a questa scheda. Poi scegli qui il tiro per questo specifico bersaglio.',
                            child: OutlinedButton.icon(
                              onPressed:
                                  onlineCombatResolving.contains(
                                    '${request['id']}',
                                  )
                                  ? null
                                  : () => showCombatActionPanel(
                                      OculumCombatAbilityRole.defense,
                                      encounterId: fight ? onlineCombatEncounterId : null,
                                      panels: panels,
                                    ),
                              icon: const Icon(Icons.shield_moon_outlined),
                              label: const Text('Skill e protezioni'),
                            ),
                          ),
                          if (schivataOculumPronta() ||
                              schivateOculumDisponibili() > 0)
                            OutlinedButton.icon(
                              onPressed:
                                  onlineCombatResolving.contains(
                                    '${request['id']}',
                                  )
                                  ? null
                                  : mostraMenuSchivataOculum,
                              icon: Icon(
                                Icons.visibility,
                                color: eyePupilGlowColor,
                              ),
                              label: Text(
                                schivataOculumPronta()
                                    ? 'Schivata pronta · ${schivataOculumProntaLabel()}'
                                    : 'Prepara Schivata Oculum',
                              ),
                            ),
                          if (referenceMantleAvailable &&
                              request['referenceMadnessWave'] != true)
                            for (final resource
                                in (planarState['mantlePrepared'] == true
                                        ? {'preparata': 'Parata già preparata'}
                                        : {
                                            'azione': 'Azione',
                                            'reazione': 'Reazione',
                                            'reazione_veloce':
                                                'Reazione veloce',
                                          })
                                    .entries)
                              OutlinedButton.icon(
                                onPressed:
                                    onlineCombatResolving.contains(
                                      '${request['id']}',
                                    )
                                    ? null
                                    : () => defendWithReferenceMantle(
                                        request,
                                        resource.key,
                                      ),
                                icon: const Icon(Icons.shield),
                                label: Text(
                                  'Mantello · ${resource.value} · senza tiro',
                                ),
                              ),
                          for (final option in <String, String>{
                            if ((request['referenceMadnessWave'] == true ||
                                isLusierDerision(request)))
                              'volonta': 'Volontà',
                            if ((request['referenceMadnessWave'] != true &&
                                !isLusierDerision(request)))
                              'cm': 'CM',
                            for (final stat in hiddenEyeStats)
                              if (oculumCombatSubtraitSelectable(stat) &&
                                  ((request['referenceMadnessWave'] != true &&
                                          !isLusierDerision(request)) ||
                                      const {
                                        'resistenza',
                                        'canalizzazione',
                                        'memoria',
                                        'controllo_corporeo',
                                        'crepa',
                                      }.contains(stat.id)) &&
                                  combatDefenseRollIds.contains(stat.id))
                                stat.id: stat.nome,
                          }.entries)
                            OutlinedButton(
                              onPressed:
                                  onlineCombatResolving.contains(
                                        '${request['id']}',
                                      ) ||
                                      (option.key != 'cm' &&
                                          option.key != 'volonta' &&
                                          !hiddenEyeStats.any(
                                            (s) =>
                                                s.id == option.key &&
                                                oculumCombatSubtraitSelectable(
                                                  s,
                                                ),
                                          ))
                                  ? null
                                  : () =>
                                        defendOnlineAttack(request, option.key),
                              child: Text(option.value),
                            ),
                        ],
                      )
                    else if (request['status'] != 'pending' &&
                        request['schiantoReactionAvailable'] == true &&
                        request['schiantoReactionUsed'] != true &&
                        readIntValue(
                              schedePersonaggio[schedaCorrente]['combatSchiantoReactionBonusPending'],
                            ) >=
                            10)
                      FilledButton.icon(
                        style: actionStyle,
                        onPressed: () => planOnlineAttack(
                          targetId: '${request['sourceTag']}',
                          initialChoice: 'schianto',
                          schiantoReactionId: '${request['id']}',
                        ),
                        icon: const Icon(Icons.flash_on),
                        label: const Text('Reazione Schianto +10'),
                      )
                    else if (request['status'] != 'pending')
                      FilledButton.icon(
                        style: actionStyle,
                        onPressed: () => planOnlineAttack(
                          targetId: '${request['sourceTag']}',
                          freeReactionId: '${request['id']}',
                        ),
                        icon: const Icon(Icons.flash_on),
                        label: Text(
                          request['criticalReaction'] == true
                              ? 'Reazione gratuita · contrattacco critico'
                              : 'Reazione gratuita · contrattacco',
                        ),
                      ),
                  ],
                ),
              ),
          // Once below all defenses, never once for each incoming hit.
          if (showVitalium)
            _vitaliumActions(
              encounterId: fight ? onlineCombatEncounterId : null,
              panels: panels,
              defensesToRoll: defensesToRoll,
            ),
        ],
      ),
    );
  }

  Widget onlineAttackButton() => onlineAttackTokens().isEmpty
      ? const SizedBox.shrink()
      : OutlinedButton.icon(
          onPressed: planOnlineAttack,
          icon: const Icon(Icons.gps_fixed),
          label: const Text('Attacca un bersaglio'),
        );
}
