part of '../../main.dart';

// The Master publishes only a confirmed entitlement on a completed encounter.
// The rolls, selections and private receipts never go into the snapshot.
String _firstKillId(String campaign, String fight, String tag) =>
    'firstKill:${jsonEncode([campaign, fight, tag])}';

Map<String, dynamic> _firstKillMap(Object? value) => value is Map
    ? {
        for (final e in value.entries)
          if (e.key is String) e.key as String: e.value,
      }
    : {};

extension _FirstKillOwner on _OculumHomePageState {
  Map<String, dynamic>? get _firstKillOwner {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return null;
    }
    final sheet = schedePersonaggio[schedaCorrente];
    return sheet['realtimeSharedSheet'] == true ? null : sheet;
  }

  /// Called once per committed subtrait roll, after rerolls. EXP gained
  /// from the roll can be zero. Multiple targets do not multiply its uses.
  void _recordFirstKillRoll(Map battle, String trait, String receipt) {
    final sheet = _firstKillOwner;
    final fight = '${battle['fightInstanceId'] ?? ''}';
    final tag = '${battle['ownerTag'] ?? ''}';
    if (sheet == null ||
        trait.isEmpty ||
        receipt.isEmpty ||
        fight.isEmpty ||
        fight.startsWith('legacy:') ||
        tag.isEmpty ||
        tag != sheetTagAt(schedaCorrente) ||
        permissionCampaignId.isEmpty ||
        currentCombatSubtraitExperienceContext()?['fightInstanceId'] != fight) {
      return;
    }
    final current = referenceTurnEncounter();
    if (current['trainingMode'] == true || isMasterOnlyDraft(current)) return;
    final key = _firstKillId(permissionCampaignId, fight, tag);
    if ((sheet['firstKillPending'] as Map?)?.containsKey(key) == true ||
        (sheet['claimedEncounterRewardIds'] as List? ?? const []).contains(
          key,
        )) {
      return;
    }
    final raw = sheet['firstKillRolls'];
    final byFight = raw is Map<String, dynamic> ? raw : _firstKillMap(raw);
    final currentRolls = byFight[key];
    final rolls = currentRolls is Map<String, dynamic>
        ? currentRolls
        : _firstKillMap(currentRolls);
    if (rolls.containsKey(receipt)) return;
    rolls[receipt] = trait;
    byFight[key] = rolls;
    sheet['firstKillRolls'] = byFight;
    programmaSalvataggio(invalidateCaches: false);
  }

  // This runs BEFORE the ordinary settlement dedupe. The Master can confirm
  // a first kill after the ordinary packet has already been paid.
  void _queueFirstKill(
    Map reward,
    int index,
    String tag, {
    String? campaignId,
  }) {
    final ticket = reward['firstKill'];
    final instances = reward['subtraitFightInstanceIds'];
    final source = campaignId ?? activeCampaignId;
    if (ticket is! Map ||
        ticket['version'] != 1 ||
        ticket['campaign'] != source ||
        source.isEmpty ||
        activeCampaignId.isEmpty ||
        tag.isEmpty ||
        ticket['death'] is! String ||
        (ticket['death'] as String).trim().isEmpty ||
        instances is! Map ||
        ticket['actors'] is! List ||
        ticket['grade'] is! int ||
        ticket['grade'] < 0 ||
        ticket['grade'] > 12 ||
        reward['trainingMode'] == true ||
        isMasterOnlyDraft(reward)) {
      return;
    }
    final actors = ticket['actors'] as List;
    final party = reward['participants'];
    if (actors.isEmpty ||
        actors.length > 3 ||
        actors.toSet().length != actors.length ||
        party is! List ||
        ticket['instances'] is! Map ||
        !actors.every(
          (a) =>
              a is String &&
              a.isNotEmpty &&
              party.contains(a) &&
              instances[a] is String &&
              instances[a].isNotEmpty &&
              ticket['instances'][a] == instances[a],
        )) {
      return;
    }
    final fight = instances[tag];
    if (fight is! String ||
        fight.isEmpty ||
        fight.startsWith('legacy:') ||
        !party.contains(tag)) {
      return;
    }
    final sheet = schedePersonaggio[index];
    if (sheet['realtimeSharedSheet'] == true) return;
    final key = _firstKillId(source, fight, tag);
    if (!actors.contains(tag)) {
      if (sheet['firstKillRolls'] is Map &&
          sheet['firstKillRolls'].containsKey(key)) {
        final left = _firstKillMap(sheet['firstKillRolls'])..remove(key);
        if (left.isEmpty) {
          sheet.remove('firstKillRolls');
        } else {
          sheet['firstKillRolls'] = left;
        }
      }
      return;
    }
    final pending = _firstKillMap(sheet['firstKillPending']);
    if (pending.containsKey(key) ||
        (sheet['claimedEncounterRewardIds'] as List? ?? const []).contains(
          key,
        )) {
      return;
    }
    final byFight = _firstKillMap(sheet['firstKillRolls']);
    final uses = <String, int>{};
    for (final trait in _firstKillMap(
      byFight.remove(key),
    ).values.whereType<String>()) {
      if (trait.isNotEmpty) uses[trait] = (uses[trait] ?? 0) + 1;
    }
    pending[key] = {
      'campaign': source,
      'localCampaign': activeCampaignId,
      'fight': fight,
      'tag': tag,
      'grade': ticket['grade'],
      'death': ticket['death'],
      'uses': uses,
      'name': '${reward['name'] ?? ''}',
    };
    sheet['firstKillPending'] = pending;
    if (byFight.isEmpty) {
      sheet.remove('firstKillRolls');
    } else {
      sheet['firstKillRolls'] = byFight;
    }
    if (index == schedaCorrente) {
      if (_distribution(pending[key]).review == FirstKillReview.subtraitTie) {
        aggiungiLog(
          '[PRIMA MORTE] Parità fra i sottotratti. Scegli come distribuire il premio in Esperienza e progressione.',
        );
      }
      experienceRevision.value++;
    }
  }

  bool _validFirstKillClaim(String key, Map row) =>
      row['localCampaign'] == activeCampaignId &&
      activeCampaignId.isNotEmpty &&
      row['tag'] == sheetTagAt(schedaCorrente) &&
      row['grade'] is int &&
      row['grade'] >= 0 &&
      row['grade'] <= 12 &&
      row['death'] is String &&
      row['death'].isNotEmpty &&
      row['campaign'] is String &&
      row['campaign'].isNotEmpty &&
      row['fight'] is String &&
      row['fight'].isNotEmpty &&
      key == _firstKillId(row['campaign'], row['fight'], row['tag']);

  Map<String, int> _firstKillUses(Map row) => {
    for (final entry in _firstKillMap(row['uses']).entries)
      if (entry.value is int && entry.value > 0) entry.key: entry.value as int,
  };

  List<String> _firstKillChoices(Map row) => row['choices'] is List
      ? (row['choices'] as List).whereType<String>().toList()
      : [];

  FirstKillDistribution _distribution(Map row) => oculumFirstKillDistribution(
    grade: row['grade'],
    uses: row['uses'] is Map && _firstKillUses(row).length == row['uses'].length
        ? _firstKillUses(row)
        : null,
    preferences: _firstKillChoices(row),
  );

  // Called under _processingEncounterRewards, just like ordinary XP. Resolve
  // each recipient independently. Never alter lifetime use counts or multiply
  // the award by the regular settlement bonus or by Chained Fate.
  void _claimFirstKills() {
    final sheet = _firstKillOwner;
    if (sheet == null || sheet['firstKillPending'] is! Map) return;
    final pending = _firstKillMap(sheet['firstKillPending']);
    final claimed = (sheet['claimedEncounterRewardIds'] as List? ?? const [])
        .map((id) => '$id')
        .toSet();
    final stats = {for (final stat in hiddenEyeStats) stat.id: stat};
    for (final key in pending.keys.toList()) {
      final row = _firstKillMap(pending[key]);
      if (!_validFirstKillClaim(key, row)) continue;
      if (claimed.contains(key) || characterProgressionReceiptRecorded(key)) {
        pending.remove(key);
        claimed.add(key);
        continue;
      }
      final distribution = _distribution(row);
      if (distribution.review != null ||
          !distribution.subtraits.keys.every(stats.containsKey)) {
        continue;
      }
      final experience = oculumFirstKillExperience(row['grade']);
      final message = applicaEsperienzaFlat(
        experience,
        motivo: 'Prima morte nemica · ${row['name']}',
        applyChainedFate: false,
        progressionReceiptId: key,
      );
      final lines = <String>[];
      for (final entry in distribution.subtraits.entries) {
        final stat = stats[entry.key]!;
        oculusSubtraitMasteryApplyGain(stat, entry.value);
        notifyHiddenEyeStatChanged(stat);
        lines.add('${stat.nome} +${entry.value}');
      }
      claimed.add(key);
      pending.remove(key);
      aggiungiLog([message, ...lines].join(' · '));
    }
    if (pending.length == (sheet['firstKillPending'] as Map).length) return;
    if (pending.isEmpty) {
      sheet.remove('firstKillPending');
    } else {
      sheet['firstKillPending'] = pending;
    }
    sheet['claimedEncounterRewardIds'] = claimed.toList();
    experienceRevision.value++;
    programmaSalvataggio();
  }

  Widget _firstKillOwnerPanel() => ValueListenableBuilder<int>(
    valueListenable: experienceRevision,
    builder: (context, _, child) {
      final sheet = _firstKillOwner;
      final pending = _firstKillMap(sheet?['firstKillPending']);
      if (sheet == null || pending.isEmpty) return const SizedBox.shrink();
      final stats = {for (final stat in hiddenEyeStats) stat.id: stat.nome};
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final key in pending.keys)
            if (_validFirstKillClaim(key, _firstKillMap(pending[key])))
              _firstKillChoicePanel(key, _firstKillMap(pending[key]), stats),
        ],
      );
    },
  );

  Widget _firstKillChoicePanel(
    String key,
    Map row,
    Map<String, String> labels,
  ) {
    final distribution = _distribution(row);
    final uses = _firstKillUses(row);
    final tied = distribution.tiedTraits;
    final grade = row['grade'] as int;
    final choices = _firstKillChoices(row);
    final chosen = choices.where(tied.contains).toSet();
    void change(List<String> value) {
      final sheet = _firstKillOwner;
      final pending = _firstKillMap(sheet?['firstKillPending']);
      if (sheet == null ||
          !_validFirstKillClaim(key, row) ||
          jsonEncode(pending[key]) != jsonEncode(row)) {
        return;
      }
      pending[key] = {...row, 'choices': value};
      sheet['firstKillPending'] = pending;
      claimQueuedEncounterRewards();
      experienceRevision.value++;
      programmaSalvataggio();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Prima morte nemica · ${row['name']}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              '+${oculumFirstKillExperience(grade)} EXP · ${oculumFirstKillPool(grade)} EXP sottotratti',
            ),
            if (tied.isNotEmpty) ...[
              Text(
                'Parità di utilizzi. Scegli ${distribution.places} per +${distribution.amount} EXP ciascuno.',
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final id in tied)
                    FilterChip(
                      label: Text('${labels[id] ?? id} ×${uses[id]}'),
                      selected: chosen.contains(id),
                      onSelected: (on) => change(
                        on ? [...choices, id] : (choices.toList()..remove(id)),
                      ),
                    ),
                ],
              ),
              if (choices.isNotEmpty)
                TextButton(
                  onPressed: () => change([]),
                  child: const Text('Azzera scelte'),
                ),
            ] else if (distribution.review != null ||
                !uses.keys.every(labels.containsKey))
              const Text(
                'Dati dei sottotratti incompleti. Il premio resta in attesa.',
              )
            else
              FilledButton(
                onPressed: claimQueuedEncounterRewards,
                child: const Text('Ritira premio'),
              ),
          ],
        ),
      ),
    );
  }
}
