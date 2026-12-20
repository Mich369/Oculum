part of '../../main.dart';

/// The Fight is a projection of the existing escape contest. A notice never
/// grants a new action and a player's screen must not disclose a hidden tag.
extension _EivaEscape on _OculumHomePageState {
  // The sheet can be in a different encounter from the one selected on the
  // board. Never project names or decisions from the selected board here.
  Map<String, dynamic>? _escapeParticipant(String tag, [Map? group]) {
    final raw = (group ?? referenceTurnEncounter())['tokens'];
    if (tag.isEmpty || raw is! List) return null;
    for (final item in raw.whereType<Map>()) {
      final token = item is Map<String, dynamic>
          ? item
          : Map<String, dynamic>.from(item);
      if (onlineCombatTokenTag(token) == tag) return token;
    }
    return null;
  }

  Record _escapePanelScope() => (
    realtimeService,
    realtimeService?.roomSessionId,
    realtimeService?.isConnected,
    OculumAuthService.instance.state.userId,
    realtimeLocalRole(),
    activeCampaignId,
    permissionScope,
    onlineCombatEncounterId,
    referenceTurnEncounter()['fightInstanceId'],
    sheetTagAt(schedaCorrente),
    _escapeParticipant(sheetTagAt(schedaCorrente))?['fightInstanceId'],
  );

  bool _pendingEscape(Map<String, dynamic> record) {
    if (record['kind'] != 'escape' ||
        record['status'] != 'pending' ||
        record['closedForFightRestart'] == true ||
        record['scope'] != permissionScope ||
        record['encounterId'] != onlineCombatEncounterId) {
      return false;
    }
    if (realtimeService?.isConnected != true) {
      return escapeRequestIsCurrent(record);
    }
    final group = referenceTurnEncounter();
    final source = _escapeParticipant('${record['sourceTag']}', group);
    if (group['combatEnded'] == true ||
        group['fightStarted'] == false ||
        source == null ||
        source['outsideFight'] == true ||
        const {'dead', 'expired', 'fled'}.contains(source['status'])) {
      return false;
    }
    final actual =
        '${source['fightInstanceId'] ?? group['fightInstanceId'] ?? ''}';
    final expected = '${record['fightInstanceId'] ?? ''}';
    return expected.isEmpty || expected == actual;
  }

  bool _canSeeEscape(Map<String, dynamic> record, String owner) {
    if (realtimeService?.isConnected != true) {
      final source = _escapeParticipant('${record['sourceTag']}');
      return source != null &&
          source['outsideFight'] != true &&
          !const {'dead', 'expired', 'fled'}.contains(source['status']);
    }
    if (escapeAuthority || record['sourceTag'] == owner) return true;
    final observer = _escapeParticipant(owner);
    if (observer == null ||
        observer['outsideFight'] == true ||
        const {'dead', 'expired', 'fled'}.contains(observer['status'])) {
      return false;
    }
    return record['passengerTag'] == owner &&
            record['flightPassengerAuthorized'] == true ||
        record['noticed'] is Map && record['noticed'][owner] == true;
  }

  bool _owesEscapeAnswer(Map<String, dynamic> record, String owner) {
    if (!_pendingEscape(record) || !_canSeeEscape(record, owner)) return false;
    if (escapeAuthority) return true;
    if (_escapeFlightUnverified(record)) {
      return record['sourceTag'] == owner &&
          readIntValue(record['noticeRevision']) > 0;
    }
    return record['noticed'] is Map &&
        record['noticed'][owner] == true &&
        (record['answers'] is! Map || !record['answers'].containsKey(owner));
  }

  String _publicEscapeName(Object? key) {
    if (key is! String || key.isEmpty) return '???';
    final token = _escapeParticipant(key);
    if (token == null || token['visible'] == false || token['hidden'] == true) {
      return '???';
    }
    if (token['forgottenByBalena'] == true ||
        campaignHasForgottenCharacter(key)) {
      return oculumForgottenCharacterName;
    }
    final name = '${token['name'] ?? ''}'.trim();
    return name.isEmpty || name == key ? '???' : name;
  }

  Widget _escapeHeading(Map<String, dynamic> record) {
    final paired = record['passengerTag'] is String;
    final carrier = _publicEscapeName(record['sourceTag']);
    final passenger = paired ? _publicEscapeName(record['passengerTag']) : null;
    final natural = record['natural'];
    final total = record['total'];
    final bonus = natural is int && total is int ? total - natural : null;
    final detail = record['stealth'] == true
        ? t('Velo', 'Veil')
        : t('Riflessi', 'Reflexes');
    const ink = Color(0xff9aebd8);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3, right: 10),
          child: Icon(
            paired ? Icons.flight_takeoff : Icons.directions_run,
            size: 23,
            color: ink,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                paired
                    ? t('FUGA IN VOLO', 'FLYING ESCAPE')
                    : t('FUGA', 'ESCAPE'),
                style: const TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              Text(
                passenger == null
                    ? carrier
                    : t('$carrier con $passenger', '$carrier with $passenger'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xfffbefd6),
                ),
              ),
              Text(
                t('Movimento + $detail', 'Movement + $detail'),
                style: const TextStyle(color: Color(0xffbdd5da), fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                total is num ? '$total' : '–',
                style: const TextStyle(
                  fontSize: 24,
                  color: Color(0xfff1cf84),
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (bonus != null)
                Text(
                  '$natural ${bonus < 0 ? '−' : '+'} ${bonus.abs()}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xffc7dadc),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _escapeAnswer(Object? tag, Map answer) {
    final actor = _publicEscapeName(tag);
    final kind = answer['answer'] ?? answer['kind'];
    final total = answer['total'];
    final bonus = answer['bonus'];
    final action = switch (kind) {
      'pass' => t('Passa', 'Pass'),
      'block' => t('Blocco', 'Block') + (total is num ? ' $total' : ''),
      'help' => t('Aiuto', 'Help') + (bonus is num ? ' +$bonus' : ''),
      'attack' => t('Intercettazione', 'Interception'),
      _ => t('Risposta ricevuta', 'Answered'),
    };
    return '$actor · $action';
  }
}
