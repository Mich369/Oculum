import '../game/oculum_resurrection_stone.dart';

enum DiarySource { diary, fight, rebirth, quest, resurrection }

// Translate only the full quest templates. Keep custom titles verbatim.
String _englishQuestTitle(String title, String Function(String)? elementName) {
  final group = RegExp(
    r'^Sconfiggete ([23]) nemici di livello almeno (0|[1-9][0-9]*)$',
  ).firstMatch(title);
  if (group != null) {
    return 'Defeat ${group[1]} enemies of level ${group[2]} or higher';
  }
  final veil = RegExp(
    r'^Un membro del party raggiunge \+([3-9]|[1-9][0-9]+) Velo$',
  ).firstMatch(title);
  if (veil != null) {
    return 'A party member reaches +${veil[1]} Veil';
  }
  final single = RegExp(
    r'^Sconfiggete un nemico(?: ([a-z_]+))? di livello almeno (0|[1-9][0-9]*)$',
  ).firstMatch(title);
  if (single == null) return title;
  final level = single[2];
  final id = single[1];
  if (id == null) return 'Defeat an enemy of level $level or higher';
  if (elementName == null) return title;
  return 'Defeat an enemy of level $level or higher (${elementName(id)})';
}

/// Derived campaign memory. Never writes to a journal or to gameplay statistics.
class DiaryDocument {
  const DiaryDocument({
    required this.id,
    required this.author,
    required this.diary,
    required this.title,
    required this.text,
    required this.day,
    this.source = DiarySource.diary,
    this.ownerTag = '',
  });
  final String id, author, ownerTag, diary, title, text;
  final int day;
  final DiarySource source;
  bool get isFightReceipt => source == DiarySource.fight;
  bool get isRebirth => source == DiarySource.rebirth;
  bool get isRecorded => source != DiarySource.diary;

  int compareDay(DiaryDocument other) {
    if ((day > 0) != (other.day > 0)) return day > 0 ? -1 : 1;
    return day.compareTo(other.day);
  }
}

class DiaryEntity {
  const DiaryEntity(
    this.id,
    this.name,
    this.kind, [
    this.aliases = const [],
    this.linkType,
  ]);
  final String id, name, kind;
  final List<String> aliases;
  final String? linkType;
}

/// Accepted aliases preserve old diary links and classify new explicit choices.
const diaryLinkKindByType = <String, String>{
  'personaggio': 'character',
  'pg': 'character',
  'party': 'party',
  'creatura': 'creature',
  'mostro': 'creature',
  'nemico': 'enemy',
  'alleato': 'party',
  'alleata': 'party',
  'alleati': 'party',
  'morto': 'dead',
  'morta': 'dead',
  'obliterato': 'obliterated',
  'obliterata': 'obliterated',
  'obliterati': 'obliterated',
  'oblio': 'obliterated',
  'png': 'npc',
  'npc': 'npc',
  'luogo': 'place',
  'ambiente': 'place',
  'oggetto': 'item',
  'arma': 'weapon',
  'armatura': 'armor',
  'scudo': 'shield',
  'missione': 'quest',
  'quest': 'quest',
  'evento': 'event',
  'art': 'art',
  'titolo': 'title',
  'fazione': 'faction',
  'potenziamento': 'upgrade',
  'skill': 'skill',
  'abilità': 'skill',
  'forgiatura': 'forge',
  'crafting': 'crafting',
  'occhio dei caduti': 'fallen_eye',
  'occhio': 'fallen_eye',
};

class DiaryEvidence {
  const DiaryEvidence(this.document, this.start, this.end);
  final DiaryDocument document;
  final int start, end;
  String get quote => document.text.substring(start, end);
}

class DiaryRelation {
  const DiaryRelation(this.from, this.to, this.state, this.evidence);
  final String from, to, state;
  final DiaryEvidence evidence;
}

class DiaryCombatDeath {
  const DiaryCombatDeath({
    required this.id,
    required this.killerName,
    this.ownerTag = '',
    required this.victimTag,
    required this.victimName,
    this.day = 0,
  });

  final String id, killerName, ownerTag, victimTag, victimName;
  final int day;
}

/// One confirmed encounter from the viewpoint of a participating sheet.
/// The legacy combat-dead: prefix is the stable key even before a death.
class DiaryCombatEscape {
  const DiaryCombatEscape({
    required this.id,
    required this.observer,
    this.ownerTag = '',
    required this.opponentTag,
    required this.opponentName,
    required this.opponentFled,
    required this.day,
  });

  final String id, observer, ownerTag, opponentTag, opponentName;
  final bool opponentFled;
  final int day;
}

/// String IDs deliberately allow future states without an enum/save migration.
const diaryStateLabels = <String, String>{
  'rebirth': 'Rebirth',
  'quest_reward': 'Quest completata',
  'resurrected': 'Resurrezione',
  'seen': 'Avvistato',
  'met': 'Incontrato',
  'spoken': 'Parlato',
  'allied': 'Alleato',
  'hostile': 'Ostile',
  'fought': 'Combattuto',
  'injured': 'Ferito',
  'defeated': 'Sconfitto',
  'felled': 'Abbattuto',
  'killed': 'Ucciso',
  'escaped': 'Fuggito',
  'defeated_us': 'Ci ha sconfitto',
  'we_escaped': 'Noi siamo fuggiti',
  'captured': 'Catturato',
  'summoned': 'Evocato',
  'saved': 'Salvato',
  'betrayed': 'Tradito',
  'lost': 'Perso',
  'missing': 'Scomparso',
  'unknown': 'Stato sconosciuto',
  'uncertain': 'Esito incerto',
  'visited': 'Ha visitato',
  'observed_at': 'Osservato nel luogo',
  'written': 'Scritto in',
  'mentioned': 'Menzionato',
  'discovered': 'Scoperto',
  'died': 'Morto',
  'resonates': 'Risuona con',
};

const _englishStates = <String, String>{
  'rebirth': 'Rebirth',
  'quest_reward': 'Quest complete',
  'resurrected': 'Resurrection',
  'seen': 'Sighted',
  'met': 'Met',
  'spoken': 'Spoke to',
  'allied': 'Ally',
  'hostile': 'Hostile',
  'fought': 'Fought',
  'injured': 'Injured',
  'defeated': 'Defeated',
  'felled': 'Felled',
  'killed': 'Killed',
  'escaped': 'Escaped',
  'defeated_us': 'Defeated us',
  'we_escaped': 'We escaped',
  'captured': 'Captured',
  'summoned': 'Summoned',
  'saved': 'Saved',
  'betrayed': 'Betrayed',
  'lost': 'Lost',
  'missing': 'Missing',
  'unknown': 'Unknown',
  'uncertain': 'Uncertain',
  'visited': 'Visited',
  'observed_at': 'Seen at',
  'written': 'Written in',
  'mentioned': 'Mentioned',
  'discovered': 'Discovered',
  'died': 'Died',
  'resonates': 'Resonates with',
};

String diaryStateLabel(String state, {required bool english}) =>
    (english ? _englishStates : diaryStateLabels)[state] ?? state;

class DiaryMemory {
  DiaryMemory(this.entities, this.relations);
  final Map<String, DiaryEntity> entities;
  final List<DiaryRelation> relations;
  final Set<String> _combatDeaths = {};
  final Set<String> _combatEscapes = {};
  int _indexedLength = -1;
  final Map<String, List<DiaryRelation>> _backlinks = {};
  final Map<String, Set<String>> _connections = {};
  void invalidateRelationIndex() => _indexedLength = -1;

  void _addPersonalRecord(DiaryDocument doc, String state) {
    if (entities.containsKey(doc.id)) return;
    final author = 'character:${diaryKey(doc.author)}';
    entities.putIfAbsent(
      author,
      () => DiaryEntity(author, doc.author, 'character'),
    );
    entities[doc.id] = DiaryEntity(
      doc.id,
      '${doc.diary} · ${doc.author}',
      'event',
    );
    relations.add(
      DiaryRelation(
        author,
        doc.id,
        state,
        DiaryEvidence(doc, 0, doc.text.length),
      ),
    );
  }

  /// Read existing records only. Neither the death clock nor the time a
  /// reward was downloaded is the calendar day on which the event occurred.
  void addStoryReceipts({
    required Map<String, dynamic> sheet,
    required Object? questRewards,
    String Function(String)? englishElementName,
    required String campaign,
    required String questCampaign,
    required String ownerTag,
    required String owner,
    required bool english,
  }) {
    if (ownerTag.trim().isEmpty ||
        ownerTag == '---' ||
        owner.trim().isEmpty ||
        (sheet['sheetTag'] != null && sheet['sheetTag'] != ownerTag)) {
      return;
    }
    final tag = Uri.encodeComponent(ownerTag);
    final history = sheet['eyeMemoryResurrections'];
    for (final row in [
      if (history is List) ...history,
      sheet['resurrectionStoneWindow'],
    ]) {
      final window = OculumResurrectionWindow.fromJson(row);
      if (window == null ||
          !window.confirmedStoneUse ||
          window.campaignId != campaign) {
        continue;
      }
      final day = row is Map ? row['calendarDay'] : null;
      _addPersonalRecord(
        DiaryDocument(
          id: 'stone:$tag:${Uri.encodeComponent(campaign)}:${Uri.encodeComponent(window.deathId)}',
          author: owner,
          ownerTag: ownerTag,
          diary: english ? 'Resurrection' : 'Resurrezione',
          title: english ? 'Resurrection Stone' : 'Pietra della Resurrezione',
          text: english
              ? 'The stone brought $owner back to life.'
              : 'La Pietra ha riportato in vita $owner.',
          day: day is int && day > 0 ? day : 0,
          source: DiarySource.resurrection,
        ),
        'resurrected',
      );
    }

    final received = sheet['receivedPartyQuestRewards'];
    if (questCampaign.trim().isEmpty ||
        received is! List ||
        questRewards is! Map) {
      return;
    }
    // The party ledger also contains unrelated planar and monster bonuses.
    final prefix = '$questCampaign:';
    final questId = RegExp(r'^quest:[0-9]+:[012]$');
    for (final receipt in received.whereType<String>()) {
      if (!receipt.startsWith(prefix)) continue;
      final id = receipt.substring(prefix.length);
      if (!questId.hasMatch(id)) continue;
      final reward = questRewards[id];
      if (reward is! Map ||
          reward['id'] != id ||
          reward['recipient'] != ownerTag) {
        continue;
      }
      final title = reward['title'];
      if (title is! String || title.trim().isEmpty) continue;
      _addPersonalRecord(
        DiaryDocument(
          id: 'quest:$tag:${Uri.encodeComponent(questCampaign)}:$id',
          author: owner,
          ownerTag: ownerTag,
          diary: 'Quest',
          title: english ? 'Quest complete' : 'Quest completata',
          text: english
              ? '$owner completed “${_englishQuestTitle(title, englishElementName)}”.'
              : '$owner ha completato «$title».',
          day: 0,
          source: DiarySource.quest,
        ),
        'quest_reward',
      );
    }
  }

  /// Project the existing ledger, never the current switch or an inferred date.
  void addRebirthHistory({
    required Object? history,
    required String campaign,
    required String ownerTag,
    required String owner,
    required bool english,
  }) {
    if (history is! List ||
        campaign.isEmpty ||
        ownerTag.trim().isEmpty ||
        owner.trim().isEmpty) {
      return;
    }
    for (final row in history.whereType<Map>()) {
      final at = row['at'];
      final level = row['previousLevel'];
      final grade = row['gradePreserved'];
      final time = '${row['campaignDay'] ?? ''}';
      final cut = time.lastIndexOf(':');
      if (cut < 1 ||
          time.substring(0, cut) != campaign ||
          (int.tryParse(time.substring(cut + 1)) ?? -1) < 0 ||
          at is! String ||
          DateTime.tryParse(at) == null ||
          level is! int ||
          level < 0 ||
          grade is! int ||
          grade < 0) {
        continue;
      }
      final id =
          'rebirth:${Uri.encodeComponent(ownerTag)}:${Uri.encodeComponent(campaign)}:$at';
      final recordedDay = row['calendarDay'];
      final text = english
          ? '$owner completed Rebirth at level $level and kept grade $grade.'
          : '$owner ha compiuto il Rebirth al livello $level e ha mantenuto il Grado $grade.';
      final source = DiaryDocument(
        id: id,
        author: owner,
        ownerTag: ownerTag,
        diary: 'Rebirth',
        title: english ? 'A new cycle' : 'Un nuovo ciclo',
        text: text,
        day: recordedDay is int && recordedDay > 0 ? recordedDay : 0,
        source: DiarySource.rebirth,
      );
      _addPersonalRecord(source, 'rebirth');
    }
  }

  void addCombatEscapes(
    Iterable<DiaryCombatEscape> escapes, {
    bool english = false,
  }) {
    for (final event in escapes) {
      if (event.id.trim().isEmpty ||
          event.opponentTag.trim().isEmpty ||
          event.opponentName.trim().isEmpty ||
          event.observer.trim().isEmpty ||
          !_combatEscapes.add(event.id)) {
        continue;
      }
      final author = 'character:${diaryKey(event.observer)}';
      final opponent = 'combat-dead:${diaryKey(event.opponentTag)}';
      entities.putIfAbsent(
        author,
        () => DiaryEntity(author, event.observer, 'character'),
      );
      final previous = entities[opponent];
      if (previous == null ||
          (previous.kind == 'enemy' &&
              previous.name == '???' &&
              event.opponentName != '???')) {
        entities[opponent] = DiaryEntity(opponent, event.opponentName, 'enemy');
      }
      final text = event.opponentFled
          ? (english
                ? '${event.opponentName} fled the fight against ${event.observer}.'
                : '${event.opponentName} ha abbandonato lo scontro con ${event.observer}.')
          : (english
                ? '${event.observer} escaped from ${event.opponentName}.'
                : '${event.observer} ha preso la fuga davanti a ${event.opponentName}.');
      final source = DiaryDocument(
        id: 'combat-escape:${event.id}',
        author: event.observer,
        ownerTag: event.ownerTag,
        source: DiarySource.fight,
        diary: english ? 'Fight memories' : 'Memorie del Fight',
        title: event.opponentFled
            ? (english ? 'Enemy escaped' : 'Nemico in fuga')
            : (english ? 'Our escape' : 'La nostra fuga'),
        text: text,
        day: event.day,
      );
      relations.add(
        DiaryRelation(
          author,
          opponent,
          event.opponentFled ? 'escaped' : 'we_escaped',
          DiaryEvidence(source, 0, text.length),
        ),
      );
    }
  }

  void addCombatDeaths(
    Iterable<DiaryCombatDeath> deaths, {
    bool english = false,
  }) {
    for (final death in deaths) {
      if (death.id.isEmpty ||
          death.victimTag.isEmpty ||
          death.killerName.trim().isEmpty ||
          death.victimName.trim().isEmpty ||
          !_combatDeaths.add(death.id)) {
        continue;
      }
      final killerId = 'character:${diaryKey(death.killerName)}';
      final victimId = 'combat-dead:${diaryKey(death.victimTag)}';
      entities.putIfAbsent(
        killerId,
        () => DiaryEntity(killerId, death.killerName, 'character'),
      );
      final previous = entities[victimId];
      entities[victimId] = DiaryEntity(victimId, death.victimName, 'dead', [
        ...?previous?.aliases,
        if (previous != null &&
            previous.name != death.victimName &&
            previous.name != '???')
          previous.name,
      ]);
      final text = english
          ? '${death.killerName} dealt the final blow to ${death.victimName}.'
          : '${death.killerName} ha dato il colpo finale a ${death.victimName}.';
      final source = DiaryDocument(
        id: 'combat-death:${death.id}',
        source: DiarySource.fight,
        author: death.killerName,
        ownerTag: death.ownerTag,
        diary: english ? 'Fight memories' : 'Memorie del Fight',
        title: english ? 'Final blow' : 'Colpo finale',
        text: text,
        day: death.day,
      );
      relations.add(
        DiaryRelation(
          killerId,
          victimId,
          'killed',
          DiaryEvidence(source, 0, text.length),
        ),
      );
    }
  }

  void _ensureRelationIndex() {
    if (_indexedLength == relations.length) return;
    _backlinks.clear();
    _connections.clear();
    for (final relation in relations) {
      (_backlinks[relation.from] ??= []).add(relation);
      if (relation.from != relation.to) {
        (_backlinks[relation.to] ??= []).add(relation);
        (_connections[relation.from] ??= {}).add(relation.to);
        (_connections[relation.to] ??= {}).add(relation.from);
      }
    }
    _indexedLength = relations.length;
  }

  List<DiaryRelation> backlinks(String id) {
    _ensureRelationIndex();
    return List.of(_backlinks[id] ?? const <DiaryRelation>[]);
  }

  Set<String> diariesFor(String id) => backlinks(id)
      .map((r) => '${r.evidence.document.author}/${r.evidence.document.diary}')
      .toSet();

  /// Number of source-backed mentions and links. Repeated mentions deliberately
  /// increase the weight: the map reflects the living memory of the campaign.
  int mentionCount(String id) {
    _ensureRelationIndex();
    return _backlinks[id]?.length ?? 0;
  }

  int uniqueConnectionCount(String id) {
    _ensureRelationIndex();
    return _connections[id]?.length ?? 0;
  }

  double importance(String id) =>
      1 + mentionCount(id) * .55 + uniqueConnectionCount(id) * 1.25;
}

String diaryKey(String value) => value.trim().toLowerCase();

class DiaryMemoryBuilder {
  DiaryMemoryBuilder({this.additionalStates = const {}, this.english = false});
  final Map<String, String> additionalStates;
  final bool english;

  DiaryMemory build(
    List<DiaryDocument> documents,
    List<DiaryEntity> catalogue, {
    String? campaign,
  }) {
    final known = <String, DiaryEntity>{for (final e in catalogue) e.id: e};
    // The suggestion picker also supplies an indexed reference to each
    // character. Only collapse a one-to-one pair, never two actual sheets.
    final indexed = <String, List<DiaryEntity>>{};
    final indexId = RegExp(r'^character:[0-9]+$');
    for (final entity in known.values) {
      if (entity.kind == 'character' && indexId.hasMatch(entity.id)) {
        (indexed[diaryKey(entity.name)] ??= []).add(entity);
      }
    }
    for (final entry in indexed.entries) {
      if (entry.value.length != 1 ||
          entry.key.isEmpty ||
          entry.value.single.aliases.isNotEmpty ||
          entry.value.single.linkType != null) {
        continue;
      }
      final canonical = known['character:${entry.key}'];
      if (canonical != null &&
          canonical.kind == 'character' &&
          diaryKey(canonical.name) == entry.key &&
          !indexId.hasMatch(canonical.id)) {
        known.remove(entry.value.single.id);
      }
    }
    // Explicit links accept a type: [[luogo:Bosco Nero]], [[png:Arven]].
    for (final d in documents) {
      for (final m in RegExp(r'\[\[([^\]\n]+)\]\]').allMatches(d.text)) {
        final raw = m[1]!.split('|').first;
        final split = raw.indexOf(':');
        final name = (split < 0 ? raw : raw.substring(split + 1)).trim();
        if (name.isEmpty) continue;
        final kind = split < 0
            ? 'unknown'
            : diaryLinkKindByType[diaryKey(raw.substring(0, split))] ??
                  'unknown';
        final existing = known.values.where(
          (e) =>
              diaryKey(e.name) == diaryKey(name) ||
              e.aliases.any((a) => diaryKey(a) == diaryKey(name)),
        );
        if (existing.isEmpty) {
          known['$kind:${diaryKey(name)}'] = DiaryEntity(
            '$kind:${diaryKey(name)}',
            name,
            kind,
            const [],
            split < 0 ? null : raw.substring(0, split).trim(),
          );
        } else if (kind != 'unknown' && existing.length == 1) {
          final entity = existing.single;
          known[entity.id] = DiaryEntity(
            entity.id,
            entity.name,
            kind,
            entity.aliases,
            split < 0 ? entity.linkType : raw.substring(0, split).trim(),
          );
        }
      }
      for (final m in RegExp(
        r'\b(?:nel|nella|al|alla|a)\s+((?:Bosco|Foresta|Città|Villaggio|Tempio|Castello|Torre|Valle|Monte|Lago|Porto|Cripta|Rovine)\s+[A-ZÀ-Ý][\wÀ-ÿ]*(?:\s+[A-ZÀ-Ý][\wÀ-ÿ]*)*)',
      ).allMatches(d.text)) {
        final name = m[1]!;
        if (!known.values.any((e) => diaryKey(e.name) == diaryKey(name))) {
          known['place:${diaryKey(name)}'] = DiaryEntity(
            'place:${diaryKey(name)}',
            name,
            'place',
          );
        }
      }
      final freeNames = <String, String>{
        'npc':
            r'(?:parlato con|incontrato il mercante|incontrato la guardia|PNG)\s+([A-ZÀ-Ý][\wÀ-ÿ]+(?:\s+[A-ZÀ-Ý][\wÀ-ÿ]+)*)',
        'item':
            r'(?:oggetto|reliquia|artefatto|spada|sigillo)\s+([A-ZÀ-Ý][\wÀ-ÿ]+(?:\s+[A-ZÀ-Ý][\wÀ-ÿ]+)*)',
        'quest':
            r'(?:missione|incarico)\s+[«"“]?([A-ZÀ-Ý][\wÀ-ÿ]+(?:\s+[A-ZÀ-Ý][\wÀ-ÿ]+)*)',
      };
      for (final rule in freeNames.entries) {
        for (final match in RegExp(rule.value).allMatches(d.text)) {
          final name = match[1]!;
          if (!known.values.any((e) => diaryKey(e.name) == diaryKey(name))) {
            known['${rule.key}:${diaryKey(name)}'] = DiaryEntity(
              '${rule.key}:${diaryKey(name)}',
              name,
              rule.key,
            );
          }
        }
      }
    }
    final matchers = <String, RegExp>{
      for (final e in known.values)
        e.id: RegExp(
          '(?<![\\wÀ-ÿ])(?:${[e.name, ...e.aliases].where((n) => n.isNotEmpty).map(RegExp.escape).join('|')})(?![\\wÀ-ÿ])',
          caseSensitive: false,
        ),
    };
    final nodes = <String, DiaryEntity>{};
    final relations = <DiaryRelation>[];
    void add(
      DiaryEntity from,
      DiaryEntity to,
      String state,
      DiaryEvidence evidence,
    ) {
      nodes[from.id] = from;
      nodes[to.id] = to;
      relations.add(DiaryRelation(from.id, to.id, state, evidence));
    }

    for (final d in documents) {
      final candidates = known.values
          .where((e) => matchers[e.id]!.hasMatch(d.text))
          .toList();
      final author = DiaryEntity(
        'character:${diaryKey(d.author)}',
        d.author,
        'character',
      );
      final diary = DiaryEntity(
        'diary:${d.id}',
        '${d.diary} · ${d.title}',
        'diary',
      );
      DiaryEntity? previousTarget;
      DiaryEntity? previousPlace;
      for (final sentence in RegExp(r'[^.!?\n]+[.!?]?').allMatches(d.text)) {
        if (sentence[0]!.trim().isEmpty) continue;
        final evidence = DiaryEvidence(d, sentence.start, sentence.end);
        final text = sentence[0]!;
        final lower = text.toLowerCase();
        final mentioned = candidates
            .where((e) => matchers[e.id]!.hasMatch(text))
            .toList();
        add(author, diary, 'written', evidence);
        if (campaign != null) {
          add(
            DiaryEntity('campaign:${diaryKey(campaign)}', campaign, 'campaign'),
            diary,
            'written',
            evidence,
          );
        }
        final places = mentioned.where((e) => e.kind == 'place').toList();
        final targets = mentioned.where((e) => e.kind != 'place').toList();
        for (final place in places) {
          final visit = RegExp(
            '(?:nel|nella|al|alla|a)\\s+(?:\\[\\[luogo:)?${RegExp.escape(place.name)}',
            caseSensitive: false,
          ).hasMatch(text);
          add(
            author,
            place,
            visit && !RegExp(r'\bnon\b|forse|vorrei|andremo').hasMatch(lower)
                ? 'visited'
                : 'mentioned',
            evidence,
          );
        }
        String? resolvedPronoun;
        if (targets.isEmpty && previousTarget != null) {
          final previousActor = const {
            'character',
            'party',
            'npc',
            'enemy',
            'creature',
            'dead',
            'unknown',
          }.contains(previousTarget.kind);
          if (previousActor) {
            resolvedPronoun = RegExp(
              r'^\s*((?:he|she)(?=\s+(?:was killed|died|fled|escaped)\b)|lui|lei|esso|essa)\b',
            ).firstMatch(lower)?.group(1);
          }
          final object = RegExp(
            r'\b(lo|abbatterlo|ucciderlo|sconfiggerlo)\b',
          ).hasMatch(lower);
          if (resolvedPronoun != null ||
              object ||
              RegExp(r'\b(lui|lei|esso)\b').hasMatch(lower)) {
            targets.add(previousTarget);
          }
        }
        for (final target in targets) {
          // Several subjects in a sentence are not enough to assign an outcome.
          final states = targets.length == 1
              ? _states(lower, matchers[target.id]!, resolvedPronoun)
              : ['mentioned'];
          for (final state in states) {
            add(author, target, state, evidence);
          }
          add(target, diary, 'mentioned', evidence);
          if (states.any(
            (s) => [
              'fought',
              'killed',
              'felled',
              'defeated',
              'defeated_us',
              'we_escaped',
              'escaped',
              'betrayed',
              'allied',
            ].contains(s),
          )) {
            final event = DiaryEntity(
              'event:${d.id}:${sentence.start}',
              '${states.map((s) => diaryStateLabel(s, english: english)).join(' · ')} — ${target.name}',
              'event',
            );
            add(author, event, 'mentioned', evidence);
            add(event, target, 'mentioned', evidence);
            add(event, diary, 'written', evidence);
          }
          final place = places.length == 1 ? places.single : previousPlace;
          if (place != null &&
              states.any((s) => ['seen', 'met', 'fought'].contains(s))) {
            add(target, place, 'observed_at', evidence);
          }
        }
        // Co-mentioned entities form a source-backed resonance. This adds
        // structure without inventing an outcome or changing the diary text.
        final coMentioned = <DiaryEntity>[...places, ...targets];
        if (coMentioned.length > 1) {
          for (var left = 0; left < coMentioned.length; left++) {
            for (var right = left + 1; right < coMentioned.length; right++) {
              add(coMentioned[left], coMentioned[right], 'resonates', evidence);
            }
          }
        }
        previousTarget = targets.length == 1 ? targets.single : null;
        previousPlace = places.length == 1 ? places.single : null;
      }
    }
    return DiaryMemory(nodes, relations);
  }

  // The auxiliary and participle identify the author, even when the object
  // comes first. The object suffix ends at a word boundary, before time/place.
  static final _authorOutcome = RegExp(
    r'\b(?:(?:io|noi)\s+)?(?:sono\s+riuscit[oa]|siamo\s+riuscit[ie])\s+ad?\s+'
    r'(uccider|abbatter|sconfigger)l([oa])\b',
  );

  List<String> _states(String text, RegExp target, String? resolvedPronoun) {
    if (RegExp(
      r'\bnon so\b|non sappiamo|forse|incert|chissà|potrebbe|sia morto|sembra|pare che|credo|spero|vorrei|avrei|sogn|sarebbe|ha detto|dice che|secondo|cercherò|voglio|dovremo|\b(?:maybe|perhaps|might|allegedly|rumou?red|if|dreamed)\b',
    ).hasMatch(text)) {
      return ['uncertain'];
    }
    final result = <String>[];
    // Split contrastive/coordinate clauses so a negated fight does not erase a meeting.
    final clauses = text.split(
      RegExp(
        r"\bma\b|\bperò(?=\s)|;|,|\be\b|\bbut\b|\band\b(?=\s+(?:i|we|they|he|she|not|never|[a-z]+n['’]t|(?:did|do|does|have|has|had|was|were)\s+not)\b)",
      ),
    );
    for (final clause in clauses) {
      // Keep shared adjectives and explicit references to the original actor.
      // "He fled and I killed him" refers back, "and she died" does not.
      final subject = resolvedPronoun == null
          ? null
          : RegExp(
              r'^\s*(lui|lei|esso|essa|io|tu|noi|voi|loro|he|she|i|you|we|they|it)\b',
            ).firstMatch(clause);
      final directObject =
          resolvedPronoun != null &&
          _actsOnPreviousActor(clause, resolvedPronoun);
      if (subject != null && subject[1] != resolvedPronoun && !directObject) {
        break;
      }
      if (RegExp(
        r"\bnon\b|\bmai\b|senza|nessun|\b(?:not|never|without|[a-z]+n['’]t)\b",
      ).hasMatch(clause)) {
        continue;
      }
      // Passive reports identify a victim, not an author of the killing.
      final plain = clause.replaceAllMapped(
        RegExp(r'\[\[([^\]\n]+)\]\]'),
        (m) => m[1]!.split('|').first.split(':').last.trim(),
      );
      final passive = RegExp(
        r'\s+(?:(?:è|era) (?:mort[oa]|stat[oa] uccis[oa])|was killed|died)\b',
      );
      final victim = resolvedPronoun == null
          ? target
                .allMatches(plain)
                .any((m) => passive.matchAsPrefix(plain, m.end) != null)
          : subject != null &&
                subject[1] == resolvedPronoun &&
                passive.matchAsPrefix(plain, subject.end) != null;
      if (victim) {
        result.add('died');
      }
      if (resolvedPronoun == null || directObject) {
        final outcome = _authorOutcome.firstMatch(plain);
        final named = target.firstMatch(plain);
        // A named topic must lead straight into the author action.
        // "Davanti ad Arven" on either side only identifies a witness.
        if (outcome != null &&
            (named == null ||
                (named.end <= outcome.start &&
                    plain.substring(0, named.start).trim().isEmpty &&
                    plain
                        .substring(named.end, outcome.start)
                        .trim()
                        .isEmpty))) {
          result.add(switch (outcome[1]) {
            'uccider' => 'killed',
            'abbatter' => 'felled',
            _ => 'defeated',
          });
        }
      }
      final rules = <String, String>{
        'we_escaped':
            r'(?:abbiamo|ho|siamo|sono).*(?:scapp|fugg)|dovuto scapp|\b(?:we|i) (?:escaped|fled|ran away)\b',
        'defeated_us': r'(?:ci|mi) ha sconfitt|ci hanno sconfitt',
        'escaped':
            r'(?:è|era|ha|sono) fuggit|è scappat|\b(?:escaped|fled|ran away)\b',
        'killed': r'\b(?:ho|abbiamo) uccis|\b(?:we|i) (?:killed|slew)\b',
        'felled': r'\b(?:ho|abbiamo) abbatt',
        'defeated': r'\b(?:ho|abbiamo) sconfitt',
        'fought': r'combatt|affrontat|lottato|\bfought\b',
        'met': r'incontrat|\bmet\b',
        'seen': r'avvistat|ho visto|abbiamo visto',
        'spoken': r'parlato|dialogato',
        'allied': r'alleat|alleanza',
        'hostile': r'ostil|nemico',
        'injured': r'ferit',
        'captured': r'catturat',
        'summoned': r'evocat',
        'saved': r'salvat',
        'betrayed': r'tradit',
        'lost': r'perso|perdut',
        'missing': r'scompars',
        'discovered': r'scopert|trovat',
        ...additionalStates,
      };
      for (final rule in rules.entries) {
        // A witness is not the victim of an action in a subordinate clause.
        // A pronoun alone can establish a passive death, never an author's kill.
        if (resolvedPronoun != null &&
            !directObject &&
            const {'killed', 'felled', 'defeated'}.contains(rule.key)) {
          continue;
        }
        if (RegExp(rule.value).hasMatch(clause)) result.add(rule.key);
      }
    }
    if (result.contains('we_escaped')) {
      result.removeWhere((s) => s == 'escaped');
    }
    return result.isEmpty ? ['mentioned'] : result.toSet().toList();
  }

  bool _actsOnPreviousActor(String clause, String pronoun) {
    final text = clause.trim().replaceFirst(RegExp(r'[.!?]+$'), '');
    if (pronoun == 'he' || pronoun == 'she') {
      final object = pronoun == 'he' ? 'him' : 'her';
      return RegExp(
        '^(?:i|we) (?:killed|slew|fought|met) $object'
        r'$',
      ).hasMatch(text);
    }
    // The elided Italian object "l’" is ambiguous until the participle.
    final ending = pronoun == 'lei' || pronoun == 'essa' ? 'a' : 'o';
    // In "sono riuscita a ucciderlo", the participle describes the author.
    // Only the object attached to the infinitive identifies the victim.
    final infinitive = _authorOutcome.matchAsPrefix(text);
    if (infinitive != null) return infinitive[2] == ending;
    final action = RegExp(
      r"^(?:(?:io|noi)\s+)?(?:l['’]|l([oa])\s+)(?:ho|abbiamo)\s+"
      r"(?:uccis|sconfitt|abbattut|incontrat|salvat|catturat|ferit|affrontat)([oa])$",
    ).firstMatch(text);
    return action != null &&
        action[2] == ending &&
        (action[1] == null || action[1] == ending);
  }
}
