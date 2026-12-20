/// Local, read-only diagnosis. Never retain tags, sheet names or images after
/// the check, and never write "repairs" into the campaign or its turn order.
class OculumCampaignReferences {
  const OculumCampaignReferences._(
    this.otherCampaign,
    this.notHere,
    this.placements,
    this.folders,
    this.groups,
  );

  final int otherCampaign;
  final int notHere;
  final int placements;
  final int folders;
  final List<({int number, int other, int unknown})> groups;

  bool get hasWarnings => otherCampaign + notHere + placements + folders > 0;

  static final _spaces = RegExp(r'\s+');
  static String _key(Object? raw) =>
      raw is String ? raw.replaceAll(_spaces, '').toUpperCase() : '';

  static Iterable<String> _identities(Object? sheets) sync* {
    if (sheets is! Iterable) return;
    for (final sheet in sheets.whereType<Map>()) {
      for (final field in const ['sheetTag', 'id', 'realtimeSourceSheetTag']) {
        final tag = _key(sheet[field]);
        if (tag.isNotEmpty) yield tag;
      }
    }
  }

  static OculumCampaignReferences check({
    required String activeId,
    required Iterable<Map> campaigns,
    required Iterable<Map> currentSheets,
    required Iterable<Map> turnGroups,
    required String selectedId,
    required Iterable<Map> liveTokens,
    required Iterable<Map> folders,
    required Map placements,
    String? owner,
  }) {
    final local = _identities(currentSheets).toSet();
    final pending = <int, Set<String>>{};
    final tags = <String>{};
    void inspect(int number, Iterable tokens) {
      final missing = <String>{};
      for (final token in tokens.whereType<Map>()) {
        // A temporary action or an encounter object needs no local sheet.
        if (token['temporaryTurn'] == true ||
            token['duplicateAction'] == true ||
            token['forgottenByBalena'] == true ||
            token['encounterObject'] == true ||
            token['isSummon'] == true ||
            _key(token['summonKind']).isNotEmpty) {
          continue;
        }
        final tag = _key(token['sheetTag']);
        // Free pieces often have a token ID but no character identity.
        if (tag.isNotEmpty && tag != '---' && !local.contains(tag)) {
          missing.add(tag);
        }
      }
      if (missing.isNotEmpty) {
        pending[number] = missing;
        tags.addAll(missing);
      }
    }

    var hasSelected = false;
    var number = 0;
    for (final group in turnGroups) {
      number++;
      final active = selectedId.isNotEmpty && group['id'] == selectedId;
      if (active) hasSelected = true;
      if (group['trainingMode'] == true || group['masterOnlyDraft'] == true) {
        continue;
      }
      final tokens = active ? liveTokens : group['tokens'];
      if (tokens is Iterable) inspect(number, tokens);
    }
    if (!hasSelected) inspect(number + 1, liveTokens);

    final others = <String>{};
    if (tags.isNotEmpty) {
      for (final campaign in campaigns) {
        if (campaign['id'] == activeId) continue;
        final account = campaign['campaignDirectoryOwnerId'];
        if (account is String && account.isNotEmpty && account != owner) {
          continue;
        }
        for (final tag in _identities(campaign['schedePersonaggio'])) {
          if (tags.contains(tag)) others.add(tag);
        }
        if (others.length == tags.length) break;
      }
    }

    // Follow every parent edge at most once. A corrupt cycle, dangling
    // folder or duplicate ID is a warning, never a reason to drop a sheet.
    final parents = <String, String>{};
    final bad = <String>{};
    for (final folder in folders) {
      final id = '${folder['id'] ?? ''}';
      if (id.isEmpty || parents.containsKey(id)) bad.add(id);
      parents[id] = '${folder['parent'] ?? ''}';
    }
    final checked = <String>{};
    for (final start in parents.keys) {
      if (checked.contains(start)) continue;
      final path = <String>{};
      var id = start;
      while (id.isNotEmpty && !checked.contains(id)) {
        if (!path.add(id) || !parents.containsKey(id) || bad.contains(id)) {
          bad.addAll(path.where(parents.containsKey));
          break;
        }
        id = parents[id]!;
      }
      if (id.isNotEmpty && bad.contains(id)) bad.addAll(path);
      checked.addAll(path);
    }

    var outside = 0;
    for (final entry in placements.entries) {
      final record = entry.value;
      final folder = record is Map ? '${record['folder'] ?? ''}' : '';
      if (!local.contains(_key(entry.key)) ||
          record is! Map ||
          (folder.isNotEmpty &&
              (!parents.containsKey(folder) || bad.contains(folder)))) {
        outside++;
      }
    }

    return OculumCampaignReferences._(
      others.length,
      tags.length - others.length,
      outside,
      bad.length,
      List.unmodifiable([
        for (final entry in pending.entries)
          (
            number: entry.key,
            other: entry.value.intersection(others).length,
            unknown: entry.value.difference(others).length,
          ),
      ]),
    );
  }
}
