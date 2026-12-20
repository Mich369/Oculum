part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member

typedef _FightTeam = ({String id, String name, Color color});

extension _OculumFightTeams on _OculumHomePageState {
  String normalizedFightTeamName(String value) =>
      cleanUiText(value).trim().replaceAll(RegExp(r'\s+'), ' ');

  Iterable<Map> _fightTeamRecords(Map<String, dynamic>? group) {
    final records = group?['fightTeams'];
    return records is List ? records.whereType<Map>() : const [];
  }

  List<_FightTeam> _fightTeamsFrom(Map<String, dynamic>? group) {
    final teams = <String, _FightTeam>{
      'ally': (
        id: 'ally',
        name: t('Alleati', 'Allies'),
        color: Colors.greenAccent,
      ),
      'enemy': (
        id: 'enemy',
        name: t('Nemici', 'Enemies'),
        color: Colors.redAccent,
      ),
      'neutral': (
        id: 'neutral',
        name: t('Neutrali', 'Neutrals'),
        color: Colors.orangeAccent,
      ),
    };
    for (final record in _fightTeamRecords(group)) {
      final id = '${record['id'] ?? ''}';
      final name = '${record['name'] ?? ''}'.trim();
      final color = readIntValue(record['colorArgb']);
      if ((teams.containsKey(id) || id.startsWith('team:')) &&
          name.isNotEmpty &&
          color >= 0xFF000000 &&
          color <= 0xFFFFFFFF) {
        teams[id] = (id: id, name: name, color: Color(color));
      }
    }
    return teams.values.toList(growable: false);
  }

  List<_FightTeam> fightTeams(String encounterId) =>
      _fightTeamsFrom(masterParticipantGroup(encounterId));

  // Resolve only against this encounter, even if a private local fight
  // happens to have the same ID as the received one.
  String Function(Map) _fightTeamLabel(Map<String, dynamic> group) {
    final names = {
      for (final team in _fightTeamsFrom(group)) team.id: team.name,
    };
    final configured = {
      for (final record in _fightTeamRecords(group))
        if ('${record['name'] ?? ''}'.trim().isNotEmpty &&
            readIntValue(record['colorArgb']) >= 0xFF000000 &&
            readIntValue(record['colorArgb']) <= 0xFFFFFFFF)
          record['id'],
    };
    return (token) {
      final id = combatParticipantTeamId(token);
      final cached = '${token['teamName'] ?? ''}'.trim();
      if (configured.contains(id) && names.containsKey(id)) return names[id]!;
      return cached.isNotEmpty ? cached : (names[id] ?? id);
    };
  }

  bool canManageFightTeams(String encounterId) =>
      canUseFightCreator &&
      referenceUsesLocalTurnState &&
      encounterId.isNotEmpty &&
      masterParticipantGroup(encounterId) != null;

  Map<String, Object> fightTeamTokenFields(
    Map<String, dynamic> group,
    Map token,
  ) {
    final id = combatParticipantTeamId(token);
    final assigned = '${token['fightTeamId'] ?? ''}'.isNotEmpty;
    final record = _fightTeamRecords(
      group,
    ).where((entry) => entry['id'] == id).lastOrNull;
    if (!assigned && record == null) return const {};
    final team = _fightTeamsFrom(
      group,
    ).where((value) => value.id == id).firstOrNull;
    if (team == null) return const {};
    final keepColor = !assigned && record?['keepTokenColors'] == true;
    final original = readIntValue(token['colorArgb']);
    return {
      if (assigned) 'fightTeamId': id,
      'teamName': team.name,
      if (!keepColor || original != 0)
        'fightTeamColorArgb': keepColor ? original : team.color.toARGB32(),
    };
  }

  void refreshFightTeamToken(
    Map<String, dynamic> group,
    Map<String, dynamic> token,
  ) {
    token
      ..remove('fightTeamColorArgb')
      ..remove('teamName')
      ..addAll(fightTeamTokenFields(group, token));
  }

  bool saveFightTeam(
    String encounterId, {
    String? teamId,
    required String name,
    required Color color,
    required String expectedFightId,
  }) {
    if (!canManageFightTeams(encounterId) ||
        masterParticipantFightId(encounterId) != expectedFightId) {
      return false;
    }
    final group = masterParticipantGroup(encounterId)!;
    final label = normalizedFightTeamName(name);
    final argb = color.toARGB32();
    if (label.isEmpty ||
        label.characters.length > 40 ||
        (argb >>> 24) != 0xFF) {
      return false;
    }
    final teams = _fightTeamsFrom(group);
    if (teamId != null && !teams.any((team) => team.id == teamId)) return false;
    if (teams.any(
      (team) =>
          team.id != teamId &&
          (normalizedFightTeamName(team.name).toLowerCase() ==
                  label.toLowerCase() ||
              team.color.toARGB32() == argb),
    )) {
      return false;
    }
    final id =
        teamId ??
        'team:${DateTime.now().microsecondsSinceEpoch}:${Random.secure().nextInt(1 << 31)}';
    // Merely naming an unconfigured side must not recolour its tokens.
    final previous = _fightTeamRecords(
      group,
    ).where((entry) => entry['id'] == id).lastOrNull;
    final keepTokenColors =
        (previous == null || previous['keepTokenColors'] == true) &&
        teams.any((team) => team.id == id && team.color.toARGB32() == argb);
    setState(() {
      group['fightTeams'] = [
        for (final record in _fightTeamRecords(group))
          if (record['id'] != id) record,
        {
          ...?previous,
          'id': id,
          'name': label,
          'colorArgb': argb,
          if (keepTokenColors || previous?['keepTokenColors'] == true)
            'keepTokenColors': keepTokenColors,
        },
      ];
      for (final token in masterParticipantTokens(encounterId)) {
        if (combatParticipantTeamId(token) == id) {
          refreshFightTeamToken(group, token);
        }
      }
    });
    saveMasterParticipantChange(encounterId);
    return true;
  }

  bool assignFightTeam(
    String encounterId,
    String tokenId,
    String teamId, {
    required String expectedFightId,
  }) {
    if (!canManageFightTeams(encounterId) ||
        masterParticipantFightId(encounterId) != expectedFightId) {
      return false;
    }
    final group = masterParticipantGroup(encounterId)!;
    if (!_fightTeamsFrom(group).any((team) => team.id == teamId)) return false;
    final tokens = masterParticipantTokens(encounterId);
    final token = tokens
        .where((item) => '${item['id'] ?? item['sheetTag']}' == tokenId)
        .firstOrNull;
    if (token == null || masterInitiativeTokenIsTemporary(token)) return false;
    if (!_allowVentusLiveSide(tokens, teamId, token: token)) return false;
    setState(() {
      for (final member in tokens) {
        if (!identical(member, token) && member['sourceTokenId'] != tokenId) {
          continue;
        }
        member['fightTeamId'] = teamId;
        refreshFightTeamToken(group, member);
      }
    });
    saveMasterParticipantChange(encounterId);
    return true;
  }

  Map<String, dynamic> fightTokenAffiliations(Map<String, dynamic> token) {
    final tag = publicInitiativeSourceTag(token);
    final index = localSheetIndexForOculumTag(tag);
    final shared = realtimeSharedSheets.reversed
        .where((record) => oculumSameSheetIdentity(record['sheetId'], tag))
        .firstOrNull?['sheet'];
    final sheet = index >= 0 ? schedePersonaggio[index] : shared;
    if (sheet is! Map) return const {};
    final planar = sheet['planarRuntime'];
    return {
      'fightChaos': planar is Map && planar['identityFateChaos'] == 'Chaos',
      'fightCelestial': oculumCelestialAllegiance(sheet),
    };
  }
}
