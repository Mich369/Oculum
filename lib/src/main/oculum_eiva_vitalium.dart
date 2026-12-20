part of '../../main.dart';

// Transient, owner-scoped presentation data. Never retain these cues in a
// sheet, turn, reward ledger, combat request or snapshot.
final _vitaliumCues = Expando<List<_VitaliumCue>>();

class _VitaliumCue {
  _VitaliumCue(
    this.anchor,
    this.tag,
    this.instance,
    this.id,
    this.after,
    this.amount,
  );
  final _EivaAnchor anchor;
  final String tag, instance, id;
  final int after, amount;
  final created = DateTime.now();
}

extension _EivaVitalium on _OculumHomePageState {
  String? _visibleVitaliumActor(_EivaAnchor a, String tag, {String? localTag}) {
    final group = _eivaGroup(a.encounter);
    if (group == null || campaignHasForgottenCharacter(tag)) return null;
    final token = _eivaTokens(group)
        .where(
          (t) =>
              oculumSameSheetIdentity(onlineCombatTokenTag(t), tag) &&
              !masterInitiativeTokenIsTemporary(t),
        )
        .singleOrNull;
    if (token == null ||
        (localTag != null &&
            !oculumSameSheetIdentity(
              token['sheetTag'] ?? token['id'],
              localTag,
            ))) {
      return null;
    }
    return _vitaliumInstance(a, token);
  }

  String? _vitaliumInstance(_EivaAnchor a, Map token) {
    if (token['outsideFight'] == true ||
        token['hidden'] == true ||
        token['visible'] == false ||
        token['forgottenByBalena'] == true ||
        const {'dead', 'expired', 'fled'}.contains(token['status'])) {
      return null;
    }
    final instance = token['fightInstanceId'] ?? a.instance;
    return instance is String && instance.isNotEmpty ? instance : null;
  }

  void _rememberVitalium(_VitaliumCue cue) {
    final cues = _vitaliumCues[this] ??= [];
    if (cues.any(
      (v) => v.id == cue.id && oculumSameSheetIdentity(v.tag, cue.tag),
    )) {
      return;
    }
    cues.removeWhere((v) => v.anchor != cue.anchor);
    if (cues.length >= 32) cues.removeAt(0);
    cues.add(cue);
    if (_eivaRoute != null) _eivaRevision.value++;
  }

  // Called synchronously after requestUtilitySpend has committed exactly one
  // cost, before the original debounced staff update. No inferred HP changes.
  void _showPaidVitalium(String tag, int before, int after) {
    final spend = pendingOnlineCombatTurnResourceSpends.lastOrNull;
    final id = spend?['id'];
    final a = _eivaAnchor(onlineCombatEncounterId);
    if (before <= 0 ||
        after <= before ||
        id is! String ||
        id.isEmpty ||
        a == null ||
        spend?['sheetTag'] != tag ||
        spend?['encounterId'] != a.encounter ||
        !oculumSameSheetIdentity(tag, a.owner)) {
      return;
    }
    final instance = _visibleVitaliumActor(a, tag);
    if (instance == null) return;
    _rememberVitalium(
      _VitaliumCue(
        a,
        tag,
        instance,
        _inkDigest([id, a.encounter, instance]),
        after,
        after - before,
      ),
    );
  }

  // The 500 ms private sheet debounce can coalesce consecutive uses. Keep
  // the exact contiguous suffix ending at the HP of this particular transfer.
  void _attachVitaliumCues(Map<String, dynamic> wire, String tag) {
    final cues = _vitaliumCues[this];
    if (cues == null || !_shareCurrentFightVitals) return;
    final a = _eivaAnchor(onlineCombatEncounterId);
    if (a == null || a.local || !oculumSameSheetIdentity(tag, a.owner)) return;
    final instance = _visibleVitaliumActor(a, tag);
    if (instance == null) return;
    final rows = <Map<String, dynamic>>[];
    var hp = readIntValue(wire['currentHp']);
    for (final cue in cues.reversed) {
      if (cue.anchor != a ||
          cue.instance != instance ||
          !oculumSameSheetIdentity(tag, cue.tag)) {
        continue;
      }
      if (cue.after != hp ||
          DateTime.now().difference(cue.created) >
              const Duration(seconds: 15)) {
        break;
      }
      rows.add({'id': cue.id, 'amount': cue.amount});
      hp -= cue.amount;
      if (rows.length >= 4) break;
    }
    if (rows.isNotEmpty) {
      wire[oculumVitaliumCueField] = {
        'encounter': a.encounter,
        'instance': instance,
        'latestFirst': rows,
      };
    }
  }

  // An accepted private update must corroborate the receipt. An ordinary HP
  // edit, a replay, a stale roster, a changed identity or a public token never
  // implies that an item was used. No gameplay action originates here.
  void _acceptVitaliumCues(
    Object? raw,
    Map packet,
    Map previous,
    Map sheet,
    String tag,
  ) {
    if (raw is! Map ||
        !realtimeIsMasterRole ||
        realtimeService?.isConnected != true ||
        packet['authenticatedRole'] != packet['senderRole'] ||
        !const {'player', 'coMaster'}.contains(packet['senderRole']) ||
        !const {
          'master_coMaster',
          'master',
        }.contains(packet['targetAudience']) ||
        '${packet['authenticatedUserId'] ?? ''}'.isEmpty ||
        !oculumSameSheetIdentity(packet['ownerTag'], tag) ||
        !oculumSameSheetIdentity(sheet['sheetTag'], tag) ||
        !oculumSameSheetIdentity(previous['realtimeSourceSheetTag'], tag) ||
        previous['realtimeRestrictedByMaster'] == true ||
        (packet['authenticatedSheetId'] != null &&
            !oculumSameSheetIdentity(packet['authenticatedSheetId'], tag)) ||
        sheet['realtimeRestrictedByMaster'] == true) {
      return;
    }
    final a = _eivaAnchor(selectedMasterInitiativeGroupId);
    if (a == null || !a.local || !a.master || raw['encounter'] != a.encounter) {
      return;
    }
    final instance = _visibleVitaliumActor(
      a,
      tag,
      localTag: '${previous['sheetTag']}',
    );
    final rows = raw['latestFirst'];
    if (instance == null ||
        raw['instance'] != instance ||
        rows is! List ||
        rows.isEmpty ||
        rows.length > 4) {
      return;
    }
    final before = readIntValue(previous['currentHp']);
    var hp = readIntValue(sheet['currentHp']);
    if (before <= 0 || hp <= before || hp > 100000000) return;
    final pending = <_VitaliumCue>[];
    for (final row in rows) {
      if (row is! Map) return;
      final id = row['id'], amount = row['amount'];
      if (id is! String ||
          id.length != 44 ||
          pending.any((v) => v.id == id) ||
          amount is! int ||
          amount <= 0 ||
          amount > hp - before) {
        return;
      }
      pending.add(_VitaliumCue(a, tag, instance, id, hp, amount));
      hp -= amount;
      if (hp == before) {
        for (final cue in pending.reversed) {
          _rememberVitalium(cue);
        }
        return;
      }
    }
  }

  Iterable<eiva_event.FightBeat> _vitaliumBeats(
    _EivaAnchor a,
    Map<String, Map<String, dynamic>> tokens,
  ) sync* {
    for (final cue in _vitaliumCues[this] ?? const <_VitaliumCue>[]) {
      if (cue.anchor != a) continue;
      final tag = tokens.containsKey(cue.tag)
          ? cue.tag
          : tokens.keys
                .where((key) => oculumSameSheetIdentity(key, cue.tag))
                .singleOrNull;
      if (tag == null ||
          _vitaliumInstance(a, tokens[tag]!) != cue.instance ||
          campaignHasForgottenCharacter(tag) ||
          masterInitiativeTokenIsTemporary(tokens[tag]!)) {
        continue;
      }
      yield eiva_event.FightBeat(
        id: 'vitalium:${cue.id}',
        from: tag,
        to: tag,
        kind: eiva_event.Strike.heal,
        contact: eiva_event.Contact.effect,
        element: 'cura',
        skill: 'Vitalium',
        healed: cue.amount,
      );
    }
  }
}
