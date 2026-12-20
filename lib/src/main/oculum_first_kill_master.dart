part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member

// Stays on the authoritative board. Public snapshots contain only the
// approved receipt. Events are scoped to active, non-training instances.
const _firstKillTrace = 'firstKillTrace';
const _firstKillReviews = 'firstKillReviews';

List<Map<String, dynamic>> _firstKillRows(Object? value) =>
    value is List ? value.whereType<Map>().map(_firstKillMap).toList() : [];

Set<String> _firstKillIds(Object? value) => value is List
    ? value.whereType<String>().where((s) => s.isNotEmpty).toSet()
    : {};

extension _FirstKillMaster on _OculumHomePageState {
  bool get _firstKillAuthority =>
      activeCampaignId.isNotEmpty && canUseFightCreator;

  bool _firstKillActive(Map group) =>
      _firstKillAuthority &&
      group['fightStarted'] == true &&
      group['combatEnded'] != true &&
      group['trainingMode'] != true &&
      !isMasterOnlyDraft(group);

  Map<String, dynamic>? _firstKillBook(Map group) {
    final raw = group[_firstKillTrace];
    if (!_firstKillActive(group) ||
        raw is! Map ||
        raw['campaign'] != activeCampaignId ||
        raw['version'] != 1 ||
        raw['events'] is! Map ||
        raw['deaths'] is! List ||
        _firstKillIds(raw['fights']).isEmpty) {
      return null;
    }
    return raw is Map<String, dynamic> ? raw : _firstKillMap(raw);
  }

  void _startFirstKill(Map<String, dynamic> group, String fight) {
    group.remove(_firstKillTrace);
    if (!_firstKillActive(group) || fight.isEmpty) return;
    group[_firstKillTrace] = <String, dynamic>{
      'version': 1,
      'campaign': activeCampaignId,
      'fights': [fight],
      'events': <String, dynamic>{},
      'deaths': <dynamic>[],
      'excluded': (_firstKillIds(
        group['rewardPreexistingDeadTokenIds'],
      )).toList(),
    };
  }

  // Instance IDs remain separate for individual receipts. Multiple histories
  // have no shared event clock. Do not compare their insertion order or dates.
  void _mergeFirstKills(
    Map<String, dynamic> destination,
    Iterable<Map<String, dynamic>> incoming,
  ) {
    final groups = [destination, ...incoming];
    final active = groups.where(
      (g) => g['fightStarted'] == true && g['combatEnded'] != true,
    );
    final traces = active
        .map(_firstKillBook)
        .whereType<Map<String, dynamic>>()
        .toList();
    for (final g in groups) {
      g.remove(_firstKillTrace);
    }
    if (traces.isEmpty ||
        traces.length != active.length ||
        groups.any((g) => g['trainingMode'] == true || isMasterOnlyDraft(g))) {
      return;
    }
    final deaths = [
      for (final trace in traces) ..._firstKillRows(trace['deaths']),
    ];
    destination[_firstKillTrace] = <String, dynamic>{
      'version': 1,
      'campaign': activeCampaignId,
      'fights': {
        for (final trace in traces) ..._firstKillIds(trace['fights']),
      }.toList(),
      'excluded': {
        for (final trace in traces) ..._firstKillIds(trace['excluded']),
      }.toList(),
      'events': {for (final trace in traces) ..._firstKillMap(trace['events'])},
      'deaths': deaths,
      'uncertainOrder':
          traces.where((t) => _firstKillRows(t['deaths']).isNotEmpty).length >
              1 ||
          traces.any((t) => t['uncertainOrder'] == true),
    };
  }

  String _firstKillOrigin(
    Map<String, dynamic> token,
    List<Map<String, dynamic>> tokens,
  ) {
    final visited = <String>{};
    var actor = token;
    while (true) {
      final tag = publicInitiativeSourceTag(actor);
      if (tag.isEmpty || !visited.add(tag)) return '';
      if (!oculumEncounterEnemyIsSummon(actor) &&
          actor['oculumShadowClone'] != true) {
        return tag;
      }
      final owner =
          '${actor['summonerTag'] ?? actor['shadowCloneOwnerTag'] ?? ''}';
      if (owner.isEmpty) return '';
      final source = tokens
          .where(
            (t) =>
                combatTokenMatchesSheet(t, owner) &&
                !masterInitiativeTokenIsTemporary(t),
          )
          .firstOrNull;
      if (source == null || !combatParticipantsShareTeam(actor, source)) {
        return '';
      }
      actor = source;
    }
  }

  Map<String, dynamic> _firstKillRoster(
    List<Map<String, dynamic>> tokens,
    Set<String> fights,
  ) {
    final actors = <String, dynamic>{};
    for (final t in tokens) {
      if (!fights.contains(t['fightInstanceId']) ||
          t['encounterObject'] == true ||
          masterInitiativeTokenIsTemporary(t) ||
          isVentusCoreToken(t) ||
          oculumEncounterEnemyIsSummon(t) ||
          t['oculumShadowClone'] == true ||
          t['side'] == 'enemy') {
        continue;
      }
      final tag = publicInitiativeSourceTag(t);
      if (tag.isEmpty) continue;
      actors[tag] = <String, dynamic>{
        'name': '${t['name'] ?? tag}',
        'team': combatParticipantTeamId(t),
        if (t['initiativeTotal'] != null)
          'initiative': readIntValue(t['initiativeTotal']),
        'fight': t['fightInstanceId'],
      };
    }
    return actors;
  }

  void _firstKillEvidence({
    required Map<String, dynamic> group,
    required List<Map<String, dynamic>> tokens,
    required Map<String, dynamic> helper,
    required FirstKillCategory category,
    required String action,
    required String receipt,
    required int amount,
    Map<String, dynamic>? enemy,
    Map<String, dynamic>? beneficiary,
    String volley = '',
    bool lethal = false,
    bool check = false,
  }) {
    final trace = _firstKillBook(group);
    if (trace == null ||
        receipt.isEmpty ||
        action.isEmpty ||
        amount < 0 ||
        (amount == 0 && !check) ||
        helper['encounterObject'] == true ||
        helper['side'] == 'enemy' ||
        masterInitiativeTokenIsTemporary(helper)) {
      return;
    }
    final fights = _firstKillIds(trace['fights']);
    if (!fights.contains(helper['fightInstanceId'])) return;
    if (enemy != null &&
        (!fights.contains(enemy['fightInstanceId']) ||
            enemy['side'] != 'enemy' ||
            enemy['encounterObject'] == true ||
            masterInitiativeTokenIsTemporary(enemy) ||
            combatParticipantsShareTeam(enemy, helper))) {
      return;
    }
    final tag = _firstKillOrigin(helper, tokens);
    if (tag.isEmpty) return;
    if (beneficiary != null &&
        (!fights.contains(beneficiary['fightInstanceId']) ||
            beneficiary['encounterObject'] == true ||
            !combatParticipantsShareTeam(helper, beneficiary) ||
            _rewardSupportMatchesTag(
              publicInitiativeSourceTag(beneficiary),
              tag,
            ))) {
      return;
    }
    final victim = enemy == null ? '' : publicInitiativeSourceTag(enemy);
    final target = beneficiary == null
        ? ''
        : publicInitiativeSourceTag(beneficiary);
    final deaths = _firstKillRows(trace['deaths']);
    if (deaths.isNotEmpty &&
        !deaths.any(
          (d) =>
              d['enemy'] == victim && d['action'] == action ||
              volley.isNotEmpty && d['volley'] == volley,
        )) {
      return;
    }
    final key = jsonEncode([
      helper['fightInstanceId'],
      tag,
      receipt,
      category.name,
      victim,
      target,
    ]);
    final evidence = trace['events'] as Map;
    if (evidence.containsKey(key)) return;
    evidence[key] = <String, dynamic>{
      'tag': tag,
      'team': combatParticipantTeamId(helper),
      'enemy': victim,
      'target': target,
      'kind': category.name,
      'amount': amount,
      'action': action,
      if (volley.isNotEmpty) 'volley': volley,
      if (lethal) 'lethal': true,
      if (check) 'check': true,
    };
    group[_firstKillTrace] = trace;
    programmaSalvataggio(invalidateCaches: false);
  }

  void _recordFirstKillDeath(Map<String, dynamic> token) {
    if (!_firstKillAuthority ||
        !oculumEncounterEnemyKilled(token) ||
        masterInitiativeTokenIsTemporary(token) ||
        token['encounterObject'] == true ||
        token['friendlyFireDowned'] == true) {
      return;
    }
    final fight = token['fightInstanceId'];
    if (fight is! String || fight.isEmpty) return;
    final enemy = publicInitiativeSourceTag(token);
    if (enemy.isEmpty) return;
    for (final group in masterInitiativeGroups) {
      final trace = _firstKillBook(group);
      if (trace == null || !_firstKillIds(trace['fights']).contains(fight)) {
        continue;
      }
      if (_firstKillIds(
        trace['excluded'],
      ).contains('${token['id'] ?? token['sheetTag']}')) {
        return;
      }
      final tokens = rewardSupportTokens(group);
      if (!tokens.any(
        (t) =>
            t['fightInstanceId'] == fight &&
            publicInitiativeSourceTag(t) == enemy,
      )) {
        return;
      }
      final deaths = _firstKillRows(trace['deaths']);
      if (deaths.any((d) => d['enemy'] == enemy)) return;
      final hit = _firstKillMap(token['eyeMemoryFinalHit']);
      final action = hit['fightInstanceId'] == fight
          ? '${hit['attackId'] ?? ''}'
          : '';
      final evidence = _firstKillMap(trace['events']).values
          .whereType<Map>()
          .where(
            (e) =>
                e['enemy'] == enemy &&
                e['action'] == action &&
                e['lethal'] == true,
          )
          .firstOrNull;
      final volley = '${evidence?['volley'] ?? ''}';
      if (deaths.isNotEmpty &&
          (volley.isEmpty || !deaths.any((d) => d['volley'] == volley))) {
        return;
      }
      final killer = '${evidence?['tag'] ?? ''}';
      final sheet = masterInitiativeSheetIndexForToken(token);
      final grade = token['manualLevelGradeOverride'] == true || sheet < 0
          ? masterInitiativeTokenGrade(token)
          : sheetIntValueAt(sheet, 'grado');
      final actors = _firstKillRoster(tokens, _firstKillIds(trace['fights']));
      deaths.add({
        'enemy': enemy,
        'name': '${token['name'] ?? enemy}',
        'grade': grade.clamp(0, 12),
        'action': action,
        'volley': volley,
        'killer': killer,
        'fight': fight,
        'team': combatParticipantTeamId(token),
        'actors': actors,
      });
      trace['deaths'] = deaths;
      group[_firstKillTrace] = trace;
      programmaSalvataggio(invalidateCaches: false);
      return;
    }
  }
}

// Only this compact decision context survives an automatic close. It is
// indexed by the original settlement, not by the currently selected board.
extension _FirstKillSettlement on _OculumHomePageState {
  Map<String, dynamic>? _firstKillDraft(
    Map<String, dynamic> group,
    List<Map<String, dynamic>> tokens,
    Set<String> participants,
    String settlement,
  ) {
    final trace = _firstKillBook(group);
    if (trace == null) return null;
    final fights = _firstKillIds(trace['fights']);
    if (_firstKillAlreadyGranted(fights)) return null;
    final deaths = _firstKillRows(trace['deaths']);
    final actors = _firstKillRoster(tokens, fights);
    if (deaths.isEmpty) {
      // A late sheet update can mark a token dead without going through
      // the local menu. Never use board order to decide who died first.
      for (final t in tokens) {
        if (!oculumEncounterEnemyKilled(t) ||
            t['encounterObject'] == true ||
            t['friendlyFireDowned'] == true ||
            masterInitiativeTokenIsTemporary(t) ||
            !fights.contains(t['fightInstanceId']) ||
            _firstKillIds(
              trace['excluded'],
            ).contains('${t['id'] ?? t['sheetTag']}')) {
          continue;
        }
        final enemy = publicInitiativeSourceTag(t);
        if (enemy.isEmpty || deaths.any((d) => d['enemy'] == enemy)) continue;
        deaths.add({
          'enemy': enemy,
          'name': '${t['name'] ?? enemy}',
          'grade': masterInitiativeTokenGrade(t).clamp(0, 12),
          'team': combatParticipantTeamId(t),
          'actors': actors,
          'fight': t['fightInstanceId'],
          'unverified': true,
        });
      }
    }
    if (deaths.isEmpty) return null;
    for (final d in deaths) {
      d['actors'] = _firstKillMap(d['actors'])
        ..removeWhere(
          (id, raw) =>
              !participants.contains(id) ||
              raw is! Map ||
              !fights.contains(raw['fight']) ||
              raw['team'] == d['team'],
        );
    }
    if (deaths.every((d) => _firstKillMap(d['actors']).isEmpty)) return null;
    return {
      'campaign': activeCampaignId,
      'settlement': settlement,
      'name': '${group['name'] ?? 'Fight'}',
      'fights': fights.toList(),
      'deaths': deaths,
      'uncertainOrder':
          trace['uncertainOrder'] == true || deaths.first['unverified'] == true,
      'events': _firstKillMap(trace['events']).values.whereType<Map>().toList(),
    };
  }

  bool _firstKillAlreadyGranted(Set<String> fights) {
    for (final g in masterInitiativeGroups) {
      for (final reward
          in (g['rewards'] as List? ?? const []).whereType<Map>()) {
        final paid = reward['firstKill'];
        if (paid is Map &&
            paid['campaign'] == activeCampaignId &&
            _firstKillIds(paid['fights']).any(fights.contains)) {
          return true;
        }
      }
    }
    return false;
  }

  bool _canAttachFirstKill(Map group, Map reward, Map review, Map ticket) {
    if (!_firstKillAuthority ||
        !masterInitiativeGroups.contains(group) ||
        isMasterOnlyDraft(group) ||
        reward['trainingMode'] == true ||
        reward['firstKill'] != null ||
        reward['id'] != review['settlement'] ||
        reward['endedEncounterId'] != group['id'] ||
        review['campaign'] != activeCampaignId ||
        ticket['campaign'] != activeCampaignId ||
        _firstKillAlreadyGranted(_firstKillIds(review['fights']))) {
      return false;
    }
    final members = _firstKillIds(reward['participants']);
    final instances = _firstKillMap(reward['subtraitFightInstanceIds']);
    final selected = _firstKillMap(ticket['instances']);
    final actors = _firstKillIds(ticket['actors']);
    return actors.isNotEmpty &&
        actors.length <= 3 &&
        actors.every(
          (id) =>
              members.contains(id) &&
              selected[id] != null &&
              selected[id] == instances[id],
        );
  }

  void _finalizeFirstKill(
    Map<String, dynamic> group,
    Map<String, dynamic> reward,
    Map<String, dynamic>? review,
    Map<String, dynamic>? ticket,
  ) {
    group.remove(_firstKillTrace);
    if (review == null ||
        !_firstKillAuthority ||
        review['campaign'] != activeCampaignId) {
      return;
    }
    if (ticket != null && _canAttachFirstKill(group, reward, review, ticket)) {
      reward['firstKill'] = ticket;
      return;
    }
    final queue = _firstKillMap(group[_firstKillReviews]);
    queue['${reward['id']}'] = review;
    group[_firstKillReviews] = queue;
    aggiungiLog(
      '[PRIMA MORTE] ${review['name']} · il Master può verificare il premio dalla turnistica.',
    );
  }

  Iterable<Widget> _firstKillReviewButtons(String groupId) sync* {
    if (!_firstKillAuthority) return;
    final group = masterParticipantGroup(groupId);
    if (group == null || isMasterOnlyDraft(group)) return;
    final pending = _firstKillMap(group[_firstKillReviews]);
    for (final entry in pending.entries) {
      final review = _firstKillMap(entry.value);
      if (review['campaign'] != activeCampaignId ||
          _firstKillAlreadyGranted(_firstKillIds(review['fights']))) {
        continue;
      }
      final reward = (group['rewards'] as List? ?? const [])
          .whereType<Map>()
          .where((r) => r['id'] == entry.key)
          .firstOrNull;
      if (reward == null ||
          reward['firstKill'] != null ||
          reward['trainingMode'] == true) {
        continue;
      }
      yield OutlinedButton.icon(
        icon: const Icon(Icons.workspace_premium_outlined),
        label: Text('Prima morte · ${review['name']}'),
        onPressed: () async {
          final before = jsonEncode(review);
          final ticket = await _showFirstKillReview(review);
          if (!mounted ||
              ticket == null ||
              !_canAttachFirstKill(group, reward, review, ticket)) {
            return;
          }
          final current = _firstKillMap(group[_firstKillReviews]);
          if (jsonEncode(current[entry.key]) != before ||
              !(group['rewards'] as List? ?? const []).contains(reward)) {
            return;
          }
          reward['firstKill'] = ticket;
          current.remove(entry.key);
          group[_firstKillReviews] = current;
          // Only the supplement arrived. Do not repeat end-of-Fight cleanup
          // when the next battle is already underway on this board.
          for (var i = 0; i < schedePersonaggio.length; i++) {
            if (schedePersonaggio[i]['realtimeSharedSheet'] == true) continue;
            final tag = sheetTagAt(i);
            if (_firstKillIds(reward['participants']).contains(tag)) {
              _queueFirstKill(reward, i, tag);
            }
          }
          claimQueuedEncounterRewards();
          sendRealtimeInitiativeSnapshot(includeStaffSheets: false);
          programmaSalvataggio();
          setState(() {});
        },
      );
    }
  }

  Future<Map<String, dynamic>?> _showFirstKillReview(
    Map<String, dynamic> review,
  ) async {
    if (!_firstKillAuthority || review['campaign'] != activeCampaignId) {
      return null;
    }
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _FirstKillDialog(review),
    );
  }
}
